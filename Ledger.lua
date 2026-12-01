-- The books: profit is counted when food is sold, against what that food cost to make.
--
--   * Buying meat (AH) or mats (vendor) isn't a loss: the gold sits in the pantry as stock.
--     Stock.lua keeps what each meat batch cost, and what the food you cooked cost (its meat as
--     paid, its mats at the vendor price).
--   * Selling food through Burger Flipper books the profit: what the vendor paid, less what that
--     food cost. Food with no cost on record (cooked by hand, or before the pantry knew it) is
--     costed at today's prices (the log says how many).
--   * The books are kept per day (a day starts at 4 a.m., so a late night is one day) and per
--     recipe for all time. Buying on one day and cooking or selling on another changes nothing.
--   * Only Burger Flipper's own sales count: never other vendoring, mail, repairs or quest gold.
--   * Per hour: the margin of the food you cooked (what the vendor will pay less what it cost)
--     over the time at the stove, both measured while cooking.
local _, ns = ...
local U, R, P = ns.U, ns.R, ns.P
local L = {}
ns.L = L

local DAY_START = 4 * 3600   -- a day runs 4:00 to 4:00
local KEEP_DAYS = 120        -- days kept; the all-time records are kept for good

L.PERIODS = { { "today", "Today" }, { "week", "7 days" }, { "month", "30 days" }, { "all", "All time" } }
local SPAN = { today = 1, week = 7, month = 30 }

local soldNow = {}      -- [food itemID] = sold through Burger Flipper since login (the stove's count)
local lastMargin = {}   -- [recipe key] = margin of the last craft (vendor value less what it cost)

---------------------------------------------------------------------------
-- Records

local FIELDS = { "sold", "revenue", "cost", "crafts", "cookTime", "margin", "marginTime" }
-- sold: food sold; revenue: what vendors paid; cost: what that food cost; crafts / cookTime:
-- cooking runs; margin / marginTime: the value of what was cooked, and the stove time it took
local function NewRec()
  local t = {}
  for _, k in ipairs(FIELDS) do t[k] = 0 end
  return t
end

local function AddRec(dst, src)
  for _, k in ipairs(FIELDS) do dst[k] = (dst[k] or 0) + (src[k] or 0) end
end

function L.DayKey(t) return date("%Y-%m-%d", math.floor((t or time()) - DAY_START)) end

function L.Day(key, create)
  key = key or L.DayKey()
  local d = ns.db.days[key]
  if not d and create then
    d = { orders = 0, bests = 0, meat = 0, mats = 0, r = {} }
    ns.db.days[key] = d
  end
  return d
end

local function DayRec(r)
  local d = L.Day(nil, true)
  local rec = d.r[r.key]
  if not rec then rec = NewRec(); d.r[r.key] = rec end
  return rec, d
end

-- Lifetime per recipe: { crafts, made, madeCrafts, runs, cookTime, soldCount, earned (what
-- vendors paid), cost (what the food sold cost), margin, marginTime, bestGPM, bestAt }
function L.Stats(r)
  local key = type(r) == "table" and r.key or r
  local s = ns.db.stats[key]
  if not s then
    s = { crafts = 0, made = 0, madeCrafts = 0, runs = 0, cookTime = 0, soldCount = 0, earned = 0, cost = 0 }
    ns.db.stats[key] = s
  end
  s.cost, s.margin, s.marginTime = s.cost or 0, s.margin or 0, s.marginTime or 0
  return s
end

-- What one of this food costs to make at today's prices (meat at the AH, mats at the vendor).
function L.FoodCostNow(r)
  local d = ns.F.Profit(r)
  if d.missing or not d.made or d.made <= 0 then return nil end
  return (d.bring + d.vendor) / d.made
end

---------------------------------------------------------------------------
-- Money in and out

-- Gold spent on stock: "meat" (AH) or "mats" (vendor). Not a loss: shown as what went in.
function L.Spent(kind, id, count, copper)
  local d = L.Day(nil, true)
  d[kind] = (d[kind] or 0) + copper
  -- vendor mats aren't logged one purchase at a time (the vendor job's line says what was bought)
  ns.Log(kind == "mats" and "debug" or "info", "books: bought %d x %s (%d) for %s (%s)", count, U.ItemName(id), id,
    U.Plain(math.floor(copper + 0.5)), kind)
  ns.Send("LEDGER", kind, id, count, copper)
