-- The window: opening by itself, the Market rows and their click, the batch order sheet on
-- both buy screens, Kitchen tickets, the Recipes tab, themes, launchers and slash commands.
-- Run from the AddOns folder:  node BurgerFlipper/tools/test/run.js BurgerFlipper/tools/test/ui.lua
local E = {}
LoadAddonFile("BurgerFlipper/tools/test/env.lua", "env", E)
local check = E.Check
local strip = E.Strip

E.known[15861], E.known[15855], E.known[3376], E.known[6500] = true, true, true, true
local ns = E.Load({ rulesets = { RPPvP = { chars = { ["Brakka-Emberfall"] = { bonus = 30 } } } } })   -- Master Chef 30%
local R, F, P, V, L, UI = ns.R, ns.F, ns.P, ns.V, ns.L, ns.UI
local stew, raptor, omelet = R.Get(15861), R.Get(15855), R.Get(3376)

---------------------------------------------------------------------------
-- Opening at the AH, docked

E.listings[12202] = { { unitPrice = 40, quantity = 50 }, { unitPrice = 60, quantity = 500 } }
E.listings[12184] = { { unitPrice = 500, quantity = 400 } }   -- a loss: 97.5 - 500 - 40
E.listings[3685] = {}
E.Add(12202, 30)
E.OpenAH()
local win = _G.BurgerFlipperFrame
check(win and win.shown and UI.current == "market", "the window opens with the AH, on Market")
local p = win.points[1]
check(p and p[1] == "TOPLEFT" and p[2] == AuctionHouseFrame and p[3] == "TOPRIGHT", "docked to the right of the AH")
local special = false
for _, n in ipairs(UISpecialFrames) do if n == "BurgerFlipperFrame" then special = true end end
check(special, "Escape closes it (UISpecialFrames)")
check(_G.BurgerFlipperAHButton and _G.BurgerFlipperAHButton.shown, "burger button on the AH")
E.Advance(7)   -- (an empty result is read again 2s later before it counts as sold out)
E.NoErrors("opening")

-- the title and the station strip, in the Undercity theme
check(win.title.text == "Burger Flipper" and win.subtitle.text:find("Deathguard"), "themed header: " .. tostring(win.subtitle.text))
check(win.stations.market.name.text == "Trade Quarter" and win.stations.counter.name.text == "Quartermaster", "Undercity stations")
check(win.stations.pantry.hint.text == "buy spices", "the Provisioner's hint: " .. tostring(win.stations.pantry.hint.text))
check(win.stations.market.borderKey == "stationLit", "at the AH the Trade Quarter is lit")
check(win.stations.market.tick.shown, "meat in the bags: Trade Quarter ticked")
check(win.nextHint.text == "Next: Buy spices", "next: buy spices, short enough to fit: " .. tostring(win.nextHint.text))
win.stations.counter.scripts.OnEnter(win.stations.counter)
check(GameTooltip.text == "Quartermaster" and E.TipText():find("collect your wages") and not E.TipText():find("Next"),
  "a station's tooltip says what it's for: " .. E.TipText())

---------------------------------------------------------------------------
-- Market rows

local market = UI.tabs.market.obj
local rows = market.list.rows
local function rowFor(r) for _, row in ipairs(rows) do if row.shown and row.item and row.item.recipe == r then return row end end end
check(rows[1].item.recipe == stew and rows[2].item.recipe == omelet and rows[3].item.recipe == raptor,
  "profitable first, no price next, losers last")
local sr = rowFor(stew)
check(strip(sr.cells.meat.text) == "40c" and strip(sr.cells.mats.text) == "15c~" and strip(sr.cells.pays.text) == "230c", "stew numbers: "
  .. strip(sr.cells.meat.text) .. " / " .. strip(sr.cells.mats.text) .. " / " .. strip(sr.cells.pays.text))
check(strip(sr.cells.profit.text) == "+175c" and strip(sr.cells.even.text) == "215c", "stew profit and break-even")
check(strip(sr.sub.text):find("You have 30: %+5250c"), "you have 30: " .. strip(sr.sub.text))
check(sr.rating.shown, "a rating on the row")
local rr = rowFor(raptor)
check(rr.icon.desaturated and rr.name.colorKey == "faint", "the loser is greyed out")
check(strip(rr.cells.profit.text) == "-443c", "but still shows its numbers (97.5 - 500 - 40): " .. strip(rr.cells.profit.text))
local orow = rowFor(omelet)
check(strip(orow.cells.profit.text) == "?" and strip(orow.sub.text):find("sold out"), "omelet: no price, says why: " .. strip(orow.sub.text))
for _, h in ipairs(market.headings) do
  check(h.text:GetStringWidth() <= h.width, "heading '" .. strip(h.text.text) .. "' fits its column")
end

-- hover: the breakdown
sr.scripts.OnEnter(sr)
local tip = E.TipText()
check(tip:find("1 Tiger Meat  AH price, just now |") and tip:find("Vendor pays 100c x 2.3") and tip:find("Master Chef 30%%"), tip)
check(tip:find("For the 30 you can cook | %+5250c") and tip:find("Break even at 215c per Tiger Meat"), tip)
check(not tip:find("at that price") and not tip:find("Master Chef is an average") and not tip:find("avg"), "kept short: " .. tip)

