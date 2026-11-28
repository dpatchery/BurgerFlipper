-- The auction house side of the window:
--   * Shop.Search(itemID): clicking a Market row searches its meat, in Auctionator's Shopping
--     tab (where you shop) or Blizzard's Buy tab.
--   * Shop.ReadBuyScreen(): while a meat's buy screen is open (Blizzard's or Auctionator's),
--     the item, quantity and total, for the batch estimate in the Market tab. Nothing is
--     attached to the AH's frames: the Market tab reads them a few times a second.
-- None of the AH frame methods have been verified in this client: everything is pcall'd with
-- fallbacks. See README.md for what to check in game.
local _, ns = ...
local U, P = ns.U, ns.P
local Shop = {}
ns.Shop = Shop

local AH = C_AuctionHouse

local function Try(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, v = pcall(f, ...)
  if ok then return v end
end

local function AuctionatorAPI()
  local api = Auctionator and Auctionator.API and Auctionator.API.v1
  if api and api.MultiSearchExact then return api end
end

-- Blizzard's Buy tab is on show (its search bar is visible).
local function BlizzardBuyShown()
  local f = AuctionHouseFrame
  return f and f:IsShown() and f.SearchBar and f.SearchBar:IsVisible() and true or false
end

-- "auctionator" or "blizzard", from the setting: auto uses Blizzard's search when its Buy tab
-- is the one on show, else Auctionator's Shopping tab (if Auctionator is installed).
function Shop.Mode()
  local pref, api = ns.S.searchWith, AuctionatorAPI()
  if pref == "blizzard" or not api then return "blizzard" end
  if pref == "auctionator" then return "auctionator" end
  return BlizzardBuyShown() and "blizzard" or "auctionator"
end

-- A commodity: open its buy screen straight away.
local function OpenCommodity(itemID)
  local f = AuctionHouseFrame
  if not (f and f.SelectBrowseResult and AH and AH.GetItemKeyInfo and AH.MakeItemKey) then
    ns.Log("info", "search %d: can't open the buy screen directly (SelectBrowseResult=%s GetItemKeyInfo=%s)", itemID,
      tostring(f and f.SelectBrowseResult ~= nil), tostring(AH and AH.GetItemKeyInfo ~= nil))
    return false
  end
  local key = AH.MakeItemKey(itemID)
  local okI, info = pcall(AH.GetItemKeyInfo, key)
  if not okI or type(info) ~= "table" then
    ns.Log("info", "search %d: GetItemKeyInfo gave %s (not cached yet?): using the search box", itemID, okI and type(info) or ("error " .. tostring(info)))
    return false
  end
  if not info.isCommodity then
    ns.Log("debug", "search %d: not a commodity: using the search box", itemID)
    return false
  end
  local rec = ns.db.ahPrices[itemID]
  local ok, err = pcall(f.SelectBrowseResult, f, { itemKey = key, minPrice = rec and rec.min or 0, totalQuantity = 0 })
  ns.Log(ok and "info" or "warn", "search %d: SelectBrowseResult %s", itemID, ok and "opened the buy screen" or ("failed: " .. tostring(err)))
  return ok
end

local function BlizzardSearch(itemID, name)
  local f = AuctionHouseFrame
  if not f then
    ns.Log("warn", "search %d: no AuctionHouseFrame", itemID)
    return false
  end
  if not BlizzardBuyShown() then
    local tab = f.BuyTab or _G.AuctionHouseFrameBuyTab
    if tab and tab.Click then
      local ok, err = pcall(tab.Click, tab)
      ns.Log(ok and "info" or "warn", "search %d: clicked the Buy tab (%s)%s", itemID,
        f.BuyTab and "AuctionHouseFrame.BuyTab" or "AuctionHouseFrameBuyTab", ok and "" or (": " .. tostring(err)))
    else
      ns.Log("warn", "search %d: Blizzard's Buy tab isn't on show and no Buy tab button was found", itemID)
    end
  end
  if OpenCommodity(itemID) then return true end
  local bar = f.SearchBar
  if not bar then
    ns.Log("warn", "search %d: no AuctionHouseFrame.SearchBar", itemID)
    return false
  end
  -- the search box route: type the name and start the search, as a player would
  local how, ok, err = "none", false, nil
  if bar.SearchBox and bar.SearchBox.SetText then
    how = "SearchBox:SetText"
    ok, err = pcall(bar.SearchBox.SetText, bar.SearchBox, name)
  elseif bar.SetSearchText then
    how = "SetSearchText"
    ok, err = pcall(bar.SetSearchText, bar, name)
  end
  local started, serr = false, "no StartSearch"
  if bar.StartSearch then started, serr = pcall(bar.StartSearch, bar) end
  ns.Log((ok and started) and "info" or "warn", "search %d (%s): %s %s, StartSearch %s", itemID, name, how,
    ok and "ok" or ("failed: " .. tostring(err)), started and "ok" or ("failed: " .. tostring(serr)))
  return started
end

-- Searches the item on the AH. Returns true and where ("Auctionator" / "the AH"), or false and why.
function Shop.Search(itemID, attempt)
  if not P.ahOpen then return false, "open the auction house first" end
  local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)) or (GetItemInfo and GetItemInfo(itemID))
  if not name then
    -- not cached yet: ask for it and try again shortly
    U.RequestItem(itemID)
    if (attempt or 0) < 5 then ns.After(0.4, Shop.Search, itemID, (attempt or 0) + 1) end
    return true, "loading the item"
  end
  local mode = Shop.Mode()
  ns.Log("info", "search %d (%s): mode %s (setting %s, Blizzard Buy tab on show=%s)", itemID, name, mode,
    tostring(ns.S.searchWith), tostring(BlizzardBuyShown()))
  if mode == "auctionator" then
    local api = AuctionatorAPI()
    local ok, err = false, "no Auctionator API"
    if api then ok, err = pcall(api.MultiSearchExact, "BurgerFlipper", { name }) end
    ns.Log(ok and "info" or "warn", "search %d: Auctionator MultiSearchExact %s", itemID, ok and "ok" or ("failed: " .. tostring(err)))
    if ok then
      ns.Send("SEARCHED", itemID, "Auctionator")
      return true, "Auctionator"
    end
  end
  if BlizzardSearch(itemID, name) then
    ns.Send("SEARCHED", itemID, "the AH")
    return true, "the AH"
  end
  return false, "couldn't reach the AH's search"