end

-- Food sold through Burger Flipper: books the profit. Returns what that food cost.
function L.Sold(r, count, revenue)
  local id = r.product
  local cost, fromPantry = 0, 0
  if ns.Stock then cost, fromPantry = ns.Stock.FoodTake(id, count) end
  local est = count - fromPantry
  if est > 0 then cost = cost + est * (L.FoodCostNow(r) or 0) end
  local rec = DayRec(r)
  rec.sold, rec.revenue, rec.cost = rec.sold + count, rec.revenue + revenue, rec.cost + cost
  local s = L.Stats(r)
  s.soldCount, s.earned, s.cost = s.soldCount + count, s.earned + revenue, s.cost + cost
  soldNow[id] = (soldNow[id] or 0) + count
  ns.Log("info", "books: sold %d %s for %s, cost %s (%d from the pantry's record, %d at today's prices): %s",
    count, r.name, U.Plain(revenue), U.Plain(math.floor(cost + 0.5)), fromPantry, est, U.Plain(math.floor(revenue - cost + 0.5)))
  ns.Send("LEDGER", "sold", r, count, revenue, cost)
  return cost
end

function L.SoldCount(id) return soldNow[id] or 0 end

-- A craft (Stock.lua, as it happens): remembers its margin for the per-hour numbers.
function L.Crafted(r, made, cost)
  local each = U.SellPrice(r.product)
  lastMargin[r.key] = each and (each * made - cost) or nil
end

-- A finished (or stopped) cooking run. Returns true if gpm is a new personal best.
function L.AddRun(r, crafts, seconds, gpm)
  if crafts <= 0 then return false end
  seconds = seconds or 0
  local s = L.Stats(r)
  s.crafts, s.runs, s.cookTime = s.crafts + crafts, s.runs + 1, s.cookTime + seconds
  local rec, d = DayRec(r)
  rec.crafts, rec.cookTime = rec.crafts + crafts, rec.cookTime + seconds
  local m = lastMargin[r.key]
  if m and seconds > 0 then
    rec.margin, rec.marginTime = rec.margin + m * crafts, rec.marginTime + seconds
    s.margin, s.marginTime = s.margin + m * crafts, s.marginTime + seconds
  end
  -- a best needs a run worth judging: 20 crafts or more
  if gpm and gpm > 0 and crafts >= 20 then
    local first = s.bestGPM == nil
    if first or gpm > s.bestGPM then
      s.bestGPM, s.bestAt = gpm, time()
      if not first then d.bests = d.bests + 1; return true end
    end
  end
  return false
end

-- Food counted out of a run: made per craft as it really happened (with Master Chef).
function L.AddMade(r, crafts, made)
  local s = L.Stats(r)
  s.made, s.madeCrafts = s.made + made, s.madeCrafts + crafts
end

function L.OrderDone()
  local d = L.Day(nil, true)
  d.orders = d.orders + 1
  return d.orders
end

function L.ResetStats()
  wipe(ns.db.stats)
  wipe(ns.db.days)
  ns.Log("info", "books: all records cleared")
  ns.Send("LEDGER", "stats")
end

---------------------------------------------------------------------------
-- Reading the books

