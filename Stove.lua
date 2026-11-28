-- The stove: follows a bulk cooking run (Create All, or a count of 122) and times it.
-- The smoothing:
--   * seconds per craft = the average so far, blended during warm-up with the last run's
--     average (or the cast time), measured at each craft so it doesn't creep between casts
--   * the bar is time-based and never moves backwards; the ETA counts down steadily and eases
--     toward the prediction instead of jumping after each cast
--   * an idle stop is noticed after 3s but the dead time isn't counted
--   * the same recipe again within 5 minutes carries on the same run
-- Runs are measured even when the stove isn't shown; the times feed the g/min numbers.
local _, ns = ...
local U, R, F, L, D = ns.U, ns.R, ns.F, ns.L, ns.DATA
local S = {}
ns.Stove = S

local IDLE_STOP = 3       -- no cast and no craft for this long = the run stopped
local WARMUP = 5          -- crafts before the run's own average takes over
local RESUME = 300        -- seconds after a stop in which the same recipe resumes the run
S.HIDE_DONE, S.HIDE_STOPPED = 4, 8

local run                 -- the current or last run
local hideAt              -- when the stove view folds away after a run ends

local function now() return GetTime() end

local function elapsed(r)
  return r.activeTime + (r.running and (now() - r.segmentStart) or 0)
end

local function castInfo()
  if not UnitCastingInfo then return end
  local _, _, _, startMS, endMS = UnitCastingInfo("player")
  if not startMS or U.IsSecret(startMS) or U.IsSecret(endMS) or endMS <= startMS then return end
  return startMS / 1000, endMS / 1000
end

local function perCraft(r)
  local prior = r.lastEach
  if not prior then
    local s, e = castInfo()
    if s then prior = e - s end
  end
  if r.done == 0 then return prior end
  local avg = r.craftedAt / r.done
  if prior and r.done < WARMUP then
    return (prior * (WARMUP - r.done) + avg * r.done) / WARMUP
  end
  return avg
end

local function barValue(r, each)
  if r.finished then return 1 end
  if r.total <= 0 then return 0 end
  local f = 0
  if r.running and each and each > 0 then
    f = math.max(0, math.min((elapsed(r) - r.craftedAt) / each, 0.98))
  end
  local target = math.min(1, (r.done + f) / r.total)
  local t = now()
  if not r.barShown then
    r.barShown = target
  elseif r.running then
    local dt = t - (r.barAt or t)
    r.barShown = math.max(r.barShown, r.barShown + (target - r.barShown) * math.min(1, dt * 6))
  end
  r.barAt = t
  return r.barShown
end

local function timeLeft(r, each)
  if not each then return nil end
  local target = math.max(0, each * (r.total - r.done) - (elapsed(r) - r.craftedAt))
  local t = now()
  if not r.shownLeft or not r.running then
    r.shownLeft = target
  else
    local dt = t - (r.shownAt or t)
    local shown = math.max(0, r.shownLeft - dt)
    local gap = target - shown
    if math.abs(gap) > 30 then shown = target            -- far off (the count changed): snap
    else shown = shown + gap * math.min(1, dt * 1.5) end
    r.shownLeft = shown
  end
  r.shownAt = t
  return r.shownLeft
end

---------------------------------------------------------------------------
-- What the window shows. state: "cooking" | "stopped" | "done"

function S.Run() return run end

function S.View()
  local r = run
  if not r then return nil end
  local each = perCraft(r)
  local v = {
    run = r, recipe = r.recipe, name = r.name, icon = r.icon, done = r.done, total = r.total,
    elapsed = elapsed(r), each = each, fake = r.fake,
    state = r.finished and "done" or (r.running and "cooking" or "stopped"),
  }
  v.frac = barValue(r, each)
  if not r.finished then v.left = timeLeft(r, each) end
  -- how far the craft in the pan is (0 when one lands, 1 when the next is due): the bar's pulse
  if r.running and each and each > 0 then
    v.craftFrac = math.max(0, math.min(1, (elapsed(r) - r.craftedAt) / each))
  end
  return v
