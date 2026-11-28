-- The countdown board: a big clock for the cooking run, readable from across the room.
--
--   * Shows while a run cooks (and the demo): the dish, crafts done, and the time left, large.
--   * When the run ends (finished or stopped) it flashes, and the game's taskbar icon blinks,
--     until you move the mouse. Then it offers the next dish: "Cook next" is a click, so the game
--     lets it craft (an addon can't start the next dish on its own).
--   * The X puts it away and remembers that (ns.S.countdown = false). It comes back with the
--     stove's Clock button, /bf clock, or Settings. Drag it anywhere: that's remembered too.
local _, ns = ...
local U, UI = ns.U, ns.UI
local Stove = ns.Stove
local C = {}
UI.Countdown = C

local W, H = 300, 156
local TASKBAR_EVERY = 8   -- seconds between taskbar blinks while flashing
local MOVED = 4           -- pixels the mouse has to move to stop the flashing
local LINGER = 60         -- seconds the board stays after the flashing stops (or a run ends quietly)

local board
local flash                -- { x, y (the mouse when it started), started, taskbarAt } while flashing
local quietSince           -- when the run ended and nothing needs you (flash over), for LINGER

function C.On() return ns.S.countdown ~= false end

local function Cursor()
  if not GetCursorPosition then return 0, 0 end
  local x, y = GetCursorPosition()
  return x or 0, y or 0
end

local function Blink()
  if FlashClientIcon then pcall(FlashClientIcon) end
end

---------------------------------------------------------------------------
-- The frame

local function SavePosition(f)
  local point, _, _, x, y = f:GetPoint(1)
  ns.S.countdownPos = { point or "CENTER", x or 0, y or 0 }
  ns.Log("debug", "countdown board moved to %s %d %d", tostring(point), U.Round(x or 0), U.Round(y or 0))
end

local function Place(f)
  f:ClearAllPoints()
  local p = ns.S.countdownPos
  if type(p) == "table" and p[1] then
    f:SetPoint(p[1], UIParent, p[1], p[2] or 0, p[3] or 0)
  else
    f:SetPoint("TOP", UIParent, "TOP", 0, -140)
  end
end

local function Build()
  local f = UI.Panel(UIParent, "panel", "panelBorder", 10, "BurgerFlipperCountdown")
  f:SetSize(W, H)
  f:SetFrameStrata("HIGH")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", ns.Wrap(function(self) self:StopMovingOrSizing(); SavePosition(self) end))
  Place(f)

  f.glow = UI.Fill(f, "BACKGROUND", "accent")
  f.glow:SetPoint("TOPLEFT", 4, -4)
  f.glow:SetPoint("BOTTOMRIGHT", -4, 4)
  f.glow:SetAlpha(0)

  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetSize(24, 24)
  f.icon:SetPoint("TOPLEFT", 10, -10)
  f.name = UI.Text(f, "heading", "heading")
  f.name:SetPoint("LEFT", f.icon, "RIGHT", 7, 0)
  f.name:SetWidth(W - 130)
  f.count = UI.Text(f, "small", "muted", "RIGHT")
  f.count:SetPoint("TOPRIGHT", -34, -15)
  f.count:SetWidth(70)

  f.close = UI.Button(f, "x", 20, 20, "secondary", "small")
  f.close:SetPoint("TOPRIGHT", -8, -8)
  UI.OnClick(f.close, function() C.SetOn(false) end)
  UI.Tip(f.close, "Put the clock away. The stove's Clock button, /bf clock or Settings brings it back.")

  f.clock = UI.Text(f, "clock", "text", "CENTER")
  f.clock:SetPoint("CENTER", 0, 4)
  f.clock:SetWidth(W - 20)

  f.sub = UI.Text(f, "small", "muted", "CENTER")
  f.sub:SetPoint("BOTTOM", 0, 14)
  f.sub:SetWidth(W - 24)

  f.next = UI.Button(f, "", W - 60, 26, "primary", "body")
  f.next:SetPoint("BOTTOM", 0, 10)
  f.next:Hide()
  UI.OnClick(f.next, function()
    C.StopFlash("cook next")
    local res, msg = Stove.CookNext()
    f.sub:SetText(msg or "")
    if UI.KitchenNote then UI.KitchenNote(msg, res and "text" or "warn") end
    C.Update()
  end)

  f:SetScript("OnUpdate", ns.Wrap(function(self, dt)
    self.acc = (self.acc or 0) + (dt or 0)
    if flash then
      local x, y = Cursor()
      if math.abs(x - flash.x) > MOVED or math.abs(y - flash.y) > MOVED then
        C.StopFlash("the mouse moved")
      else
        self.glow:SetAlpha(0.12 + 0.38 * math.abs(math.sin((GetTime() - flash.started) * 3)))
        if GetTime() - flash.taskbarAt >= TASKBAR_EVERY then flash.taskbarAt = GetTime(); Blink() end
      end
    end
    if self.acc >= 0.2 then self.acc = 0; C.Update() end
  end))
  f:Hide()
  ns.Log("info", "countdown board made (FlashClientIcon=%s)", tostring(FlashClientIcon ~= nil))
  return f
end

local function Board() board = board or Build(); return board end
C.Frame = function() return board end

---------------------------------------------------------------------------
-- Flashing

function C.StartFlash(why)
  local x, y = Cursor()
  flash = { x = x, y = y, started = GetTime(), taskbarAt = GetTime() }
  quietSince = nil
  Blink()
  ns.Log("info", "countdown: flashing (%s) until the mouse moves", tostring(why))
end

function C.StopFlash(why)
  if not flash then return end
  flash = nil
  quietSince = GetTime()
  if board then board.glow:SetAlpha(0) end
  ns.Log("info", "countdown: flashing stopped (%s)", tostring(why))
end

function C.Flashing() return flash ~= nil end

---------------------------------------------------------------------------
-- What it shows

local function NextDish(current)
  for _, c in ipairs(Stove.CookList()) do
    if c.recipe ~= current then return c end
  end
end

function C.Update()
  local v = Stove.View()
  local ended = v and v.state ~= "cooking"
  local show = C.On() and ns.S.stove ~= false and v ~= nil
    and (not ended or flash ~= nil or (quietSince and GetTime() - quietSince < LINGER))
  if not show then
    if board and board:IsShown() then board:Hide() end
    if not C.On() and flash then C.StopFlash("put away") end
    return
  end
  local f = Board()
  f:Show()
  f.icon:SetTexture(v.icon)
  f.name:SetText(v.name or "")
  f.count:SetText(string.format("%d/%d", v.done or 0, v.total or 0))
  if not ended then
    f.clock:SetText(v.left and U.Clock(v.left) or "--:--")
    UI.SetColor(f.clock, "text")
    local after = NextDish(v.recipe)
    f.sub:SetText(after and ("then " .. after.recipe.name .. (v.fake and "  (demo)" or "")) or (v.fake and "(demo)" or ""))
    f.sub:Show()
    f.next:Hide()
    return
  end
  local done = v.state == "done"
  f.clock:SetText(done and ns.Text("stoveDone") or (v.left and U.Clock(v.left) or "Stopped"))
  UI.SetColor(f.clock, done and "good" or "warn")
  local nxt = Stove.CookList()[1]
  local cur = Stove.Run()
  if nxt and not (cur and cur.running) then
    f.next:SetLabel("Cook next: " .. nxt.recipe.name .. " (" .. nxt.n .. ")")
    f.next:SetActive(true)
    f.next:Show()
    f.sub:Hide()
  else
    f.next:Hide()
    f.sub:SetText(done and "Nothing left to cook." or "Stopped: craft it again to carry on.")
    f.sub:Show()
  end
end

---------------------------------------------------------------------------
-- On / off

function C.SetOn(on)
  ns.S.countdown = on and true or false
  ns.Log("info", "countdown board %s", on and "on" or "off")
  if on then
    local v = Stove.View()
    if v and v.state ~= "cooking" and not flash then quietSince = GetTime() end   -- show the last run a while
    if not v then ns.Print("the clock shows up when you start cooking.") end
  end
  C.Update()
  if UI.Refresh then UI.Refresh() end
end

function C.Toggle() C.SetOn(not C.On()) end

---------------------------------------------------------------------------
-- Events

ns.Listen("STOVE", function(what, r)
  if what == "start" or what == "resume" then
    if flash then C.StopFlash("cooking again") end
    quietSince = nil
  elseif what == "stop" and r and C.On() and ns.S.stove ~= false then
    C.StartFlash(r.finished and "the run finished" or ("the run stopped: " .. tostring(r.stopReason)))
  end
  C.Update()
end)

ns.Listen("THEME", function() if board then C.Update() end end)
