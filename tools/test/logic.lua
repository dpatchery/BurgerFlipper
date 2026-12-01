-- Prices, profit maths, buy planning, selling, auto, the ledger and tooltips.
-- Run from the AddOns folder:  node BurgerFlipper/tools/test/run.js BurgerFlipper/tools/test/logic.lua
local E = {}
LoadAddonFile("BurgerFlipper/tools/test/env.lua", "env", E)
local check = E.Check

E.known[15861], E.known[15855], E.known[3376] = true, true, true
local ns = E.Load({ rulesets = { RPPvP = { chars = { ["Brakka-Emberfall"] = { bonus = 30 } } } } })   -- Master Chef 30%
local R, P, F, V, L, U = ns.R, ns.P, ns.F, ns.V, ns.L, ns.U
E.NoErrors("loading")

local stew, raptor, omelet = R.Get(15861), R.Get(15855), R.Get(3376)
check(stew and raptor and omelet, "the three main flips are in the registry")
check(#R.All() >= 120, "every cooking recipe with a product is listed, got " .. #R.All())
check(R.IsSelected(stew) and R.IsSelected(raptor) and R.IsSelected(omelet), "main flips ticked on first login")
check(#R.Selected() == 3, "3 known + ticked")
check(ns.ruleset == "RPPvP" and ns.char == BurgerFlipperDB.rulesets.RPPvP.chars["Brakka-Emberfall"], "per ruleset, per character (Name-Realm)")

---------------------------------------------------------------------------
-- Master Chef and the profit maths

local bonus, from = F.Bonus()
check(bonus == 30 and from == "set", "Master Chef 30%, set for this character")

-- AH: tiger meat 50 + 20 @ 40, 100 @ 60, 500 @ 90; raptor flesh: our own 30 @ 20 (skipped), 400 @ 30; no eggs
E.listings[12202] = { { unitPrice = 40, quantity = 50 }, { unitPrice = 40, quantity = 20 }, { unitPrice = 60, quantity = 100 },
                      { unitPrice = 90, quantity = 500 } }
E.listings[12184] = { { unitPrice = 20, quantity = 30, numOwnerItems = 30 }, { unitPrice = 30, quantity = 400 } }
E.listings[3685] = {}
E.OpenAH()
check(#E.sent == 0, "no lookups straight away (a search you start goes first)")
E.Advance(3.5)
E.Advance(2)
check(#E.sent == 3, "3 meats looked up after 3s, got " .. #E.sent)
E.NoErrors("lookups")

local d = F.Profit(stew)
check(d.meat.unit == 40, "price shown = the cheapest listing (40), got " .. tostring(d.meat.unit))
check(d.meat.minQty == 70, "70 listed at that cheapest price (two listings at 40), got " .. tostring(d.meat.minQty))
check(ns.db.ahPrices[12202].avg == nil and ns.db.ahPrices[12202].depth == nil, "no average over the dearer listings is kept")
check(d.vendor == 15, "vendor mats 5 + 2 x 5 = 15")
check(d.yield == 2 and d.yieldSource == "confirmed", "Jungle Stew makes 2 (confirmed)")
check(d.made == 2.3, "made per craft 2.3")
check(d.sell == 230, "vendor pays exactly 230 (100 x 2 + 100 x 30 / 100), got " .. string.format("%.17g", d.sell))
check(d.profit == 175 and d.maxMeat == 215, "profit 175, break-even 215")
check(d.estimated, "water/apple prices are estimates until seen at a vendor")
check(U.Money(d.sell) == "230c", "no copper lost in display: " .. U.Money(d.sell))

local rr = F.Profit(raptor)
check(rr.meat.unit == 30, "own raptor flesh auctions don't count, got " .. tostring(rr.meat.unit))
check(rr.meat.minQty == 400, "400 at 30 (not your 30 at 20)")
check(rr.sell == 97.5 and rr.profit == 27.5, "roast raptor: 75 x 1.3 = 97.5, minus 30 meat and 40 spices")
local om = F.Profit(omelet)
check(om.profit == nil and om.missing, "no eggs listed: no profit")
check(ns.db.ahPrices[3685].none, "none listed is recorded")

-- the sort: profitable first by profit, no price in the middle, losers last
local saved = ns.db.ahPrices[12184]
ns.db.ahPrices[12184] = { min = 500, minTime = E.now, time = E.now }
local ranked = F.Ranked(R.Selected(), "profit")
check(ranked[1].recipe == stew and ranked[2].recipe == omelet and ranked[3].recipe == raptor,
  "order: stew (profit), omelet (no price), raptor (loss): " .. ranked[1].recipe.name .. ", " .. ranked[2].recipe.name .. ", " .. ranked[3].recipe.name)
ns.db.ahPrices[12184] = saved

-- Master Chef 0, then cleared (not set: 0)
F.SetBonus(0)
check(F.Profit(stew).sell == 200, "bonus 0 set here: 2 stews x 100")
F.SetBonus(nil)
check(F.Bonus() == 0 and select(2, F.Bonus()) == "none", "cleared: 0, not set")
F.SetBonus(30)

---------------------------------------------------------------------------
-- Made per craft

E.schematics[15861] = { outputItemID = 12212, quantityMin = 1 }
check(R.Yield(stew) == 2, "user-confirmed 2 beats the game's schematic for Jungle Stew")
local kodo = R.Get(6414)   -- Roasted Kodo Meat: "Classic made 1 x"
local y, src = R.Yield(kodo)
check(y == 2 and src == "guess", "a doubled Classic recipe guesses 2, got " .. y .. " " .. src)
local lizard = R.Get(6418)
E.schematics[6418] = { outputItemID = 5479, quantityMin = 3 }
y, src = R.Yield(lizard)
check(y == 3 and src == "game", "the game's schematic wins over the data")
check(ns.db.yields[6418] == 3, "the game's number is saved")
R.SetYield(kodo, 4)
check(R.Yield(kodo) == 4 and select(2, R.Yield(kodo)) == "set", "your own number wins")
R.SetYield(kodo, nil)

---------------------------------------------------------------------------
-- More price sources

-- Browse results (Auctionator Shopping, the Blizzard search box): the cheapest only
E.browse = { { itemKey = { itemID = 12202 }, minPrice = 744 }, { itemKey = { itemID = 2589 }, minPrice = 5 },
             { itemKey = { itemID = 159 }, minPrice = 3 } }
E.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
E.Advance(0.2)
d = F.Profit(stew)
check(d.meat.unit == 744 and d.meat.note:find("^AH price, "), "browse min used: " .. tostring(d.meat.unit) .. " " .. tostring(d.meat.note))
check(d.meat.minQty == nil, "a new cheapest price from a browse: how many at it isn't known")
check(ns.db.ahPrices[2589] == nil, "items that aren't meat are ignored")
check(ns.db.ahPrices[159] == nil, "vendor mats found on the AH aren't recorded")
E.Fire("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", { { itemKey = { itemID = 12202 }, minPrice = 583 } })
check(ns.db.ahPrices[12202].min == 583, "browse results added: newest wins")

-- your own commodity search: the cheapest and how many at it
E.listings[12202] = { { unitPrice = 594, quantity = 60 }, { unitPrice = 800, quantity = 500 } }
C_AuctionHouse.SendSearchQuery({ itemID = 12202 })
d = F.Profit(stew)
check(d.meat.unit == 594 and d.meat.minQty == 60, "your search: cheapest 594, 60 at that price")
-- a browse showing the same cheapest price keeps the count
E.Fire("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", { { itemKey = { itemID = 12202 }, minPrice = 594, totalQuantity = 560 } })
check(ns.db.ahPrices[12202].minQty == 60, "same price in a browse: still 60 at it (not the browse's total 560)")

-- an item (non-commodity) search: the recipe item, own auctions skipped
E.itemListings[12231] = { { buyoutAmount = 5000, quantity = 1, containsOwnerItem = true }, { buyoutAmount = 8000, quantity = 1 } }
C_AuctionHouse.SendSearchQuery({ itemID = 12231 })
check(ns.db.ahPrices[12231] and ns.db.ahPrices[12231].min == 8000, "recipe item priced from an item search, own auction skipped")

-- an item search: how many at the cheapest buyout per item
E.itemListings[12184] = { { buyoutAmount = 600, quantity = 2 }, { buyoutAmount = 300, quantity = 1 }, { buyoutAmount = 900, quantity = 2 } }
C_AuctionHouse.SendSearchQuery({ itemID = 12184 })
check(ns.db.ahPrices[12184].min == 300 and ns.db.ahPrices[12184].minQty == 3, "item search: 300 each, 3 at that price")
E.itemListings[12184] = nil

---------------------------------------------------------------------------
-- The lookup queue

-- fresh prices aren't looked up again on reopening
E.CloseAH()
local before = #E.sent
E.OpenAH(); E.Advance(5)
check(#E.sent == before, "no lookups when prices are fresh, got " .. (#E.sent - before))
-- 11 minutes later they are
E.CloseAH()
E.now = E.now + 660
E.OpenAH(); E.Advance(5)
check(#E.sent - before == 3, "stale meats looked up on opening, got " .. (#E.sent - before))
-- the AH's throttle: wait for it
before = #E.sent
E.ahReady = false
P.Check({ 12202 })
E.Advance(1)
check(#E.sent == before, "waits while the AH is throttled")
E.ahReady = true
E.Advance(0.6)
check(#E.sent == before + 1, "sent once the AH is ready")
-- no answer: move on after 5s, 0.3s between items
E.silentAH = true
before = #E.sent
P.Check({ 12202, 12184 })
E.Advance(0.1)
check(#E.sent == before + 1 and P.Status() == 12202, "one at a time")
E.Advance(4.5)
check(#E.sent == before + 1, "still waiting before 5s")
E.Advance(1)
check(#E.sent == before + 2 and P.Status() == 12184, "moved on after the 5s timeout")
E.silentAH = false
E.Advance(6)
check(P.Status() == nil, "queue done")
E.NoErrors("queue")

-- 1.6.4: the most profitable meat of the last 7 days is looked up first (the Pay Book's profit)
local function DayAgo(n) return L.DayKey(time() - n * 86400) end
check(not ns.db.days[DayAgo(2)] and not ns.db.days[DayAgo(3)] and not ns.db.days[DayAgo(10)], "those days are free")
ns.db.days[DayAgo(2)] = { r = { [raptor.key] = { revenue = 900, cost = 400 } } }      -- raptor flesh: 500
ns.db.days[DayAgo(3)] = { r = { [stew.key] = { revenue = 300, cost = 200 },           -- tiger meat: 100
                                [omelet.key] = { revenue = 100, cost = 150 } } }       -- raptor egg: -50
ns.db.days[DayAgo(10)] = { r = { [omelet.key] = { revenue = 99999, cost = 0 } } }     -- too old to count
local order = P.Order({ 3685, 12202, 12184, 2589 })
check(table.concat(order, ",") == "12184,12202,2589,3685",
  "most profitable first, none earned after, a loss last: " .. table.concat(order, ","))
check(table.concat(P.Order({ 2589, 117 }), ",") == "2589,117" and table.concat(P.Order({ 117, 2589 }), ",") == "117,2589",
  "no profit either way: the order stays")
E.silentAH = true
before = #E.sent
P.Check({ 3685, 12202, 12184 })
E.Advance(0.1)
check(E.sent[before + 1] == 12184 and P.Status() == 12184, "the raptor flesh is looked up first, got " .. tostring(E.sent[before + 1]))
E.Advance(5.5)
check(E.sent[before + 2] == 12202, "then the tiger meat, got " .. tostring(E.sent[before + 2]))
E.silentAH = false
E.Advance(6)
check(E.sent[before + 3] == 3685 and P.Status() == nil, "the egg last")
check(E.Logged("AH lookups queued: 12184, 12202, 3685 %(most profitable first%)"), "the log gives the order")
ns.db.days[DayAgo(2)], ns.db.days[DayAgo(3)], ns.db.days[DayAgo(10)] = nil, nil, nil
E.NoErrors("lookup order")

-- Auctionator: the fallback while it's at most 7 days old
local atrPrice, atrAge = {}, {}
Auctionator = { API = { v1 = {
  GetAuctionPriceByItemID = function(_, id) return atrPrice[id] end,
  GetAuctionAgeByItemID = function(_, id) return atrAge[id] end,
} } }
ns.db.ahPrices[3685] = nil
atrPrice[3685], atrAge[3685] = 115, 2
local p, note = P.AH(3685)
check(p == 115 and note == "Auctionator, 2d old", "Auctionator fallback: " .. tostring(p) .. " " .. tostring(note))
atrAge[3685] = 9
check(P.AH(3685) == nil, "older than 7 days: not used")
atrAge[3685] = nil
check(P.AH(3685) == nil, "no age (over 21 days): not used")
Auctionator = nil
E.CloseAH()

---------------------------------------------------------------------------
-- Buy planning

E.Empty()
E.vendor = { { id = 159, price = 5 }, { id = 4536, price = 5 }, { id = 2692, price = 40 }, { id = 117, price = 25 } }
ns.db.ahPrices[3685] = { min = 50, minTime = E.now, time = E.now }
ns.db.ahPrices[12184] = { min = 30, minTime = E.now, time = E.now }
-- shared reagent: Roast Raptor (30 flesh) and the Omelet (20 eggs) both need Hot Spices; you carry 10
E.Add(12184, 30); E.Add(3685, 20); E.Add(2692, 10)
E.OpenVendor()
check(next(E.bought) == nil, "nothing bought without a click")
local plan = V.Plan()
local spiceTickets = 0
for _, e in ipairs(plan) do
  for _, it in ipairs(e.buy and e.buy.items or {}) do
    if it.id == 2692 then
      spiceTickets = spiceTickets + 1
      check(it.qty == 40 and #it.with == 1, "pooled Hot Spices: 50 needed, 10 carried, buy 40, on either ticket (got " .. it.qty .. ")")
    end
  end
end
check(spiceTickets == 2, "both tickets offer the same pooled buy")
check(ns.db.vendorPrices[2692] == 40 and ns.db.vendorPrices[159] == 5, "vendor prices learned at the vendor")
check(not F.Profit(raptor).estimated, "the spices price is no longer an estimate")
E.CloseVendor()

-- 1.2.1: mats belong to no recipe. 25 spices: enough for the 20 omelets on their own (cook them
-- first if you like), 5 short for the 30 raptor; 25 short for both together.
E.Add(2692, 15)
local function find(r) for _, x in ipairs(V.Plan()) do if x.recipe == r then return x end end end
local om, ra = find(omelet), find(raptor)
check(#om.needs == 0, "the omelet doesn't 'need' spices it has: " .. #om.needs)
check(#om.shared == 1 and om.shared[1].qty == 25 and om.shared[1].with[1] == "Roast Raptor", "it says they're short for both together")
check(#ra.needs == 1 and ra.needs[1].qty == 5, "the raptor on its own is 5 short")
check(F.CraftableNow(omelet) == 20, "the omelet's Cook button cooks all 20")
ns.UI.Open("kitchen", "user")
E.Advance(1)
local omNote = E.FindText("^25 more Hot Spices to cook Roast Raptor too$")[1]
check(omNote, "the omelet's ticket: a note, not a need")
local omHit
for _, f in ipairs(E.frames) do if f.full and f.parent == omNote.parent then omHit = f end end
check(omHit and omHit:IsVisible(), "the note can be hovered")
omHit.scripts.OnEnter(omHit)
check(E.Strip(GameTooltip.text) == "You have enough Hot Spices to cook this. To cook Roast Raptor too, you need 25 more.",
  "the tooltip says all of it: " .. E.Strip(GameTooltip.text))
-- 1.6.4: too long for the line (it was cut off): the shorter form, all of it on hover
omNote.width = 230
ns.Send("BAGS")
E.Advance(1)
check(E.Strip(omNote.text) == "25 more Hot Spices for other recipes", "the shorter note: " .. E.Strip(omNote.text))
check(#omNote.text * 6 <= 230 and omHit:IsVisible(), "it fits, and the whole note is a hover away")
omNote.width = 258
check(#E.FindText("Mats for 25 of 30  %-  needs 5 Hot Spices") > 0, "the raptor's ticket: 5 short on its own")
-- 1.2.2: at the Provisioner beside the fire (Undercity has such a spot), Buy doesn't take Cook away
local function Buttons(pattern)
  local out = {}
  for _, f in ipairs(E.frames) do
    if f.label and type(f.label.text) == "string" and E.Strip(f.label.text):find(pattern) and f:IsVisible() then out[#out + 1] = f end
  end
  return out
end
local awayCooks = #Buttons("^Cook ?%d*$")
check(awayCooks == 2, "away from a vendor: both tickets can cook (" .. awayCooks .. ")")
E.OpenVendor()
E.Advance(1)
check(#Buttons("^Buy$") == 2 and #Buttons("^Cook ?%d*$") == 2, "at the vendor: Buy, and Cook beside it, on both tickets")
check(#E.FindText("%-  needs") == 0, "no 'needs' line at the vendor: the Buy line says what to get")
E.CloseVendor()
ns.UI.Close()
E.Advance(1)
E.OpenVendor()
om = find(omelet)
check(om.buy and om.buy.items[1].id == 2692 and om.buy.items[1].qty == 25 and om.buy.crafts == 20, "Buy on the omelet: the 25 for both")
E.bought = {}
V.Buy(om)
E.Advance(5)
check(E.bought[2692] == 25 and E.Count(2692) == 50, "bought once")
ra = find(raptor)
check(not ra.buy and #ra.needs == 0 and #ra.shared == 0, "the raptor has nothing left to buy")
E.CloseVendor()
E.Take(2692, 50)

-- 1.2.5: Do all, with purchases that reach the bags a moment after the vendor takes the gold (as
-- on the real server). A mat two tickets share is bought once, not once per ticket.
E.buyLag = 0.5
E.Empty()
E.Add(12184, 30); E.Add(3685, 20); E.Add(12202, 10)   -- 30 raptor, 20 omelets, 10 stew
E.bought = {}
E.OpenVendor()
V.DoAll(V.AllActions())
E.Advance(15)
check(E.bought[2692] == 50, "Hot Spices bought once for both tickets: " .. tostring(E.bought[2692]))
check(ns.Text("sharedBuy", "Hot Spices") == "One Buy covers Hot Spices for all recipes", "the shared note is short")
check(E.bought[159] == 10 and E.bought[4536] == 20, "the stew's own mats once: " .. tostring(E.bought[159]) .. ", " .. tostring(E.bought[4536]))
check(E.Count(2692) == 50 and E.Count(159) == 10, "all of it arrived")
E.bought = {}
V.DoAll(V.AllActions())
E.Advance(5)
check(next(E.bought) == nil, "Do all again: nothing more to buy")
E.CloseVendor()
E.buyLag = nil
E.Empty()
wipe(ns.db.days)   -- (the spices bought here are not the stew test's)

-- not enough gold: as many as can be paid for
E.Empty()
E.Add(12202, 40)
E.money = 100       -- water 5 + 2 apples 10 = 15c a stew -> 6
E.OpenVendor()
local function entry(r) for _, e in ipairs(V.Plan()) do if e.recipe == r then return e end end end
local e = entry(stew)
check(e.buy.crafts == 6 and e.buy.wanted == 40 and e.buy.limit == "gold", "limited to 6 by gold, got " .. e.buy.crafts)
E.CloseVendor()

-- not enough bag space: one slot kept free for the food
E.money = 1000000
E.Empty()
E.Add(12202, 30); E.Add(159, 20)
local realFree = C_Container.GetContainerNumFreeSlots
C_Container.GetContainerNumFreeSlots = function(b) return b == 0 and 4 or 0 end   -- 4 free, 1 kept
E.OpenVendor()
e = entry(stew)
check(e.buy.crafts == 20 and e.buy.limit == "bag space", "limited to 20 by bag space (1 slot kept), got " .. e.buy.crafts)
ns.S.keepSlots = 0
e = entry(stew)
check(e.buy.crafts == 30 and not e.buy.limit, "with no slot kept all 30 fit (1 + 3 slots), got " .. e.buy.crafts)
ns.S.keepSlots = 1
C_Container.GetContainerNumFreeSlots = realFree
E.CloseVendor()

-- 1.6.4: a quiver, ammo pouch or soul bag only holds its own kind: its empty slots aren't room
E.Empty()
check(U.FreeSlots() == 80, "5 empty bags: 80 free, got " .. U.FreeSlots())
E.family[1], E.family[2] = 2, 4      -- an ammo pouch and a soul bag
check(U.FreeSlots() == 48, "the ammo pouch and soul bag don't count: 48, got " .. U.FreeSlots())
check(E.Logged("bag space: not counting bag 1 %(family 2, 16 free%), bag 2 %(family 4, 16 free%)"), "the skipped bags are logged")
E.Add(12202, 30); E.Add(159, 20)
for _, b in ipairs({ 0, 3, 4 }) do
  for s = 1, 16 do if not E.bags[b][s] then E.bags[b][s] = { itemID = 2589, stackCount = 1 } end end
end
E.OpenVendor()
e = entry(stew)
check(e.buy.crafts == 0 and e.buy.limit == "bag space", "the normal bags are full: no room, got " .. e.buy.crafts)
E.CloseVendor()
E.family[1], E.family[2] = nil, nil
E.Empty()

-- 1.2.8: bag space is each ticket's own. Room for either ticket's mats but not both: neither is cut
-- (cooking frees room again); whichever Buy you press first takes the room.
E.Empty()
E.Add(12184, 40); E.Add(12202, 20)   -- 40 raptor (2 slots of spices), 20 stew (1 water + 2 apples)
local function FillBags(leave)
  local free = 0
  for b = 0, 4 do for s = 1, 16 do if not E.bags[b][s] then free = free + 1 end end end
  for b = 0, 4 do for s = 1, 16 do
    if free > leave and not E.bags[b][s] then E.bags[b][s] = { itemID = 2589, stackCount = 1 }; free = free - 1 end
  end end
end
FillBags(4)                          -- 4 free, 1 kept: room for 3
E.OpenVendor()
local ra2, st2 = entry(raptor), entry(stew)
check(ra2.buy and ra2.buy.crafts == 40 and not ra2.buy.limit, "the raptor's spices fit: " .. tostring(ra2.buy and ra2.buy.crafts))
check(st2.buy and st2.buy.crafts == 20 and not st2.buy.limit, "and so do the stew's mats, on their own: " .. tostring(st2.buy and st2.buy.crafts))
ns.UI.Open("kitchen", "user")
E.Advance(1)
check(#E.FindText("not enough bag space") == 0 and #E.FindText("Bag room") == 0, "no ticket says the bags are full")
E.bought = {}
V.Buy(ra2)
E.Advance(5)
check(E.bought[2692] == 40, "the raptor's Buy took the room: " .. tostring(E.bought[2692]))
st2 = entry(stew)
check(st2.buy and st2.buy.crafts == 0 and st2.buy.limit == "bag space", "now the stew has no room: " .. tostring(st2.buy and st2.buy.crafts))
E.Advance(1)
check(#E.FindText("Bag room for mats for 0 of 20: cook some to make room") > 0, "and says to cook to make room")
E.Take(12184, 40); E.Take(2692, 40)  -- the raptor cooked and sold: room again
E.Advance(1)
st2 = entry(stew)
check(st2.buy and st2.buy.crafts == 20 and not st2.buy.limit, "room again for the stew after cooking")
ns.UI.Close()
E.CloseVendor()
E.Empty()
wipe(ns.db.days)
E.NoErrors("bag space per ticket")

-- 1.6.4: Do all plans the next ticket while the last one's purchases are still on their way.
-- Their slots read as empty but aren't room: the slots kept free stay free.
ns.S.keepSlots = 2
E.buyLag = 0.5
E.Empty()
E.Add(12184, 40); E.Add(12202, 20)   -- the raptor's spices take 2 slots, the stew's mats 3
FillBags(6)                          -- 2 kept + room for 4: not both
E.bought = {}
E.OpenVendor()
V.DoAll(V.AllActions())
E.Advance(15)
local emptyNow = 0
for b = 0, 4 do for s = 1, 16 do if not E.bags[b][s] then emptyNow = emptyNow + 1 end end end
check(emptyNow >= 2, "the 2 slots kept free are still free after Do all: " .. emptyNow)
check(E.Logged("planned again %(bag slots: 6 empty, 2 for purchases on their way, 2 kept free: room 2%)"),
  "the second ticket's plan counted the spices on their way")
E.CloseVendor()
E.buyLag = nil
ns.S.keepSlots = 1
E.Empty()
wipe(ns.db.days)
check(not E.Logged("books: bought %d+ x .*%(mats%)"), "1.6.4: vendor mats aren't logged one purchase at a time")
check(E.Logged("vendor open: %d+ items for sale, supplies for your recipes: %a+, %d+ cooking reagents %(")
  and not E.Logged("vendor open: .*%d%.%d%dc"), "the vendor-open line has no prices")
E.NoErrors("Do all with purchases on their way")

-- 1.6.4: a purchase is booked as it reaches the bags. The vendor refuses what doesn't fit and
-- takes no gold for it: that isn't booked.
ns.S.keepSlots = 0
E.buyLag = 0.5
E.Empty()
E.Add(12202, 20)                     -- 20 stew: 20 water (1 slot) + 40 apples (2 slots)
E.OpenVendor()
local stewBuy = entry(stew)
check(stewBuy.buy and stewBuy.buy.crafts == 20, "room for all 20 when planned")
FillBags(1)                          -- the bags fill up before Buy: room for the water only
E.bought, E.refused = {}, {}
local moneyBefore = E.money
V.Buy(stewBuy)
E.Advance(3)
check(E.bought[159] == 20 and not E.bought[4536] and #E.refused == 2, "the water fits, the apples are refused")
check(L.Today().mats == 20 * 5 and moneyBefore - E.money == 20 * 5, "only the water is booked: " .. L.Today().mats)
check(V.Owned(4536) == 40, "the apples still count as on their way for now")
E.Advance(12)
check(V.Owned(4536) == 0, "then they're let go")
check(E.Logged("bought 40 Shiny Red Apple, but only 0 reached the bags after 10s %(bags full%?%): the other 40 not booked"),
  "and the log says so")
check(L.Today().mats == 20 * 5, "still only the water booked")
-- cooking while a purchase lands isn't a failed purchase
E.Empty()
E.Add(12202, 20); E.Add(159, 5)      -- 5 water from before
wipe(ns.db.days)
E.bought = {}
V.Buy(entry(stew))
E.Advance(0.3)                       -- on its way...
E.Take(159, 5)                       -- ...while the 5 from before are cooked away
E.Fire("BAG_UPDATE_DELAYED")
E.Advance(12)
check(E.bought[159] == 15 and E.bought[4536] == 40, "bought 15 water, 40 apples")
check(L.Today().mats == 15 * 5 + 40 * 5, "everything that arrived is booked: " .. L.Today().mats)
check(not E.Logged("Refreshing Spring Water, but only"), "no purchase taken for failed")
E.CloseVendor()
E.buyLag = nil
ns.S.keepSlots = 1
E.Empty()
wipe(ns.db.days)
E.NoErrors("booked on arrival")

-- this vendor doesn't sell a mat
E.Empty()
E.vendor = { { id = 159, price = 5 }, { id = 4536, price = 5, bundle = 5 }, { id = 117, price = 25 } }
E.Add(12202, 122); E.Add(12184, 10)
E.OpenVendor()
local re = entry(raptor)
check(re and re.missing and re.missing[1] == "Hot Spices" and not re.buy, "raptor: Hot Spices not sold here")
-- bundles and the max stack per call
e = entry(stew)
local want = {}
for _, it in ipairs(e.buy.items) do want[it.id] = it.qty end
check(want[159] == 122 and want[4536] == 245, "122 water, 244 apples rounded up to bundles of 5: " .. tostring(want[4536]))
E.bought, E.buyCalls = {}, {}
V.Buy(e)
E.Advance(20)
check(E.bought[159] == 122 and E.bought[4536] == 245, "bought exactly what was planned")
local waterCalls, appleCalls = 0, 0
for _, n in ipairs(E.buyCalls) do
  if n == 20 or n == 2 then waterCalls = waterCalls + 1 elseif n == 5 then appleCalls = appleCalls + 1 end
end
check(waterCalls == 7, "122 water in 7 calls of at most a stack (6 x 20 + 2), got " .. waterCalls)
check(appleCalls == 49, "245 apples as 49 bundles, got " .. appleCalls)
check(E.Last():find("122 Refreshing Spring Water, 245 Shiny Red Apple"), "buy summary: " .. E.Last())
check(L.Today().mats == 122 * 5 + 245 * 5, "mats counted as stock bought today: " .. L.Today().mats)
check(L.Today().profit == 0, "buying mats isn't a loss")
e = entry(stew)
check(not e.buy, "nothing more to buy for stew")
E.NoErrors("buying")

---------------------------------------------------------------------------
-- Selling: flipped food only, and never with the vendor closed

E.Take(12202, 122); E.Take(159, 122); E.Take(4536, 244)
E.Add(12212, 122); E.Add(117, 5)
wipe(ns.db.days)
local m0 = E.money
e = entry(stew)
check(e.sell and e.sell.count == 122 and e.sell.value == 12200, "sell 122 stew for 12200c")
V.Sell(e)
E.Advance(5)
check(E.Count(12212) == 0 and E.Count(117) == 5 and E.Count(12184) == 10, "all the stew sold, nothing else")
check(E.money - m0 == 12200 and L.Today().revenue == 12200 and L.Today().sold == 122, "12200c, counted")
check(L.Today().cost > 0, "stew with no cost on record: costed at today's prices")
check(E.Last():find("122 Jungle Stew"), "sell summary: " .. E.Last())
check(L.Stats(stew).soldCount == 122 and L.Stats(stew).earned == 12200, "lifetime sold")
check(L.Today().orders == 1, "an order completed")

-- the vendor closes in the middle of a step: not one more call
E.Add(12212, 100)
e = entry(stew)
local realUse = C_Container.UseContainerItem
local calls = 0
C_Container.UseContainerItem = function(b, sl)
  calls = calls + 1
  realUse(b, sl)
  E.merchantOpen = false; MerchantFrame.shown = false   -- the window closes (no event yet)
end
V.Sell(e)
E.Advance(2)
check(calls == 1, "stopped after the call that closed the vendor, got " .. calls)
check(E.eaten == 0 and E.Count(12212) == 80, "no food eaten")
check(V.Job() == nil, "job stopped")
C_Container.UseContainerItem = realUse
E.CloseVendor()

-- MERCHANT_CLOSED cancels a job at once
E.Empty()
E.Add(12202, 100)
E.OpenVendor()
E.bought = {}
V.Buy(entry(stew))
E.Advance(0.25)
E.CloseVendor()
local got = E.bought[159] or 0
E.Advance(3)
check((E.bought[159] or 0) == got and V.Job() == nil, "nothing bought after the vendor closed")
check(E.Printed("Stopped"), "said it stopped")
E.NoErrors("closing")

---------------------------------------------------------------------------
-- Auto: session only

E.Empty()
E.Add(12202, 40); E.Add(12212, 30)
E.bought = {}
E.OpenVendor(); E.Advance(3)
check(E.Count(12212) == 30 and next(E.bought) == nil, "no auto without the boxes ticked")
E.CloseVendor()
V.Auto(15861).buy, V.Auto(15861).sell = true, true
E.OpenVendor(); E.Advance(10)
check(E.Count(12212) == 0, "auto-sold on opening")
check(E.bought[159] == 40 and E.Count(4536) == 80, "auto-bought 40 water and 80 apples")
-- food cooked while standing at the vendor is sold too
E.Add(12212, 12)
E.Fire("BAG_UPDATE_DELAYED")
E.Advance(3)
check(E.Count(12212) == 0, "new food auto-sold")
E.CloseVendor()
local function hasAuto(t, depth)
  if depth > 8 then return false end
  for k, v in pairs(t) do
    if k == "auto" then return true end
    if type(v) == "table" and hasAuto(v, depth + 1) then return true end
  end
  return false
end
check(not hasAuto(BurgerFlipperDB, 0), "auto boxes are never saved (so they reset on reload)")
V.Auto(15861).buy, V.Auto(15861).sell = nil, nil

---------------------------------------------------------------------------
-- Buying them all: the last price stays, and the Kitchen counts what you paid

local Stock = ns.Stock
E.Empty()
ns.db.lots = {}
ns.db.ahPrices[12202] = { min = 600, minTime = E.now, time = E.now }
E.OpenAH()
E.BuyOnAH(12202, 40, 24000)          -- 40 at 600
E.Add(12202, 40)
check(Stock.Total(12202) == 40 and Stock.Cost(12202, 40) == 600, "a batch of 40 at 600")
E.listings[12202] = {}                -- you bought every listing
C_AuctionHouse.SendSearchQuery({ itemID = 12202 })
check(not ns.db.ahPrices[12202].none, "1.6.4: empty results aren't sold out at once (the AH may be refilling them)")
E.Advance(2.5)
local p0, n0 = P.AH(12202)
check(p0 == 600 and n0:find("^sold out, last price"), "sold out: the last price stays: " .. tostring(p0) .. " " .. tostring(n0))
check(F.Profit(stew).profit == 230 - 600 - 15, "the Market still has a profit")
-- the price moves on; the Kitchen keeps counting the 600 you paid
ns.db.ahPrices[12202] = { min = 100, minTime = E.now, time = E.now }
check(F.Profit(stew).meat.unit == 100, "Market: today's AH price")
local kd = F.Profit(stew, true)
check(kd.meat.unit == 600 and kd.meat.note:find("^you paid") and kd.profit == 230 - 600 - 15, "Kitchen: what you paid")
-- cooking 20 uses 20 from the batch
for _ = 1, 20 do E.Take(12202, 1); E.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 15861) end
check(Stock.Total(12202) == 20, "20 left in the batch after cooking 20")
E.now = E.now + 3600   -- an hour later
-- a second purchase is a second batch: used after the first (oldest first)
E.BuyOnAH(12202, 20, 6000)
E.Add(12202, 20)
check(Stock.Cost(12202, 20) == 600 and Stock.Cost(12202, 40) == 450, "next 20 at 600, all 40 at 450 on average")
check(F.Profit(stew, true).meat.unit == 450, "the Kitchen: what the 40 you can cook cost you")
-- meat that came from elsewhere is priced at the AH
E.Add(12202, 20)
local c, info = Stock.Cost(12202, 60)
check(math.abs(c - (20 * 600 + 20 * 300 + 20 * 100) / 60) < 1e-9 and info.unbought == 20, "20 not bought: at today's AH price")
-- the meat goes (sold, deleted): the oldest batches are trimmed; a fresh purchase gets 10 minutes
E.Empty()
E.Fire("BAG_UPDATE_DELAYED")
E.Advance(2)
check(Stock.Total(12202) == 40, "1.6.4: not trimmed the moment the bags change (the meat may be moving)")
E.Advance(5)
check(Stock.Total(12202) == 20 and Stock.Cost(12202, 1) == 300, "the old 600s trimmed once settled, the fresh 300s wait")
check(E.Logged("stock Tiger Meat: 20 trimmed"), "trimmed")
check(ns.db.stockLog[#ns.db.stockLog]:find("20 Tiger Meat trimmed: you hold 0, 20 left in batches"),
  "the stock history says so: " .. tostring(ns.db.stockLog[#ns.db.stockLog]))
local cookedLine
for _, l in ipairs(ns.db.stockLog) do if l:find("Tiger Meat cooked") then cookedLine = l end end
check(cookedLine and cookedLine:find("20 Tiger Meat cooked %(paid 6s 0c each%), 20 left in batches"),
  "the 20 crafts are one history entry: " .. tostring(cookedLine))
E.now = E.now + 700
E.Fire("BAG_UPDATE_DELAYED")
E.Advance(7)
check(Stock.Total(12202) == 0 and F.Profit(stew, true).meat.unit == 100, "none held: back to the AH price")
E.CloseAH()
E.NoErrors("paid")

---------------------------------------------------------------------------
-- The ledger: flip transactions only

wipe(ns.db.days)
check(L.IsEmpty() and L.Text():find("no rations delivered today"), "starts empty: " .. L.Text())
E.Add(117, 3)
E.OpenVendor()
for b = 0, 4 do for sl = 1, 16 do local it = E.bags[b][sl]
  if it and it.itemID == 117 then C_Container.UseContainerItem(b, sl) end end end
check(L.IsEmpty(), "jerky sold by hand doesn't count")
E.CloseVendor()
E.BuyOnAH(12202, 20, 800)
E.BuyOnAH(2589, 5, 50)
E.BuyOnAH(12202, 10, 400, true)
C_AuctionHouse.StartCommoditiesPurchase(12202, 7)
E.Fire("COMMODITY_PRICE_UPDATED", 40, 280)
E.Fire("COMMODITY_PURCHASE_SUCCEEDED")   -- never confirmed
check(L.Today().meat == 800, "only the confirmed, successful tiger meat buy counts: " .. L.Today().meat)
check(L.IsEmpty() and L.Today().profit == 0, "and it isn't a loss: " .. L.Text())

---------------------------------------------------------------------------
-- Tooltips

local text = E.HoverItem(12231)   -- Recipe: Jungle Stew, known
check(not text:find("Burger Flipper"), "a learned recipe gets nothing")
E.known[15861] = false
R.ForgetKnown()
ns.db.ahPrices[12202] = { min = 40, minTime = E.now, time = E.now }   -- profitable: 230 - 40 - 15 = 175
text = E.HoverItem(12231)
check(text:find("Burger Flipper | if you learn it") and text:find("Profit per craft") and text:find("Vendor pays %(2 made %+ Master Chef 30%%%)"), text)
check(text:find("Recipe pays for itself in | 46 crafts"), "payback: 8000 / 175 = 46 crafts: " .. text)
check(text:find("Already in your list"), "ticked: " .. text)
ns.S.tooltip = false
check(E.HoverItem(12231) == "", "setting off: nothing")
ns.S.tooltip = true
E.known[15861] = true
R.ForgetKnown()
text = E.HoverItem(12202)   -- the meat
check(text:find("Burger Flipper: Jungle Stew") and text:find("break%-even"), "meat tooltip: " .. text)
check(E.HoverItem(2589) == "", "other items: nothing")
E.NoErrors("tooltips")

-- 1.6.4: sold out only if it truly is. Buying, the AH empties the results and refills them a
-- moment later with the new price: the Market didn't say "sold out just now" in between.
E.OpenAH()
E.Advance(10)                        -- (the opening lookups done)
E.listings[12184] = { { unitPrice = 700, quantity = 30 } }
C_AuctionHouse.SendSearchQuery({ itemID = 12184 })
check(ns.db.ahPrices[12184].min == 700, "700 listed")
E.listings[12184] = {}               -- bought: the results are emptied...
C_AuctionHouse.SendSearchQuery({ itemID = 12184 })
E.Advance(0.5)
check(not ns.db.ahPrices[12184].none and not select(2, P.AH(12184)):find("sold out"), "...not sold out")
E.listings[12184] = { { unitPrice = 750, quantity = 20 } }   -- ...and filled again
C_AuctionHouse.SendSearchQuery({ itemID = 12184 })
E.Advance(3)
check(ns.db.ahPrices[12184].min == 750 and not ns.db.ahPrices[12184].none, "the new price, never sold out")
-- truly none left: sold out, once the AH says the results are all in
E.listings[12184] = {}
E.ahFull = false
C_AuctionHouse.SendSearchQuery({ itemID = 12184 })
E.Advance(2.5)
check(not ns.db.ahPrices[12184].none, "results still coming in: not yet")
E.ahFull = nil
E.Advance(2.5)
check(ns.db.ahPrices[12184].none and ns.db.ahPrices[12184].min == 750 and select(2, P.AH(12184)):find("^sold out"),
  "all in and empty: sold out, the last price kept")
-- an empty read, then the AH closes before the check: nothing is called sold out
E.listings[12184] = { { unitPrice = 800, quantity = 5 } }
C_AuctionHouse.SendSearchQuery({ itemID = 12184 })
E.listings[12184] = {}
C_AuctionHouse.SendSearchQuery({ itemID = 12184 })
E.CloseAH()
E.Advance(3)
check(ns.db.ahPrices[12184].min == 800 and not ns.db.ahPrices[12184].none, "AH closed: no sold out from unreadable results")
E.NoErrors("sold out only if it is")

io.write("logic tests passed\n")
