-- At a vendor: buy the vendor mats for the meat you carry, and sell the food you cooked.
--
-- For each recipe you flip:
--   * Buy: crafts = what your meat allows. A vendor mat several recipes use is bought once, for all
--     of them: what they need together less what you carry, rounded up to the vendor's bundle,
--     then cut down until it fits your gold (shared by all tickets) and your bag space (each
--     ticket's own, keeping N slots free for the food).
--   * Sell: all of that recipe's food in your bags. Nothing else is ever sold.
-- Nothing happens until you click, except recipes with Auto ticked (session only, never saved).
-- Selling checks the vendor is still open before every single call: with no vendor open,
-- using the food would EAT it.
local _, ns = ...
local U, R, P, F, L = ns.U, ns.R, ns.P, ns.F, ns.L
local V = {}
ns.V = V

local STEP = 0.2          -- seconds between buy / sell steps
local SELL_PER_STEP = 6   -- stacks sold per step

local TRANSIT = 10        -- seconds a purchase has to show up in the bags

local merchantOpen = false
local job                 -- the buy/sell job in progress
local inTransit = {}      -- [itemID] = { qty, base, t }: bought, not in the bags yet (the server is a moment behind)
local auto = {}           -- [recipe key] = { buy = bool, sell = bool }: session only, never saved

function V.IsOpen()
  return merchantOpen and (not MerchantFrame or MerchantFrame:IsShown()) and true or false
end

function V.Job() return job end

function V.Auto(key)
  auto[key] = auto[key] or {}
  return auto[key]
end

---------------------------------------------------------------------------
-- What you carry, counting purchases still on their way to the bags. Without this, a plan made
-- right after a buy (Do all goes ticket by ticket; or two quick Buy clicks) sees the mats
-- missing still and buys them again: 1.2.1-1.2.4 bought a mat 4 tickets share 4 times over.

--
-- A purchase goes in the books only as it reaches the bags (1.6.4). The vendor refuses what
-- doesn't fit (bags full) and takes no gold for it, so booking it when sent counted mats never
-- bought. Arrivals are what the bags gain: cooking or banking the same mat meanwhile only lowers
-- the count, so it isn't mistaken for a purchase that failed.

-- inTransit[id] = { qty = bought, arrived = landed so far, last = the bag count last seen,
--   t = time of the latest purchase, unit = copper each }
local function Settle(id)
  local p = inTransit[id]
  if not p then return end
  local n = U.Count(id)
  if n > p.last then
    local got = math.min(n - p.last, p.qty - p.arrived)
    if got > 0 then
      p.arrived = p.arrived + got
      L.Spent("mats", id, got, got * p.unit)
    end
  end
  p.last = n
  if p.arrived >= p.qty then
    inTransit[id] = nil
  elseif GetTime() - p.t > TRANSIT then
    ns.Log("warn", "bought %d %s, but only %d reached the bags after %ds (bags full?): the other %d not booked",
      p.qty, U.ItemName(id), p.arrived, TRANSIT, p.qty - p.arrived)
    inTransit[id] = nil
  end
end

function V.Owned(id)
  Settle(id)
  local p = inTransit[id]
  local n = U.Count(id)
  return p and (n + p.qty - p.arrived) or n
end

-- before: what the bags held just before this purchase (the first of a job starts the count)
local function Bought(id, q, before, unit)
  local p = inTransit[id]
  if p then p.qty, p.t, p.unit = p.qty + q, GetTime(), unit
  else
    p = { qty = q, arrived = 0, last = before, t = GetTime(), unit = unit }
    inTransit[id] = p
  end
  Settle(id)                                   -- (already there, if the client was quick)
  ns.After(TRANSIT + 0.5, Settle, id)          -- what never arrives is let go, even with no bag change
end

-- The bag slots purchases still on their way will take. Those slots read as empty until the items
-- land, so without this a plan made right after a buy (Do all's next ticket) counted them as room
-- and filled the bags past the slots kept free (before 1.6.4).
function V.TransitSlots()
  local ids, n = {}, 0
  for id in pairs(inTransit) do ids[#ids + 1] = id end
  for _, id in ipairs(ids) do
    local owned, have = V.Owned(id), U.Count(id)
    if owned > have then
      local st = U.ItemStack(id)
      n = n + math.ceil(owned / st) - math.ceil(have / st)
    end
  end
  return n
end

-- once the bags have it, it's simply in the bags (so cooking it right away isn't miscounted)
ns.On("BAG_UPDATE_DELAYED", function()
  local ids = {}
  for id in pairs(inTransit) do ids[#ids + 1] = id end
  for _, id in ipairs(ids) do Settle(id) end
end)

---------------------------------------------------------------------------
-- Merchant scan

local reagentSet
local function Reagents()
  if not reagentSet then
    reagentSet = {}
    for _, r in ipairs(R.All()) do
      for _, g in ipairs(r.reagents) do reagentSet[g[1]] = true end
    end
  end
  return reagentSet
end
ns.Listen("RECIPES", function() reagentSet = nil end)

-- [itemID] = { index, unit = copper per item, bundle = items per purchase } for plain-gold,
-- unlimited items here. Cooking reagents seen here are remembered as vendor items.
function V.Scan()
  local sells, reagents = {}, Reagents()
  for i = 1, (GetMerchantNumItems and GetMerchantNumItems() or 0) do
    local id = GetMerchantItemID and GetMerchantItemID(i)
    local price, bundle, available, extended
    if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
      local info = C_MerchantFrame.GetItemInfo(i)
      if info then price, bundle, available, extended = info.price, info.stackCount, info.numAvailable, info.hasExtendedCost end
    elseif GetMerchantItemInfo then
      local _
      _, _, price, bundle, available, _, _, extended = GetMerchantItemInfo(i)
    end
    if id and price and price > 0 and not extended and (available == nil or available < 0) then
      bundle = math.max(1, bundle or 1)
      sells[id] = { index = i, unit = price / bundle, bundle = bundle }
      if reagents[id] then P.SeenAtVendor(id, price / bundle) end
    end
  end
  return sells
end

---------------------------------------------------------------------------
-- The plan
--
-- Your mats belong to no recipe in particular: you may cook any ticket first.
--   * Each ticket says what IT needs to cook what its meat allows, counting everything in your
--     bags (needs), and, for a vendor mat another ticket uses too, how many are short for all of
--     them together (shared). (Before 1.2.1 the most profitable recipe claimed the mats you carry,
--     so a later ticket said "needs Hot Spice" when it had plenty to be cooked first.)
--   * At a vendor, buying is pooled: per vendor mat, what all your tickets need together less what
--     you carry. A ticket's Buy buys the pooled amount of each of its mats (marked when it's for
--     another ticket too), so you leave with enough for every ticket, whichever you cook first.
--   * Only when gold runs short does order matter: the most profitable recipes are funded first.
--     Bag space isn't shared out: each Buy fits the bags as they are (cooking frees room again).
--
-- Returns a list of entries, one per recipe you flip with something to do:
--   { recipe, d (F.Profit), cookable, have,
--     sell = { count, value },
--     needs = { {id, qty} }               vendor mats this recipe is short of on its own
--     shared = { {id, qty, with = {names}} }   enough for this one, short for all together
--     buy = { crafts, wanted, items = { {id, qty, index, bundle, cost, with} }, cost, limit }   (at a vendor)
--     missing = { names }                 vendor mats this vendor doesn't sell (at a vendor) }
function V.Plan()
  local atVendor = V.IsOpen()
  local sells = atVendor and V.Scan() or {}
  local out = {}
  local owned, demand, users = {}, {}, {}   -- per vendor mat: in your bags, wanted by all tickets, by which
  for _, d in ipairs(F.Ranked(R.Selected(), "profit", true)) do
    local r = d.recipe
    local e = { recipe = r, d = d, have = U.Count(r.product), cookable = F.Cookable(r) }
    if e.have > 0 then e.sell = { count = e.have, value = d.each and d.each * e.have } end
    if e.cookable > 0 then
      for _, g in ipairs(r.reagents) do
        local id = g[1]
        if P.IsVendorItem(id) then
          owned[id] = owned[id] or V.Owned(id)
          demand[id] = (demand[id] or 0) + e.cookable * g[2]
          users[id] = users[id] or {}
          users[id][#users[id] + 1] = r
        end
      end
    end
    if e.sell or e.cookable > 0 then out[#out + 1] = e end
  end

  local function Others(id, r)
    local names, recipes = {}, {}
    for _, o in ipairs(users[id] or {}) do
      if o ~= r then names[#names + 1] = o.name; recipes[#recipes + 1] = o end
    end
    return names, recipes
  end

  -- each ticket on its own, and what's short for all of them together
  for _, e in ipairs(out) do
    if e.cookable > 0 then
      e.needs, e.shared = {}, {}
      for _, g in ipairs(e.recipe.reagents) do
        local id = g[1]
        if P.IsVendorItem(id) then
          local own, all = e.cookable * g[2] - owned[id], demand[id] - owned[id]
          if own > 0 then
            e.needs[#e.needs + 1] = { id = id, qty = own }
          elseif all > 0 then
            e.shared[#e.shared + 1] = { id = id, qty = all, with = Others(id, e.recipe) }
          end
        end
      end
    end
  end
  if not atVendor then return out end

  -- At a vendor: the pooled purchase. Gold is shared, best profit first: what's spent is gone.
  local money = GetMoney()
  local claimed, buying = {}, {}   -- per vendor mat: wanted by the crafts funded so far; to buy so far
  local function Extra(r, n)       -- what n crafts of r add to the purchase: { [id] = qty }, copper
    local add, total = {}, 0
    for _, g in ipairs(r.reagents) do
      local id, s = g[1], sells[g[1]]
      if P.IsVendorItem(id) and s then
        local want = math.max(0, (claimed[id] or 0) + n * g[2] - owned[id])
        local qty = math.ceil(want / s.bundle) * s.bundle - (buying[id] or 0)
        if qty > 0 then
          add[id] = qty
          total = total + math.ceil(qty * s.unit)
        end
      end
    end
    return add, total
  end
  for _, e in ipairs(out) do
    if e.cookable > 0 then
      local r, n, limit = e.recipe, e.cookable, nil
      local add, total = Extra(r, n)
      while n > 0 and total > money do
        limit = "gold"
        n = n - 1
        add, total = Extra(r, n)
      end
      money = money - total
      for id, q in pairs(add) do buying[id] = (buying[id] or 0) + q end
      for _, g in ipairs(r.reagents) do
        if P.IsVendorItem(g[1]) then claimed[g[1]] = (claimed[g[1]] or 0) + n * g[2] end
      end
      e.funded, e.limit = n, limit
    end
  end

  -- Bag space is each ticket's own (1.2.8). Cooking frees it again (you can cook with the vendor
  -- open), so one ticket's purchase doesn't take another's room: each Buy is judged against the
  -- free slots as they are. Whichever you press first gets the room, and the plan is made again
  -- once the bags change. (Before, the most profitable ticket claimed the room first and the next
  -- said "Only 0 of 268: not enough bag space" with the bags half empty.)
  -- Slots still to be filled by purchases on their way aren't room.
  local empty, coming, keep = U.FreeSlots(), V.TransitSlots(), ns.S.keepSlots or 1
  local free = math.max(0, empty - coming - keep)
  V.lastRoom = string.format("%d empty, %d for purchases on their way, %d kept free: room %d", empty, coming, keep, free)
  local function Slots(qtys)        -- { [id] = qty } -> the slots those take beyond your stacks
    local n = 0
    for id, q in pairs(qtys) do
      local st, have = U.ItemStack(id), owned[id]
      n = n + math.ceil((have + q) / st) - math.ceil(have / st)
    end
    return n
  end
  local function Own(r, n)          -- what n crafts of r need bought, for this ticket alone
    local q = {}
    for _, g in ipairs(r.reagents) do
      local id, s = g[1], sells[g[1]]
      if P.IsVendorItem(id) and s then
        local want = math.max(0, n * g[2] - owned[id])
        local qty = math.min(buying[id] or 0, math.ceil(want / s.bundle) * s.bundle)
        if qty > 0 then q[id] = qty end
      end
    end
    return q
  end

  -- each ticket's Buy: the pooled amount of each of its mats, or its own when that's all there's room for
  for _, e in ipairs(out) do
    if e.cookable > 0 then
      local r = e.recipe
      local qtys, crafts, alone = {}, e.funded, false
      for _, g in ipairs(r.reagents) do
        if sells[g[1]] and (buying[g[1]] or 0) > 0 then qtys[g[1]] = buying[g[1]] end
      end
      if Slots(qtys) > free then
        alone = true
        qtys = Own(r, crafts)
        while crafts > 0 and Slots(qtys) > free do
          crafts = crafts - 1
          qtys = Own(r, crafts)
        end
        if crafts < e.funded then e.limit = "bag space" end
        ns.Log("debug", "plan: %s: room in the bags (%d slots) for %d of %d", r.name, free, crafts, e.cookable)
      end
      local items, total, missing = {}, 0, {}
      for _, g in ipairs(r.reagents) do
        local id = g[1]
        if P.IsVendorItem(id) then
          local s = sells[id]
          if s and qtys[id] then
            local c = math.ceil(qtys[id] * s.unit)
            local names, recipes = Others(id, r)
            items[#items + 1] = { id = id, qty = qtys[id], index = s.index, bundle = s.bundle, cost = c,
              with = alone and {} or names, withRecipes = alone and {} or recipes }
            total = total + c
          elseif not s and demand[id] > owned[id] then
            missing[#missing + 1] = U.ItemName(id)
          end
        end
      end
      if not e.limit then crafts = e.cookable end
      if #items > 0 then
        e.buy = { crafts = crafts, wanted = e.cookable, items = items, cost = total, limit = e.limit }
      elseif e.limit then
        e.buy = { crafts = 0, wanted = e.cookable, items = {}, cost = 0, limit = e.limit }
      end
      if #missing > 0 then e.missing = missing end
    end
  end
  return out
end

-- Is there anything to buy or sell here?
function V.HasWork(plan)
  for _, e in ipairs(plan or V.Plan()) do
    if e.sell or (e.buy and e.buy.crafts > 0) then return true end
  end
  return false
end

---------------------------------------------------------------------------
-- Jobs: one step every STEP seconds; stops the moment the vendor closes.

local function RunJob(kind, recipe, steps, total, onDone)
  if job then
    ns.Log("info", "vendor job %s for %s refused: another job is running", kind, recipe and recipe.name or "?")
    return false
  end
  job = { kind = kind, recipe = recipe, steps = steps, i = 1, done = 0, total = total, onDone = onDone }
  ns.Log("info", "vendor job %s for %s: %d steps, %d items", kind, recipe and recipe.name or "?", #steps, total or 0)
  ns.Send("JOB", job)
  job.ticker = ns.Ticker(STEP, function()
    local j = job
    if not j then return end
    if not V.IsOpen() then return V.Cancel() end
    local step = j.steps[j.i]
    local again = false
    if step then
      local ok, res = ns.Safe(step, j)
      again = ok and res
    end
    if job ~= j then return end              -- cancelled during the step
    if not again then j.i = j.i + 1 end
    if j.i > #j.steps then
      j.ticker:Cancel()
      job = nil
      ns.Log("info", "vendor job %s for %s done: %d of %d", j.kind, j.recipe and j.recipe.name or "?", j.done or 0, j.total or 0)
      ns.Send("JOB", nil)
      if j.onDone then ns.Safe(j.onDone) end
    else
      ns.Send("JOB", j)
    end
  end)
  return true
end

function V.Cancel(quiet)
  local j = job
  if not j then return end
  j.ticker:Cancel()
  job = nil
  ns.Log("warn", "vendor job %s for %s cancelled at step %d of %d (%d of %d done): vendor open=%s",
    j.kind, j.recipe and j.recipe.name or "?", j.i, #j.steps, j.done or 0, j.total or 0, tostring(V.IsOpen()))
  if not quiet then ns.Print(ns.Text("vendorClosed")) end
  ns.Send("JOB", nil, "cancelled")
end

function V.Buy(e, onDone)
  local b = e.buy
  if not b or #b.items == 0 or b.crafts <= 0 then if onDone then onDone() end return false end
  if not V.IsOpen() then return false end
  local steps, total = {}, 0
  for _, it in ipairs(b.items) do
    local index, id, left = it.index, it.id, it.qty
    local unit = it.cost / it.qty
    local maxStack = math.max(1, (GetMerchantItemMaxStack and GetMerchantItemMaxStack(index)) or U.ItemStack(id))
    while left > 0 do
      local q = it.bundle > 1 and it.bundle or math.min(left, maxStack)
      local bundleBuy = it.bundle > 1
      steps[#steps + 1] = function(j)
        if not V.IsOpen() then
          ns.Log("info", "buy step skipped: the vendor isn't open")
          return
        end
        ns.Log("debug", "BuyMerchantItem(%d%s) for %s", index, bundleBuy and "" or (", " .. q), U.ItemName(id))
        local before = U.Count(id)
        if bundleBuy then BuyMerchantItem(index) else BuyMerchantItem(index, q) end
        Bought(id, q, before, unit)          -- booked as it reaches the bags
        j.done = j.done + q
      end
      total = total + q
      left = left - q
    end
  end
  return RunJob("buy", e.recipe, steps, total, function()
    local parts = {}
    for _, it in ipairs(b.items) do parts[#parts + 1] = it.qty .. " " .. U.ItemName(it.id) end
    ns.Print(ns.Text("boughtChat", table.concat(parts, ", "), U.Money(b.cost), b.crafts, e.recipe.name))
    ns.Send("BOUGHT", e)
    if onDone then onDone() end
  end)
end

function V.Sell(e, onDone)
  local r = e.recipe
  local id = r.product
  if not V.IsOpen() then return false end
  local price = U.SellPrice(id) or 0
  local sold, value, cost, tries = 0, 0, 0, 0
  if ns.Stock then ns.Stock.Snapshot(); ns.Stock.FoodReconcile(id) end   -- food gone by other means leaves first
  local step = function(j)
    local n, any = 0, false
    U.EachBagItem(function(bag, slot, info)
      if info.itemID ~= id then return end
      any = true
      if info.isLocked or n >= SELL_PER_STEP then return end
      -- the vendor must still be open for this very call, or the food gets eaten
      if not V.IsOpen() then
        ns.Log("info", "sell stopped before bag %d slot %d: the vendor closed", bag, slot)
        return true
      end
      ns.Log("debug", "UseContainerItem(%d, %d): %d %s", bag, slot, info.stackCount or 1, U.ItemName(id))
      C_Container.UseContainerItem(bag, slot)
      local c = info.stackCount or 1
      sold, value, n = sold + c, value + c * price, n + 1
      cost = cost + L.Sold(r, c, c * price)
      j.done = sold
    end)
    tries = tries + 1
    return any and tries < 60 and V.IsOpen()   -- again while any are left (locked ones finish selling)
  end
  return RunJob("sell", r, { step }, e.have or U.Count(id), function()
    if sold > 0 then
      local profit = value - cost
      ns.Print(ns.Text("soldChat", sold, r.name, U.Money(value)) .. " " .. ns.Text("soldProfit", ns.Signed(profit)))
      L.OrderDone()
      ns.Send("SOLD", r, sold, value, profit)
    end
    if onDone then onDone() end
  end)
end

-- Runs actions { {kind = "buy"|"sell", e = entry} } one after another (selling first frees
-- bag space for the mats).
function V.DoAll(list)
  table.sort(list, function(a, b) return (a.kind == "sell" and 0 or 1) < (b.kind == "sell" and 0 or 1) end)
  local i = 0
  local function nextAction()
    i = i + 1
    local a = list[i]
    if not a or not V.IsOpen() then return end
    if a.kind == "sell" then
      if not V.Sell(a.e, nextAction) then nextAction() end
    else
      -- plan the buy again: selling changed bag space and gold
      local fresh
      for _, e in ipairs(V.Plan()) do if e.recipe == a.e.recipe then fresh = e end end
      local parts = {}
      for _, it in ipairs(fresh and fresh.buy and fresh.buy.items or {}) do parts[#parts + 1] = it.qty .. " " .. U.ItemName(it.id) end
      ns.Log("info", "do all: %s, planned again (bag slots: %s): %s", a.e.recipe.name, V.lastRoom or "?",
        #parts > 0 and table.concat(parts, ", ") or "nothing left to buy")
      if not (fresh and V.Buy(fresh, nextAction)) then nextAction() end
    end
  end
  nextAction()
end

-- Everything there is to do here.
function V.AllActions(plan)
  local list = {}
  for _, e in ipairs(plan or V.Plan()) do
    if e.sell then list[#list + 1] = { kind = "sell", e = e } end
    if e.buy and e.buy.crafts > 0 then list[#list + 1] = { kind = "buy", e = e } end
  end
  return list
end

---------------------------------------------------------------------------
-- Auto: ticked recipes are bought and sold on opening a vendor without asking, and food cooked
-- while you stand there is sold too.

local function RunAuto()
  local plan = V.Plan()
  local list, asks = {}, false
  for _, e in ipairs(plan) do
    local a = auto[e.recipe.key] or {}
    if e.sell then
      if a.sell then list[#list + 1] = { kind = "sell", e = e } else asks = true end
    end
    if e.buy and e.buy.crafts > 0 then
      if a.buy then list[#list + 1] = { kind = "buy", e = e } else asks = true end
    end
  end
  ns.Log("info", "vendor: %d recipes with work, %d auto actions, asks=%s", #plan, #list, tostring(asks))
  if asks or #list > 0 then ns.Send("VENDOR_WORK", asks, #list) end
  if #list > 0 then V.DoAll(list) end
end

local function AutoSellNew()
  if job or not V.IsOpen() then return end
  for _, e in ipairs(V.Plan()) do
    if e.sell and (auto[e.recipe.key] or {}).sell then return V.Sell(e) end
  end
end

---------------------------------------------------------------------------
-- Events

ns.On("MERCHANT_SHOW", function()
  merchantOpen = true
  local ok, sells = pcall(V.Scan)
  local supplies = false   -- does it sell a mat of a recipe you flip? (a cooking supplies vendor)
  if ok then
    for _, r in ipairs(R.Selected()) do
      for _, g in ipairs(r.reagents) do
        if sells[g[1]] and P.IsVendorItem(g[1]) then supplies = true end
      end
    end
    -- (the prices aren't logged: they only change with reputation, and filled the log)
    local found = 0
    for id in pairs(sells) do if Reagents()[id] then found = found + 1 end end
    ns.Log("info", "vendor open: %d items for sale, supplies for your recipes: %s, %d cooking reagents (C_MerchantFrame.GetItemInfo=%s)",
      GetMerchantNumItems and GetMerchantNumItems() or -1, tostring(supplies), found,
      tostring(C_MerchantFrame and C_MerchantFrame.GetItemInfo ~= nil))
  else
    ns.Log("warn", "vendor scan failed: %s", tostring(sells))
  end
  ns.Send("VENDOR", "show", supplies)
  ns.After(0.3, function() if V.IsOpen() then RunAuto() end end)
  ns.After(2, ns.TaintCheck, "vendor")
end)

ns.On("MERCHANT_CLOSED", function()
  merchantOpen = false
  ns.Log("info", "vendor closed%s", job and " (a job was running)" or "")
  if job then V.Cancel() end
  ns.Send("VENDOR", "close")
end)

ns.On("MERCHANT_UPDATE", function()
  if V.IsOpen() then ns.Soon("merchantUpdate", 0.3, function() ns.Send("VENDOR", "update") end) end
end)

ns.On("BAG_UPDATE_DELAYED", function()
  ns.Soon("bags", 0.3, function()
    if V.IsOpen() and not job then AutoSellNew() end
    ns.Send("BAGS")
  end)
end)
