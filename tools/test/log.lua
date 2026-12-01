-- The diagnostic log: what gets written to BurgerFlipperDB.log, so problems can be read from
-- SavedVariables\BurgerFlipper.lua after a /reload.
-- Run from the AddOns folder:  node BurgerFlipper/tools/test/run.js BurgerFlipper/tools/test/log.lua
local E = {}
LoadAddonFile("BurgerFlipper/tools/test/env.lua", "env", E)
local check = E.Check

E.known[15861], E.known[15855], E.known[3376], E.known[6500] = true, true, true, true
-- a realm-less character entry from 1.0.0 (GetRealmName was empty at that login)
-- (and 1.0.1's saved data: version 1, with the AH averages and the depth setting)
-- (star2 = 5 was the old default, star3 = 25 a number you set yourself)
local ns = E.Load({ version = 1, settings = { depth = 100, star2 = 5, star3 = 25 },
  ahPrices = { [12202] = { min = 683, avg = 689.86, qty = 100, depth = 100, avgTime = 5, minTime = 5, time = 5 } },
  chars = { Brakka = { selected = { [6500] = true, [15861] = true }, seeded = true, known = {} } } })
-- 1.0.8's top-level data moved into this character's ruleset (RP-PvP)
local DB = BurgerFlipperDB.rulesets.RPPvP
E.Check(ns.db == DB and BurgerFlipperDB.settings == nil and BurgerFlipperDB.chars == nil, "the old data moved into RPPvP")
local old = DB.ahPrices[12202]
E.Check(DB.version == 8 and DB.settings.depth == nil, "upgraded to version 8, depth setting gone")
E.Check(DB.settings.star2 == 10 and DB.settings.star3 == 25,
  "the old 5g default became 10g; your own 25g was kept")
E.Check(old.min == 683 and old.minTime == 5 and old.avg == nil and old.qty == nil and old.depth == nil and old.avgTime == nil,
  "the old averages are dropped, the cheapest price kept")
local log = BurgerFlipperDB.log
local function has(pattern)
  for _, l in ipairs(log) do if l:find(pattern) then return l end end
end

check(has("INFO ==== login: Burger Flipper 1.0.0%-test"), "a login header: " .. tostring(log[1]))
check(has("Brakka%-Emberfall, ruleset RPPvP, realm 'Emberfall'"), "with the character, ruleset and realm")
check(has("moved character data from 'Brakka' to 'Brakka%-Emberfall'"), "the realm-less entry moved")
check(ns.char.selected[6500] and DB.chars.Brakka == nil, "its ticks kept")
check(has("recipes: %d+ in the registry, %d+ known, %d+ ticked"), "recipe counts")
check(has("IsPlayerSpell=true"), "how known recipes were found")
check(has("kitchen theme: undercity %(where you are: Undercity, map 1458%)"), "the theme, and why")
check(has("tooltips: hooked with TooltipDataProcessor"), "the tooltip hook (logged before the saved variables loaded)")
check(has("saved data upgraded to version 2"), "the upgrade")
E.Advance(3.5)
check(has("taint check %(login%): all clean"), "a clean taint check after login")
E.NoErrors("login")

-- errors: logged once with their stack, repeats counted at logout
for _ = 1, 3 do ns.Safe(function() local t = nil; return t.boom end) end
local errLine = has("ERROR .-attempt to index")
check(errLine and errLine:find("log.lua"), "the error and where it happened: " .. tostring(errLine))
check(#E.Errors() == 1, "printed in chat once")
E.printed = {}

-- blocked actions: logged (any addon's), ours said in chat, with what ran just before
E.Fire("BAG_UPDATE_DELAYED")
E.HoverItem(12202)
local tipShows = 0
local origShow = GameTooltip.Show
GameTooltip.Show = function(self, ...) tipShows = tipShows + 1; return origShow(self, ...) end
E.HoverItem(12202)
GameTooltip.Show = origShow
check(tipShows == 0, "the tooltip hook adds lines only: Blizzard shows the tooltip")
check(not GameTooltip.scripts.OnTooltipCleared, "no hooks on the tooltip's own scripts")
function GetMouseFoci() return { { GetDebugName = function() return "ContainerFrame1Item3" end } } end
function SpellIsTargeting() return true end
E.Fire("ADDON_ACTION_FORBIDDEN", "BurgerFlipper", "UNKNOWN()")
GetMouseFoci, SpellIsTargeting = nil, nil
E.Fire("ADDON_ACTION_BLOCKED", "SomeOtherAddon", "CastSpellByName()")
E.Pump()
check(has("WARN ADDON_ACTION_FORBIDDEN: addon=BurgerFlipper function=UNKNOWN%(%)"), "our blocked action logged")
check(has("ADDON_ACTION_BLOCKED: addon=SomeOtherAddon function=CastSpellByName"), "others' too")
check(E.Printed("the game blocked"), "said in chat")
check(has("when blocked: mouse over ContainerFrame1Item3, spell targeting"), "where the mouse was")
local trail = has("Burger Flipper ran just before")
check(trail and trail:find("tooltip 12202") and trail:find("BAG_UPDATE_DELAYED"), "the trail: " .. tostring(trail))
check(has("taint check %(after a blocked action%)"), "and a taint check right away")

-- the AH, a search, a buy screen, a vendor job, a cooking run: each leaves a trail
E.listings[12202] = { { unitPrice = 40, quantity = 500 } }
E.OpenAH()
E.Advance(5)
check(has("AH opened") and has("AH lookups queued: "), "AH and lookups")
local market = ns.UI.tabs.market.obj
market.list.rows[1].scripts.OnClick(market.list.rows[1])
check(has("search 12202 %(Tiger Meat%): mode blizzard") and has("SelectBrowseResult opened the buy screen"), "the search route taken")
local cbf = AuctionHouseFrame.CommoditiesBuyFrame
cbf.shown = true
cbf.BuyDisplay = E.Obj("Frame", nil, cbf)
cbf.BuyDisplay.itemID = 12202
cbf.BuyDisplay.QuantityInput = { GetQuantity = function() return 50 end }
E.Advance(1)
check(has("buy screen blizzard: item 12202, quantity 50, total 2000 %(worked out from the listings%)"), "what the buy screen gave")
local n = #log
E.Advance(2)
check(#log == n or not log[#log]:find("buy screen"), "read 4x a second but logged once")
E.BuyOnAH(12202, 20, 800)
check(has("books: bought 20 x Tiger Meat"), "the purchase counted")
cbf.shown = false
E.CloseAH()
E.Empty()
E.Add(12212, 20)
E.OpenVendor()
check(has("vendor open: %d+ items for sale"), "vendor contents")
ns.V.Sell(ns.V.Plan()[1])
E.Advance(2)
check(has("vendor job sell for Jungle Stew: 1 steps") and has("vendor job sell for Jungle Stew done: 20 of 20"), "the vendor job")
E.CloseVendor()
C_TradeSkillUI.CraftRecipe(15861, 5)
for _ = 1, 5 do E.Cast(15861, 3, 12212, 2) end
E.Advance(3)
check(has("stove: Jungle Stew x5") and has("stove: Jungle Stew finished at 5 of 5") and has("made 10 from 5 crafts"), "the cooking run")
E.NoErrors("trail")

-- verbose: off by default, /bf debug turns it on
check(not has("DEBUG"), "no debug lines by default")
SlashCmdList.BURGERFLIPPER("debug")
check(ns.S.debugLog, "/bf debug")
E.OpenAH()
C_AuctionHouse.SendSearchQuery({ itemID = 12202 })
check(has("DEBUG price 12202: cheapest 40"), "debug lines with it on")
SlashCmdList.BURGERFLIPPER("debug")
E.CloseAH()

-- /bf log shows the end; it's capped at 1500 lines
E.printed = {}
SlashCmdList.BURGERFLIPPER("log 5")
check(E.printed[1]:find("last 5 of") and #E.printed == 6, "/bf log 5")
for i = 1, 1600 do ns.Log("info", "filler %d", i) end
check(#log == 1500 and log[1500]:find("filler 1600"), "capped at 1500, newest last")
-- secret values and bad formats don't break it
ns.Log("info", "%d things", "not a number")
check(log[#log]:find("things"), "a bad format still logs")

-- logout: repeated errors counted
E.Fire("PLAYER_LOGOUT")
check(has("errors repeated this session: 3x"), "repeats counted at logout")
check(log[#log]:find("==== logout"), "logout marked")
SlashCmdList.BURGERFLIPPER("log clear")
check(#log == 1, "cleared")
E.NoErrors("the end")

io.write("log tests passed\n")