end

---------------------------------------------------------------------------
-- Buy screens

-- Cost of the cheapest qty in the current commodity search (not your own auctions).
function Shop.SearchCost(itemID, qty)
  if not (AH and AH.GetNumCommoditySearchResults) then return nil end
  local left, cost = qty, 0
  for i = 1, AH.GetNumCommoditySearchResults(itemID) or 0 do
    local r = AH.GetCommoditySearchResultInfo(itemID, i)
    if r and r.unitPrice then
      local n = math.min(left, (r.quantity or 0) - (r.numOwnerItems or 0))
      if n > 0 then cost, left = cost + n * r.unitPrice, left - n end
      if left <= 0 then return cost end
    end
  end
  return nil   -- not enough listed (or the results aren't loaded)
end

-- Each screen: the frame, and how to read item, quantity and total from it.
Shop.SCREENS = {
  {
    key = "blizzard",
    frame = function() return AuctionHouseFrame and AuctionHouseFrame.CommoditiesBuyFrame end,
    read = function(f)
      local d = f.BuyDisplay
      if not d then return end
      local id = Try(f.GetItemID, f) or Try(d.GetItemID, d) or d.itemID
      local q = d.QuantityInput
      local qty = q and (Try(q.GetQuantity, q) or (q.InputBox and Try(q.InputBox.GetNumber, q.InputBox)))
      local tp = type(d.TotalPrice) == "table" and d.TotalPrice
      local total = tp and Try(tp.GetAmount, tp)
      return id, qty, total
    end,
  },
  {
    key = "auctionator",
    frame = function() return _G.AuctionatorBuyCommodityFrame end,
    read = function(f)
      local total
      if f.results and type(f.GetPrices) == "function" then
        local ok, _, t = pcall(f.GetPrices, f)
        if ok then total = t end
      end
      return f.expectedItemID, f.selectedQuantity, total
    end,
  },
}

-- What a buy screen gave, logged once per screen and outcome per AH visit (it's read 4x a second).
local seenReads = {}
ns.Listen("AH", function() wipe(seenReads) end)
local function NoteRead(key, outcome, fmt, ...)
  local k = key .. ":" .. outcome
  if seenReads[k] then return end
  seenReads[k] = true
  ns.Log(outcome == "ok" and "info" or "warn", "buy screen " .. key .. ": " .. fmt, ...)
end

-- The buy screen on show: itemID, quantity, total copper (may be nil), which screen.
function Shop.ReadBuyScreen()
  if not P.ahOpen then return nil end
  for _, s in ipairs(Shop.SCREENS) do
    local f = s.frame()
    if f and f.IsVisible and f:IsVisible() then
      local ok, id, qty, total = pcall(s.read, f)
      if ok and type(id) == "number" and type(qty) == "number" and qty > 0 then
        local fromScreen = type(total) == "number" and total > 0
        if not fromScreen then total = Shop.SearchCost(id, qty) end
        NoteRead(s.key, "ok", "item %d, quantity %d, total %s (%s)", id, qty, tostring(total),
          fromScreen and "from the screen" or "worked out from the listings")
        return id, qty, total, s.key
      elseif not ok then
        NoteRead(s.key, "error", "reading it failed: %s", tostring(id))
      else
        NoteRead(s.key, "partial", "on show but item=%s quantity=%s (type %s/%s)", tostring(id), tostring(qty), type(id), type(qty))
      end
    end
  end
end
