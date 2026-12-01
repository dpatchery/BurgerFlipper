-- Prices: what vendors charge for the mats, and what the AH wants for the meat.
--
-- AH rules:
--   * the price is the CHEAPEST listing (it has to match what the AH and Auctionator show).
--     There's no average over the next listings: how much to buy, and whether to go past the
--     cheapest price, is the player's call on the buy screen.
--   * a commodity/item search also says how many are listed at that cheapest price
--   * newest source wins: browse results (Auctionator Shopping, the Blizzard search box) give
--     the cheapest price only
--   * your own auctions never count
--   * Auctionator's last scan is the fallback while it's at most 7 days old
local _, ns = ...
local U, R, D = ns.U, ns.R, ns.DATA
local P = {}
ns.P = P

local AH = C_AuctionHouse
P.ahOpen = false
local queue, current, token = {}, nil, 0
local watchCache

local function Changed()
  ns.Soon("pricesChanged", 0.1, function() ns.Send("PRICES") end)
end
P.Changed = Changed

---------------------------------------------------------------------------
-- Vendor reagents

-- Is this reagent bought from a vendor (rather than brought: AH meat)?
function P.IsVendorItem(id)
  local o = ns.db.vendorItems[id]
  if o ~= nil then return o end
  return (D.vendorItems[id] or D.vendorPrices[id] ~= nil) and true or false
end

-- Copper per item at a vendor, and true if that's an estimate (never seen at a vendor).
function P.Vendor(id)
  local p = ns.db.vendorPrices[id]
  if p then return p, false end
  p = D.vendorPrices[id] or D.vendorPriceExtra[id]
  if p then return p, true end
  return nil, true
end

-- /bf vendor <item>: flips an item between "bought at a vendor" and "you bring it".
function P.ToggleVendor(id)
  ns.db.vendorItems[id] = not P.IsVendorItem(id)
  P.Invalidate()
  return ns.db.vendorItems[id]
end

-- A reagent seen on a vendor's list (unlimited, plain gold): remember it and its price.
function P.SeenAtVendor(id, unit)
  if ns.db.vendorItems[id] == nil and not D.vendorItems[id] and D.vendorPrices[id] == nil then
    ns.db.vendorItems[id] = true
    P.Invalidate()
  end
  if ns.db.vendorPrices[id] ~= unit then
    ns.db.vendorPrices[id] = unit
    Changed()
  end
end

---------------------------------------------------------------------------
-- AH prices

local function FromAuctionator(id)
  local api = Auctionator and Auctionator.API and Auctionator.API.v1
  if not (api and api.GetAuctionPriceByItemID) then return end
  local ok, p = pcall(api.GetAuctionPriceByItemID, "BurgerFlipper", id)
  if not ok or type(p) ~= "number" or p <= 0 then return end
  local age
  if api.GetAuctionAgeByItemID then
    local okA, a = pcall(api.GetAuctionAgeByItemID, "BurgerFlipper", id)
    if not okA or type(a) ~= "number" then return end   -- nil: over 21 days old
    if a > D.AUCTIONATOR_MAX_AGE then return end
    age = a
  end
  return p, age
end

-- Price of one on the AH: unit, a few words on where it's from, the saved record, source
-- ("ah", "auctionator", "none" or nil).
function P.AH(id)
  local rec = ns.db.ahPrices[id]
  if rec and rec.min then
    if rec.none then   -- none listed now (you may have bought them all): the last price stands
      return rec.min, "sold out, last price " .. U.Ago(rec.minTime or rec.time), rec, "ah"
    end
    return rec.min, "AH price, " .. U.Ago(rec.minTime or rec.time), rec, "ah"
  end
  if rec and rec.none then
    return nil, "none listed (" .. U.Ago(rec.time) .. ")", rec, "none"
  end
  local p, age = FromAuctionator(id)
  if p then
    return p, "Auctionator" .. (age and (", " .. (age == 0 and "today" or (age .. "d old"))) or ""), rec, "auctionator"
  end
  return nil, nil, rec
end

-- Items whose AH price we record: every recipe's bring reagents, and the recipe items
-- (for "the recipe pays for itself in N crafts"). Vendor mats found on the AH are ignored.
function P.Watched()
  if not watchCache then
    watchCache = {}
    for _, r in ipairs(R.All()) do
      for _, g in ipairs(r.reagents) do
        if not P.IsVendorItem(g[1]) then watchCache[g[1]] = true end
      end
      if r.recipeItem then watchCache[r.recipeItem] = true end
    end
  end
  return watchCache
end

function P.Invalidate()
  watchCache = nil
  Changed()
end

