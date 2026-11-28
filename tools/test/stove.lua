-- The stove: following a cooking run, its smoothing, auto-hide, stats and celebrations.
-- Run from the AddOns folder:  node BurgerFlipper/tools/test/run.js BurgerFlipper/tools/test/stove.lua
local E = {}
LoadAddonFile("BurgerFlipper/tools/test/env.lua", "env", E)
local check = E.Check

E.known[15861], E.known[15855], E.known[3376] = true, true, true
local ns = E.Load()
local R, F, L, UI, Stove = ns.R, ns.F, ns.L, ns.UI, ns.Stove
local stew = R.Get(15861)
ns.db.ahPrices[12202] = { min = 40, minTime = E.now, time = E.now }   -- stew profit 230 - 40 - 15 = 175 (no Master Chef here: 200 - 55 = 145)
E.schematics[15861] = { outputItemID = 12212, quantityMin = 2 }


-- small runs and other professions are ignored
C_TradeSkillUI.CraftRecipe(15861, 3)
check(Stove.Run() == nil, "a run under 5 crafts isn't followed")
C_TradeSkillUI.CraftRecipe(3865, 50)
check(Stove.Run() == nil, "tailoring isn't followed")
check(R.lastCrafted == 3865, "last crafted noted (for /bf add)")

-- A 20-craft run, one craft every 2.5s, sampled 4 times a second.
local win = _G.BurgerFlipperFrame
check(not (win and win.shown), "window closed before cooking")
E.Add(12202, 20); E.Add(159, 20); E.Add(4536, 40)
C_TradeSkillUI.CraftRecipe(15861, 20)
win = _G.BurgerFlipperFrame
check(Stove.Run() and Stove.Run().total == 20, "run started")
check(win and win.shown and UI.compact and UI.openedBy == "stove", "the window opens compact, for the stove")
check(ns.db.recipeIDs[12212] == 15861, "learned which recipe makes the stew")
local prevLeft, worstUp = nil, 0
local prevBar, barBack, barStep = 0, 0, 0
for i = 1, 20 do
  for k = 1, 10 do
    E.casting = k < 10
    E.Advance(0.25)
    local v = Stove.View()
    if v.left and prevLeft and i > 2 then worstUp = math.max(worstUp, v.left - prevLeft) end
    prevLeft = v.left or prevLeft
    barBack = math.max(barBack, prevBar - v.frac)
    if i > 2 then barStep = math.max(barStep, v.frac - prevBar) end
    prevBar = v.frac
  end
  E.casting = false
  E.Add(12212, (i % 10 == 0) and 3 or 2)      -- Master Chef: 2 extra over 20 crafts
  E.Take(12202, 1)
  E.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 15861)
end
check(barBack == 0, "the bar never moved back (by " .. barBack .. ")")
check(barStep < 0.012, "the bar never jumped (largest step " .. barStep .. ")")
check(worstUp < 0.01, "time left never went up between samples (by " .. worstUp .. "s)")
local run = Stove.Run()
check(run.finished and run.done == 20, "finished 20")
check(math.abs(ns.db.craftTimes[15861] - 2.5) < 0.05, "2.5s a craft saved: " .. tostring(ns.db.craftTimes[15861]))
check(E.Last():find("20 Jungle Stew off the fire in 50s %(2.5s each%)"), "chat: " .. E.Last())
local st = L.Stats(stew)
check(st.crafts == 20 and st.runs == 1, "lifetime: 20 crafts in 1 run")
check(st.bestGPM and st.bestGPM > 0, "a first best g/min recorded")
check(L.Today().bests == 0, "the first run isn't a 'new record'")
check(F.SecondsPerCraft(stew) == ns.db.craftTimes[15861] and select(2, F.SecondsPerCraft(stew)), "the per-minute numbers use the measured time")
E.NoErrors("the run")

