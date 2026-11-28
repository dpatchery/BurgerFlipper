-- A fresh account: no saved variables, a new orc with no Cooking, out in Durotar. What does a new
-- player see? Then the first recipe is learned.
-- Run from the AddOns folder:  node BurgerFlipper/tools/test/run.js BurgerFlipper/tools/test/fresh.lua
local E = {}
LoadAddonFile("BurgerFlipper/tools/test/env.lua", "env", E)
local check = E.Check
local strip = E.Strip

E.me, E.race = "Newbie", "Orc"
E.zone, E.mapID = "Durotar", 1411
local ns = E.Load(nil)
local R, UI = ns.R, ns.UI

local function Shown(pattern)
  for _, f in ipairs(E.frames) do
    if type(f.text) == "string" and f:IsVisible() and strip(f.text):find(pattern) then return f end
  end
end

check(BurgerFlipperDB and BurgerFlipperDB.rulesets, "saved data created")
check(#E.printed == 0, "nothing said in chat at login: " .. tostring(E.printed[1]))
check(next(ns.char.selected) == nil and not ns.char.seeded, "nothing ticked before the character knows a recipe")
check(ns.Theme.id == "orgrimmar", "an orc out in Durotar: Orgrimmar's kitchen, not " .. tostring(ns.Theme.id))
E.NoErrors("login")

-- the AH and a vendor don't open the window: there's nothing to buy or sell for
E.OpenAH()
check(not (_G.BurgerFlipperFrame and _G.BurgerFlipperFrame.shown), "the AH doesn't open it")
E.CloseAH()
E.OpenVendor()
check(not (_G.BurgerFlipperFrame and _G.BurgerFlipperFrame.shown), "a vendor doesn't open it")
E.CloseVendor()

-- opened by hand: every tab says what to do, none lists recipes this character can't cook
SlashCmdList.BURGERFLIPPER("")
E.Advance(0.5)
local win = _G.BurgerFlipperFrame
check(win.shown and UI.current == "market", "/bf opens it")
check(#UI.tabs.market.obj.rows == 0, "the Market lists nothing: " .. #UI.tabs.market.obj.rows)
check(Shown("No cooking recipes on this character yet"), "the Market says how to start")
UI.ShowTab("kitchen"); E.Advance(0.3)
check(Shown("No cooking recipes on this character yet"), "so does the Kitchen")
check(not Shown("tick recipes"), "and doesn't send you to tick recipes there are none of")
UI.ShowTab("recipes"); E.Advance(0.3)
check(Shown("0 of 0 ticked"), "the Recipes tab: none known")
UI.ShowTab("settings"); E.Advance(0.3)
for _, id in ipairs(UI.tabOrder) do
  UI.ShowTab(id); E.Advance(0.3)
  check(not Shown("AuctionUtils"), "no other addon named on " .. id)
end
check(Shown("Master Chef 0%%") and not Shown("not set%)"), "Master Chef: 0%, no nagging")
UI.Close()
E.NoErrors("tabs")

-- the bank: no stash button on a character that doesn't cook
E.Add(2589, 20)   -- linen
E.OpenBank()
check(not Shown("for the shift"), "no stash button for a character that doesn't cook")
E.CloseBank()
-- a mailbox with no cook set: no mail button
E.OpenMail()
check(not Shown("^Send "), "no mail button without a cook")
E.CloseMail()
E.NoErrors("places")

-- the first recipe: Roasted Boar Meat. It's ticked, and the Market shows it.
E.known[2540] = true
E.Fire("NEW_RECIPE_LEARNED", 2540)
E.Advance(1)
local boar = R.Get(2540)
check(boar and R.IsSelected(boar) and ns.char.seeded, "the first recipe is ticked")
SlashCmdList.BURGERFLIPPER("")
E.Advance(0.5)
UI.ShowTab("market"); E.Advance(0.3)
check(#UI.tabs.market.obj.rows == 1 and UI.tabs.market.obj.rows[1].recipe == boar, "the Market lists Roasted Boar Meat")
UI.ShowTab("recipes"); E.Advance(0.3)
check(Shown("1 of 1 ticked"), "Recipes: 1 of 1 ticked")
UI.Close()
E.OpenBank()
check(Shown("for the shift"), "a cook gets the stash button")
E.CloseBank()
E.NoErrors("first recipe")

-- a later login: the ticks stay as the player left them
ns.char.selected[boar.key] = nil
E.Relog("Newbie", true)
check(not R.IsSelected(R.Get(2540)), "unticked stays unticked")
E.NoErrors("relog")
io.write("fresh tests passed\n")
