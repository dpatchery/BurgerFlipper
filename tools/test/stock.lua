-- What you paid, across characters and days: an alt buys the meat, mails it to the cook with
-- one click, the cook cooks it days later at what was paid. And rulesets kept apart.
-- Run from the AddOns folder:  node BurgerFlipper/tools/test/run.js BurgerFlipper/tools/test/stock.lua
local E = {}
LoadAddonFile("BurgerFlipper/tools/test/env.lua", "env", E)
local check = E.Check

E.known[15861], E.known[15855], E.known[3376] = true, true, true
local ns = E.Load()
local Stock, F, R = ns.Stock, ns.F, ns.R
local stew = R.Get(15861)
local RP = ns.db
check(ns.ruleset == "RPPvP", "Brakka is on RP-PvP")
ns.db.ahPrices[12202] = { min = 100, minTime = E.now, time = E.now }

-- Brakka is the cook
Stock.SetCook("brakka")
check(Stock.Cook() == "Brakka", "the cook, capitalised")
E.OpenMail()
check(not (_G.BurgerFlipperMailButton or {}).shown, "no mail button on the cook")
E.CloseMail()

---------------------------------------------------------------------------
-- An alt buys 60 Tiger Meat and mails it with one click

E.Relog("Pell")
check(ns.charName == "Pell" and ns.db == RP, "Pell: same ruleset, same data")
E.OpenAH()
E.BuyOnAH(12202, 60, 30000)   -- 500 each
E.Add(12202, 60)
E.CloseAH()
check(Stock.Total(12202) == 60 and Stock.Lots(12202)[1].by == "Pell", "a batch bought by Pell")
E.OpenMail()
local button
for _, f in ipairs(E.frames) do if f.label and E.Strip(f.label.text or ""):find("meat to Brakka") then button = f end end
check(button and button.shown and E.Strip(button.label.text) == "Send 60 meat to Brakka", "the button: " .. tostring(button and button.label.text))
button.scripts.OnClick(button)
E.Advance(1)
local mail = E.mailsSent[1]
if not mail then
  for _, l in ipairs(BurgerFlipperDB.log) do if l:find("mail") then io.write(l, "\n") end end
  for _, p in ipairs(E.printed) do io.write("P: ", p, "\n") end