end

-- Should the stove be on show? (a run going, or ended a few seconds ago)
function S.Visible()
  if not run then return false end
  if run.running then return true end
  return hideAt ~= nil
end

-- Hovering the stove holds it open.
function S.Hold()
  if hideAt then hideAt = math.max(hideAt, now() + 2) end
end

function S.Dismiss()
  hideAt = nil
  ns.Send("STOVE", "hide")
end

---------------------------------------------------------------------------
-- Driving: a hidden frame ticks while a run is going or about to fold away.

local driver = CreateFrame("Frame")
driver:Hide()
local acc = 0
driver:SetScript("OnUpdate", ns.Wrap(function(_, dt)
  acc = acc + (dt or 0)
  if acc < 0.05 then return end
  acc = 0
  S.Tick()
  if hideAt and not (run and run.running) and now() >= hideAt then
    hideAt = nil
    ns.Send("STOVE", "hide")
  end
  if not (run and run.running) and not hideAt then driver:Hide() end
  ns.Send("STOVE_TICK")
end))
S.driver = driver

local function ScheduleHide()
  local delay = run and (run.finished and S.HIDE_DONE or S.HIDE_STOPPED)
  hideAt = delay and (now() + delay) or nil
  driver:Show()
end

---------------------------------------------------------------------------
-- Runs

local function SoldSoFar(product) return L.SoldCount(product) end

-- Adds the crafts not yet counted in the lifetime stats.
local function Settle(r, gpm)
  if r.fake then return false end
  local add = r.done - (r.settled or 0)
  r.settled = r.done
  if add <= 0 then return false end
  return L.AddRun(r.recipe, add, elapsed(r), r.finished and gpm or nil)
end

function S.StartRun(recipeID, count, recipe)
  local r = recipe or R.ForSpell(recipeID)
  if not r then return end
  local t = now()
  local cur = run
  local same = cur and not cur.fake and cur.recipe == r
  if same and not cur.finished and (cur.running or (t - cur.stoppedAt) <= RESUME) then
    if not cur.running then cur.running, cur.segmentStart = true, t end
    cur.total = cur.done + count
    cur.lastActivity = t
    cur.barShown = nil   -- the total changed, so the bar may need to move back
    hideAt = nil
    driver:Show()
    ns.Log("info", "stove: resumed %s, now %d of %d", r.name, cur.done, cur.total)
    ns.Send("STOVE", "resume", cur)
    return cur
  end
  if count < (ns.S.stoveMin or 5) then
    ns.Log("debug", "craft %s x%d: under %d, not followed", r.name, count, ns.S.stoveMin or 5)
    return
  end
  if cur and not cur.finished then Settle(cur) end
  local id = recipeID or r.recipeID
  local each, measured = F.SecondsPerCraft(r)
  run = {
    recipe = r, recipeID = id, name = r.name, icon = U.ItemIcon(r.product),
    total = count, done = 0, craftedAt = 0, activeTime = 0, segmentStart = t, lastActivity = t,
    running = true, finished = false, stoppedAt = 0,
    lastEach = measured and each or nil,   -- a guess isn't used: the cast bar is better
    startCount = U.Count(r.product), startSold = SoldSoFar(r.product),
  }
  hideAt = nil
  driver:Show()
  ns.Log("info", "stove: %s x%d (recipe %s), %.2fs a craft known=%s", r.name, count, ns.Str(id), each, tostring(measured))
  ns.Send("STOVE", "start", run)
  return run
end