-- A period: "today", "week" (7 days), "month" (30) or "all". Totals, plus .r = { [key] = rec }.
-- profit = revenue - cost; perHour from the margin of what was cooked.
function L.Period(which)
  local t = NewRec()
  t.orders, t.bests, t.meat, t.mats, t.r = 0, 0, 0, 0, {}
  local function Day(d)
    t.orders, t.bests = t.orders + (d.orders or 0), t.bests + (d.bests or 0)
    t.meat, t.mats = t.meat + (d.meat or 0), t.mats + (d.mats or 0)
  end
  if which == "all" then
    for key, s in pairs(ns.db.stats) do
      t.r[key] = { sold = s.soldCount, revenue = s.earned, cost = s.cost or 0, crafts = s.crafts,
                   cookTime = s.cookTime, margin = s.margin or 0, marginTime = s.marginTime or 0 }
    end
    for _, d in pairs(ns.db.days) do Day(d) end
  else
    local seen = {}
    for i = 0, (SPAN[which] or 1) - 1 do
      local key = L.DayKey(time() - i * 86400)
      local d = not seen[key] and ns.db.days[key]
      seen[key] = true
      if d then
        Day(d)
        for k, rec in pairs(d.r) do
          t.r[k] = t.r[k] or NewRec()
          AddRec(t.r[k], rec)
        end
      end
    end
  end
  for _, rec in pairs(t.r) do
    AddRec(t, rec)
    rec.profit = rec.revenue - rec.cost
    rec.perHour = rec.marginTime >= 60 and rec.margin * 3600 / rec.marginTime or nil
  end
  t.profit = t.revenue - t.cost
  t.perHour = t.marginTime >= 60 and t.margin * 3600 / t.marginTime or nil
  t.which = which
  return t
end

function L.PeriodName(which)
  for _, p in ipairs(L.PERIODS) do if p[1] == which then return p[2] end end
  return which
end

function L.Today() return L.Period("today") end

function L.IsEmpty() local t = L.Today(); return t.sold == 0 end

-- "Wages today: +12g 30s  (sold 120 for 30g, cost 17g 70s)"; short: "Wages today: +12g 30s  (120 sold)"
function L.Text(label, short)
  local t = L.Today()
  label = label or ns.Text("scoreLabel")
  if t.sold == 0 then return label .. ": " .. ns.Text("scoreEmpty") end
  if short then return label .. ": " .. ns.Signed(t.profit) .. "  " .. ns.Paint(string.format("(%d sold)", t.sold), "muted") end
  return label .. ": " .. ns.Signed(t.profit) .. "  "
    .. ns.Paint(string.format("(sold %d for %s, cost %s)", t.sold, U.Money(t.revenue), U.Money(U.Round(t.cost))), "muted")
end