-- The bring reagents (meat) of the recipes you shop for, in order: these are looked up.
function P.Tracked()
  local ids, seen = {}, {}
  for _, r in ipairs((R.Shopping())) do
    for _, g in ipairs(r.reagents) do
      local id = g[1]
      if not seen[id] and not P.IsVendorItem(id) then seen[id] = true; ids[#ids + 1] = id end
    end
  end
  return ids, seen
end

-- listings: { unit, qty } cheapest first, your own auctions already taken out. Keeps the
-- cheapest price and how many are listed at exactly that price.
function P.Record(id, listings)
  local min, minQty = nil, 0
  for _, a in ipairs(listings) do
    if a.qty > 0 then
      if not min then min = a.unit end
      if a.unit == min then minQty = minQty + a.qty else break end
    end
  end
  local now = time()
  if min then
    ns.db.ahPrices[id] = { min = min, minQty = minQty, minTime = now, time = now }
    ns.Log("debug", "price %d: cheapest %s, %d listed at that price (%d listings)", id, min, minQty, #listings)
  else
    -- none listed: keep the last price seen (buying them all shouldn't wipe what they cost)
    local old = ns.db.ahPrices[id]
    ns.db.ahPrices[id] = { none = true, time = now, min = old and old.min, minTime = old and (old.minTime or old.time) }
    ns.Log("info", "price %d (%s): none listed (%d listings, all yours or empty); last price %s kept", id, U.ItemName(id),
      #listings, ns.Str(old and old.min))
  end
  Changed()
end

-- A browse search only gives the cheapest price (its quantity is the total over all prices),
-- so how many are at that price is kept only if the price hasn't changed.
function P.RecordMin(id, minPrice)
  local now = time()
  local rec = ns.db.ahPrices[id]
  local minQty = rec and rec.min == minPrice and rec.minQty or nil
  ns.db.ahPrices[id] = { min = minPrice, minQty = minQty, minTime = now, time = now }
  ns.Log("debug", "price %d: cheapest %s from browse results", id, minPrice)
  Changed()
end

local function ReadBrowse(results)
  local watched = P.Watched()
  for _, r in ipairs(results or {}) do
    local id = type(r) == "table" and r.itemKey and r.itemKey.itemID
    if id and watched[id] and type(r.minPrice) == "number" and r.minPrice > 0 then
      P.RecordMin(id, r.minPrice)
    end
  end
end

-- Commodity listings for an item, cheapest first, without your own.
function P.ReadCommodity(itemID)
  local list = {}
  for i = 1, AH.GetNumCommoditySearchResults(itemID) or 0 do
    local r = AH.GetCommoditySearchResultInfo(itemID, i)
    if r and r.unitPrice then
      list[#list + 1] = { unit = r.unitPrice, qty = (r.quantity or 0) - (r.numOwnerItems or 0) }
    end
  end
  return list
end

local function ReadItems(itemKey)
  local list = {}
  for i = 1, AH.GetNumItemSearchResults(itemKey) or 0 do
    local r = AH.GetItemSearchResultInfo(itemKey, i)
    if r and r.buyoutAmount and (r.quantity or 0) > 0 and not r.containsOwnerItem then
      list[#list + 1] = { unit = r.buyoutAmount / r.quantity, qty = r.quantity }
    end
  end
  table.sort(list, function(a, b) return a.unit < b.unit end)
  return list
end

---------------------------------------------------------------------------
-- Our own lookups: one item at a time, waiting for the AH's throttle.

local SORT = { { sortOrder = Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price or 0, reverseSort = false } }

function P.Status() return current, #queue end

local function Finish(id)
  if current ~= id then return end
  current = nil
  Changed()
  ns.After(0.3, P.NextLookup)
end

function P.NextLookup()
  if current or not P.ahOpen then return end
  local id = table.remove(queue, 1)
  if not id then Changed(); ns.Send("LOOKUPS_DONE"); return end
  current = id
  token = token + 1
  local mine = token
  local function send()
    if current ~= id or not P.ahOpen then return end
    if AH.IsThrottledMessageSystemReady and not AH.IsThrottledMessageSystemReady() then
      ns.Log("debug", "lookup %d: the AH is throttled, waiting", id)
      return ns.After(0.5, send)
    end
    local ok, err = pcall(AH.SendSearchQuery, AH.MakeItemKey(id), SORT, true)
    ns.Log(ok and "debug" or "warn", "lookup %d (%s): SendSearchQuery %s", id, U.ItemName(id), ok and "sent" or ("failed: " .. tostring(err)))
    ns.After(5, function()   -- no answer: move on
      if token == mine and current == id then
        ns.Log("info", "lookup %d (%s): no answer after 5s, moving on", id, U.ItemName(id))
        Finish(id)
      end
    end)
  end
  Changed()
  send()
end

-- What each item earned in the last 7 days: the Pay Book's profit of every recipe that uses it.
function P.WeekProfit()
  local week, out = ns.L.Period("week"), {}
  for key, rec in pairs(week.r) do
    local r = R.Get(key)
    if r and rec.profit and rec.profit ~= 0 then
      for _, g in ipairs(r.reagents or {}) do out[g[1]] = (out[g[1]] or 0) + rec.profit end
    end
  end
  return out
end

-- Most profitable first (the last 7 days), so the prices that matter most come in first; items
-- with the same profit keep their order.
function P.Order(ids)
  local ok, earned = pcall(P.WeekProfit)
  if not ok then ns.Log("warn", "lookup order: %s", tostring(earned)); return ids end
  local at = {}
  for i, id in ipairs(ids) do at[id] = at[id] or i end
  table.sort(ids, function(a, b)
    local pa, pb = earned[a] or 0, earned[b] or 0
    if pa ~= pb then return pa > pb end
    return at[a] < at[b]
  end)
  return ids
end

-- Looks up these items (default: the meat of every recipe you flip).
function P.Check(ids)
  if not P.ahOpen then ns.Print("open the auction house first."); return false end
  ids = ids or P.Tracked()
  if #ids == 0 then return false end
  local queued = {}
  for _, id in ipairs(queue) do queued[id] = true end
  for _, id in ipairs(ids) do
    if not queued[id] and id ~= current then queue[#queue + 1] = id; queued[id] = true end
  end
  P.Order(queue)
  ns.Log("info", "AH lookups queued: %s (most profitable first)", table.concat(queue, ", "))
  P.NextLookup()
  return true
end

-- Of these items, the ones without an AH price from the last 10 minutes.
function P.Stale(ids, maxAge)
  local out, now = {}, time()
  for _, id in ipairs(ids) do
    local rec = ns.db.ahPrices[id]
    if not rec or now - (rec.time or 0) > (maxAge or D.STALE) then out[#out + 1] = id end
  end
  return out
end

---------------------------------------------------------------------------
-- Events

ns.On("AUCTION_HOUSE_SHOW", function()
  P.ahOpen = true
  ns.Log("info", "AH opened (AuctionHouseFrame=%s, Auctionator API=%s)", tostring(AuctionHouseFrame ~= nil),
    tostring(Auctionator and Auctionator.API and Auctionator.API.v1 and true or false))
  ns.Send("AH", true)
  ns.After(5, ns.TaintCheck, "auction house")
  -- A few seconds in (so a search you start straight away goes first), look up the meat
  -- without a price from the last 10 minutes.
  ns.After(3, function()
    if not P.ahOpen or current then return end
    local stale = P.Stale((P.Tracked()))
    if #stale > 0 then P.Check(stale) end
  end)
end)

ns.On("AUCTION_HOUSE_CLOSED", function()
  ns.Log("info", "AH closed")
  P.ahOpen, current, queue = false, nil, {}
  ns.Send("AH", false)
end)

ns.On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", function()
  if AH and AH.GetBrowseResults then ReadBrowse(AH.GetBrowseResults()) end
end)

ns.On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", function(_, added)
  ReadBrowse(added)
end)

-- Sold out only if it truly is (1.6.4). Right after you buy, the AH empties the item's results
-- and fills them again a moment later: taken at its word, the Market said "sold out just now"
-- until the new price came. So empty results are read again a little later (and again while the
-- AH says they're still coming in) before anything is called sold out; listings in between
-- cancel it.
local RECHECK, RECHECKS = 2, 3
local noneCheck = {}   -- [itemID] = token of the pending re-read
local function Listed(list)
  for _, a in ipairs(list) do if a.qty > 0 then return true end end
  return false
end
local function Complete(id, commodity)
  if commodity and AH.HasFullCommoditySearchResults then
    local ok, full = pcall(AH.HasFullCommoditySearchResults, id)
    if ok and full == false then return false end
  end
  return true
end
local function Results(id, list, reread, commodity)
  noneCheck[id] = (noneCheck[id] or 0) + 1
  if Listed(list) then return P.Record(id, list) end
  local mine, tries = noneCheck[id], 0
  ns.Log("debug", "price %d: no listings in the results; reading them again in %ds", id, RECHECK)
  local function again()
    if noneCheck[id] ~= mine or not P.ahOpen then return end
    tries = tries + 1
    local l = reread()
    if Listed(l) then return P.Record(id, l) end
    if not Complete(id, commodity) and tries < RECHECKS then return ns.After(RECHECK, again) end
    P.Record(id, l)
  end
  ns.After(RECHECK, again)
end
P.Results = Results

-- Ours, or a search you made yourself (any buy screen): either way, note the price.
ns.On("COMMODITY_SEARCH_RESULTS_UPDATED", function(_, itemID)
  if type(itemID) ~= "number" or not P.Watched()[itemID] then return end
  Results(itemID, P.ReadCommodity(itemID), function() return P.ReadCommodity(itemID) end, true)
  if current == itemID then Finish(itemID) end
end)

ns.On("ITEM_SEARCH_RESULTS_UPDATED", function(_, itemKey)
  local id = type(itemKey) == "table" and itemKey.itemID
  if not id or not P.Watched()[id] then return end
  Results(id, ReadItems(itemKey), function() return ReadItems(itemKey) end, false)
  if current == id then Finish(id) end
end)

ns.Listen("RECIPES", function() watchCache = nil end)
ns.Listen("SELECTION", Changed)
