-- Stock: what you paid for the meat, across all your characters on this ruleset.
--
--   * Every AH purchase (on any character) is a batch: { qty, unit (copper each), time, by }.
--   * Cooking uses the batches up, oldest first (each successful craft takes its meat).
--   * Batches belong to the ruleset, not a character: mailing meat to your cook or banking it
--     doesn't change what it cost.
--   * Each character's meat is noted (bags, bank, mailbox) whenever it's seen, plus meat mailed
--     to someone who hasn't opened their mailbox yet. If the batches add up to more meat than
--     you hold everywhere (you sold it, deleted it...), the oldest are trimmed to match. Fresh
--     purchases get 10 minutes to arrive before they count against that.
--   * Meat you didn't buy (looted, traded, from before this existed) is priced at today's AH price.
--   * Nothing is trimmed while meat may be on the move (1.6.4): with the mailbox or bank open, or
--     for a few seconds after the bags or the mailbox change. Taking mail, the meat leaves the
--     mailbox a moment before it shows in the bags; trimming then lost what you'd paid for good.
--   * ns.db.stockLog: the batches' history (bought, cooked, trimmed, mailed), kept apart from the
--     log so a busy vendor visit can't push it out.
--
-- Food: what the food you cooked cost (ns.db.food[id] = { qty, cost }, an average).
--   * Each craft adds what it made (made per craft with Master Chef's average) at what its
--     reagents cost: meat from the batches (past them, today's AH price), mats at the vendor price.
--   * A cooking run's real count (the stove counts the bags) corrects the quantity.
--   * Selling through Burger Flipper takes from it (Ledger.lua books the profit).
--   * Food that went without a sale (eaten, sold by hand, deleted) leaves with its share of the cost.
local _, ns = ...
local U, R, P = ns.U, ns.R, ns.P
local S = {}
ns.Stock = S

local FRESH = 600   -- seconds a new batch has to show up in your bags or mailbox
local SETTLE = 5    -- seconds after the bags or mailbox change before the batches are trimmed
local HISTORY = 400 -- entries kept in ns.db.stockLog

local bankOpen, mailOpen = false, false

-- "Brakka Emberfall" (WoW Forever names have a surname) or "Brakka-Realm" -> "Brakka"
local function First(name)
  if type(name) ~= "string" then return nil end
  return name:match("^%s*([^%s%-]+)") or name
end
S.FirstName = First
-- names are matched on the first name, lower case
local function Lower(name) return type(name) == "string" and (First(name) or ""):lower() or "" end
S.NameKey = Lower
local function Cap(s) return (s:gsub("(%a)(%w*)", function(a, b) return a:upper() .. b end)) end

-- The meat we keep count of: every recipe's bring reagents.
local meatCache
local function Meats()
  if not meatCache then
    meatCache = {}
    for _, r in ipairs(R.All()) do
      for _, g in ipairs(r.reagents) do
        if not P.IsVendorItem(g[1]) then meatCache[g[1]] = true end
      end
    end
  end
  return meatCache
end
S.Meats = Meats
-- ...and what each character holds of: the meat, and the food you flip or have a cost for
local function Tracked()
  local t = {}
  for id in pairs(Meats()) do t[id] = true end
  for _, r in ipairs(R.Selected()) do t[r.product] = true end
  for id in pairs(ns.db.food) do t[id] = true end
  return t
end
ns.Listen("RECIPES", function() meatCache = nil end)

---------------------------------------------------------------------------
-- History: "12-01 08:00 Brakka: 18 Tiger Meat cooked (paid 7s 36c each), 37 left in batches"

local lastCooked   -- { id, index, n, cost, t }: a run's crafts add up in one entry
local function Note(text)
  local h = ns.db.stockLog
  h[#h + 1] = (date and date("%m-%d %H:%M") or "") .. " " .. tostring(ns.charName or "?") .. ": " .. text
  local cut = #h - HISTORY
  if cut > 0 then
    for _ = 1, cut do table.remove(h, 1) end
    if lastCooked then lastCooked.index = lastCooked.index - cut end
  end
  return #h
end
S.Note = Note

local function NoteCooked(id, n, cost)
  local h, now = ns.db.stockLog, time()
  local c = lastCooked
  if not (c and c.id == id and c.index >= 1 and c.index == #h and now - c.t < 900) then
    c = { id = id, n = 0, cost = 0 }
    lastCooked = c
    c.index = Note("")
  end
  c.n, c.cost, c.t = c.n + n, c.cost + cost, now
  h[c.index] = h[c.index]:gsub(": .*$", "") .. string.format(": %d %s cooked (paid %s each), %d left in batches",
    c.n, U.ItemName(id), U.Plain(U.Round(c.cost / c.n)), S.Total(id))
end

---------------------------------------------------------------------------
-- Batches

function S.Lots(id) return ns.db.lots[id] or {} end

function S.Total(id)
  local n = 0
  for _, l in ipairs(ns.db.lots[id] or {}) do n = n + l.qty end
  return n
end

-- Takes n from the oldest batches. Returns how many came out of batches, and what they cost.
function S.Consume(id, n, why)
  local lots = ns.db.lots[id]
  if not lots or n <= 0 then return 0, 0 end
  local left, cost = n, 0
  while left > 0 and lots[1] do
    local l = lots[1]
    local take = math.min(l.qty, left)
    l.qty, left, cost = l.qty - take, left - take, cost + take * l.unit
    if l.qty <= 0 then table.remove(lots, 1) end
  end
  if #lots == 0 then ns.db.lots[id] = nil end
  ns.Log("debug", "stock %s: %d used (%s), %d left in batches", U.ItemName(id), n - left, why or "cooked", S.Total(id))
  if not why and n - left > 0 then NoteCooked(id, n - left, cost) end
  return n - left, cost
end

-- A purchase: a new batch, newest last.
function S.Add(id, qty, total, who)
  if not (type(qty) == "number" and qty > 0 and type(total) == "number" and total > 0) then return end
  S.Reconcile(id)
  ns.db.lots[id] = ns.db.lots[id] or {}
  table.insert(ns.db.lots[id], { qty = qty, unit = total / qty, time = time(), by = who or ns.charName })
  ns.Log("info", "stock %s: bought %d at %.1fc each by %s (%d in batches now)", U.ItemName(id), qty, total / qty,
    tostring(who or ns.charName), S.Total(id))
  Note(string.format("%d %s bought at %s each, %d in batches", qty, U.ItemName(id), U.Plain(U.Round(total / qty)), S.Total(id)))
  P.Changed()
end

-- Copper each for the next `units` you'll use (oldest batches first; past your batches, today's
-- AH price). nil if none of it was bought. Also { fromLots, unbought, oldest }.
function S.Cost(id, units)
  units = math.max(1, units or 1)
  local left, cost, fromLots, oldest = units, 0, 0, nil
  for _, l in ipairs(ns.db.lots[id] or {}) do
    if left <= 0 then break end
    local take = math.min(l.qty, left)
    cost, left, fromLots = cost + take * l.unit, left - take, fromLots + take
    oldest = oldest or l.time
  end
  if fromLots == 0 then return nil end
  local info = { fromLots = fromLots, unbought = left, oldest = oldest }
  if left > 0 then
    local ah = P.AH(id)
    if ah then cost = cost + left * ah else units = fromLots end   -- no AH price: what you paid stands
  end
  return cost / units, info
end

-- "40 at 6s 75c (3d ago, Brakka)" for each batch.
function S.Describe(id)
  local out = {}
  for _, l in ipairs(ns.db.lots[id] or {}) do
    out[#out + 1] = string.format("%d at %s (%s, %s)", l.qty, U.Money(l.unit), U.Ago(l.time), tostring(l.by))
  end
  return out
end

---------------------------------------------------------------------------
-- What each character holds

local function Holding(create)
  local h = ns.db.holdings[ns.charKey]
  if not h and create then
    h = { bags = {}, bank = {}, mail = {} }
    ns.db.holdings[ns.charKey] = h
  end
  return h
end

-- Notes this character's meat: bags always; bank while it's open (or when the game still
-- knows it); the mailbox while it's open.
function S.Snapshot()
  if not ns.charKey then return end
  local h = Holding(true)
  h.name, h.time = ns.charName, time()
  h.bags = {}
  local tracked = Tracked()
  for id in pairs(tracked) do
    local bags = U.Count(id)
    if bags > 0 then h.bags[id] = bags end
    if C_Item and C_Item.GetItemCount then
      local ok, all = pcall(C_Item.GetItemCount, id, true)
      local bank = ok and type(all) == "number" and math.max(0, all - bags) or 0
      if bankOpen or bank > 0 then h.bank[id] = bank > 0 and bank or nil end
    end
  end
  if mailOpen and GetInboxNumItems then
    h.mail = {}
    local max = ATTACHMENTS_MAX_RECEIVE or 16
    for i = 1, GetInboxNumItems() or 0 do
      for a = 1, max do
        local ok, _, itemID, _, count = pcall(GetInboxItem, i, a)
        if ok and itemID and tracked[itemID] then h.mail[itemID] = (h.mail[itemID] or 0) + (count or 1) end
      end
    end
    -- whatever was mailed to this character is in that count now
    if ns.db.transit[Lower(ns.charName)] then
      ns.Log("info", "stock: mail to %s arrived (in transit cleared)", ns.charName)
      local parts = {}
      for id, n in pairs(ns.db.transit[Lower(ns.charName)]) do
        if Meats()[id] then parts[#parts + 1] = n .. " " .. U.ItemName(id) end
      end
      if #parts > 0 then Note("mail arrived: " .. table.concat(parts, ", ")) end
      ns.db.transit[Lower(ns.charName)] = nil
    end
  end
end

-- How much of an item you hold, all characters on this ruleset (others as last seen), plus
-- what's in the mail to someone.
function S.Held(id)
  local n = 0
  for key, h in pairs(ns.db.holdings) do
    local bags = key == ns.charKey and U.Count(id) or (h.bags and h.bags[id] or 0)
    n = n + bags + (h.bank and h.bank[id] or 0) + (h.mail and h.mail[id] or 0)
  end
  for _, t in pairs(ns.db.transit) do n = n + (t[id] or 0) end
  return n
end

-- Is meat maybe on the move? (Mailbox or bank open, or the bags/mailbox changed just now.)
local lastMove = -100
local function Moving()
  return mailOpen or bankOpen or (GetTime() - lastMove) < SETTLE
end
local function Moved() lastMove = GetTime() end
S.Moved = Moved

-- Trims the oldest batches down to what you hold (fresh purchases get time to arrive). Not
-- while meat may be on the move: tried again once it's settled.
local Settled
function S.Reconcile(id)
  local total = S.Total(id)
  if total == 0 then return end
  if Moving() then
    ns.Soon("stockSettled", SETTLE + 0.5, Settled)
    return
  end
  local fresh, now = 0, time()
  for _, l in ipairs(ns.db.lots[id] or {}) do
    if now - (l.time or 0) < FRESH then fresh = fresh + l.qty end
  end
  local excess = total - S.Held(id) - fresh
  if excess > 0 then
    S.Consume(id, excess, "no longer held")
    ns.Log("info", "stock %s: %d trimmed from the oldest batches (you hold %d)", U.ItemName(id), excess, S.Held(id))
    Note(string.format("%d %s trimmed: you hold %d, %d left in batches", excess, U.ItemName(id), S.Held(id), S.Total(id)))
    P.Changed()
  end
end

function S.ReconcileAll()
  local ids = {}
  for id in pairs(ns.db.lots) do ids[#ids + 1] = id end
  for _, id in ipairs(ids) do S.Reconcile(id) end
end

-- once things have settled: count again, then trim (or wait longer if they're still moving)
Settled = function()
  if Moving() then return ns.Soon("stockSettled", SETTLE + 0.5, Settled) end
  S.Snapshot()
  S.ReconcileAll()
end

-- Meat mailed to a character: counted as held until they open their mailbox.
function S.Mailed(to, items)
  local key = Lower(to)
  ns.db.transit[key] = ns.db.transit[key] or {}
  local parts = {}
  for id, n in pairs(items) do
    ns.db.transit[key][id] = (ns.db.transit[key][id] or 0) + n
    parts[#parts + 1] = n .. " " .. U.ItemName(id)
  end
  ns.Log("info", "stock: mailed %s to %s", table.concat(parts, ", "), tostring(to))
  Note("mailed " .. table.concat(parts, ", ") .. " to " .. tostring(to))
  S.Snapshot()
end

---------------------------------------------------------------------------
-- Food: what the food you cooked cost

local FOOD_SETTLE = 60   -- seconds after a craft before the food's count is trusted

function S.Food(id) return ns.db.food[id] end

-- qty may be fractional (1.3 made per craft is Master Chef's average)
function S.FoodAdd(id, qty, cost)
  if not (qty and qty > 0) then return end
  local f = ns.db.food[id] or { qty = 0, cost = 0 }
  f.qty, f.cost, f.time = f.qty + qty, f.cost + math.max(0, cost or 0), time()
  ns.db.food[id] = f
end

-- Takes n sold: returns what they cost and how many had a cost on record.
function S.FoodTake(id, n)
  local f = ns.db.food[id]
  if not f or f.qty <= 0 or n <= 0 then return 0, 0 end
  local take = math.min(n, f.qty)
  local cost = f.cost * take / f.qty
  f.qty, f.cost = f.qty - take, f.cost - cost
  if f.qty < 0.01 then ns.db.food[id] = nil end
  return cost, take
end

-- A cooking run counted what it really made: the extra (or missing) food shares the cost.
function S.FoodCorrect(id, delta, why)
  local f = ns.db.food[id]
  if not f or delta == 0 then return end
  local was = f.qty
  f.qty = math.max(0, f.qty + delta)
  ns.Log("info", "pantry %s: %.1f -> %.1f (%s), cost %s", U.ItemName(id), was, f.qty, why or "counted", U.Plain(U.Round(f.cost)))
  if f.qty < 0.01 then ns.db.food[id] = nil end
end

-- Food that left without a Burger Flipper sale (eaten, sold by hand...) takes its share of the
-- cost with it. Not while it's still being cooked (the bags lag behind the crafts).
function S.FoodReconcile(id)
  local f = ns.db.food[id]
  if not f or time() - (f.time or 0) < FOOD_SETTLE then return end
  local held = S.Held(id)
  if held + 0.5 < f.qty then
    local gone = f.qty - held
    local cost = f.cost * gone / f.qty
    f.qty, f.cost = held, f.cost - cost
    ns.Log("info", "pantry %s: %.1f gone without a sale here (you hold %d): %s of its cost dropped",
      U.ItemName(id), gone, held, U.Plain(U.Round(cost)))
    if f.qty < 0.01 then ns.db.food[id] = nil end
  end
end

function S.FoodReconcileAll()
  for id in pairs(ns.db.food) do S.FoodReconcile(id) end
end

-- What's in the pantry: meat bought (its batches) and food cooked, with what it cost and what
-- the vendor pays for the food. { meatQty, meatCost, foodQty, foodCost, foodValue, meat = {}, food = {} }
function S.Pantry()
  local p = { meatQty = 0, meatCost = 0, foodQty = 0, foodCost = 0, foodValue = 0, meat = {}, food = {} }
  for id, lots in pairs(ns.db.lots) do
    local q, c = 0, 0
    for _, l in ipairs(lots) do q, c = q + l.qty, c + l.qty * l.unit end
    if q > 0 then
      p.meatQty, p.meatCost = p.meatQty + q, p.meatCost + c
      p.meat[#p.meat + 1] = { id = id, qty = q, cost = c }
    end
  end
  for id, f in pairs(ns.db.food) do
    local value = (U.SellPrice(id) or 0) * f.qty
    p.foodQty, p.foodCost, p.foodValue = p.foodQty + f.qty, p.foodCost + f.cost, p.foodValue + value
    p.food[#p.food + 1] = { id = id, qty = f.qty, cost = f.cost, value = value }
  end
  table.sort(p.meat, function(a, b) return a.cost > b.cost end)
  table.sort(p.food, function(a, b) return a.value > b.value end)
  return p
end

-- One craft: its reagents leave (meat from the oldest batches), its food arrives with their cost.
local function Crafted(r)
  local cost, est = 0, false
  for _, g in ipairs(r.reagents) do
    local id, n = g[1], g[2]
    if P.IsVendorItem(id) then
      local unit = P.Vendor(id)
      cost = cost + (unit or 0) * n
      if not unit then est = true end
    else
      local fromLots, paid = S.Consume(id, n)
      cost = cost + paid
      if fromLots < n then
        local ah = P.AH(id)
        cost = cost + (ah or 0) * (n - fromLots)
        if not ah then est = true end
      end
    end
  end
  local made = R.Yield(r) + ns.F.Bonus() / 100
  S.FoodAdd(r.product, made, cost)
  ns.L.Crafted(r, made, cost)
  ns.Log("debug", "pantry %s: +%.2f made at %s a craft%s", r.name, made, U.Plain(U.Round(cost)),
    est and " (a price unknown: counted as 0)" or "")
end

---------------------------------------------------------------------------
-- The cook: the character the meat goes to.

-- The cook's first name (what's matched and shown); the surname is kept apart (ns.db.cookSurname).
function S.Cook() return ns.db.cook end

-- "Brakka" or "Brakka Emberfall". The same first name again without a surname keeps the one known.
function S.SetCook(name)
  if type(name) ~= "string" then name = nil end
  local first, sur
  if name then
    name = name:gsub("^%s+", ""):gsub("%s+$", "")
    first = name:match("^([^%s%-]+)")
    sur = first and name:sub(#first + 1):gsub("^[%s%-]+", "")
    if first then first = first:gsub("^%l", string.upper) end
    if sur == "" then sur = nil end
  end
  local same = first and Lower(first) == Lower(ns.db.cook)
  ns.db.cook = first
  ns.db.cookSurname = sur and Cap(sur) or (same and ns.db.cookSurname or nil)
  ns.Log("info", "cook: %s (surname %s)", tostring(first), tostring(ns.db.cookSurname))
  ns.Send("COOK")
end

-- Where the mail goes: "Brakka Emberfall" when the surname is known (typed in Settings, learned
-- from a mail that arrived, or read on the cook's own login), else the first name. Second value:
-- whether the surname is known.
function S.CookAddress()
  local cook = ns.db.cook
  if not cook then return nil, false end
  local sur = ns.db.cookSurname
  if not sur then local c = S.CookChar(); sur = c and c.surname end
  if sur then return cook .. " " .. sur, true end
  return cook, false
end

-- A mail that went to "<cook> <surname>": that's the cook's surname.
function S.LearnAddress(to)
  if type(to) ~= "string" or not ns.db.cook or Lower(to) ~= Lower(ns.db.cook) then return end
  local sur = to:gsub("^%s+", ""):gsub("%s+$", ""):match("^[^%s%-]+[%s%-]+(.+)$")
  if not sur or to:find("%-") then return end   -- "Name-Realm" isn't a surname
  sur = Cap(sur)
  if sur ~= ns.db.cookSurname then
    ns.db.cookSurname = sur
    ns.Log("info", "cook's surname learned from a mail: %s %s", ns.db.cook, sur)
    ns.Send("COOK")
  end
end

-- The cook's saved character record (their ticks, Master Chef), once they've logged in here.
function S.CookChar()
  local cook = Lower(ns.db.cook)
  if cook == "" then return nil end
  for key, h in pairs(ns.db.holdings) do
    if Lower(h.name) == cook then return ns.db.chars[key] end
  end
end

-- The recipes the cook flips (their ticks), else the ones this character shops for.
function S.CookRecipes()
  local c = S.CookChar()
  if c and c.selected and next(c.selected) then
    local out = {}
    for k in pairs(c.selected) do local r = R.Get(k); if r then out[#out + 1] = r end end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
  end
  return (R.Shopping())
end

---------------------------------------------------------------------------
-- Events

local function Later() ns.Soon("stockSnapshot", 1, function() S.Snapshot(); S.ReconcileAll() end) end

-- 1.3.1: a cook typed with a surname is split, and mail sent to "Brakka Emberfall" (kept under
-- that whole name before, so it never cleared) joins Brakka's and teaches the surname.
local function TidyNames()
  local db = ns.db
  if type(db.cook) == "string" and db.cook:find("[%s%-]") then S.SetCook(db.cook) end
  for key, t in pairs(db.transit) do
    local k = Lower(key)
    if k ~= key then
      if db.cook and k == Lower(db.cook) and not db.cookSurname then S.LearnAddress(key) end
      db.transit[k] = db.transit[k] or {}
      for id, n in pairs(t) do db.transit[k][id] = (db.transit[k][id] or 0) + n end
      db.transit[key] = nil
      ns.Log("info", "stock: mail in transit to '%s' kept under '%s'", key, k)
    end
  end
end

ns.Listen("READY", function()
  TidyNames()
  S.Snapshot()
  S.ReconcileAll()
  S.FoodReconcileAll()
end)
ns.On("PLAYER_LOGOUT", function() if ns.ready then ns.Safe(S.Snapshot) end end)
ns.On("BAG_UPDATE_DELAYED", function() Moved(); Later() end)
ns.On("BANKFRAME_OPENED", function() bankOpen = true; Later() end)
ns.On("BANKFRAME_CLOSED", function() S.Snapshot(); bankOpen = false; Moved(); S.ReconcileAll() end)
ns.On("MAIL_SHOW", function() mailOpen = true end)
ns.On("MAIL_INBOX_UPDATE", function() if mailOpen then Moved(); Later() end end)
ns.On("MAIL_CLOSED", function() S.Snapshot(); mailOpen = false; Moved(); S.ReconcileAll() end)

-- each successful craft takes its meat from the oldest batches, and its food carries the cost
ns.OnUnit("UNIT_SPELLCAST_SUCCEEDED", "player", function(_, _, _, spellID)
  if U.IsSecret(spellID) then return end
  local r = R.ForSpell(spellID)
  if r then Crafted(r) end
end)

-- the first character to cook becomes the cook (Settings changes it)
ns.Listen("STOVE", function(what, run)
  if what == "start" and run and not run.fake and not ns.db.cook then
    S.SetCook(ns.charName)
    ns.Print(ns.charName .. " is your cook now: alts can mail the meat here from the mailbox (Settings changes it).")
  end
end)
