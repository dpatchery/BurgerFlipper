-- The fun part: coin bursts, toasts, rubber stamps and pulses, all drawn inside the window.
-- Short (under 2s), never blocking (no mouse), and toned down by Settings > Celebrations:
--   "full"   coins, sparkles, pop-in toasts and stamps
--   "subtle" a quiet toast and a plain stamp, no flying coins
--   "off"    nothing (the chat line still says what happened)
local _, ns = ...
local U, UI = ns.U, ns.UI
local unpack = ns.unpack
local FX = {}
ns.FX = FX

local COINS = {
  "Interface\\MoneyFrame\\UI-GoldIcon",
  "Interface\\MoneyFrame\\UI-SilverIcon",
  "Interface\\MoneyFrame\\UI-CopperIcon",
}

local function Level() return ns.S and ns.S.celebrate or "full" end
local function On() return Level() ~= "off" and UI.frame and UI.frame:IsShown() end

-- Animation setters differ a little between clients: try each name.
local function Call(obj, names, ...)
  for _, name in ipairs(type(names) == "table" and names or { names }) do
    local f = obj[name]
    if type(f) == "function" and pcall(f, obj, ...) then return true end
  end
  return false
end

local function Alpha(ag, from, to, dur, delay)
  local a = ag:CreateAnimation("Alpha")
  Call(a, "SetFromAlpha", from); Call(a, "SetToAlpha", to)
  a:SetDuration(dur)
  if delay then a:SetStartDelay(delay) end
  return a
end

local function Move(ag, dx, dy, dur, delay, smooth)
  local m = ag:CreateAnimation("Translation")
  m:SetOffset(dx, dy)
  m:SetDuration(dur)
  if delay then m:SetStartDelay(delay) end
  if smooth then m:SetSmoothing(smooth) end
  return m
end

local function Scale(ag, from, to, dur, delay, smooth)
  local s = ag:CreateAnimation("Scale")
  if not Call(s, "SetScaleFrom", from, from) then Call(s, "SetFromScale", from, from) end
  if not Call(s, "SetScaleTo", to, to) then Call(s, "SetToScale", to, to) end
  s:SetDuration(dur)
  if delay then s:SetStartDelay(delay) end
  if smooth then s:SetSmoothing(smooth) end
  return s
end

---------------------------------------------------------------------------
-- A layer over the window for flying things.

local layer
local function Layer()
  if layer then return layer end
  layer = CreateFrame("Frame", nil, UI.frame)
  layer:SetAllPoints(UI.frame)
  layer:SetFrameLevel((UI.frame:GetFrameLevel() or 0) + 40)
  layer:EnableMouse(false)
  return layer
end

---------------------------------------------------------------------------
-- Bursts: coins (and theme sparkles) fly up and out of a frame, arc down and fade.

