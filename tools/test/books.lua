-- The books (1.2.0, clean from 1.2.3): profit counts when food sells, against what that food cost to make. Buying
-- meat one day, logging off, cooking the next and selling the day after books the profit once,
-- on the day it sold; the day you bought shows no loss.
-- Run from the AddOns folder:  node BurgerFlipper/tools/test/run.js BurgerFlipper/tools/test/books.lua
local E = {}
LoadAddonFile("BurgerFlipper/tools/test/env.lua", "env", E)
local check = E.Check

E.known[15861] = true
E.schematics[15861] = { outputItemID = 12212, quantityMin = 2 }   -- 2 stew a craft
local ns = E.Load()
local L, F, R, V, UI, Stock = ns.L, ns.F, ns.R, ns.V, ns.UI, ns.Stock
local stew = R.Get(15861)
R.SetSelected(stew, true)
F.SetBonus(0)
ns.db.ahPrices[12202] = { min = 40, minTime = E.now, time = E.now }
ns.db.vendorPrices[159], ns.db.vendorPrices[4536] = 5, 5   -- water 5c, apples 5c: 15c of mats a craft
local function Logged(pattern)
  for _, l in ipairs(BurgerFlipperDB.log) do if l:find(pattern) then return true end end
end
local function NextDay() E.now = E.now + 86400; E.Pump() end
local day1 = L.DayKey()

---------------------------------------------------------------------------
-- Day 1: buy 20 Tiger Meat at 30c, log off

E.OpenAH()
E.BuyOnAH(12202, 20, 600)
E.Add(12202, 20)
E.CloseAH()
local t = L.Today()
check(t.profit == 0 and t.sold == 0 and L.IsEmpty(), "buying isn't a loss: no profit, no loss")
check(t.meat == 600, "the day notes the stock bought: " .. t.meat)
local p = Stock.Pantry()
check(p.meatQty == 20 and p.meatCost == 600, "the pantry holds it at what it cost")
check(L.Text():find("no rations delivered today"), "the header line: " .. L.Text())
E.Relog("Brakka", true)

---------------------------------------------------------------------------
-- Day 2: cook it all

NextDay()
E.Add(159, 20); E.Add(4536, 40)
for _ = 1, 20 do
  E.Take(12202, 1); E.Take(159, 1); E.Take(4536, 2)
  E.Cast(15861, 0.5, 12212, 2)
end
local food = Stock.Food(12212)
check(food and math.abs(food.qty - 40) < 0.01 and math.abs(food.cost - 20 * 45) < 0.01,
  "40 stew carry their cost: 20 x (30c meat + 15c mats) = 900c, got " .. tostring(food and food.cost))
check(Stock.Total(12202) == 0, "the meat batches are used up")
check(L.IsEmpty() and L.Today().profit == 0, "cooking isn't profit yet")
p = Stock.Pantry()
check(p.foodQty == 40 and p.foodValue == 4000 and p.meatQty == 0, "the pantry: 40 stew worth 4000c at the vendor")
E.Relog("Brakka", true)

---------------------------------------------------------------------------
-- Day 3: sell it

NextDay()
E.OpenVendor()
V.Sell({ recipe = stew, have = 40 })
E.Advance(5)
check(E.Count(12212) == 0, "sold")
t = L.Today()
check(t.sold == 40 and t.revenue == 4000 and math.abs(t.cost - 900) < 0.01 and math.abs(t.profit - 3100) < 0.01,
  "the profit lands on the day it sold: 4000 - 900 = 3100, got " .. tostring(t.profit))
check(E.Printed("delivered 40 Jungle Stew") and E.Printed("in wages%."), "chat says the wages: " .. E.Last())
check(Stock.Food(12212) == nil, "the pantry's stew is gone")
local d1 = ns.db.days[day1]
check(d1 and d1.meat == 600 and next(d1.r) == nil, "day 1 bought stock, booked nothing")
local week = L.Period("week")
check(math.abs(week.profit - 3100) < 0.01 and week.meat == 600 and week.crafts == 0, "the week: 3100 profit, 600 of stock bought")
local s = L.Stats(stew)
check(s.soldCount == 40 and s.earned == 4000 and math.abs(s.cost - 900) < 0.01, "all time: sold 40, paid 4000, cost 900")
check(Logged("books: sold 20 Jungle Stew for 20s 0c, cost 4s 50c %(20 from the pantry"), "each stack logged with its cost")
E.NoErrors("buy, log off, cook, sell")

---------------------------------------------------------------------------
-- Food with no cost on record (cooked by hand): at today's prices, no marks on screen

E.Add(12212, 10)
V.Sell({ recipe = stew, have = 10 })
E.Advance(5)
t = L.Today()
local unit = L.FoodCostNow(stew)
check(unit == (40 + 15) / 2, "today's cost: (40c meat + 15c mats) / 2 made = 27.5c, got " .. tostring(unit))
check(math.abs(t.cost - (900 + 275)) < 0.01, "10 costed at today's prices")
check(not L.Text():find("~"), "no ~ mark: " .. L.Text())
check(Logged("%(0 from the pantry's record, 10 at today's prices%)"), "the log says which")
E.CloseVendor()

-- food eaten (not sold here) takes its share of the cost with it
E.Add(12202, 2); E.Add(159, 2); E.Add(4536, 4)
for _ = 1, 2 do
  E.Take(12202, 1); E.Take(159, 1); E.Take(4536, 2)
  E.Cast(15861, 0.5, 12212, 2)