-- What was spent on stock in the period (not under Profit: buying stock isn't a loss), then the
-- larder: the meat and food waiting now. (The spending sat under the larder before 1.6.4, which
-- read as the cost of what's in it.)
local function PantryLines(tip, t, which)
  local p = ns.Stock and ns.Stock.Pantry()
  local spent = t.meat + t.mats
  local meatQty, foodQty = p and p.meatQty or 0, p and p.foodQty or 0
  if spent <= 0 and meatQty == 0 and foodQty == 0 then return end
  if spent > 0 then
    tip:AddDoubleLine((which == "today") and "Spent on stock today" or "Spent on stock", U.Money(U.Round(spent)),
      0.8, 0.8, 0.8, 1, 1, 1)
  end
  if meatQty == 0 and foodQty == 0 then return end
  tip:AddLine(" ")
  tip:AddLine(ns.Text("pantryHeading"), 1, 0.82, 0)
  if meatQty > 0 then
    tip:AddDoubleLine(string.format("Meat to cook: %d", meatQty), U.Money(U.Round(p.meatCost)), 0.85, 0.85, 0.85, 1, 1, 1)
  end
  if foodQty > 0 then
    tip:AddDoubleLine(string.format("Food to sell: %d (cost %s)", U.Round(foodQty), U.Money(U.Round(p.foodCost))),
      ns.Signed(p.foodValue - p.foodCost) .. " to come", 0.85, 0.85, 0.85, 1, 1, 1)
  end
end

function L.Tooltip(owner, which)
  local t = L.Period(which or "today")
  GameTooltip:SetOwner(owner, "ANCHOR_TOP")
  GameTooltip:SetText(which and which ~= "today" and (ns.Text("ledgerHeading") .. ": " .. L.PeriodName(which)) or ns.Text("scoreTitle"))
  local keys = {}
  for key, rec in pairs(t.r) do if rec.sold > 0 then keys[#keys + 1] = key end end
  table.sort(keys, function(a, b) return t.r[a].profit > t.r[b].profit end)
  for _, key in ipairs(keys) do
    local rec, r = t.r[key], R.Get(key)
    GameTooltip:AddDoubleLine(string.format("%d %s for %s", rec.sold, r and r.name or key, U.Money(rec.revenue)),
      ns.Signed(rec.profit), 1, 1, 1, 1, 1, 1)
  end
  if #keys == 0 then GameTooltip:AddLine(ns.Text("scoreEmpty"), 0.7, 0.7, 0.7) end
  if t.sold > 0 then
    GameTooltip:AddDoubleLine("Vendors paid", U.Money(t.revenue), 0.8, 0.8, 0.8, 1, 1, 1)
    GameTooltip:AddDoubleLine("Cost of food sold", "-" .. U.Money(U.Round(t.cost)), 0.8, 0.8, 0.8, 1, 1, 1)
    GameTooltip:AddDoubleLine("Profit", ns.Signed(t.profit), 1, 0.82, 0, 1, 1, 1)
  end
  if t.perHour then GameTooltip:AddDoubleLine("At the stove", ns.Signed(t.perHour, true) .. "/h", 0.8, 0.8, 0.8, 1, 1, 1) end
  if t.orders > 0 then GameTooltip:AddDoubleLine(ns.Text("ordersLabel"), tostring(t.orders), 0.8, 0.8, 0.8, 1, 1, 1) end
  PantryLines(GameTooltip, t, which or "today")
  GameTooltip:AddLine(ns.Text("scoreNote"), 0.6, 0.6, 0.6, true)
  GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Upkeep

local function Prune()
  local oldest, n = L.DayKey(time() - KEEP_DAYS * 86400), 0
  for key in pairs(ns.db.days) do
    if key < oldest then ns.db.days[key] = nil; n = n + 1 end
  end
  if n > 0 then ns.Log("info", "books: %d days older than %d days dropped (all-time records kept)", n, KEEP_DAYS) end
end

ns.Listen("READY", Prune)

---------------------------------------------------------------------------
-- AH meat purchases: Start -> COMMODITY_PRICE_UPDATED -> Confirm -> SUCCEEDED. Blizzard's buy
-- screen and Auctionator's both go through these calls. Counted only on success, after a
-- confirm: into the meat batches (Stock.lua) and the day's "stock bought".

local AH = C_AuctionHouse
local purchase
if AH and AH.StartCommoditiesPurchase then
  hooksecurefunc(AH, "StartCommoditiesPurchase", ns.Wrap(function(itemID, quantity)
    purchase = { id = itemID, qty = quantity }
    ns.Log("debug", "AH purchase started: %s x %s", ns.Str(quantity), ns.Str(itemID))
  end))
end
if AH and AH.ConfirmCommoditiesPurchase then
  hooksecurefunc(AH, "ConfirmCommoditiesPurchase", ns.Wrap(function(itemID, quantity)
    if purchase and purchase.id == itemID then purchase.confirmed, purchase.qty = true, quantity or purchase.qty end
    ns.Log("debug", "AH purchase confirmed: %s x %s (matched: %s)", ns.Str(quantity), ns.Str(itemID), ns.Str(purchase and purchase.id == itemID))
  end))
end

ns.On("COMMODITY_PRICE_UPDATED", function(_, unitPrice, totalPrice)
  if purchase then purchase.total = totalPrice end
end)
ns.On("COMMODITY_PURCHASE_FAILED", function()
  if purchase then ns.Log("info", "AH purchase failed: %s x %s (not counted)", ns.Str(purchase.qty), ns.Str(purchase.id)) end
  purchase = nil
end)
ns.On("COMMODITY_PURCHASE_SUCCEEDED", function()
  local p = purchase
  purchase = nil
  if not (p and p.confirmed and p.total) then
    ns.Log("debug", "AH purchase succeeded but not counted (started=%s confirmed=%s total=%s)",
      ns.Str(p ~= nil), ns.Str(p and p.confirmed), ns.Str(p and p.total))
    return
  end
  if ns.Stock.Meats()[p.id] then ns.Stock.Add(p.id, p.qty, p.total) end
  local _, tracked = P.Tracked()
  if not tracked[p.id] then
    ns.Log("debug", "AH purchase of %s isn't the meat of a recipe you flip: not counted", ns.Str(p.id))
    return
  end
  L.Spent("meat", p.id, p.qty, p.total)
  ns.Send("MEAT_BOUGHT", p.id, p.qty, p.total)
end)