local pool = {}
local function Particle()
  for _, p in ipairs(pool) do if not p.busy then return p end end
  local p = { tex = Layer():CreateTexture(nil, "OVERLAY", nil, 7) }
  p.tex:Hide()
  pool[#pool + 1] = p
  return p
end

local function Fly(p, from, dx, dy, dur, size, texture, color)
  local t = p.tex
  p.busy = true
  if p.ag then p.ag:Stop() end
  p.ag = t:CreateAnimationGroup()   -- a fresh group: offsets differ every time
  t:SetTexture(texture)
  if color then t:SetVertexColor(unpack(color)) else t:SetVertexColor(1, 1, 1) end
  t:SetSize(size, size)
  t:ClearAllPoints()
  t:SetPoint("CENTER", from, "CENTER", math.random(-6, 6), math.random(-3, 3))
  t:SetAlpha(1)
  t:Show()
  Move(p.ag, dx, dy, dur * 0.55, nil, "OUT")
  Move(p.ag, dx * 0.15, -math.abs(dy) * 0.35 - 12, dur * 0.45, dur * 0.55, "IN")
  Alpha(p.ag, 1, 0, dur * 0.4, dur * 0.6)
  if math.random() < 0.5 then
    local r = p.ag:CreateAnimation("Rotation")
    Call(r, "SetDegrees", math.random(-200, 200))
    r:SetDuration(dur)
  end
  p.ag:SetScript("OnFinished", function() t:Hide(); p.busy = false end)
  p.ag:Play()
end

-- tier 1..4: how big the win was.
function FX.Burst(from, tier, sparklesOnly)
  if not On() or Level() ~= "full" then return end
  from = (from and from.IsVisible and from:IsVisible()) and from or UI.frame.logo or UI.frame
  tier = tier or 1
  local coins = sparklesOnly and 0 or ({ 6, 10, 15, 22 })[tier] or 6
  local sparkles = ({ 4, 6, 9, 14 })[tier] or 4
  local reach = 50 + tier * 18
  local sparkleColor = ns.Color("sparkle")
  local sparkleTex = ns.Tex("sparkle")
  for i = 1, coins + sparkles do
    local angle = math.rad(math.random(25, 155))
    local dist = reach * (0.5 + math.random() * 0.6)
    local dur = 0.8 + math.random() * 0.45
    if i <= coins then
      local coin = COINS[math.random(1, tier >= 3 and 1 or 3)]
      Fly(Particle(), from, math.cos(angle) * dist, math.sin(angle) * dist, dur, math.random(12, 17), coin)
    else
      Fly(Particle(), from, math.cos(angle) * dist * 0.8, math.sin(angle) * dist * 0.8, dur, math.random(10, 20), sparkleTex, sparkleColor)
    end
  end
end

---------------------------------------------------------------------------
-- Toasts: a banner over the top of the window. Big text (often money) and a line under it.

local toast
local function Toast()
  if toast then return toast end
  local t = UI.Panel(Layer(), "toast", "toastBorder", 14)
  t:SetSize(320, 58)
  t:EnableMouse(false)
  t.glow = UI.Tex(t, "BACKGROUND", "glow", "sparkle", -1)
  t.glow:SetPoint("TOPLEFT", -40, 30)
  t.glow:SetPoint("BOTTOMRIGHT", 40, -30)
  t.icon = t:CreateTexture(nil, "ARTWORK")
  t.icon:SetSize(34, 34)
  t.icon:SetPoint("LEFT", 12, 0)
  t.big = UI.Text(t, "huge", "good", "CENTER")
  t.big:SetPoint("TOP", 18, -8)
  t.small = UI.Text(t, "body", "text", "CENTER")
  t.small:SetPoint("TOP", t.big, "BOTTOM", 0, -3)
  t:Hide()
  toast = t
  return t
end

-- opts: { big, small, icon, color (theme key), tier, after (seconds to wait) }
local queueAt = 0   -- when the last queued toast is over
function FX.Toast(opts, slotted)
  if not On() then return end
  if not slotted then
    local now = GetTime()
    local start = math.max(now, queueAt)
    queueAt = start + 1.9
    if start - now > 0.05 then return ns.After(start - now, FX.Toast, opts, true) end
  end
  local t = Toast()
  local full = Level() == "full"
  local tier = opts.tier or 1
  t.big:SetFontObject(UI.Font(tier >= 3 and "huge" or "big"))
  UI.SetColor(t.big, opts.color or "good")
  t.big:SetText(opts.big or "")
  t.small:SetText(opts.small or "")
  t.icon:SetTexture(opts.icon)
  t.icon:SetShown(opts.icon ~= nil)
  local w = math.max(t.big:GetStringWidth() or 100, t.small:GetStringWidth() or 100) + (opts.icon and 90 or 50)
  t:SetSize(math.min(math.max(240, w), (UI.frame:GetWidth() or 680) - 40), 58)
  t:ClearAllPoints()
  t:SetPoint("TOP", UI.frame, "TOP", 0, UI.compact and 46 or -54)
  t.glow:SetShown(full and tier >= 2)
  if t.ag then t.ag:Stop() end
  t.ag = t:CreateAnimationGroup()
  Alpha(t.ag, 0, 1, 0.12)
  if full then Scale(t.ag, 0.7, 1, 0.2, nil, "OUT") end
  Alpha(t.ag, 1, 0, 0.35, 1.45)
  Move(t.ag, 0, 14, 0.35, 1.45, "IN")
  t.ag:SetScript("OnFinished", function() t:Hide() end)
  t:SetAlpha(1)
  t:Show()
  t.ag:Play()
end

---------------------------------------------------------------------------
-- Stamps: slammed onto a ticket ("DELIVERED", "STOCKED").

function FX.Stamp(target, text, color)
  if not On() or not target or not target:IsVisible() then return end
  local s = target.stamp
  if not s then
    s = CreateFrame("Frame", nil, target)
    s:SetSize(150, 60)
    s:SetPoint("CENTER", target, "CENTER", 10, 0)
    s:SetFrameLevel((target:GetFrameLevel() or 0) + 10)
    s:EnableMouse(false)
    s.tex = UI.Tex(s, "OVERLAY", "stamp", "stamp")
    s.tex:SetAllPoints()
    s.text = UI.Text(s, "stamp", "stamp", "CENTER")
    s.text:SetPoint("CENTER", 0, 0)
    -- tilted if this client can rotate both
    if s.text.SetRotation and s.tex.SetRotation then
      local ok = pcall(s.text.SetRotation, s.text, math.rad(-10))
      if ok then pcall(s.tex.SetRotation, s.tex, math.rad(-10)) end
    end
    target.stamp = s
  end
  s.tex.colorKey, s.text.colorKey = color or "stamp", color or "stamp"
  s.tex:SetVertexColor(unpack(ns.Color(s.tex.colorKey)))
  s.text:SetTextColor(unpack(ns.Color(s.text.colorKey)))
  s.text:SetText(text)
  if s.ag then s.ag:Stop() end
  s.ag = s:CreateAnimationGroup()
  if Level() == "full" then
    Scale(s.ag, 1.8, 1, 0.16, nil, "IN")
    Alpha(s.ag, 0, 1, 0.1)
  end
  Alpha(s.ag, 1, 0, 0.3, 1.3)
  s.ag:SetScript("OnFinished", function() s:Hide() end)
  s:SetAlpha(1)
  s:Show()
  s.ag:Play()
end

-- A finished ticket fades and slides off to the right after its stamp (it stays faded until
-- the window redraws it with something else).
function FX.SlideAway(target, delay)
  if not On() or not target or not target:IsVisible() then return end
  if target.slide then target.slide:Stop() end
  local ag = target:CreateAnimationGroup()
  target.slide = ag
  if Level() == "full" then Move(ag, 40, 0, 0.35, delay or 1.2, "IN") end
  Alpha(ag, 1, 0, 0.35, delay or 1.2)
  if ag.SetToFinalAlpha then pcall(ag.SetToFinalAlpha, ag, true) end
  ag:Play()
end

---------------------------------------------------------------------------
-- A soft flash on a frame (a station lighting up).

function FX.Pulse(target)
  if not On() or not target then return end
  local g = target.pulse
  if not g then
    g = UI.Tex(target, "OVERLAY", "glow", "sparkle")
    g:SetPoint("TOPLEFT", -14, 14)
    g:SetPoint("BOTTOMRIGHT", 14, -14)
    g:SetBlendMode("ADD")
    g:SetAlpha(0)
    target.pulse = g
  end
  if g.ag then g.ag:Stop() end
  g.ag = g:CreateAnimationGroup()
  Alpha(g.ag, 0, 0.8, 0.15)
  Alpha(g.ag, 0.8, 0, 0.5, 0.15)
  g.ag:SetScript("OnFinished", function() g:SetAlpha(0) end)
  g:SetAlpha(0)
  g.ag:Play()
end

---------------------------------------------------------------------------
-- What happened -> how it's celebrated.

local function Tier(copper)
  local g = (copper or 0) / 10000
  if g >= 50 then return 4 elseif g >= 10 then return 3 elseif g >= 1 then return 2 end
  return 1
end
FX.Tier = Tier

-- Food sold to a vendor: the biggest moment.
function FX.Sold(recipe, count, value, from, profit)
  local tier = Tier(math.max(0, profit or value))
  ns.Sound(tier >= 3 and "big" or "coin")
  FX.Burst(from, tier)
  FX.Toast({ big = profit and ns.Signed(profit) or ("+" .. U.Money(value)),
             small = ns.Text("toastSold", count, recipe.name) .. (profit and ("  (paid " .. U.Money(value) .. ")") or ""),
             icon = U.ItemIcon(recipe.product), tier = tier })
  -- the Kitchen tab slides the ticket away if that was all it had to do
  local ticket = from and (from.ticket or from)
  if ticket then FX.Stamp(ticket, ns.Text("stampSold")) end
  if UI.PulseStation then UI.PulseStation("counter") end
end

-- Mats bought.
function FX.Bought(e, ticket)
  ns.Sound("bought")
  if ticket then FX.Stamp(ticket, ns.Text("stampBought"), "accent2") end
  if UI.PulseStation then UI.PulseStation("pantry") end
end

-- A cooking run finished.
function FX.Cooked(run, info, from)
  local tier = info.profit and Tier(info.profit) or 1
  ns.Sound("cooked")
  FX.Burst(from, math.min(tier, 3), true)
  FX.Toast({ big = ns.Text("toastCooked"),
             small = ns.Text("toastCookedSub", run.done, run.name, U.Duration(info.seconds or 0),
               info.each and string.format("%.1fs", info.each) or "-"),
             icon = run.icon, color = "accent2", tier = tier })
  if info.best and info.gpm then
    ns.Sound("best")
    FX.Toast({ big = ns.Text("toastBest", run.name, U.Money(info.gpm)), small = "", icon = run.icon,
               color = "accent", tier = 3 })
  end
  if UI.PulseStation then UI.PulseStation("stove") end
end

-- Meat bought on the AH for a recipe you flip.
function FX.Meat(itemID, qty, total)
  ns.Sound("bought")
  FX.Toast({ big = ns.Text("toastMeat", qty, U.ItemName(itemID)), small = "-" .. U.Money(total),
             icon = U.ItemIcon(itemID), color = "text", tier = 1 })
  if UI.PulseStation then UI.PulseStation("market") end
end