-- at: when it really stopped (an idle stop is noticed late; the dead time isn't counted)
function S.Pause(r, reason, at)
  if not r.running then return end
  at = math.max(at or now(), r.segmentStart)
  r.activeTime = r.activeTime + (at - r.segmentStart)
  r.running = false
  r.stoppedAt = at
  r.stopReason = reason
  if not r.fake then
    ns.Log("info", "stove: %s %s at %d of %d after %.1fs of cooking", r.name, r.finished and "finished" or ("stopped (" .. tostring(reason) .. ")"),
      r.done, r.total, r.activeTime)
  end
  ScheduleHide()
  ns.Send("STOVE", "stop", r)
end

-- Measures what the run really made (Master Chef included) once the bags have caught up.
local function MeasureMade(r)
  local product = r.recipe.product
  local made = U.Count(product) - r.startCount + (SoldSoFar(product) - r.startSold)
  local yield = R.Yield(r.recipe)
  if made >= r.done * yield * 0.9 and made <= r.done * (yield + 1) * 1.05 then
    L.AddMade(r.recipe, r.done, made)
    r.made = made
    -- the pantry counted Master Chef's average: now it knows
    if ns.Stock then
      ns.Stock.FoodCorrect(product, made - r.done * (yield + ns.F.Bonus() / 100), "counted after the run")
    end
    ns.Log("info", "stove: %s made %d from %d crafts (%.2f each)", r.name, made, r.done, made / r.done)
  else
    ns.Log("warn", "stove: %s counted %d made from %d crafts (yield %s): implausible, not recorded", r.name, made, r.done, ns.Str(yield))
  end
end

function S.Finish(r)
  r.finished = true
  S.Pause(r)
  local el = r.activeTime
  local each = r.done > 0 and el / r.done or nil
  local info = { each = each, seconds = el }
  if not r.fake then
    if each and r.recipeID and r.done >= 3 then ns.db.craftTimes[r.recipeID] = each end
    local d = F.Profit(r.recipe, true)
    if d.profit and el > 0 then
      info.profit = d.profit * r.done
      info.gpm = info.profit / (el / 60)
      info.rating = F.Rating(info.gpm * 60)
    end
    info.best = Settle(r, info.gpm)
    ns.Log("info", "stove: %s run %d crafts, %.2fs each, profit/min %s, new best=%s", r.name, r.done, each or 0,
      info.gpm and U.Plain(math.floor(info.gpm + 0.5)) or "?", tostring(info.best))
    ns.After(1.5, MeasureMade, r)
  end
  ns.Print(ns.Text("cookedChat", r.done, r.name, U.Duration(el), each and string.format("%.1fs", each) or "-"))
  ScheduleHide()
  ns.Send("COOKED", r, info)
  ns.Send("PRICES")   -- cook times feed the per-minute numbers
end

function S.OnCrafted(r)
  if not r.running then
    -- a craft arrived after we thought it stopped (slow server): pick it back up
    r.running, r.segmentStart = true, now()
    hideAt = nil
    driver:Show()
  end
  local prev = r.craftedAt
  r.done = r.done + 1
  r.craftedAt = elapsed(r)
  r.lastActivity = now()
  -- each craft's own time (cooking time only: a pause isn't in it), for the stove's sparkline
  r.times = r.times or {}
  r.times[r.done] = r.craftedAt - prev
  if r.done >= r.total then S.Finish(r) else ns.Send("STOVE", "craft", r) end
end

function S.Tick()
  local r = run
  if not r or not r.running or r.fake then return end
  if UnitCastingInfo and UnitCastingInfo("player") then r.lastActivity = now(); return end
  if now() - r.lastActivity > IDLE_STOP then S.Pause(r, "idle", r.lastActivity) end
end

local function Matches(r, spellID)
  if not r or r.fake or U.IsSecret(spellID) then return false end
  if r.recipeID then return spellID == r.recipeID end
  local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)
  return name ~= nil and name == r.name
end


---------------------------------------------------------------------------
-- A pretend run (/bf demo): shows the stove and the celebration without cooking.