end
food = Stock.Food(12212)
check(food and food.qty == 4 and food.cost == 110, "4 stew at 55c a craft (no batches: AH price)")
E.Take(12212, 2)   -- ate two
Stock.Snapshot()
Stock.FoodReconcile(12212)
check(food.qty == 4, "not while it was just cooked (the bags lag)")
E.now = E.now + 120
Stock.FoodReconcile(12212)
check(food.qty == 2 and food.cost == 55, "2 gone without a sale: half the cost goes with them")
check(Logged("pantry Jungle Stew: 2.0 gone without a sale"), "logged")
E.NoErrors("food costs")

---------------------------------------------------------------------------
-- Days: the window's header is today; tomorrow starts at zero; 4 a.m. is the line

local key = L.DayKey()
check(L.DayKey(E.now + 1) == key, "same day a second later")
local h = tonumber(date("%H", math.floor(E.now)))
local toFour = ((4 - h) % 24) * 3600 - tonumber(date("%M", math.floor(E.now))) * 60 - tonumber(date("%S", math.floor(E.now)))
if toFour <= 0 then toFour = toFour + 86400 end
check(L.DayKey(E.now + toFour - 1) == key and L.DayKey(E.now + toFour + 1) ~= key, "a new day at 4 a.m.")
NextDay()
check(L.IsEmpty() and L.Today().profit == 0, "a new day starts empty")
check(L.Period("week").sold == 50 and L.Period("all").sold == 50, "the week and all time still have it")

---------------------------------------------------------------------------
-- 1.2.3: books saved by 1.2.0-1.2.2 (sales with guessed costs) start clean; cooking records stay

local old = { version = 6, settings = { theme = "undercity" }, chars = {}, lots = {}, food = { [12212] = { qty = 5, cost = 100 } },
  days = { ["2026-11-25"] = { orders = 6, bests = 1, meat = 0, mats = 0, r = {} } },
  stats = { [stew.key] = { crafts = 100, made = 230, madeCrafts = 100, runs = 5, cookTime = 300, bestGPM = 900,
    soldCount = 100, earned = 10000, cost = 2750, est = 100 } } }
ns.Upgrade(old)
local os_ = old.stats[stew.key]
check(old.version == 8 and next(old.days) == nil, "the days are cleared")
-- 1.4.0: Undercity was the only kitchen, so it wasn't really picked: it becomes "Where you are"
check(old.settings.theme == "auto", "the kitchen follows where you are: " .. tostring(old.settings.theme))
local picked = { version = 7, settings = { theme = "testcity" }, chars = {}, lots = {}, food = {}, stats = {}, days = {} }
ns.Upgrade(picked)
check(picked.settings.theme == "testcity", "a kitchen picked on purpose stays")
check(os_.soldCount == 0 and os_.earned == 0 and os_.cost == 0 and os_.est == nil, "the old sales are dropped")
check(os_.crafts == 100 and os_.made == 230 and os_.bestGPM == 900, "the cooking records stay")
check(old.food[12212].cost == 100, "the pantry stays")
check(Logged("books cleared: 100 sales with guessed costs dropped"), "logged")

---------------------------------------------------------------------------
-- The Pay Book tab

UI.Open("shift", "user")
E.Advance(1)
check(#E.FindText("^Pay book$") > 0 and #E.FindText("Service record, per recipe: Today") > 0, "the headings")
check(#E.FindText("Nothing cooked or sold: today") > 0, "today is empty")
local allButton
for _, f in ipairs(E.frames) do if f.label and f.label.text == "All time" and f:IsVisible() then allButton = f end end
allButton.scripts.OnClick(allButton)
E.Advance(1)
check(ns.S.ledgerPeriod == "all" and #E.FindText("Service record, per recipe: All time") > 0, "all time picked")
check(#E.FindText("Jungle Stew") > 0, "the stew's row")
check(#E.FindText("In the larder") > 0, "the larder")
check(#E.FindText("^Cost of food sold$") > 0 and #E.FindText("^Spent on stock$") > 0, "the panel's cost and spending rows")
check(#E.FindText("That food cost") == 0 and #E.FindText("Stock bought") == 0, "the old names are gone")
-- the wages tooltip: spending after Profit, not under the larder (1.6.4: it read as what the
-- larder's stock cost)
ns.L.Tooltip(UIParent, "all")
local tip = E.TipText()
local atProfit, atLarder, atSpent = tip:find("\nProfit"), tip:find("In the larder"), tip:find("Spent on stock")
check(tip:find("Cost of food sold") and atProfit and atLarder and atSpent and atProfit < atSpent and atSpent < atLarder,
  "the tooltip: cost of food sold, profit, spending, then the larder:\n" .. tip)
-- and on the panel: with Cooked and the rest of the period, above the larder's heading
local spentRow, larderHead, cookedRow = E.FindText("^Spent on stock$")[1], E.FindText("^In the larder$")[1], E.FindText("^Cooked$")[1]
local function Y(fs) return fs.points[1][3] end
check(Y(spentRow) > Y(larderHead) and Y(spentRow) < Y(cookedRow),
  "the panel: Spent on stock below Cooked, above In the larder: " .. Y(cookedRow) .. ", " .. Y(spentRow) .. ", " .. Y(larderHead))
check(not tip:find("Stock bought") and not tip:find("That food cost"), "the tooltip drops the old names")
check(#E.FindText("~") == 0 and #E.FindText("1%.2%.0") == 0, "no ~ marks or talk of old versions on the tab")
E.NoErrors("the tab")

SlashCmdList.BURGERFLIPPER("reset")
check(E.Printed("nothing to reset"), "/bf reset explains")

io.write("books tests passed\n")