end
check(mail and mail.to == "Brakka" and #mail.items == 3, "one mail to Brakka with 3 stacks")
check(SendMailFrame.shown and SendMailNameEditBox.text == "Brakka", "on the Send tab, addressed")
check(E.Count(12202) == 0, "the meat left Pell's bags")
check(Stock.Total(12202) == 60 and RP.transit.brakka[12202] == 60, "the batch stays: 60 in the mail to Brakka")
check(E.Printed("mailed the meat to Brakka %(1 mail%)"), "said so")
E.CloseMail()
E.NoErrors("mailing")

-- more than 12 stacks: mail after mail
E.Add(12202, 300)   -- 15 stacks
E.OpenAH(); E.BuyOnAH(12202, 300, 120000); E.CloseAH()   -- 400 each
E.OpenMail()
button.scripts.OnClick(button)
E.Advance(3)
check(#E.mailsSent == 3 and #E.mailsSent[2].items == 12 and #E.mailsSent[3].items == 3, "15 stacks: a mail of 12, then one of 3")
check(RP.transit.brakka[12202] == 360 and E.Count(12202) == 0, "360 in the mail")
-- a mail that fails stops it
E.Add(12202, 20)
E.Fire("BAG_UPDATE_DELAYED")
E.Advance(0.5)
check(button.shown and button.active and E.Strip(button.label.text) == "Send 20 meat to Brakka", "the button comes back for new meat")
E.mailFails = true
button.scripts.OnClick(button)
E.Advance(2)
check(E.Printed("the mail didn't go") and E.Count(12202) == 0, "a failed mail stops the sending")
E.mailFails = false
E.CloseMail()
E.Empty()

---------------------------------------------------------------------------
-- Three days later the cook opens the mailbox and cooks

E.now = E.now + 3 * 86400
E.Relog("Brakka")
check(Stock.Total(12202) == 360, "the batches wait while the meat is in the mail")
E.inbox = { { { 12202, 20 }, { 12202, 20 }, { 12202, 20 } } }
for _ = 1, 15 do table.insert(E.inbox, { { 12202, 20 } }) end
E.OpenMail()
check(RP.transit.brakka == nil and RP.holdings["Brakka-Emberfall"].mail[12202] == 360, "in Brakka's mailbox now")
E.TakeMail()
E.CloseMail()
check(E.Count(12202) == 360 and Stock.Total(12202) == 360, "in the bags, batches intact")
local d = F.Profit(stew, true)
check(math.abs(d.meat.unit - (60 * 500 + 300 * 400) / 360) < 1e-9 and d.meat.note:find("^you paid, 3d ago"),
  "the Kitchen: what Pell paid: " .. tostring(d.meat.unit) .. " " .. tostring(d.meat.note))
check(F.Profit(stew).meat.unit == 100, "the Market: today's AH price")
for _ = 1, 60 do E.Take(12202, 1); E.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 15861) end
check(Stock.Total(12202) == 300 and Stock.Cost(12202, 1) == 400, "cooked the 500s first; the 400s are next")
E.NoErrors("cooking days later")

---------------------------------------------------------------------------
-- Another ruleset: nothing shared

ns.S.sort = "name"
E.rules = { [1] = true }   -- PvP only
E.Relog("Aldric", true)   -- (the test's bags are shared: keep Brakka's meat for when he's back)
check(ns.ruleset == "PvP" and ns.db ~= RP and BurgerFlipperDB.rulesets.PvP == ns.db, "PvP has its own data")
check(ns.S.sort == "profit" and Stock.Total(12202) == 0 and Stock.Cook() == nil, "its own settings, no batches, no cook")
E.OpenMail()
check(not (button and button.shown), "no mail button (no cook here)")
E.CloseMail()
E.rules = { [1] = true, [2] = true }
E.Relog("Brakka", true)
check(ns.db == RP and ns.S.sort == "name" and Stock.Total(12202) == 300, "back on RP-PvP: all as it was")
E.NoErrors("rulesets")

---------------------------------------------------------------------------
-- 1.3.0: an alt with no cooking at all shops for the cook, and mails the meat and the mats

local raptor, omelet = R.Get(15855), R.Get(3376)
local L, P, UI = ns.L, ns.P, ns.UI
R.SetSelected(omelet, false)   -- Brakka flips stew and raptor
F.SetBonus(50)
E.known = {}                   -- Wren never learned cooking
E.Relog("Wren")
check(not R.CooksAny() and #R.Selected() == 0, "Wren cooks nothing")
local shop, forCook = R.Shopping()
check(#shop == 2 and shop[1].key == 15861 and shop[2].key == 15855 and forCook == "Brakka",
  "Wren shops for Brakka's stew and raptor, not her own omelet tick: " .. #shop)
local _, tracked = P.Tracked()
check(tracked[12202] and tracked[12184] and not tracked[3685], "the price checks look up Brakka's meat")
local b, from = F.Bonus()
check(b == 50 and from == "cook", "Brakka's Master Chef prices the food: " .. tostring(b) .. " " .. tostring(from))

E.listings[12202] = { { unitPrice = 60, quantity = 200 } }
E.listings[12184] = { { unitPrice = 30, quantity = 200 } }
E.OpenAH()
E.Advance(5)
local win = _G.BurgerFlipperFrame
check(win and win.shown and UI.current == "market", "the window opens on Market at the AH")
local market = UI.tabs.market.obj
check(#market.rows == 2 and market.rows[1].recipe and true, "two rows on the Market")
check(ns.db.ahPrices[12184] and ns.db.ahPrices[12184].min == 30 and ns.db.ahPrices[12184].time > E.now - 5,
  "raptor meat priced on the alt")
check(E.Strip(win.foot.status.text):find("Buying for Brakka's cauldron"), "the footer says who it's for: " .. E.Strip(win.foot.status.text))
local before = L.Today().meat
E.BuyOnAH(12202, 40, 2400)
E.Add(12202, 40)
check(L.Today().meat == before + 2400 and Stock.Lots(12202)[#Stock.Lots(12202)].by == "Wren",
  "the larder stock Wren bought is booked: " .. tostring(L.Today().meat - before))
E.CloseAH()
UI.Open("kitchen", "user")
check(#E.FindText("Brakka tends the cauldron") > 0, "the Kitchen says who cooks")
UI.Close()
E.NoErrors("shopping on an alt")

-- 1.3.1: WoW Forever names have a surname, and mail to "Brakka" alone goes nowhere
C_PlayerInfo = { ShouldDisplaySurname = function() return true end }
E.OpenMail()
local sb
for _, f in ipairs(E.frames) do if f.label and E.Strip(f.label.text or ""):find("to Brakka") then sb = f end end
local sentBefore = #E.mailsSent
sb.scripts.OnClick(sb)
E.Advance(2)
check(#E.mailsSent == sentBefore and E.Printed("Brakka's last name isn't known yet"), "no surname known: nothing sent, says how")
-- a mail sent by hand to "Brakka Emberfall" teaches it
SendMailFrame.shown = true
SendMail("Brakka Emberfall", "hi", "")
E.Advance(1)
check(ns.db.cook == "Brakka" and ns.db.cookSurname == "Emberfall", "learned from the mail: " .. tostring(ns.db.cookSurname))
check(E.Strip(sb.label.text) == "Send 40 meat to Brakka Emberfall", "the button: " .. E.Strip(sb.label.text))
E.CloseMail()
-- typed in Settings: first and last name; the same first name alone keeps the surname
Stock.SetCook("brakka ashfall")
check(Stock.Cook() == "Brakka" and Stock.CookAddress() == "Brakka Ashfall", "typed in full: " .. tostring(Stock.CookAddress()))
Stock.SetCook("Brakka")
check(Stock.CookAddress() == "Brakka Ashfall", "the first name alone keeps the surname")
Stock.SetCook("Brakka Emberfall")
check(ns.Mail.CanSend() and R.Shopping()[1] and select(2, R.Shopping()) == "Brakka", "still Brakka's kitchen")
-- the mats go in the same mails, meat first; other things stay
E.Add(159, 40); E.Add(4536, 25); E.Add(2692, 30)   -- water, apples (stew), hot spices (raptor)
E.Add(3685, 10); E.Add(2589, 5)                    -- omelet meat (not Brakka's), linen
E.OpenMail()
local mb
for _, f in ipairs(E.frames) do if f.label and E.Strip(f.label.text or ""):find("to Brakka") then mb = f end end
check(mb and mb.shown and E.Strip(mb.label.text) == "Send 40 meat, 95 mats to Brakka Emberfall", "the button: " .. tostring(mb and mb.label.text))
mb.scripts.OnEnter(mb)
check(E.TipText():find("Hot Spices | 30") and E.TipText():find("8 stacks, 1 mail"), "the tooltip lists it: " .. E.TipText())
local sent = #E.mailsSent
mb.scripts.OnClick(mb)
E.Advance(2)
local m = E.mailsSent[sent + 1]
check(m and #E.mailsSent == sent + 1 and #m.items == 8 and m.items[1].itemID == 12202 and m.subject == "Meat for the kitchen"
  and m.to == "Brakka Emberfall" and SendMailNameEditBox.text == "Brakka Emberfall", "one mail of 8 stacks to Brakka Emberfall, meat first")
check(E.Count(12202) + E.Count(159) + E.Count(4536) + E.Count(2692) == 0 and E.Count(3685) == 10 and E.Count(2589) == 5,
  "the meat and mats went; the omelet meat and linen stayed")
check(RP.transit.brakka[12202] == 40, "the meat is in the mail at what Wren paid")
check(E.Printed("mailed the meat and mats to Brakka Emberfall %(1 mail%)%."), "said so")
check(RP.transit.brakka and not RP.transit["brakka emberfall"], "in the mail under Brakka (cleared when he opens his mailbox)")
-- bulk mats only: mail after mail
E.Add(2692, 260)   -- 13 stacks
E.Fire("BAG_UPDATE_DELAYED")
E.Advance(0.5)
check(E.Strip(mb.label.text) == "Send 260 mats to Brakka Emberfall", "mats only: " .. E.Strip(mb.label.text))
mb.scripts.OnClick(mb)
E.Advance(3)
check(#E.mailsSent == sent + 3 and #E.mailsSent[sent + 2].items == 12 and #E.mailsSent[sent + 3].items == 1
  and E.mailsSent[sent + 2].subject == "Mats for the kitchen" and E.Count(2692) == 0, "13 stacks of spices: two mails")
check(E.Printed("mailed the mats to Brakka Emberfall %(2 mails%)"), "said so")
-- a wrong name: the game says so (no MAIL_FAILED), and the sending stops instead of hanging
E.Add(2692, 20)
E.mailNoAnswer = "No player named \"Brakka Emberfall\" was found."
E.Fire("BAG_UPDATE_DELAYED"); E.Advance(0.5)
mb.scripts.OnClick(mb)
E.Advance(2)
check(E.Printed("the mail didn't go %(No player named") and mb.active, "a wrong name stops it, says so")
E.mailNoAnswer = true
E.Clear()
E.sendItems = {}   -- (cleared from the mail by hand, back in the bags)
E.Add(2692, 20)
mb.scripts.OnClick(mb)
E.Advance(10)
check(E.Printed("no word back from the mail to Brakka Emberfall") and mb.active, "no answer at all: stops after 8s")
E.mailNoAnswer = nil
E.sendItems = {}
E.CloseMail()
E.NoErrors("mailing the mats")

-- 1.3.0 saved mail to "Brakka Emberfall" under that whole name: it joins Brakka's and teaches the surname
RP.transit["brakka emberfall"] = { [12202] = 5 }
local inMail = RP.transit.brakka[12202]
ns.db.cookSurname = nil
-- back on the cook: just his own list; a surname the game gives is read at login
C_PlayerInfo.GetSurname = function() return "Emberfall" end
E.known[15861], E.known[15855], E.known[3376] = true, true, true
E.Relog("Brakka")
check(RP.transit["brakka emberfall"] == nil and ns.db.cookSurname == "Emberfall", "the old transit key is tidied, surname learned")
check(ns.char.surname == "Emberfall" and E.Logged("names: .*C_PlayerInfo.GetSurname=Emberfall.*surname 'Emberfall'"),
  "the login probe found the surname")
ns.db.cookSurname = nil
check(Stock.CookAddress() == "Brakka Emberfall", "the cook's own record gives the address")
C_PlayerInfo = nil
local own, who = R.Shopping()
check(#own == 2 and who == nil and select(2, F.Bonus()) == "set", "Brakka shops for his own flips")
E.NoErrors("back on the cook")

-- 1.6.4: taking mail, the meat leaves the mailbox a moment before it shows in the bags. The
-- batches aren't trimmed in that gap (1.6.3 lost what you'd paid for good).
RP.lots[12184] = nil
E.Relog("Pell")
E.OpenAH()
E.BuyOnAH(12184, 50, 15000)          -- 300 each
E.Add(12184, 50)
E.CloseAH()
E.Take(12184, 50)                    -- mailed by hand to Brakka
Stock.Mailed("Brakka", { [12184] = 50 })
E.now = E.now + 3600                 -- the next day: not a fresh purchase any more
E.Relog("Brakka")
E.inbox = { { { 12184, 50 } } }
E.OpenMail()
check(Stock.Total(12184) == 50, "the mail is in the mailbox: 50 paid for")
E.inbox = {}                         -- taken: out of the mailbox...
E.Fire("MAIL_INBOX_UPDATE")
E.Advance(1.5)
check(Stock.Total(12184) == 50, "...not in the bags yet: nothing trimmed")
E.Add(12184, 50)                     -- ...and in the bags
E.Fire("BAG_UPDATE_DELAYED")
E.Advance(1.5)
E.CloseMail()
E.Advance(7)
check(Stock.Total(12184) == 50 and Stock.Cost(12184, 50) == 300, "all 50 still at what Pell paid")
local hist = table.concat(RP.stockLog, "\n")
check(hist:find("Pell: 50 Raptor Flesh bought at 3s 0c each, 50 in batches")
  and hist:find("Pell: mailed 50 Raptor Flesh to Brakka") and hist:find("Brakka: mail arrived: [^\n]*50 Raptor Flesh"),
  "the stock history:\n" .. hist)
-- meat really gone (sold, deleted) is still trimmed, once things settle
E.Take(12184, 20)
E.Fire("BAG_UPDATE_DELAYED")
E.Advance(7)
check(Stock.Total(12184) == 30 and RP.stockLog[#RP.stockLog]:find("20 Raptor Flesh trimmed: you hold 30"), "20 gone: trimmed")
E.NoErrors("taking mail")

io.write("stock tests passed\n")