local demoTicker
function S.Demo(r, crafts, every)
  r = r or R.Selected()[1] or R.All()[1]
  if not r then return end
  -- never on top of a real run (it would replace it)
  if run and not run.fake and (run.running or (not run.finished and now() - run.stoppedAt <= RESUME)) then
    ns.Log("info", "demo refused: a real run (%s %d/%d) is going", run.name, run.done, run.total)
    return false
  end
  if demoTicker then demoTicker:Cancel() end
  local t = now()
  run = { recipe = r, name = r.name, icon = U.ItemIcon(r.product), total = crafts or 12, done = 0,
          craftedAt = 0, activeTime = 0, segmentStart = t, lastActivity = t, running = true,
          finished = false, stoppedAt = 0, fake = true, lastEach = every or 0.5 }
  local mine = run
  hideAt = nil
  driver:Show()
  ns.Send("STOVE", "start", run)
  demoTicker = ns.Ticker(every or 0.5, function()
    if run ~= mine then demoTicker:Cancel(); return end
    S.OnCrafted(mine)
    if mine.finished then demoTicker:Cancel() end
  end)
end

---------------------------------------------------------------------------
-- Cooking from a ticket. The game only crafts for an addon while the cooking window is open,
-- so the first click opens it (C_TradeSkillUI.OpenTradeSkill) and the next one cooks
-- (C_TradeSkillUI.CraftRecipe). Both happen inside your click: nothing is crafted later on its own.

local COOKING_SKILL_LINE = 185

