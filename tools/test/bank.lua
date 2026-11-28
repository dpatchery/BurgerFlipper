-- Stash for the shift: at the bank, everything you don't need for cooking goes in with one click
-- and comes back out with another, exactly what went in. Reminders while it's in there.
-- Run from the AddOns folder:  node BurgerFlipper/tools/test/run.js BurgerFlipper/tools/test/bank.lua
local E = {}
LoadAddonFile("BurgerFlipper/tools/test/env.lua", "env", E)
local check = E.Check

E.known[15861] = true
local ns = E.Load()
local B, R = ns.Bank, ns.R
local stew = R.Get(15861)
R.SetSelected(stew, true)

local LINEN, ORE, HEARTH, QUEST, POTION = 2589, 2770, 6948, 5000, 118
E.class = { [QUEST] = 12 }
local function Fill()
  E.Add(12202, 40)       -- the stew's meat
  E.Add(159, 10)         -- its water
  E.Add(15861, 0)
  E.Add(HEARTH, 1)
  E.Add(QUEST, 1)
  E.Add(LINEN, 45)       -- 3 stacks
  E.Add(ORE, 20)
  E.Add(POTION, 4)        -- (with the quest item: 70 things to stow)
end
Fill()
E.bags[-1][1] = { itemID = LINEN, stackCount = 20 }   -- linen already in the bank before the shift

local function Logged(pattern)
  local n = 0
  for _, l in ipairs(BurgerFlipperDB.log) do if l:find(pattern) then n = n + 1 end end
  return n > 0 and n or nil
end
local function Button(pattern)
  for _, f in ipairs(E.frames) do
    if f.label and type(f.label.text) == "string" and E.Strip(f.label.text):find(pattern) then return f end
  end
end
local function Click(b) b.scripts.OnClick(b) end

-- nothing away from the bank
check(not Button("for the shift"), "no buttons before the bank opens")
check(not B.IsOpen(), "the bank is closed")

---------------------------------------------------------------------------
-- Stash

E.OpenBank()
local stash = Button("for the shift")
check(stash and stash.shown and E.Strip(stash.label.text) == "Stow 70 things for the shift", "the stash button: " .. tostring(stash and stash.label.text))
local take = Button("from the vault")
check(not (take and take.shown), "no take-back button while nothing's stashed")
check(not E.Printed("in the vault"), "no reminder: nothing stashed")

GameTooltip.lines = {}
stash.scripts.OnEnter(stash)
local tip = E.TipText()
local goes, kept = tip:match("^(.-)Kept in your bags:(.*)$")
check(goes and goes:find("Linen Cloth | 45") and goes:find("item 5000 | 1") and not goes:find("Tiger Meat") and not goes:find("Hearthstone"),
  "the tooltip lists what goes, the quest item too (1.2.11): " .. tip)
check(kept:find("Tiger Meat | 40") and kept:find("item 6948 | 1") and not kept:find("item 5000"),
  "...and what stays (meat, hearthstone): " .. kept)

Click(stash)
E.Advance(2)
check(E.Count(LINEN) == 0 and E.Count(ORE) == 0 and E.Count(POTION) == 0 and E.Count(QUEST) == 0, "linen, ore, potions and the quest item went in the bank")
check(E.BankCount(LINEN) == 65 and E.BankCount(ORE) == 20 and E.BankCount(POTION) == 4 and E.BankCount(QUEST) == 1, "all in the bank")
check(E.Count(12202) == 40 and E.Count(159) == 10 and E.Count(HEARTH) == 1, "kept: meat, water, hearthstone")
check(ns.char.stash[LINEN] == 45 and ns.char.stash[ORE] == 20 and ns.char.stash[POTION] == 4 and ns.char.stash[QUEST] == 1 and B.Count() == 70,
  "remembered what went in (not the linen that was already there)")