-- sort by gold per minute (header click)
market.headings[#market.headings - 1].scripts.OnClick(market.headings[#market.headings - 1])
check(ns.S.sort == "gpm", "profit heading switches to per-minute sorting")
ns.S.sort = "profit"

-- click: search the meat. Auctionator (Blizzard's Buy tab not on show) ...
local searched
Auctionator = { API = { v1 = { MultiSearchExact = function(_, terms) searched = terms[1] end,
  GetAuctionPriceByItemID = function() end } } }
AuctionHouseFrame.SearchBar.shown = false
sr.scripts.OnClick(sr)
check(searched == "Tiger Meat", "searched in Auctionator's Shopping tab")
-- ... or Blizzard's: a commodity opens its buy screen
AuctionHouseFrame.SearchBar.shown = true
sr.scripts.OnClick(sr)
check(E.selectedBrowse == 12202, "Blizzard: opened Tiger Meat's buy screen")
ns.S.searchWith = "auctionator"
searched = nil
sr.scripts.OnClick(sr)
check(searched == "Tiger Meat", "the setting forces Auctionator")
ns.S.searchWith = "auto"
Auctionator = nil
-- a non-commodity goes through the search box
E.itemListings[12184] = { { buyoutAmount = 600, quantity = 1 } }
rr.scripts.OnClick(rr)
check(AuctionHouseFrame.SearchBar.SearchBox.text == "Raptor Flesh" and E.blizzardSearches == 1, "Blizzard search box for a non-commodity")
E.itemListings[12184] = nil
E.Advance(1)
E.NoErrors("clicks")

---------------------------------------------------------------------------
-- The order sheet: Blizzard's buy screen

local sheet = market.sheet
E.Advance(0.5)
check(not sheet.shown and market.hint.shown, "no buy screen: a hint where the sheet goes")
local cbf = AuctionHouseFrame.CommoditiesBuyFrame
cbf.shown = true
cbf.BuyDisplay = E.Obj("Frame", nil, cbf)
cbf.BuyDisplay.itemID = 12202
cbf.BuyDisplay.QuantityInput = { GetQuantity = function() return 120 end }
C_AuctionHouse.SendSearchQuery({ itemID = 12202 })   -- listings 50 @ 40, 500 @ 60
E.Advance(0.5)
check(sheet.shown, "the order sheet shows while Tiger Meat's buy screen is open")
check(strip(sheet.title.text) == "Buying 120 Tiger Meat: 120 Jungle Stew", sheet.title.text)
check(strip(sheet.sub.text):find("276 food"), sheet.sub.text)
check(strip(sheet.blocks.meat.value.text) == "6200c", "total from the listings: 50 x 40 + 70 x 60: " .. strip(sheet.blocks.meat.value.text))
check(strip(sheet.blocks.mats.value.text) == "1800c~" and strip(sheet.blocks.pays.value.text) == "27600c", "mats and pays")
E.Advance(1)
check(strip(sheet.blocks.profit.value.text) == "+19600c", "profit rolled to 27600 - 1800 - 6200: " .. strip(sheet.blocks.profit.value.text))
check(sheet.blocks.profit.value.colorKey == "inkGood", "in green ink")
-- Auctionator's buy screen (its own total)
cbf.shown = false
AuctionatorBuyCommodityFrame = E.Obj("Frame", "AuctionatorBuyCommodityFrame")
local abf = AuctionatorBuyCommodityFrame
abf.expectedItemID, abf.selectedQuantity, abf.results = 12184, 116, {}
abf.GetPrices = function() return 359, 41644 end
E.Advance(0.5)
check(strip(sheet.title.text) == "Buying 116 Raptor Flesh: 116 Roast Raptor", sheet.title.text)
check(strip(sheet.blocks.meat.value.text) == "41644c", "Auctionator's total")
E.Advance(1)
check(sheet.blocks.profit.value.colorKey == "inkBad", "a losing batch in red ink")
abf.expectedItemID = 2589
E.Advance(0.5)
check(not sheet.shown and market.hint.shown, "not a meat you flip: no sheet")
abf.shown = false
ns.S.batch = false
E.Advance(0.5)
check(not market.hint.shown, "batch estimate off: nothing")
ns.S.batch = true
E.NoErrors("order sheet")

-- the footer: check prices
local foot = win.foot
check(foot.buttons[1].shown and strip(foot.buttons[1].label.text) == "Check AH prices", "Check AH prices button")
local sent = #E.sent
foot.buttons[1].scripts.OnClick(foot.buttons[1])
E.Advance(2)
check(#E.sent > sent, "it looks the meat up")
check(strip(foot.chef.text.text) == "Master Chef 30%", foot.chef.text.text)
check(strip(foot.session.text.text):find("Wages today"), "the day's line")

-- meat bought on the AH: counted, and a toast
E.BuyOnAH(12202, 20, 800)
check(L.Today().meat == 800 and L.Today().profit == 0, "meat counted as stock, not a loss")
check(#E.FindText("20 Tiger Meat hauled in from the Trade Quarter") > 0, "a toast for the meat")
E.Advance(3)

-- closing the AH closes the window it opened
E.CloseAH()
check(not win.shown, "closes with the AH")

---------------------------------------------------------------------------
-- Kitchen at a vendor

E.vendor = { { id = 159, price = 5 }, { id = 4536, price = 5 }, { id = 2692, price = 40 } }
E.Add(12212, 50)
E.OpenVendor()
check(win.shown and UI.current == "kitchen", "opens on Kitchen at a vendor with work to do")
check(win.points[1][2] == MerchantFrame, "docked beside the vendor")
check(win.stations.pantry.borderKey == "stationLit", "the Provisioner is lit")
local kitchen = UI.tabs.kitchen.obj
local t = kitchen.cards[1]
check(t.shown and t.e.recipe == stew, "a ticket for Jungle Stew")
check(strip(t.buy.text.text) == "30 Refreshing Spring Water, 60 Shiny Red Apple" and strip(t.buy.value.text) == "450c", "buy line: " .. strip(t.buy.text.text))
check(strip(t.sell.text.text) == "50 in your bags" and strip(t.sell.value.text) == "5000c", "sell line")
check(t.buy.tag.text == "BUY" and t.sell.tag.text == "SELL", "tags")
check(t.buy.text.width <= 268 - 50 - (t.buy.value:GetStringWidth() + 8) and t.buy.text.width >= 40,
  "the buy text stops before its value: width " .. tostring(t.buy.text.width))
check(t.buy.button.active and t.sell.button.active, "buttons ready")
check(foot.buttons[1].shown and foot.buttons[1].active, "Do all ready")
-- cook time: the ticket's order in seconds, and every ticket's added up
do
  local e = t.e
  local secs = math.floor(e.cookable * e.d.secs + 0.5)
  check(e.cookable > 0 and UI.CookSeconds(e) == secs, "the order's cook time: " .. tostring(UI.CookSeconds(e)))
  local want = string.format("%.1fs x %d = %ds", e.d.secs, e.cookable, secs)
  check(strip(t.sub.text):find(want, 1, true), "the ticket says " .. want .. ": " .. strip(t.sub.text))
  local n, total = 0, 0
  for _, p in ipairs(kitchen.plan) do
    local s = UI.CookSeconds(p)
    if s > 0 then n, total = n + 1, total + s end
  end
  check(total == UI.TotalCookSeconds(kitchen.plan), "the total adds every ticket")
  local mins = math.ceil(total / 60) .. " min"
  check(foot.note:IsVisible() and strip(foot.note.text.text) == "Cook time: " .. mins, "the total beside Cook all: " .. strip(foot.note.text.text))
  check(foot.note.points[1][2] == foot.buttons[2] and foot.status.points[#foot.status.points][2] == foot.note,
    "the note sits against Cook all; the status line stops before it")
  check(kitchen.total == nil, "no total between the tickets and the stove")
  check(UI.CookSeconds({ recipe = stew, d = e.d, cookable = 0 }) == 0, "nothing to cook: no time")
end
-- Sell: the celebration
t.sell.button.scripts.OnClick(t.sell.button)
E.Advance(1)
check(E.Count(12212) == 0, "sold")
check(#E.FindText("50 Jungle Stew for the Deathguard!  %(paid 5000c%)") > 0, "toast: the profit, 50 Jungle Stew for the Deathguard! (paid 5000c)")
check(t.stamp and t.stamp.shown and t.stamp.text.text == "DELIVERED", "stamped DELIVERED")
check(win.stations.counter.tick.shown, "the Quartermaster ticked")
E.Advance(3)
-- Buy
t = kitchen.cards[1]
t.buy.button.scripts.OnClick(t.buy.button)
E.Advance(1)
check(#E.FindText("Haggling for Jungle Stew") > 0, "status while buying")
E.Advance(5)
check(E.Count(159) == 30 and E.Count(4536) == 60, "bought the mats")
check(#E.FindText("STOCKED", true) > 0, "stamped STOCKED")
-- auto boxes on the ticket
t = kitchen.cards[1]
t.autoSell.checked = true
t.autoSell.scripts.OnClick(t.autoSell)
check(V.Auto(stew.key).sell == true, "ticking Auto-sell")
t.autoSell.scripts.OnEnter(t.autoSell)
check(E.TipText():find("Resets when you log out or /reload"), "its tooltip says it's session only")
-- a ticket with nothing left after its sale: stamped, then it slides away
E.Add(3665, 10)   -- omelets, and no eggs to cook more
E.Fire("BAG_UPDATE_DELAYED")
E.Advance(0.6)
local function omeletTicket()
  for _, c in ipairs(kitchen.cards) do if c.shown and c.e and c.e.recipe == omelet then return c end end
end
local ot = omeletTicket()
check(ot and ot.sell.button.active, "an omelet ticket to sell")
ot.sell.button.scripts.OnClick(ot.sell.button)
E.Advance(0.6)
ot = omeletTicket()
check(ot and ot.e.delivered and strip(ot.sub.text) == "10 delivered for 500c. Requisition filled.", "delivered: " .. tostring(ot and ot.sub.text))
check(ot.stamp.shown and ot.slide and ot.slide.playing, "stamped and sliding away")
check(strip(win.score.label.text):find("requisitions filled"), "the orders count beside the score: " .. win.score.label.text)
E.Advance(2)
check(omeletTicket() == nil, "gone once it slid away")
-- a mat two tickets share: a short note, and one Buy stamps both tickets it stocked
E.Add(12184, 30); E.Add(3685, 20)   -- raptor flesh and eggs: both recipes need Hot Spices
E.Fire("BAG_UPDATE_DELAYED")
E.Advance(0.6)
local function ticketFor(r)
  for _, c in ipairs(kitchen.cards) do if c.shown and c.e and c.e.recipe == r then return c end end
end
local rt = ticketFor(raptor)
check(rt and ticketFor(omelet), "raptor and omelet tickets")
check(strip(rt.note.text) == "One Buy covers Hot Spices for all recipes", "the shared note: " .. strip(rt.note.text))
local function Hex(key) return ns.U.Paint("x", ns.Color(key)):match("|c%x+") end
check(rt.worth.text:find(Hex("inkBad"), 1, true) and not rt.worth.text:find(Hex("bad"), 1, true),
  "the order's loss in ink red on the paper, not the bright red: " .. rt.worth.text)
check(ns.Signed(500, true, true):find(Hex("inkGood"), 1, true), "and a profit in ink green")
for _, c in ipairs(kitchen.cards) do if c.stamp then c.stamp.text.text = "" end end
rt.buy.button.scripts.OnClick(rt.buy.button)
E.Advance(1.5)
check(E.Count(2692) == 50, "Hot Spices for both: " .. E.Count(2692))
check(ticketFor(raptor).stamp.text.text == "STOCKED", "the raptor ticket stamped")
local ot2 = ticketFor(omelet)
check(ot2 and ot2.stamp and ot2.stamp.text.text == "STOCKED", "the omelet ticket stamped too")
E.Advance(3)
E.NoErrors("shared buy")
E.CloseVendor()
check(win.shown and UI.openedBy == "user", "1.2.6: stays open after the supplies vendor (you cook next)")
UI.Close(true)
-- any other vendor: the window it opened goes with it
local supplier = E.vendor
E.vendor = { { id = 117, price = 25 } }
E.Add(12212, 5)
E.OpenVendor()
check(win.shown and UI.openedBy == "vendor", "opened at a vendor with food to sell")
E.CloseVendor()
check(not win.shown, "and closes with it: it sells none of your mats")
E.Take(12212, 5)
E.vendor = supplier
E.NoErrors("kitchen")

-- the window already open (by you, on another tab): a cooking supplies vendor switches it to Kitchen
UI.Open("market", "user")
check(UI.current == "market", "on Market")
E.OpenVendor()
check(win.shown and UI.current == "kitchen", "switched to Kitchen at the supplies vendor")
local logged = false
for _, l in ipairs(BurgerFlipperDB.log) do if l:find("kitchen: switched from market for the vendor") then logged = true end end
check(logged, "logged why")
E.CloseVendor()
check(win.shown, "opened by you: it stays open after the vendor")
-- a vendor that sells none of your supplies, with nothing to buy or sell: the tab stays
UI.ShowTab("market")
local savedVendor = E.vendor
E.vendor = { { id = 117, price = 25 } }
E.OpenVendor()
check(UI.current == "market", "not a supplies vendor and nothing to do: the tab stays")
E.CloseVendor()
E.vendor = savedVendor
-- Settings off: no switching
ns.S.autoVendor = false
E.OpenVendor()
check(UI.current == "market", "'open at a vendor' off: the tab stays")
E.CloseVendor()
ns.S.autoVendor = true
UI.Close()
E.NoErrors("vendor tab")

-- away from a vendor
UI.Open("kitchen", "user")
E.Advance(0.5)
t = kitchen.cards[1]
check(strip(t.buy.text.text):find("Can cook 30") and strip(t.buy.button.label.text) == "Cook", "away: can cook, a Cook button (not Buy): " .. strip(t.buy.text.text))
check(not foot.buttons[1].active, "Do all needs a vendor")
-- every card has its tags, including one reused after a delivered ticket (they lost them in 1.0.2)
kitchen.plan = { { recipe = stew, d = F.Profit(stew), have = 0, cookable = 0, delivered = { count = 1, value = 100, slid = true } } }
kitchen:Layout()
check(kitchen.cards[1].buy.tag.text == "", "a delivered ticket has no lines")
kitchen:Refresh()
for _, c in ipairs(kitchen.cards) do
  if c.shown then check(c.buy.tag.text == "COOK" and c.sell.tag.text == "SELL", "tags on every card: " .. c.e.recipe.name) end
end
-- the order: steady while cooking. Stew: 175 a craft, 30 to cook, nothing cooked yet
check(strip(t.worth.text) == "order +5250c", "order = 30 crafts x 175: " .. strip(t.worth.text))
local function cook(extra)   -- one craft: 1 meat (+ mats) in, 2 stew out (3 with a Master Chef extra)
  E.Take(12202, 1); E.Take(159, 1); E.Take(4536, 2); E.Add(12212, extra and 3 or 2)
  E.Fire("BAG_UPDATE_DELAYED"); E.Advance(0.5)
  local o = UI.OrderProfit(kitchen.cards[1].e)
  return o
end
local orders = {}
for i = 1, 10 do orders[i] = cook(i % 3 == 0) end   -- 3 extras in 10: about Master Chef's 30%
check(math.abs(orders[10] - 5250) < 175, "after 10 crafts the order is about the same: " .. orders[10])
check(orders[3] > orders[2], "a Master Chef extra adds to it")
check(strip(kitchen.cards[1].sell.text.text) == "23 in your bags", "the cooked food shows on the sell line")
kitchen.cards[1].scripts.OnEnter(kitchen.cards[1])
check(E.TipText():find("This order %(20 to cook %+ 23 cooked%) | %+"), E.TipText())
check(not E.TipText():find("holds steady"), "no explanation paragraph: " .. E.TipText())

-- Cook: the first click opens the cooking window, the next one cooks what the bags allow
t = kitchen.cards[1]
local cookBtn = t.buy.button
check(cookBtn.shown and strip(cookBtn.label.text) == "Cook" and cookBtn.active, "a Cook button on the ticket: " .. tostring(cookBtn.label.text))
cookBtn.scripts.OnEnter(cookBtn)
check(GameTooltip.text == "Cook 20 Jungle Stew" and E.TipText():find("this click opens it"), tostring(GameTooltip.text) .. " / " .. E.TipText())
cookBtn.scripts.OnClick(cookBtn)
check(E.opened[1] == 185 and #E.crafts == 0, "opened Cooking (skill line 185), crafted nothing yet")
E.Advance(0.2)
check(strip(foot.status.text):find("click Cook again"), "status: " .. strip(foot.status.text))
-- the cooking window comes up
E.allRecipeIDs = { 15861, 15855, 3376 }
E.recipeInfo[15861], E.recipeInfo[15855], E.recipeInfo[3376] = { learned = true }, { learned = true }, { learned = true }
E.Fire("TRADE_SKILL_SHOW")
E.Advance(1)
check(R.cookingOpen, "the cooking window is open")
t = kitchen.cards[1]
cookBtn = t.buy.button
check(strip(cookBtn.label.text) == "Cook 20", "the button now cooks 20: " .. strip(cookBtn.label.text))
E.requirements[15861] = { { name = "Cooking Fire", met = false } }
cookBtn.scripts.OnClick(cookBtn)
check(E.crafts[1] and E.crafts[1].id == 15861 and E.crafts[1].n == 20, "CraftRecipe(15861, 20)")
check(ns.Stove.Run() and ns.Stove.Run().total == 20, "the stove follows it")
E.Advance(0.2)
check(strip(foot.status.text):find("needs Cooking Fire"), "the missing fire is said: " .. strip(foot.status.text))
check(strip(kitchen.cards[1].buy.button.label.text) == "Cooking" and not kitchen.cards[1].buy.button.active, "no second run while cooking")
E.requirements[15861] = nil
E.Advance(10)   -- no casts: the run stops idle
E.Fire("TRADE_SKILL_CLOSE")
E.Advance(0.5)
check(not R.cookingOpen, "the cooking window closed")
E.NoErrors("cook button")

-- Cook all (1.2.6): one click a dish, the next ticket each time (the game starts a craft only
-- from a click, so it can't chain them by itself)
E.T = E.T + 400   -- past the stove's 5 minutes to resume the stew run stopped above
local savedBags = {}
for b = 0, 4 do savedBags[b] = E.bags[b] end
E.Empty()
E.Add(12202, 2); E.Add(159, 2); E.Add(4536, 4)   -- 2 stew
E.Add(3685, 3); E.Add(2692, 3)                   -- 3 omelets
E.Fire("TRADE_SKILL_SHOW")
E.Advance(1)
local cookAll = foot.buttons[2]
check(cookAll.shown and cookAll.active and strip(cookAll.label.text) == "Cook all (2)", "Cook all (2): " .. strip(cookAll.label.text))
-- shift-click: each dish's cook time, +10s and rounded up to 10s, in a box to copy; no cooking
check(UI.PadSeconds(876) == 890 and UI.PadSeconds(59) == 70 and UI.PadSeconds(618) == 630 and UI.PadSeconds(303) == 320
  and UI.PadSeconds(870) == 880, "+10, rounded up to 10")
check(UI.CookMinutes(5752) == "96 min" and UI.CookMinutes(60) == "1 min" and UI.CookMinutes(61) == "2 min", "minutes, rounded up")
local wantTimes = {}
for _, c in ipairs(ns.Stove.CookList()) do
  wantTimes[#wantTimes + 1] = tostring(UI.PadSeconds(math.floor(c.n * ns.F.SecondsPerCraft(c.recipe) + 0.5)))
end
wantTimes = table.concat(wantTimes, ", ")
E.crafts = {}
E.shift = true
cookAll.scripts.OnClick(cookAll)
E.shift = false
check(#E.crafts == 0, "shift-click doesn't cook")
local box
for _, f in ipairs(E.frames) do if f.kind == "EditBox" and f.text == wantTimes then box = f end end
check(box and box.parent:IsVisible() and wantTimes:find("^%d+, %d+$"), "the copy box holds " .. wantTimes)
cookAll.scripts.OnEnter(cookAll)
check(E.TipText():find("All | %d+ min") and E.TipText():find("Shift%-click: copy"), "the tooltip: total in minutes, the hint:\n" .. E.TipText())
E.ctrl = true
box.scripts.OnKeyDown(box, "C")
E.ctrl = false
E.Advance(0.3)
check(not box.parent:IsVisible(), "Ctrl+C closes the box")
check(strip(foot.status.text) == "Cook times copied: " .. wantTimes, "the status: " .. strip(foot.status.text))
check(E.Logged("cook times copied: " .. (wantTimes:gsub("%p", "%%%0"))), "logged")
E.crafts = {}
cookAll.scripts.OnClick(cookAll)
local first = E.crafts[1]
check(first and #E.crafts == 1, "one click, one dish")
E.Advance(0.3)
check(strip(foot.status.text):find("Next: "), "it says what's next: " .. strip(foot.status.text))
-- that dish cooks (under 5: the stove doesn't follow it)
if first.id == 15861 then E.Take(12202, 2); E.Take(159, 2); E.Take(4536, 4); E.Add(12212, 4)
else E.Take(3685, 3); E.Take(2692, 3); E.Add(3665, 3) end
E.Fire("BAG_UPDATE_DELAYED")
E.Advance(1)
check(strip(cookAll.label.text) == "Cook next (2/2)" and cookAll.active, "Cook next (2/2): " .. strip(cookAll.label.text))
cookAll.scripts.OnClick(cookAll)
check(#E.crafts == 2 and E.crafts[2].id ~= first.id, "the other ticket")
E.Empty()
E.Fire("BAG_UPDATE_DELAYED")
E.Advance(1)
check(strip(cookAll.label.text) == "Cook all" and not cookAll.active, "nothing left: greyed")
SlashCmdList.BURGERFLIPPER("cook")
check(E.Printed("nothing left to cook"), "/bf cook says so")
E.Fire("TRADE_SKILL_CLOSE")
for b = 0, 4 do E.bags[b] = savedBags[b] end
E.Advance(0.5)
E.NoErrors("cook all")

---------------------------------------------------------------------------
-- Recipes tab

UI.ShowTab("recipes")
E.Advance(0.3)
local rt = UI.tabs.recipes.obj
local function recipeRow(r) for _, row in ipairs(rt.list.rows) do if row.shown and row.item.recipe == r then return row end end end
local clams = R.Get(6500)
check(recipeRow(clams), "a known recipe that isn't ticked is listed")
local row = recipeRow(clams)
check(not row.check.checked, "not ticked")
row.check.checked = true
row.check.scripts.OnClick(row.check)
check(R.IsSelected(clams) and ns.char.selected[6500], "ticked and saved per character")
E.Advance(0.2)
check(strip(rt.count.text) == "4 of 4 ticked", rt.count.text)
row = recipeRow(stew)
row.makes.scripts.OnClick(row.makes, "LeftButton")
check(ns.db.yieldOverride[15861] == 2, "first click keeps the yield as yours")
row = recipeRow(stew)
row.makes.scripts.OnClick(row.makes, "LeftButton")
check(ns.db.yieldOverride[15861] == 3, "next click: 3")
row = recipeRow(stew)
row.makes.scripts.OnClick(row.makes, "RightButton")
check(ns.db.yieldOverride[15861] == nil, "right-click: automatic again")
rt.none.scripts.OnClick(rt.none)
check(#R.Selected() == 0, "untick all")
rt.all.scripts.OnClick(rt.all)
check(#R.Selected() == 4, "tick all")
ns.S.allRecipes = true
rt:Refresh()
check(#rt.list.data > 100, "all recipes listed")
local lizard = R.Get(6418)
ns.S.allRecipes = false
E.NoErrors("recipes")

-- the cooking window button
E.schematics[9999] = { outputItemID = 5555, quantityMin = 1, name = "Hustle Pie", reagentSlotSchematics = {
  { reagentType = 1, quantityRequired = 2, reagents = { { itemID = 6666 } } },
  { reagentType = 1, quantityRequired = 1, reagents = { { itemID = 159 } } } } }
E.names[5555], E.names[6666], E.sell[5555] = "Hustle Pie", "Mystery Meat", 300
ProfessionsFrame = E.Obj("Frame", "ProfessionsFrame")
ProfessionsFrame.CraftingPage = E.Obj("Frame", nil, ProfessionsFrame)
local form = E.Obj("Frame", nil, ProfessionsFrame.CraftingPage)
form.GetRecipeInfo = function() return { recipeID = 9999 } end
form.TrackRecipeCheckbox = E.Obj("CheckButton", nil, form)
ProfessionsFrame.CraftingPage.SchematicForm = form
E.Fire("TRADE_SKILL_SHOW")
E.Advance(0.6)
local pb
for _, f in ipairs(E.frames) do
  if f.label and strip(f.label.text or "") == "+ Burger Flipper" then pb = f end
end
check(pb and pb.points[1][1] == "RIGHT" and pb.points[1][2] == form.TrackRecipeCheckbox, "left of Track Recipe")
pb.scripts.OnClick(pb)
local pie = R.ByProduct(5555)
check(pie and pie.custom and R.IsSelected(pie) and ns.db.custom[9999], "Hustle Pie added (same shape as built-ins) and ticked")
check(E.Last():find("added Hustle Pie. You bring 2 Mystery Meat"), E.Last())
E.Advance(0.6)
check(strip(pb.label.text) == "Flipping (on)", "button shows on: " .. strip(pb.label.text))
pb.scripts.OnClick(pb)
check(not R.IsSelected(pie), "a second click unticks it")
E.NoErrors("profession button")

---------------------------------------------------------------------------
-- Themes: a new city drops in

ns.Themes.Register("testcity", {
  name = "Test City",
  colors = { title = { 1, 0, 0 } },
  text = { subtitle = "Valley of Testing" },
  stations = { market = { name = "Valley of Strength", hint = "the AH" } },
})
SlashCmdList.BURGERFLIPPER("theme testcity")
check(ns.Theme.id == "testcity" and ns.S.theme == "testcity", "switched")
check(win.title.color[1] == 1 and win.title.color[2] == 0, "re-coloured live")
check(win.subtitle.text == "Valley of Testing", "its words")
check(win.stations.market.name.text == "Valley of Strength" and win.stations.pantry.name.text == "Pantry", "its stations, the rest from the base theme")
check(ns.Text("scoreLabel") == "Profit today", "base words where the city has none")
SlashCmdList.BURGERFLIPPER("theme undercity")
check(win.stations.market.name.text == "Trade Quarter" and ns.Text("scoreLabel") == "Wages today", "and back")
E.NoErrors("themes")

-- 1.4.0: the kitchen of the city you're in
SlashCmdList.BURGERFLIPPER("theme auto")
check(ns.S.theme == "auto" and ns.Theme.id == "undercity" and E.Printed("kitchen: where you are %(Undercity%)"), "auto, in Undercity")
E.GoTo("Thunder Bluff", 1456)
check(ns.Theme.id == "thunderbluff", "walked into Thunder Bluff")
check(win.stations.market.name.text == "Traders" and win.stations.stove.name.text == "Cookfire", "its stations")
check(win.subtitle.text:find("braves of the bluffs") and ns.Text("scoreLabel") == "Your share today", "its words")
check(win.tabButtons.shift.label.text == "Tally Hide", "its tab names: " .. tostring(win.tabButtons.shift.label.text))
check(win.head.band.texture:find("totem") and win.head.edge.texture:find("fringe") and win.head.edge.shown, "its painted band and fringe")
check(E.Logged("kitchen theme: thunderbluff %(where you are: Thunder Bluff, map 1456%)"), "logged, with why")
local logs = #BurgerFlipperDB.log
E.Fire("PLAYER_ENTERING_WORLD")
check(#BurgerFlipperDB.log == logs, "the same city again: nothing redone")
-- out in the world: the last city you were in
E.GoTo("Mulgore", 1412)
check(ns.Theme.id == "thunderbluff" and ns.char.lastCity == "thunderbluff", "Mulgore: still Thunder Bluff's kitchen")
-- the map number is enough (another language's zone names), and a sub-map counts as its city
E.GoTo("Fossoyeuse", 1458)
check(ns.Theme.id == "undercity", "Undercity by its map number")
E.GoTo("Les Pitons-du-Tonnerre", 88)
check(ns.Theme.id == "thunderbluff", "Thunder Bluff by its modern map number")
E.maps[9001] = 90
E.GoTo("The Apothecarium", 9001)
check(ns.Theme.id == "undercity", "a sub-map of Undercity")
-- 1.4.1: Stormwind (its zone is "Stormwind City")
E.GoTo("Stormwind City", 1453)
check(ns.Theme.id == "stormwind" and win.stations.market.name.text == "Trade District" and win.stations.stove.name.text == "Hearth",
  "Stormwind: " .. tostring(ns.Theme.id))
check(win.subtitle.text:find("Pig and Whistle") and ns.Text("scoreLabel") == "Takings today"
  and win.tabButtons.shift.label.text == "Accounts", "its words")
check(win.head.band.texture:find("heraldry") and win.head.edge.texture:find("pennant"), "its tabard band and pennants")
E.GoTo("Somewhere", 84)
check(ns.Theme.id == "stormwind", "by its modern map number")
-- 1.5.0: Orgrimmar, Ironforge, Darnassus: by the classic map number, the modern one, and the zone's name
for _, c in ipairs({
  { "Orgrimmar", 1454, 85, "orgrimmar", "Valley of Strength", "Fire Pit", "War Chest", "warplate", "spikes", "axe" },
  { "Ironforge", 1455, 87, "ironforge", "The Commons", "Forge", "Tally Stone", "runestone", "chain", "anvil" },
  { "Darnassus", 1457, 89, "darnassus", "Market", "Ember Grove", "Leaf Tally", "leafband", "vines", "moon" },
}) do
  local zone, classic, modern, id = c[1], c[2], c[3], c[4]
  E.GoTo("Elsewhere", 1)
  E.GoTo(zone, nil)
  check(ns.Theme.id == id, zone .. " by its name: " .. tostring(ns.Theme.id))
  E.GoTo("Elsewhere", 1)
  E.GoTo("?", classic)
  check(ns.Theme.id == id, zone .. " by its classic map number")
  E.GoTo("Elsewhere", 1)
  E.GoTo("?", modern)
  check(ns.Theme.id == id, zone .. " by its modern map number")
  check(win.stations.market.name.text == c[5] and win.stations.stove.name.text == c[6], zone .. "'s stations")
  check(win.tabButtons.shift.label.text == c[7], zone .. "'s ledger tab: " .. tostring(win.tabButtons.shift.label.text))
  check(win.head.band.texture:find(c[8]) and win.head.edge.texture:find(c[9]) and ns.Tex("rating"):find(c[10]), zone .. "'s textures")
  check(win.subtitle.text:find("^" .. zone .. " %- "), zone .. "'s subtitle: " .. tostring(win.subtitle.text))
  UI.ShowTab("market"); E.Advance(0.3); UI.ShowTab("kitchen"); E.Advance(0.3); UI.ShowTab("shift"); E.Advance(0.3)
  E.NoErrors(zone .. "'s tabs")
end
-- every city keeps the base theme's %s / %d order (Lua can't reorder them), and its own words
local function Holes(s) local out = {}; for h in tostring(s):gmatch("%%[sd]") do out[#out + 1] = h end; return table.concat(out) end
local base = ns.Themes.base
for id, def in pairs(ns.Themes.list) do
  for key, v in pairs(def.text or {}) do
    for _, one in ipairs(type(v) == "table" and v or { v }) do
      local want = type(base.text[key]) == "table" and base.text[key][1] or base.text[key]
      check(want ~= nil, id .. ": text." .. key .. " isn't a base key")
      check(Holes(one) == Holes(want), id .. ": text." .. key .. " has " .. Holes(one) .. ", the base has " .. Holes(want))
    end
  end
  for kind, v in pairs(def.cooking or {}) do
    if type(v) == "string" then check(Holes(v) == "%s", id .. ": cooking." .. kind .. " needs one %s") end
  end
end
E.GoTo("Elsewhere", 1)
E.GoTo("Undercity", 1458)
-- picked in Settings: it stays wherever you go
local tb
UI.ShowTab("settings")
for _, b in ipairs(UI.tabs.settings.obj.cycles or {}) do if strip(b.label.text or ""):find("Where you are") then tb = b end end
check(tb, "Settings: Kitchen: Where you are")
tb.scripts.OnClick(tb)
check(ns.S.theme == "undercity" and strip(tb.label.text):find("^Undercity"), "the next choice: Undercity")
tb.scripts.OnClick(tb)
check(ns.S.theme == "thunderbluff" and ns.Theme.id == "thunderbluff", "then Thunder Bluff")
E.GoTo("Undercity", 1458)
check(ns.Theme.id == "thunderbluff", "picked: stays in Undercity too")
SlashCmdList.BURGERFLIPPER("theme auto")
check(ns.Theme.id == "undercity", "back to where you are")
E.NoErrors("themes by city")

-- 1.6.4: the footer's status line runs to what's shown on its right (it stopped at the second
-- button even when that was hidden, and the Pay Book's and Settings' lines were cut off)
local function StatusRight() local p = foot.status.points[#foot.status.points]; return p[1], p[2] end
UI.ShowTab("shift"); E.Advance(0.3)
local at, to = StatusRight()
check(at == "RIGHT" and to == foot.buttons[1] and not foot.buttons[2]:IsShown(), "the Pay Book: to its one button")
UI.ShowTab("settings"); E.Advance(0.3)
at, to = StatusRight()
check(at == "RIGHT" and to == foot and not foot.buttons[1]:IsShown(), "Settings: no buttons, to the footer's edge")
UI.ShowTab("kitchen"); E.Advance(0.3)
at, to = StatusRight()
check(to == foot.buttons[2] or to == foot.note, "the Kitchen: to its buttons (or the cook time beside them)")
-- the wages line: as wide as the Master Chef note leaves it, the short form if it still won't fit
local sp = foot.session.points[#foot.session.points]
check(sp[1] == "RIGHT" and sp[2] == foot.chef, "the wages line runs to the Master Chef note")
check(foot.chef.width == #strip(foot.chef.text.text) * 6 + 4, "the note is as wide as its text")
local realToday = ns.L.Today
ns.L.Today = function() return { sold = 546, profit = 21578, revenue = 165840, cost = 144262, orders = 6, meat = 0, mats = 0, r = {} } end
foot.session.width = 2000
UI.Refresh(true)
check(strip(foot.session.text.text):find("^Wages today: %+.*%(sold 546 for .*, cost .*%)$"), "room: all of it: " .. strip(foot.session.text.text))
foot.session.width = 200
UI.Refresh(true)
check(strip(foot.session.text.text):find("^Wages today: %+.*%(546 sold%)$"), "no room: the short form: " .. strip(foot.session.text.text))
ns.L.Today = realToday
foot.session.width = 420
UI.Refresh(true)
E.NoErrors("footer fit")

---------------------------------------------------------------------------
-- Every tab draws without errors, compact mode, slash commands

for _, id in ipairs(UI.tabOrder) do
  UI.ShowTab(id)
  E.Advance(0.3)
  E.NoErrors("tab " .. id)
end
check(#UI.tabOrder == 5, "five tabs")
win.mini.scripts.OnClick(win.mini)
check(UI.compact and win.width < 400 and not win.content.shown, "compact")
win.mini.scripts.OnClick(win.mini)
check(not UI.compact and win.width == 680, "full again")

SlashCmdList.BURGERFLIPPER("")
check(not win.shown, "/bf closes it")
SlashCmdList.BURGERFLIPPER("recipes")
check(win.shown and UI.current == "recipes", "/bf recipes")
SlashCmdList.BURGERFLIPPER("bonus 25")
check(F.Bonus() == 25 and ns.char.bonus == 25, "/bf bonus 25")
SlashCmdList.BURGERFLIPPER("bonus clear")
check(F.Bonus() == 0 and ns.char.bonus == nil, "/bf bonus clear: not set")
SlashCmdList.BURGERFLIPPER("bonus 30")
SlashCmdList.BURGERFLIPPER("depth 50")
check(ns.S.depth == nil and E.Printed("commands:"), "/bf depth is gone (prints the help)")
SlashCmdList.BURGERFLIPPER("vendor 12202")
check(P.IsVendorItem(12202) and E.Last():find("bought at vendors"), "/bf vendor marks it")
SlashCmdList.BURGERFLIPPER("vendor 12202")
check(not P.IsVendorItem(12202), "and back")
SlashCmdList.BURGERFLIPPER("remove roast")
check(not R.IsSelected(raptor), "/bf remove roast")
SlashCmdList.BURGERFLIPPER("reset")
check(E.Printed("nothing to reset"), "/bf reset explains there are no shifts")
SlashCmdList.BURGERFLIPPER("nonsense")
check(E.Printed("commands:"), "unknown words print the help")
E.NoErrors("slash")

-- celebrations off: no toast
ns.S.celebrate = "off"
local before = #E.FindText("for the Deathguard!", true)
ns.FX.Sold(stew, 1, 100)
check(#E.FindText("for the Deathguard!", true) == before, "no toast with celebrations off")
ns.S.celebrate = "full"

-- the AH opening without auto-open: the burger button does it
ns.S.autoAH = false
UI.Close()
E.OpenAH()
check(not win.shown, "doesn't open by itself when that's off")
_G.BurgerFlipperAHButton.scripts.OnClick(_G.BurgerFlipperAHButton)
check(win.shown and UI.current == "market", "the burger button opens it on Market")
_G.BurgerFlipperAHButton.scripts.OnClick(_G.BurgerFlipperAHButton)
check(not win.shown, "and closes it")
E.CloseAH()
E.NoErrors("the end")

-- a new character out in the world: the first city of their faction
E.GoTo("Elwynn Forest", 1429)
E.faction = "Alliance"
E.Relog("Brightwing")
check(ns.Theme.id == "stormwind", "Alliance, no city yet: Stormwind")
E.faction = nil
E.Relog("Wanderer")
check(ns.Theme.id == "base" and ns.Theme.name == "Kitchen" and win.subtitle.text == "Kitchen", "no faction, no city: the plain kitchen")
E.faction = "Horde"
E.Relog("Zugzug")
check(ns.Theme.id == "undercity", "Horde, no city yet: Undercity")
E.NoErrors("new characters")

io.write("ui tests passed\n")