-- the celebration: a toast inside the window
local toasts = E.FindText("Rations up!")
check(#toasts > 0, "a 'Rations up!' toast")

-- counted what was really made, once the bags caught up
E.Advance(2)
check(st.madeCrafts == 20 and st.made == 42, "made 42 from 20 crafts (2.1 each), got " .. tostring(st.made))
local food = ns.Stock.Food(12212)
check(food and math.abs(food.qty - 42) < 0.01, "the pantry counted 2 a craft, then the run's real 42: " .. tostring(food and food.qty))
check(L.Today().crafts == 20 and L.Today().margin > 0 and L.Today().marginTime > 0, "today: 20 crafts at the stove, and what they are worth")

-- folds away 4s after done (hovering holds it), and the compact window closes with it
check(Stove.Visible(), "still on show right after")
win.mouseOver = true
E.Advance(6)
check(Stove.Visible(), "hovering holds it open")
win.mouseOver = false
E.Advance(3)
check(not Stove.Visible(), "gone once the mouse left")
check(not win.shown, "the compact window closed with it")
E.NoErrors("folding")

-- Interrupted: stops, folds away 8s later
C_TradeSkillUI.CraftRecipe(15861, 10)
check(win.shown, "shown again for a new run")
E.Cast(15861, 2.5, 12212, 2)
E.Fire("UNIT_SPELLCAST_INTERRUPTED", "player", "cast", 15861)
E.Advance(0.1)
check(Stove.View().state == "stopped", "stopped when interrupted")
E.Advance(7.5)
check(Stove.Visible(), "still up 7.5s after the stop")
E.Advance(1)
check(not Stove.Visible() and not win.shown, "gone 8s after the stop")

-- Resume within 5 minutes: same run, the paused time isn't counted
E.Advance(60)
C_TradeSkillUI.CraftRecipe(15861, 9)
run = Stove.Run()
check(run.done == 1 and run.total == 10, "resumed the same run: 1 done of 10")
for _ = 1, 9 do E.Cast(15861, 2.5, 12212, 2) end
check(run.finished and math.abs(run.activeTime - 25) < 0.5, "10 crafts in ~25s of cooking (the minute paused not counted), got " .. run.activeTime)

-- Idle stop: no cast for 3s ends the run at the last craft (dead time not counted)
E.Advance(10)
C_TradeSkillUI.CraftRecipe(15861, 10)
run = Stove.Run()
check(run ~= nil and not run.finished and run.done == 0, "a new run")
E.Cast(15861, 3, 12212, 2)
E.Cast(15861, 3, 12212, 2)
E.Advance(10)
check(not run.running and run.stopReason == "idle", "stopped when idle")
check(math.abs(run.activeTime - 6) < 0.2, "dead time not counted: " .. run.activeTime)

-- Closing the window yourself: it stays closed for that run
E.Advance(400)
C_TradeSkillUI.CraftRecipe(15861, 20)
check(win.shown, "opened for the run")
UI.Close(true)
E.Cast(15861, 2.5, 12212, 2)
check(not win.shown, "stays closed after you closed it")

-- A faster complete run: a new record
E.Advance(400)
UI.Open("kitchen", "user")
C_TradeSkillUI.CraftRecipe(15861, 20)
for _ = 1, 20 do E.Cast(15861, 2.0, 12212, 2) end
check(L.Today().bests == 1, "a new best g/min")
check(#E.FindText("Rations up!") > 0, "first the run's toast")
E.Advance(2)
check(#E.FindText("A record for the Deathguard: Jungle Stew") > 0, "then, queued behind it, the record toast")
E.Advance(5)
E.NoErrors("records")

-- the stove shows in the Kitchen tab when the window is open
UI.ShowTab("kitchen")
C_TradeSkillUI.CraftRecipe(15861, 6)
E.Cast(15861, 2.0, 12212, 2)
check(not UI.compact and win.shown, "an open window stays as it is")
check(#E.FindText("Stirring Jungle Stew in the cauldron") > 0, "the Kitchen tab's stove shows the run, its line fitting the dish")
check(ns.CookText(R.Get(15855)) == "Roasting Roast Raptor on the spit" and ns.CookText(R.Get(3376)) == "Frying Curiously Tasty Omelet on the griddle",
  "each dish its own line: " .. ns.CookText(R.Get(15855)) .. " / " .. ns.CookText(R.Get(3376)))
check(ns.DishKind("Murloc Fin Soup") == "stew" and ns.DishKind("Herb Baked Egg") == "bake" and ns.DishKind("Rockscale Cod") == "fish"
  and ns.DishKind("Sweet Nectar Tea") == "drink" and ns.DishKind("Gingerbread Cookie") == "bake", "dish kinds")
E.Advance(30)

-- the sparkline under the Kitchen stove's bar: each craft's time, lined up with the bar
E.Advance(400)
UI.ShowTab("kitchen")
C_TradeSkillUI.CraftRecipe(15861, 10)
local spark = UI.stovePanel.spark
for _, secs in ipairs({ 3, 3, 3, 3, 6, 3 }) do E.Cast(15861, secs, 12212, 2) end
E.Advance(0.1)
local st = spark.stats
check(spark.shown and st and st.n == 6, "6 crafts drawn")
-- while cooking, the footer and the hint talk about the batch, not vendors
local win = _G.BurgerFlipperFrame
check(E.Strip(win.foot.status.text or "") == "", "no status line under the stove while cooking: " .. tostring(win.foot.status.text))
check(win.nextHint.text == "Next: Sell food", "hint: " .. tostring(win.nextHint.text))
check(math.abs(st.hi - 6) < 0.1 and math.abs(st.avg - 3.5) < 0.1, "slowest 6s, average 3.5s: " .. st.hi .. " " .. st.avg)
local pts = spark.pts
check(#pts == 6, "one point per craft")
for i, p in ipairs(pts) do
  check(math.abs(p.x - spark.w * (i - 0.5) / 10) < 0.01, "craft " .. i .. " sits under its spot on the bar")
end
check(pts[5].y > pts[4].y + 4 and pts[5].y > pts[6].y + 4, "the slow craft stands out")
local segs = 0
for _, l in ipairs(spark.segs) do if l.shown then segs = segs + 1 end end
check(segs == 5 and spark.segs[4].endPoint[3] == pts[5].x and spark.segs[4].endPoint[4] == pts[5].y, "5 lines joining the 6 points")
check(spark.last.shown and spark.avgLine.shown, "a dot on the latest, a line at the average")
spark.scripts.OnEnter(spark)
check(E.TipText():find("Average | 3%.%d%ds") and E.TipText():find("Fastest / slowest | 2%.95s / 6%.00s"), E.TipText())
for _ = 1, 4 do E.Cast(15861, 3, 12212, 2) end
E.Advance(0.1)
check(spark.stats.n == 10 and #spark.pts == 10, "all 10 once the run is done")
-- a long run is averaged into buckets: at most one point per 3 pixels
E.Advance(400)
C_TradeSkillUI.CraftRecipe(15861, 600)
for _ = 1, 400 do E.Cast(15861, 0.5, 12212, 2) end
E.Advance(0.1)
check(#spark.pts <= math.floor(spark.w / 3) and spark.pts[1].first == 1 and spark.pts[1].last == 3,
  "600 crafts on " .. spark.w .. "px: 3 crafts a point, " .. #spark.pts .. " points so far")
-- the pulse: one trip from the start of the bar to the fill's edge per craft
local panel = UI.stovePanel
E.casting = true
E.Advance(0.1)
local x1 = panel.pulseX
E.Advance(0.25)
local x2 = panel.pulseX
local edge = panel.bar.value * panel.bar:GetWidth()
check(x1 and x2 and x2 > x1 + 10, "the pulse travels with the craft: " .. tostring(x1) .. " -> " .. tostring(x2))
check(x2 <= edge + 0.01 and panel.bar.pulse.shown, "it stays inside the fill (" .. x2 .. " <= " .. edge .. ")")
E.casting = false
E.Add(12212, 2)
E.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 15861)
E.Advance(0.1)
check(panel.pulseX < x1, "the craft landed: the next pulse starts again from the left (" .. panel.pulseX .. ")")
E.casting = true
E.Advance(0.45)
E.casting = false
E.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 15861)
E.Advance(0.05)
E.Advance(30)
E.NoErrors("sparkline")

-- /bf demo: a pretend run, nothing saved, and never on top of a real one
local crafts = L.Stats(stew).crafts
local real = Stove.Run()
check(real and not real.fake and not real.finished, "a real run (stopped, could still resume)")
SlashCmdList.BURGERFLIPPER("demo")
check(Stove.Run() == real and E.Last():find("cooking for real"), "the demo is refused: " .. E.Last())
E.Advance(400)
SlashCmdList.BURGERFLIPPER("demo")
E.Advance(8)
check(Stove.Run().fake and Stove.Run().finished, "demo run finished")
check(L.Stats(stew).crafts == crafts, "the demo isn't counted")
E.NoErrors("demo")

---------------------------------------------------------------------------
-- The countdown board (1.2.7): a big clock across the room; flashes at the end until the mouse moves

local CD = UI.Countdown
E.Cursor = nil
CD.StopFlash("test")
E.Advance(70)
local board = CD.Frame()
check(not (board and board:IsShown()), "nothing after the demo has gone quiet")
E.Add(12202, 10); E.Add(159, 10); E.Add(4536, 20)
E.Add(3685, 4); E.Add(2692, 4)   -- eggs and spices: something to cook next
C_TradeSkillUI.CraftRecipe(15861, 10)
E.casting = true
E.Advance(1)
board = CD.Frame()
check(board and board:IsShown() and board.name.text == "Jungle Stew", "the board shows the run")
check(board.count.text == "0/10" and board.clock.text:find("^%d+:%d%d$"), "crafts and the time left: " .. tostring(board.clock.text))
check(board.sub.text:find("then Curiously Tasty Omelet"), "and what's next: " .. tostring(board.sub.text))
for _ = 1, 10 do
  E.Take(12202, 1); E.Take(159, 1); E.Take(4536, 2)
  E.Cast(15861, 2, 12212, 2)
end
E.Advance(0.5)
check(Stove.Run().finished and CD.Flashing(), "done: flashing")
check(board.clock.text == "Done!" or board.clock.text == ns.Text("stoveDone"), "says done: " .. board.clock.text)
local f0 = E.flashes
check(f0 >= 1, "the taskbar icon blinked")
E.Advance(20)
check(CD.Flashing() and board:IsShown() and E.flashes > f0, "still flashing 20s later, blinking again (" .. E.flashes .. ")")
check(board.glow.alpha and board.glow.alpha > 0, "the board glows")
check(board.next.shown and E.Strip(board.next.label.text) == "Cook next: Curiously Tasty Omelet (4)", "Cook next on the board: " .. tostring(board.next.label.text))
E.cursor = { 300, 200 }
E.Advance(0.3)
check(not CD.Flashing() and board.glow.alpha == 0, "the mouse moved: the flashing stops")
check(board:IsShown(), "the board stays a while")
E.crafts = {}
R.SetCookingOpen(true)   -- (the cooking window is up; else the first click opens it)
board.next.scripts.OnClick(board.next)
check(E.crafts[1] and E.crafts[1].id == 3376 and E.crafts[1].n == 4, "Cook next cooks the omelets (a click)")
E.Take(3685, 4); E.Take(2692, 4)
E.Advance(70)

-- put away with its X, remembered; back with /bf clock
board.close.scripts.OnClick(board.close)
check(ns.S.countdown == false and not board:IsShown(), "the X puts it away and remembers")
E.Add(12202, 6); E.Add(159, 6); E.Add(4536, 12)
C_TradeSkillUI.CraftRecipe(15861, 6)
E.casting = true
E.Advance(1)
check(not board:IsShown(), "off: no board while cooking")
SlashCmdList.BURGERFLIPPER("clock")
check(ns.S.countdown == true and board:IsShown(), "/bf clock brings it back")
local mini = _G.BurgerFlipperFrame.miniStove
check(mini and mini.clockButton, "the stove has a Clock button")
mini.clockButton.scripts.OnClick(mini.clockButton)
check(ns.S.countdown == false and not board:IsShown(), "the stove's Clock button puts it away")
mini.clockButton.scripts.OnClick(mini.clockButton)
check(ns.S.countdown == true and board:IsShown(), "and brings it back")
-- dragged: the place is remembered
board:ClearAllPoints()
board:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -60)
board.scripts.OnDragStop(board)
check(ns.S.countdownPos and ns.S.countdownPos[1] == "TOPLEFT" and ns.S.countdownPos[2] == 40, "its place is remembered")
E.casting = false
E.Advance(30)
E.NoErrors("countdown")

io.write("stove tests passed\n")