check(E.Printed("stowed 70 things in the vault %(6 stacks%)"), "said so")
check(E.Cursor() == nil and E.eaten == 0, "nothing left on the cursor, nothing used")
take = Button("from the vault")
check(take and take.shown and E.Strip(take.label.text) == "Fetch 70 things from the vault", "the take-back button")
check(stash.shown and not stash.active and E.Strip(stash.label.text) == "Nothing to stow", "nothing more to stash: the button says so")
GameTooltip.lines = {}
stash.scripts.OnEnter(stash)
check(E.TipText():find("Everything in your bags is your hearthstone or for cooking") and E.TipText():find("Tiger Meat | 40"),
  "and its tooltip says why: " .. E.TipText())
check(Logged("bank opened: 70 things to stash %(6 stacks%), 51 kept in the bags, 0 stashed"), "the visit logged")
E.NoErrors("stashing")

-- the reminder in the window
ns.UI.Open("kitchen", "user")
E.Advance(1)
check(#E.FindText("70 of your things are in the vault") > 0, "the window's footer reminds you")
E.CloseBank()
check(not take.shown and not stash.shown, "the buttons go with the bank")

-- after a delivery, and at login
ns.Send("SOLD", stew, 10, 1000)
E.Advance(2)
check(E.Printed("the vault still holds 70 of your things"), "reminded after a delivery")
E.Relog("Brakka", true)
E.Advance(7)
check(E.Printed("70 of your things are still in the bank vault"), "reminded at login")
check(B.Count() == 70, "the stash survives a logout")

---------------------------------------------------------------------------
-- Take back: exactly what went in

-- the relog emptied the fake bank: put it back as it was
E.bags[-1] = {}
E.bags[-1][1] = { itemID = LINEN, stackCount = 20 }
E.bags[-1][2] = { itemID = LINEN, stackCount = 20 }
E.bags[-1][3] = { itemID = LINEN, stackCount = 20 }
E.bags[-1][4] = { itemID = LINEN, stackCount = 5 }
E.bags[-1][5] = { itemID = ORE, stackCount = 20 }
E.bags[-1][6] = { itemID = POTION, stackCount = 4 }
E.bags[-1][7] = { itemID = QUEST, stackCount = 1 }
E.printed = {}
E.OpenBank()
check(E.Printed("70 of your things are in the vault"), "reminded at the bank")
take = Button("from the vault")
Click(take)
E.Advance(2)
check(E.Count(LINEN) == 45 and E.Count(ORE) == 20 and E.Count(POTION) == 4 and E.Count(QUEST) == 1, "all back in the bags, the quest item too")
check(E.BankCount(LINEN) == 20, "the linen that was already in the bank stays (a stack split)")
check(B.Count() == 0 and next(ns.char.stash) == nil, "nothing stashed now")
check(E.Printed("fetched 70 things from the vault"), "said so")
check(not take.shown and stash.shown, "the stash button is back (there's stuff to stash again)")
E.NoErrors("taking back")

---------------------------------------------------------------------------
-- Full bags, a full bank, the bank closing mid-way

-- a full bank: what fits goes in, the rest stays
E.CloseBank()
E.bankSlots = 3   -- slot 1 has the old linen: 2 free
E.OpenBank()
local free = 0
for s = 1, E.bankSlots do if not E.bags[-1][s] then free = free + 1 end end
Click(stash)
E.Advance(2)
local inBank = B.Count()
check(inBank > 0 and (ns.char.stash[LINEN] or 0) + (ns.char.stash[ORE] or 0) + (ns.char.stash[POTION] or 0) + (ns.char.stash[QUEST] or 0) == inBank,
  "the stash is what went in")
check(E.Printed("The bank is full: the rest stayed in your bags"), "bank full said")
check(E.Count(LINEN) + E.Count(ORE) + E.Count(POTION) + E.Count(QUEST) == 70 - inBank, "the rest is in the bags")
E.NoErrors("bank full")

-- full bags on the way back
Click(take)
E.Advance(2)
check(B.Count() == 0, "took it all back")
E.CloseBank()
E.bankSlots = 24
E.OpenBank()
Click(stash)
E.Advance(2)
check(B.Count() == 70, "stashed again")
local junk = 0
while true do
  local ok = pcall(E.Add, 9999, 20)
  if not ok then break end
  junk = junk + 1
end
for _ = 1, 2 do E.Take(9999, 20) end   -- 2 free slots
Click(take)
E.Advance(2)
check(B.Count() > 0 and B.Count() < 70, "some came back, the rest is still stashed: " .. B.Count())
check(E.Printed("more things in the bank: your bags are full"), "bags full said")
E.Take(9999, 20 * junk)
Click(take)
E.Advance(2)
check(B.Count() == 0 and E.Count(LINEN) == 45, "the rest once there's room")
E.NoErrors("bags full")

-- the bank closes mid-way: stops, nothing used, the stash matches the bank
for _ = 1, 30 do E.Add(ORE, 20) end   -- 31 stacks of ore now
E.bankSlots = 60
E.CloseBank(); E.OpenBank()
Click(stash)
E.Advance(0.15)
E.CloseBank()
E.Advance(2)
check(E.eaten == 0 and E.Cursor() == nil, "nothing used, nothing on the cursor")
check(E.Printed("bank: the bank closed"), "said it stopped")
check(ns.char.stash[ORE] == E.BankCount(ORE) - 0 and ns.char.stash[ORE] > 0 and ns.char.stash[ORE] < 620,
  "the stash is what got in before it closed: " .. tostring(ns.char.stash[ORE]))
E.OpenBank()
Click(take)
E.Advance(5)
check(B.Count() == 0 and E.BankCount(ORE) == 0, "all back")
E.NoErrors("bank closed mid-way")

---------------------------------------------------------------------------
-- The keep list, and things taken out by hand

check(B.ToggleKeep(POTION) == true, "keep potions")
local _, n = B.Stashable()
local stacks = B.Stashable()
local anyPotion = false
for _, s in ipairs(stacks) do if s.id == POTION then anyPotion = true end end
check(not anyPotion, "potions stay in the bags")
SlashCmdList.BURGERFLIPPER("keep")
check(E.Printed("kept in your bags when stashing"), "/bf keep lists it")
check(B.ToggleKeep(POTION) == false, "and let them go again")

Click(stash)
E.Advance(5)
check(B.Count() > 0, "stashed")
E.bags[-1] = {}   -- you emptied the bank by hand
Click(take)
E.Advance(1)
check(B.Count() == 0 and E.Printed("none of what you stashed is in the bank any more"), "forgotten")
E.CloseBank()
E.NoErrors("keep list")

---------------------------------------------------------------------------
-- A bank container the server refuses (1.1.1: "That item doesn't go in that container")

local function Logged(pattern)   -- (counts, for the checks below)
  local n = 0
  for _, l in ipairs(BurgerFlipperDB.log) do if l:find(pattern) then n = n + 1 end end
  return n
end
wipe(ns.char.stash)
E.Empty()
E.bags[-1] = {}
E.bankSlots = 2
E.bags[6], E.extraSlots[6], E.serverRefuse[6] = {}, 48, true   -- looks like any bag (family 0)
E.Add(LINEN, 45); E.Add(ORE, 20)   -- 4 stacks: 2 fit the main bank
E.printed = {}
E.OpenBank()
check(Logged("bank containers: %-1: 2 slots.-6: 48 slots, 48 free, family 0") > 0, "the containers logged at the bank")
Click(stash)
E.Advance(3)
check(ns.char.stash[LINEN] == 40 and B.Count() == 40, "only what landed counts: " .. B.Count())
check(E.Count(LINEN) == 5 and E.Count(ORE) == 20 and #E.bags[6] == 0 and next(E.bags[6]) == nil, "the refused ones are back in the bags")
check(Logged("doesn't go in container 6") == 1, "the refusing container logged once")
check(Logged("the game said That item doesn't go in that container") > 0, "the game's message logged")
check(E.Printed("stowed 40 things") and E.Printed("The bank is full"), "said what went in")
check(E.Cursor() == nil and E.eaten == 0, "nothing left on the cursor, nothing used")
E.NoErrors("server refusal")
Click(take)
E.Advance(3)
check(B.Count() == 0 and E.Count(LINEN) == 45, "took back")
E.CloseBank()

-- a container that says what it takes (a herb bag): not even tried
E.serverRefuse[6], E.family[6] = nil, 32
E.OpenBank()
local before = Logged("doesn't go in container")
Click(stash)
E.Advance(3)
check(next(E.bags[6]) == nil and Logged("doesn't go in container") == before, "the herb bag gets nothing, no refusals")
check(B.Count() == 40, "the main bank took what fit")
E.itemFamily = { [ORE] = 32 }   -- ...but ore is its kind
Click(stash)
E.Advance(3)
check(E.bags[6][1] and E.bags[6][1].itemID == ORE and ns.char.stash[ORE] == 20, "ore goes in the bag made for it")
E.itemFamily = nil
E.family[6] = nil
E.NoErrors("bag families")

-- a stash record bigger than the bank (the 1.1.0 double count): corrected at the bank
ns.char.stash[LINEN] = 999
ns.char.stash[12345] = 7   -- not in the bank at all
E.CloseBank()
E.OpenBank()
check(ns.char.stash[LINEN] == E.BankCount(LINEN) and ns.char.stash[12345] == nil, "corrected to what the bank holds")
check(Logged("stash corrected to what the bank holds") > 0, "logged")
E.CloseBank()
E.NoErrors("reconcile")

-- 1.2.9: in game the bank window shows a moment AFTER BANKFRAME_OPENED ("BankFrame shown=false"
-- in the log, and no buttons). They show anyway, and move above the window once it's up.
check(not stash.shown, "closed: no buttons")
E.Fire("BANKFRAME_OPENED")           -- BankFrame not up yet
E.Pump()
check(B.IsOpen() and stash.shown and B.anchoredTo == "screen", "the buttons show before the bank window does")
BankFrame:Show()
E.Advance(0.2)
check(stash.shown and B.anchoredTo == "BankFrame", "and sit above it once it shows")
E.Advance(1)
check(Logged("half a second later: BankFrame shown=true, buttons=true above BankFrame"), "logged where they went")
BankFrame:Hide()
E.Advance(0.2)
check(not B.IsOpen() and not stash.shown, "the bank window closing hides them")
E.Fire("BANKFRAME_CLOSED")
E.Pump()
-- a bank window that isn't BankFrame at all: still there, at the top of the screen
E.Fire("BANKFRAME_OPENED")
E.Advance(1)
check(stash.shown and B.anchoredTo == "screen", "no BankFrame: the buttons at the top of the screen")
E.Fire("BANKFRAME_CLOSED")
E.Pump()
check(not stash.shown, "gone when the bank closes")
E.NoErrors("late bank window")

-- 1.2.10: this client's Enum.BagIndex (from the in-game log). -1 is the KEYRING there, not the
-- bank: stashing "into -1" got no answer from the server. The bank is the character tabs.
Enum.BagIndex = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, ReagentBag = 5, Keyring = -1,
  Characterbanktab = -2, Accountbanktab = -3, CharacterBankTab_1 = 6, CharacterBankTab_2 = 7, CharacterBankTab_3 = 8,
  CharacterBankTab_9 = 14, AccountBankTab_1 = 15, AccountBankTab_9 = 23 }
local cs = table.concat(B.Containers(), ",")
check(cs == "6,7,8,9,10,11,14", "the character's bank tabs only, no keyring or account bank: " .. cs)
local inKeyring = 0
for _ in pairs(E.bags[-1]) do inKeyring = inKeyring + 1 end
E.bags[6], E.extraSlots[6] = {}, 48
wipe(ns.char.stash)
E.Add(LINEN, 20)
E.OpenBank()
Click(stash)
E.Advance(3)
local after = 0
for _ in pairs(E.bags[-1]) do after = after + 1 end
check(after == inKeyring and E.bags[6][1] and ns.char.stash[LINEN], "stashed into tab 6, nothing into the keyring")
check(Logged("into containers 6,7,8,9,10,11,14"), "logged where it stashes")
E.CloseBank()
Enum.BagIndex = nil
E.NoErrors("keyring")

io.write("bank tests passed\n")