-- What the recipe needs that isn't there (e.g. "Cooking Fire"), as names; {} if all is met or
-- the game doesn't say.
function S.Missing(r)
  local out = {}
  local id = F.RecipeID(r)
  if not (id and C_TradeSkillUI and C_TradeSkillUI.GetRecipeRequirements) then return out end
  local ok, reqs = pcall(C_TradeSkillUI.GetRecipeRequirements, id)
  if ok and type(reqs) == "table" then
    for _, q in ipairs(reqs) do
      if type(q) == "table" and q.met == false and q.name then out[#out + 1] = q.name end
    end
  end
  return out
end

-- Returns "cooking", "opening" or false, and a few words for the status line.
function S.Cook(r, n)
  n = n or F.CraftableNow(r)
  local id = F.RecipeID(r)
  if n <= 0 then return false, "nothing to cook with: buy the spices first" end
  if not id then return false, "this recipe's spell isn't known yet: craft it once from the cooking window" end
  if run and run.running and not run.fake then return false, "the cauldron is busy" end
  if not R.cookingOpen then
    if not (C_TradeSkillUI and C_TradeSkillUI.OpenTradeSkill) then
      ns.Log("warn", "cook %s: no C_TradeSkillUI.OpenTradeSkill in this client", r.name)
      return false, "open your cooking window, then click Cook"
    end
    local ok, res = pcall(C_TradeSkillUI.OpenTradeSkill, COOKING_SKILL_LINE)
    ns.Log(ok and "info" or "warn", "cook %s: opening the cooking window (OpenTradeSkill(%d) %s)", r.name,
      COOKING_SKILL_LINE, ok and ("returned " .. ns.Str(res)) or ("failed: " .. tostring(res)))
    if not ok then return false, "couldn't open the cooking window: open it, then click Cook" end
    return "opening", "opening your cooking window: click Cook again"
  end
  local missing = S.Missing(r)
  if not (C_TradeSkillUI and C_TradeSkillUI.CraftRecipe) then return false, "this client can't craft for an addon" end
  local ok, err = pcall(C_TradeSkillUI.CraftRecipe, id, n)
  ns.Log(ok and "info" or "warn", "cook %s: CraftRecipe(%d, %d) %s%s", r.name, id, n, ok and "sent" or ("failed: " .. tostring(err)),
    #missing > 0 and (" (the game says it needs: " .. table.concat(missing, ", ") .. ")") or "")
  if not ok then return false, "the game wouldn't start it: " .. tostring(err) end
  if #missing > 0 then return "cooking", "needs " .. table.concat(missing, ", ") end
  return "cooking", string.format("cooking %d %s", n, r.name)
end

---------------------------------------------------------------------------
-- Cook all: every ticket you can cook, one after another, in the Kitchen's order. The game only
-- starts a craft for an addon inside your own click (or key, or macro: /bf cook), so it can't
-- chain them on its own: each dish takes one click, and the button always cooks the next.

local cookAll   -- { started = { [recipe key] = true }, at } while a round of cooking is going

-- What you can cook now, in the Kitchen's order: { {recipe, n} }
function S.CookList()
  local out = {}
  for _, e in ipairs(ns.V.Plan()) do
    local n = F.CraftableNow(e.recipe)
    if n > 0 then out[#out + 1] = { recipe = e.recipe, n = n } end
  end
  return out
end

-- The round so far: nil, or { finished, total, index } with the list you can still cook.
function S.CookAllState(list)
  if cookAll and time() - cookAll.at > 1800 then cookAll = nil end
  if not cookAll then return nil end
  list = list or S.CookList()
  local left, finished = {}, 0
  for _, c in ipairs(list) do left[c.recipe.key] = true end
  for key in pairs(cookAll.started) do if not left[key] then finished = finished + 1 end end
  return { finished = finished, total = finished + #list, index = finished + 1 }
end

-- Cooks the next ticket (from a click, a key or /bf cook). Returns like S.Cook.
function S.CookNext()
  local list = S.CookList()
  if #list == 0 then
    if cookAll then ns.Log("info", "cook all: nothing left to cook") end
    cookAll = nil
    return false, "nothing left to cook with what's in your bags"
  end
  local nxt = list[1]
  local res, msg = S.Cook(nxt.recipe, nxt.n)
  if res == "cooking" then
    cookAll = (S.CookAllState(list) and cookAll) or { started = {} }
    cookAll.started[nxt.recipe.key], cookAll.at = true, time()
    local st = S.CookAllState(list)
    ns.Log("info", "cook all: %d of %d, %s x%d", st.index, st.total, nxt.recipe.name, nxt.n)
    if list[2] then msg = msg .. string.format(". Next: %s (click again when this is done)", list[2].recipe.name) end
  end
  return res, msg
end

---------------------------------------------------------------------------
-- Hooks and events

if C_TradeSkillUI and C_TradeSkillUI.CraftRecipe then
  hooksecurefunc(C_TradeSkillUI, "CraftRecipe", ns.Wrap(function(recipeID, numCasts)
    if not ns.ready or type(recipeID) ~= "number" then return end
    R.lastCrafted = recipeID
    -- learn which recipe makes which food (also for recipes not in the data)
    if C_TradeSkillUI.GetRecipeSchematic then
      local ok, s = pcall(C_TradeSkillUI.GetRecipeSchematic, recipeID, false)
      if ok and type(s) == "table" and s.outputItemID and R.ByProduct(s.outputItemID) then
        ns.db.recipeIDs[s.outputItemID] = recipeID
      end
    end
    S.StartRun(recipeID, tonumber(numCasts) or 1)
  end))
end

if DoTradeSkill and GetTradeSkillInfo then
  hooksecurefunc("DoTradeSkill", ns.Wrap(function(index, repeatCount)
    if not ns.ready then return end
    local name = GetTradeSkillInfo(index)
    local r = name and R.Find(name)
    if r and r.name == name then S.StartRun(r.recipeID, tonumber(repeatCount) or 1, r) end
  end))
end

ns.OnUnit("UNIT_SPELLCAST_SUCCEEDED", "player", function(_, _, _, spellID)
  local r = run
  if r and not r.finished and Matches(r, spellID) then S.OnCrafted(r) end
end)

ns.OnUnit("UNIT_SPELLCAST_INTERRUPTED", "player", function(_, _, _, spellID)
  local r = run
  if r and r.running and not r.finished and Matches(r, spellID) then S.Pause(r, "interrupted") end
end)

ns.On("UPDATE_TRADESKILL_CAST_STOPPED", function()
  local r = run
  if not r or r.finished or r.fake then return end
  -- also fires as the last craft lands: give SUCCEEDED a moment to count it
  ns.After(0.5, function()
    if run == r and r.running and not r.finished and not (UnitCastingInfo and UnitCastingInfo("player")) then
      S.Pause(r, "stopped")
    end
  end)
end)
