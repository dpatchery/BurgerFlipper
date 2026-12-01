-- Kitchen tab: an order ticket per recipe with something to do (buy its mats, sell its food),
-- "Do all", and the stove (the cooking run in progress). At a vendor the tickets have Buy and
-- Sell buttons and Auto boxes; away from one they say what you can cook and what you carry.
local _, ns = ...
local U, UI, R, F, P, V, L = ns.U, ns.UI, ns.R, ns.F, ns.P, ns.V, ns.L
local Stove = ns.Stove
local unpack = ns.unpack

local TICKET_W, TICKET_H, GAP = 318, 120, 8
local STOVE_H = 76

---------------------------------------------------------------------------
-- The stove view: in the Kitchen tab (full) and in compact mode (compact).

-- The sparkline under the stove's bar: each craft's time, lined up with the bar (a craft sits
-- under the spot where it landed), higher = slower, a faint line at the average and a dot on
-- the latest. Long runs are averaged into buckets: at most one point per 3 pixels.
local SPARK_H = 12

local function Sparkline(v, bar, width)
  local s = CreateFrame("Frame", nil, v)
  s:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -2)
  s:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, -2)
  s:SetHeight(SPARK_H)
  s.w = width
  s.segs, s.dots = {}, {}
  s.avgLine = UI.Fill(s, "BACKGROUND", "divider")
  s.avgLine:SetHeight(1)
  s.last = UI.Fill(s, "OVERLAY", "accent")
  s.last:SetSize(3, 3)
  local canLine = type(s.CreateLine) == "function"

  local function Seg(i)
    local l = s.segs[i]
    if not l then
      if canLine then
        l = s:CreateLine(nil, "ARTWORK")
        l:SetThickness(1.5)
      else
        l = s:CreateTexture(nil, "ARTWORK")   -- no lines in this client: dots
        l:SetSize(2, 2)
      end
      s.segs[i] = l
    end
    return l
  end

  -- points = { {x, value, first, last craft} } for this run
  function s:Points(run)
    local times = run.times or {}
    local n, total = #times, math.max(run.total, #times)
    local per = math.max(1, math.ceil(total / math.max(2, math.floor(self.w / 3))))
    local pts = {}
    for first = 1, n, per do
      local last = math.min(first + per - 1, n)
      local sum = 0
      for i = first, last do sum = sum + times[i] end
      pts[#pts + 1] = { x = self.w * ((first - 1 + last) / 2) / total, v = sum / (last - first + 1), first = first, last = last }
    end
    return pts
  end

  function s:Draw(run)
    local times = run and run.times or {}
    local key = run and (tostring(run) .. ":" .. #times .. ":" .. run.total) or "none"
    if key == self.key then return end
    self.key = key
    for _, l in ipairs(self.segs) do l:Hide() end
    if #times < 2 then
      self.avgLine:Hide()
      self.last:Hide()
      self.stats = nil
      return
    end
    local pts = self:Points(run)
    local lo, hi, sum = math.huge, 0, 0
    for _, t in ipairs(times) do lo, hi, sum = math.min(lo, t), math.max(hi, t), sum + t end
    local avg = sum / #times
    self.stats = { n = #times, lo = lo, hi = hi, avg = avg }
    -- a little headroom: steady runs draw as a calm line, not magnified noise
    local span = math.max(hi - lo, avg * 0.15, 0.2)
    local base = (hi + lo) / 2 - span / 2
    local function Y(val) return 1.5 + U.Clamp((val - base) / span, 0, 1) * (SPARK_H - 3) end
    local c = ns.Color("bar")
    for i, p in ipairs(pts) do
      p.y = Y(p.v)
      if canLine then
        if i > 1 then
          local l = Seg(i - 1)
          l:SetColorTexture(c[1], c[2], c[3], 0.9)
          l:SetStartPoint("BOTTOMLEFT", self, pts[i - 1].x, pts[i - 1].y)
          l:SetEndPoint("BOTTOMLEFT", self, p.x, p.y)
          l:Show()
        end
      else
        local d = Seg(i)
        d:SetColorTexture(c[1], c[2], c[3], 0.9)
        d:ClearAllPoints()
        d:SetPoint("CENTER", self, "BOTTOMLEFT", p.x, p.y)
        d:Show()
      end
    end
    self.pts = pts
    local ya = Y(avg)
    self.avgLine:ClearAllPoints()
    self.avgLine:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", 0, ya)
    self.avgLine:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", 0, ya)
    self.avgLine:Show()
    local tail = pts[#pts]
    self.last:ClearAllPoints()
    self.last:SetPoint("CENTER", self, "BOTTOMLEFT", tail.x, tail.y)
    self.last:Show()
  end

  s:EnableMouse(true)
  s:SetScript("OnEnter", ns.Wrap(function(self)
    Stove.Hold()
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Each craft's time")
    local st = self.stats
    if st then
      GameTooltip:AddDoubleLine("Average", string.format("%.2fs", st.avg), 1, 1, 1, 1, 1, 1)
      GameTooltip:AddDoubleLine("Fastest / slowest", string.format("%.2fs / %.2fs", st.lo, st.hi), 1, 1, 1, 1, 1, 1)
      GameTooltip:AddLine("Higher is slower. Each craft sits under where it landed on the bar.", 0.7, 0.7, 0.7, true)
    else
      GameTooltip:AddLine("Shows after the second craft.", 0.7, 0.7, 0.7)
    end
    GameTooltip:Show()
  end))
  s:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return s
end
UI.Sparkline = Sparkline

function UI.StoveView(parent, w, compact)
  local v = CreateFrame("Frame", nil, parent)
  v:SetSize(w, compact and 42 or STOVE_H)
  v.compact = compact
  if not compact then
    v.bgPanel = UI.Panel(v, "panel", "panelBorder", 10)
    v.bgPanel:SetAllPoints()
    v.bgPanel:SetFrameLevel(math.max(0, (v:GetFrameLevel() or 1) - 1))
  end
  local pad = compact and 2 or 8
  v.icon = v:CreateTexture(nil, "ARTWORK")
  v.icon:SetSize(compact and 26 or 36, compact and 26 or 36)
  v.icon:SetPoint("TOPLEFT", pad, -pad)
  v.name = UI.Text(v, compact and "small" or "heading", "text")
  v.name:SetPoint("TOPLEFT", v.icon, "TOPRIGHT", 7, compact and 0 or -1)
  v.name:SetWidth(w - (compact and 150 or 230))
  v.clockButton = UI.Button(v, "Clock", 40, 16, "secondary", "tiny")
  v.clockButton:SetPoint("TOPRIGHT", v, "TOPRIGHT", -pad, -pad + 1)
  UI.OnClick(v.clockButton, function() if UI.Countdown then UI.Countdown.Toggle() end end)
  UI.Tip(v.clockButton, function()
    local on = UI.Countdown and UI.Countdown.On()
    GameTooltip:SetText(on and "Put the big clock away" or "Show the big clock")
    GameTooltip:AddLine("A large countdown for the run, readable across the room. It flashes when the run ends, "
      .. "until you move the mouse. Remembered; also /bf clock.", 1, 1, 1, true)
  end)
  UI.Skin(function() v.clockButton:SetStyle(UI.Countdown and UI.Countdown.On() and "primary" or "secondary") end)
  v.count = UI.Text(v, "small", "text", "RIGHT")
  v.count:SetPoint("TOPRIGHT", v.clockButton, "TOPLEFT", -6, -2)
  v.count:SetWidth(compact and 90 or 160)

  local bar = CreateFrame("StatusBar", nil, v)
  bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  bar:SetMinMaxValues(0, 1)
  bar:SetValue(0)
  bar:SetHeight(compact and 10 or 14)
  bar:SetPoint("TOPLEFT", v.icon, "TOPRIGHT", 7, compact and -15 or -18)
  bar:SetPoint("RIGHT", v, "RIGHT", -pad, 0)
  bar.bg = UI.Fill(bar, "BACKGROUND", "barBg")
  bar.bg:SetAllPoints()
  bar.spark = bar:CreateTexture(nil, "OVERLAY")
  bar.spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
  bar.spark:SetBlendMode("ADD")
  bar.spark:SetSize(14, compact and 22 or 30)
  bar.text = UI.Text(bar, "tiny", "text", "CENTER")
  bar.text:SetPoint("CENTER", 0, 0)
  -- the pulse: one glow per craft, running from the start of the bar to the fill's edge in time
  -- with the craft in the pan, so each pulse is one item cooked
  bar.pulse = UI.Tex(bar, "OVERLAY", "glow", "sparkle")
  bar.pulse:SetBlendMode("ADD")
  bar.pulse:SetSize(compact and 18 or 26, compact and 12 or 18)
  bar.pulse:Hide()
  v.bar = bar
  v.barW = w - 2 * pad - (compact and 26 or 36) - 7

  if not compact then
    v.spark = Sparkline(v, bar, w - 2 * pad - 36 - 7)
    v.line1 = UI.Text(v, "small", "muted")
    v.line1:SetPoint("TOPLEFT", v.spark, "BOTTOMLEFT", 0, -3)
    v.line2 = UI.Text(v, "small", "muted", "RIGHT")
    v.line2:SetPoint("TOPRIGHT", v.spark, "BOTTOMRIGHT", 0, -3)
    v.idle = UI.Text(v, "body", "muted", "LEFT")
    v.idle:SetPoint("LEFT", v.icon, "RIGHT", 10, 0)
    v.idle:SetPoint("RIGHT", -10, 0)
    v.idle:SetWordWrap(true)
  end

  v:EnableMouse(true)
  v:SetScript("OnEnter", ns.Wrap(function(self)
    Stove.Hold()
    local run = Stove.Run()
    if not run then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(run.name)
    GameTooltip:AddLine("Seconds per craft are measured from the run and saved: they set the per-minute numbers.", 1, 1, 1, true)
    if run.recipe and not run.fake then
      local d = F.Profit(run.recipe, true)
      if d.profit then GameTooltip:AddDoubleLine("This run is worth", ns.Signed(d.profit * run.total), 1, 0.82, 0, 1, 1, 1) end
    end
    GameTooltip:AddLine("Hovering keeps this open.", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end))
  v:SetScript("OnLeave", function() GameTooltip:Hide() end)

  function v:Update()
    self.clockButton:SetStyle(UI.Countdown and UI.Countdown.On() and "primary" or "secondary")
    local view = Stove.View()
    local live = view and Stove.Visible()
    if not compact then
      v.idle:SetShown(not live)
      v.bar:SetShown(live and true or false)
      v.name:SetShown(live and true or false)
      v.count:SetShown(live and true or false)
      v.line1:SetShown(live and true or false)
      v.line2:SetShown(live and true or false)
      v.spark:SetShown(live and true or false)
      if not live then
        local run = Stove.Run()
        local text = ns.Text("stoveCold", ns.S.stoveMin or 5)
        if run and run.finished and run.done > 0 then
          text = text .. "\n" .. ns.Paint(ns.Text("stoveLast", run.done, run.name, U.Duration(run.activeTime),
            string.format("%.1fs", run.activeTime / run.done)), "faint")
        end
        v.idle:SetText(text)
        v.icon:SetTexture(ns.Tex("stove"))
        v.icon:SetDesaturated(true)
        return
      end
    end
    if not view then return end
    v.icon:SetTexture(view.icon)
    v.icon:SetDesaturated(false)
    local state
    if view.state == "done" then state = ns.Text("stoveDone") .. " " .. view.name
    elseif view.state == "stopped" then state = ns.Paint(ns.Text("stoveStopped"), "warn")
    else state = ns.CookText(view.recipe, view.name) end
    v.name:SetText(state)
    local pct = view.total > 0 and math.floor(100 * view.done / view.total) or 0
    if compact then
      v.count:SetText(string.format("%d/%d  %s", view.done, view.total,
        view.left and ("~" .. U.Clock(view.left)) or ""))
    else
      v.count:SetText(string.format("%d / %d  (%d%%)", view.done, view.total, pct))
    end
    local frac = view.frac or 0
    bar:SetValue(frac)
    bar:SetStatusBarColor(unpack(ns.Color(view.state == "done" and "barDone" or (view.state == "stopped" and "barStopped" or "bar"))))
    bar.spark:ClearAllPoints()
    bar.spark:SetPoint("CENTER", bar, "LEFT", (bar:GetWidth() or 0) * frac, 0)
    bar.spark:SetShown(view.state == "cooking" and frac > 0 and frac < 1)
    local cf = view.state == "cooking" and view.craftFrac
    if cf then
      local bw = (bar:GetWidth() or 0) > 0 and bar:GetWidth() or v.barW
      local x = cf * frac * bw
      bar.pulse:ClearAllPoints()
      bar.pulse:SetPoint("CENTER", bar, "LEFT", x, 0)
      -- fades in off the start and out into the fill's edge
      bar.pulse:SetAlpha(math.min(1, cf * 8, (1 - cf) * 6) * 0.9)
      bar.pulse:Show()
      v.pulseX = x
    else
      bar.pulse:Hide()
      v.pulseX = nil
    end
    if not compact then
      v.spark:Draw(view.run)
      v.line1:SetText(string.format("Elapsed %s    %s each%s", ns.Paint(U.Clock(view.elapsed), "text"),
        ns.Paint(view.each and string.format("%.1fs", view.each) or "-", "text"), view.fake and "   (demo)" or ""))
      v.line2:SetText(view.state == "done" and "" or (view.left and (ns.Paint("~" .. U.Clock(view.left), "text") .. " left") or ""))
    end
  end
  return v
end

---------------------------------------------------------------------------
-- Tickets

local tickets = {}   -- visible tickets by recipe key, for the celebrations

function UI.TicketFor(recipe)
  local t = recipe and tickets[recipe.key]
  if t and t:IsVisible() and t.e and t.e.recipe == recipe then return t end
end

-- A ticket line: TAG  text ........ value [second] [button]
-- (second: the prep line's Cook while Buy is up, at a vendor beside the fire)
local TAG_X, TEXT_X = 10, 50          -- the tag column is 34 wide, then a gap before the text
local VALUE_RIGHT = TICKET_W - 66     -- right edge of the value (left of the button)
local SECOND_W = 56                   -- what a second button takes from the text

local function Line(t, y)
  local l = {}
  l.tag = UI.Text(t, "ink_tiny", "inkMuted")
  l.tag:SetPoint("TOPLEFT", t, "TOPLEFT", TAG_X, y)
  l.tag:SetWidth(TEXT_X - TAG_X - 6)
  l.text = UI.Text(t, "ink_small", "ink")
  l.text:SetPoint("TOPLEFT", t, "TOPLEFT", TEXT_X, y + 1)
  l.value = UI.Text(t, "ink_small", "ink", "RIGHT")
  l.value:SetPoint("TOPRIGHT", t, "TOPLEFT", VALUE_RIGHT, y + 1)
  l.value:SetWidth(80)
  l.button = UI.Button(t, "", 52, 18, "primary", "tiny")
  l.button:SetPoint("TOPRIGHT", t, "TOPRIGHT", -8, y + 4)
  l.t, l.y = t, y
  return l
end

-- Sets a line's tag and gives its text the room the value and button leave.
local function FitLine(l, tag)
  l.tag:SetText(tag)
  local value = l.value:GetText() or ""
  local right = (l.button:IsShown() or value ~= "") and VALUE_RIGHT or (TICKET_W - 10)
  if l.second and l.second:IsShown() then right = VALUE_RIGHT - SECOND_W end
  l.value:SetPoint("TOPRIGHT", l.t, "TOPLEFT", right, l.y + 1)
  local valueW = value ~= "" and ((l.value:GetStringWidth() or 40) + 8) or 0
  l.text:SetWidth(math.max(40, right - valueW - TEXT_X))
end

-- The order's profit at today's prices: the crafts you can still cook plus the food already
-- cooked (as crafts: food / made per craft). Cooking turns one into the other, so it holds
-- steady while you cook (a Master Chef extra nudges it up); selling the food clears it.
local function OrderProfit(e)
  local d = e.d
  if not d.profit or not d.made or d.made <= 0 then return nil end
  local cooked = (e.have or 0) / d.made
  if e.cookable <= 0 and cooked <= 0 then return nil end
  return d.profit * (e.cookable + cooked), cooked
end
UI.OrderProfit = OrderProfit

-- How long the ticket's order takes at the stove, in whole seconds: the crafts it can cook
-- times the seconds a craft (measured, or the guess until a run is timed).
local function CookSeconds(e)
  if e.delivered or e.selling or (e.cookable or 0) <= 0 then return 0 end
  return math.floor(e.cookable * (e.d.secs or 0) + 0.5)
end
UI.CookSeconds = CookSeconds

-- Every active ticket's cook time added up.
local function TotalCookSeconds(plan)
  local total = 0
  for _, e in ipairs(plan or {}) do total = total + CookSeconds(e) end
  return total
end
UI.TotalCookSeconds = TotalCookSeconds

-- A total cook time in whole minutes, rounded up: "96 min".
local function Minutes(s) return math.ceil(s / 60) .. " min" end
UI.CookMinutes = Minutes

-- Shift-click Cook all copies each dish's cook time for a timer of your own: its seconds plus
-- 10, rounded up to the next 10 (876 -> 890, 59 -> 70). Same order as Cook all.
local function PadSeconds(s) return math.ceil((s + 10) / 10) * 10 end
UI.PadSeconds = PadSeconds

local function CookTimesText(list)
  local out = {}
  for _, c in ipairs(list) do
    out[#out + 1] = tostring(PadSeconds(math.floor(c.n * F.SecondsPerCraft(c.recipe) + 0.5)))
  end
  return table.concat(out, ", ")
end
UI.CookTimesText = CookTimesText

-- An addon can't write the clipboard (CopyToClipboard is Blizzard's only), so the text goes in a
-- box, selected: Ctrl+C copies it and closes the box; Escape or Enter closes it.
local copyBox
local function ShowCopyBox(parent, text)
  if not copyBox then
    local f = UI.Panel(parent, "panel", "panelBorder", 10)
    f:SetSize(300, 76)
    f:SetPoint("CENTER", parent, "CENTER", 0, 30)
    f:SetFrameLevel(parent:GetFrameLevel() + 30)
    f:EnableMouse(true)
    f.label = UI.Text(f, "small", "text")
    f.label:SetPoint("TOPLEFT", 12, -10)
    f.label:SetWidth(276)
    f.label:SetWordWrap(true)
    f.label:SetText("Cook times, +10s and rounded up. Ctrl+C copies them; Escape closes.")
    local e = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    e:SetSize(266, 20)
    e:SetPoint("TOPLEFT", 20, -42)
    e:SetAutoFocus(false)
    e:SetFontObject(UI.Font("body"))
    e:SetScript("OnEscapePressed", ns.Wrap(function() f:Hide() end))
    e:SetScript("OnEnterPressed", ns.Wrap(function() f:Hide() end))
    e:SetScript("OnTextChanged", ns.Wrap(function(self, user)   -- typing can't change it
      if user then self:SetText(f.text); self:HighlightText() end
    end))
    e:SetScript("OnKeyDown", ns.Wrap(function(_, key)
      if key == "C" and IsControlKeyDown and IsControlKeyDown() then
        ns.Log("info", "cook times copied: %s", f.text)
        ns.After(0.1, function()
          f:Hide()
          UI.KitchenNote("Cook times copied: " .. f.text, "good")
        end)
      end
    end))
    f.edit = e
    copyBox = f
  end
  copyBox.text = text
  copyBox.edit:SetText(text)
  copyBox:Show()
  copyBox.edit:SetFocus()
  copyBox.edit:HighlightText()
  ns.Log("debug", "cook times to copy: %s", text)
  return copyBox
end
UI.ShowCopyBox = ShowCopyBox

local function MakeTicket(parent)
  local t = UI.Paper(parent, TICKET_W, TICKET_H)
  t:EnableMouse(true)
  t.icon = t:CreateTexture(nil, "ARTWORK")
  t.icon:SetSize(28, 28)
  t.icon:SetPoint("TOPLEFT", 9, -9)
  t.title = UI.Text(t, "ink_heading", "ink")
  t.title:SetPoint("TOPLEFT", t.icon, "TOPRIGHT", 7, -1)
  t.title:SetWidth(200)
  t.sub = UI.Text(t, "ink_tiny", "inkMuted")
  t.sub:SetPoint("TOPLEFT", t.title, "BOTTOMLEFT", 0, -3)
  t.sub:SetWidth(240)
  t.rating = UI.Rating(t, 12)
  t.rating:SetPoint("TOPRIGHT", -9, -11)
  t.buy = Line(t, -46)
  t.buy.second = UI.Button(t, "", 52, 18, "secondary", "tiny")
  t.buy.second:SetPoint("TOPRIGHT", t.buy.button, "TOPLEFT", -4, 0)
  t.buy.second:Hide()
  t.note = UI.Text(t, "ink_tiny", "inkWarn")
  t.note:SetPoint("TOPLEFT", t, "TOPLEFT", TEXT_X, -61)
  t.note:SetWidth(TICKET_W - TEXT_X - 10)
  -- hover the note for all of it, when it had to be cut (it stops short of the Buy/Cook button)
  t.noteHit = CreateFrame("Frame", nil, t)
  t.noteHit:SetPoint("TOPLEFT", t.note, "TOPLEFT", 0, 1)
  t.noteHit:SetSize(VALUE_RIGHT - TEXT_X - 4, 12)
  t.noteHit:EnableMouse(true)
  t.noteHit:Hide()
  UI.Tip(t.noteHit, function(self) GameTooltip:SetText(self.full or "", 1, 1, 1, 1, true) end)
  t.sell = Line(t, -76)
  t.sellButton = t.sell.button
  t.sellButton.ticket = t
  t.autoBuy = UI.Check(t, "Auto-buy", nil, nil, "ink", "ink_tiny")
  t.autoBuy:SetPoint("TOPLEFT", t, "TOPLEFT", 36, -92)
  t.autoSell = UI.Check(t, "Auto-sell", nil, nil, "ink", "ink_tiny")
  t.autoSell:SetPoint("TOPLEFT", t, "TOPLEFT", 136, -92)
  t.worth = UI.Text(t, "ink_tiny", "inkMuted", "RIGHT")
  t.worth:SetPoint("TOPRIGHT", t, "TOPRIGHT", -10, -97)
  t.worth:SetWidth(120)
  UI.Tip(t.autoBuy, function(self)
    local name = self.recipe and self.recipe.name or "this recipe"
    GameTooltip:SetText("Auto-buy")
    GameTooltip:AddLine("Buy the spices and other supplies for " .. name .. " without asking, whenever you open a vendor that sells them.", 1, 1, 1, true)
    GameTooltip:AddLine("Resets when you log out or /reload.", 0.7, 0.7, 0.7, true)
  end, "ANCHOR_RIGHT")
  UI.Tip(t.autoSell, function(self)
    local name = self.recipe and self.recipe.name or "this recipe"
    GameTooltip:SetText("Auto-sell")
    GameTooltip:AddLine("Sell " .. name .. " without asking when you open a vendor, and what you cook while you're there.", 1, 1, 1, true)
    GameTooltip:AddLine("Resets when you log out or /reload.", 0.7, 0.7, 0.7, true)
  end, "ANCHOR_RIGHT")
  t:SetScript("OnEnter", ns.Wrap(function(self)
    local e = self.e
    if not e then return end
    UI.RecipeTooltip(self, e.d)
    -- what you paid: the batches, oldest (used first) first
    for _, p in ipairs(e.d.parts) do
      local lots = (not p.vendor) and ns.Stock.Describe(p.id) or {}
      if #lots > 0 then
        GameTooltip:AddLine(U.ItemName(p.id) .. " bought: " .. table.concat(lots, ", "), 0.7, 0.7, 0.7, true)
      end
    end
    GameTooltip:Show()
    -- with food already cooked, the order is more than "the N you can cook"
    local order = OrderProfit(e)
    if order and (e.have or 0) > 0 then
      GameTooltip:AddDoubleLine(string.format("This order (%d to cook + %d cooked)", e.cookable, e.have), ns.Signed(order),
        1, 0.82, 0, 1, 1, 1)
      GameTooltip:Show()
    end
  end))
  t:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return t
end

local function Names(list)
  local parts = {}
  for _, it in ipairs(list) do parts[#parts + 1] = it.qty .. " " .. U.ItemName(it.id) end
  return table.concat(parts, ", ")
end

-- "Dragonbreath Chili" / "Dragonbreath Chili and Hot Wolf Ribs" / "Chili, Ribs and 2 more"
local function Recipes(names)
  if #names <= 2 then return table.concat(names, " and ") end
  return names[1] .. ", " .. names[2] .. " and " .. (#names - 2) .. " more"
end

-- A mat this ticket shares with others: one note for the first, "+ N" for the rest.
local function SharedNote(list, key)
  local first = list[1]
  if not first then return nil end
  local names = {}
  for _, it in ipairs(list) do if #it.with > 0 then names[#names + 1] = U.ItemName(it.id) end end
  if #names == 0 then return nil end
  if key == "sharedShort" then   -- the note, a shorter one if that won't fit, the whole of it for the tooltip
    local mat = U.ItemName(first.id)
    return ns.Text(key, first.qty, mat, Recipes(first.with)), ns.Text("sharedShorter", first.qty, mat),
      ns.Text("sharedTip", mat, table.concat(first.with, ", "), first.qty)
  end
  return ns.Text(key, table.concat(names, " and "))
end

-- The warning under the Buy/Cook line: one line, so a shorter form when it won't fit, and the
-- whole of it on hover when it's shortened or still cut off.
local function SetNote(t, full, short, tip)
  local fs = t.note
  fs:SetText(full or "")
  local width = fs:GetWidth() or 0
  local cut = full and width > 0 and (fs:GetStringWidth() or 0) > width
  if cut and short then
    fs:SetText(short)
    cut = (fs:GetStringWidth() or 0) > width
    tip = tip or full
  end
  t.noteHit.full = tip or full
  t.noteHit:SetShown(full ~= nil and (cut or tip ~= nil))
end

-- Makes a button Cook: as many as the meat and supplies in your bags allow (nothing to cook:
-- hidden). Returns how many.
local function CookButton(button, r, busy)
  local can = F.CraftableNow(r)
  if can <= 0 then button:Hide(); return 0 end
  local cur = Stove.Run()
  local cooking = cur and cur.running and not cur.fake
  button:SetLabel(cooking and "Cooking" or (R.cookingOpen and ("Cook " .. can) or "Cook"))
  button:SetActive(not cooking and not busy)
  button:SetScript("OnClick", nil)
  UI.OnClick(button, function()
    local res, msg = Stove.Cook(r, can)
    UI.KitchenNote(msg, res and "text" or "warn")
  end)
  UI.Tip(button, function()
    GameTooltip:SetText("Cook " .. can .. " " .. r.name)
    GameTooltip:AddLine("As many as the meat and supplies in your bags allow"
      .. (V.IsOpen() and ", without buying more first." or "."), 1, 1, 1, true)
    if not R.cookingOpen then
      GameTooltip:AddLine("The game only lets an addon cook while your cooking window is open: this click opens it, "
        .. "the next one starts cooking.", 1, 1, 1, true)
    end
    local missing = Stove.Missing(r)
    if #missing > 0 then GameTooltip:AddLine("Needs: " .. table.concat(missing, ", "), 1, 0.5, 0.3, true) end
  end)
  button:Show()
  return can
end

-- A ticket whose food is being sold, or was just sold and has nothing left to do (stamped,
-- then it slides away).
local function FillDelivered(t, e)
  local info = e.delivered
  if info then
    t.sub:SetText(ns.Text("ticketDelivered", info.count, U.Money(info.value)))
  else
    local job = V.Job()
    t.sub:SetText(ns.Text("statusSelling", e.recipe.name, job and job.done or 0, job and job.total or 0))
  end
  for _, l in ipairs({ t.buy, t.sell }) do
    if l.second then l.second:Hide() end
    l.tag:SetText(""); l.text:SetText(""); l.value:SetText(""); l.button:Hide()
  end
  t.note:SetText("")
  t.noteHit:Hide()
  t.worth:SetText("")
  t.autoBuy:Hide()
  t.autoSell:Hide()
  if info and not info.slid then
    info.slid = true
    ns.FX.SlideAway(t, 1.0)
  end
end

local function FillTicket(t, e)
  local r, d = e.recipe, e.d
  local atVendor = V.IsOpen()
  local busy = V.Job() ~= nil
  if t.e ~= e and t.slide and not e.delivered then
    t.slide:Stop()
    t:SetAlpha(1)
  end
  t.e = e
  tickets[r.key] = t
  t.icon:SetTexture(U.ItemIcon(r.product))
  t.title:SetText(r.name)
  t.rating:Set(d.rating)
  if e.delivered or e.selling then return FillDelivered(t, e) end
  t.autoBuy:Show()
  t.autoSell:Show()
  local secs = CookSeconds(e)
  local timing = secs > 0 and string.format("%.1fs x %d = %ds", d.secs, e.cookable, secs)
    or string.format("%.1fs each", d.secs or 0)
  if d.profit then
    t.sub:SetText((d.profit >= 0 and "+" or "-") .. U.Money(math.abs(U.Round(d.profit))) .. " a craft  -  " .. timing)
  else
    t.sub:SetText("no price yet: check the Market tab")
  end

  -- buy / cook line
  local b, note, noteShort, noteTip = e.buy, nil, nil, nil
  local bl = t.buy
  local buyTag = "COOK"
  if atVendor and b and b.crafts > 0 then
    buyTag = "BUY"
    bl.text:SetText(Names(b.items))
    bl.value:SetText(U.Money(b.cost))
    bl.button:SetLabel("Buy")
    bl.button:SetActive(not busy)
    bl.button:SetScript("OnClick", nil)
    UI.OnClick(bl.button, function() V.Buy(e) end)
    UI.Tip(bl.button, function()
      GameTooltip:SetText("Buy " .. Names(b.items) .. " for " .. U.Money(b.cost))
      GameTooltip:AddLine("Enough to cook " .. b.crafts .. " " .. r.name .. ".", 1, 1, 1, true)
      for _, it in ipairs(b.items) do
        if #it.with > 0 then
          GameTooltip:AddLine(U.ItemName(it.id) .. ": what all your tickets need together, less what you carry, so you can "
            .. "cook " .. r.name .. " and " .. Recipes(it.with) .. " in any order.", 0.7, 0.7, 0.7, true)
        end
      end
    end)
    bl.button:Show()
    note = SharedNote(b.items, "sharedBuy")
    CookButton(bl.second, r, busy)
  else
    bl.second:Hide()
    local needs = e.needs or {}
    local can = F.CraftableNow(r)
    if #needs > 0 then
      bl.text:SetText((can > 0 and string.format("Mats for %d of %d", can, e.cookable) or ("Meat for " .. e.cookable))
        .. "  -  needs " .. Names(needs))
    elseif e.cookable > 0 then
      bl.text:SetText("Can cook " .. e.cookable .. "  -  mats in your bags")
      note, noteShort, noteTip = SharedNote(e.shared or {}, "sharedShort")
    else
      bl.text:SetText("No meat in your bags")
    end
    bl.value:SetText("")
    CookButton(bl.button, r, busy)
  end
  if atVendor and b and b.limit then
    note = b.limit == "bag space" and ns.Text("shortRoom", b.crafts, b.wanted)
      or ns.Text("shortfall", b.crafts, b.wanted, b.limit)   -- (more pressing than a shared mat)
    noteShort, noteTip = nil, nil
  end
  if atVendor and e.missing then
    local m = ns.Text("notSoldHere", table.concat(e.missing, ", "))
    note = note and (note .. ". " .. m) or m
    noteShort = noteShort and (noteShort .. ". " .. m)
    noteTip = noteTip and (noteTip .. " " .. m .. ".")
  end
  SetNote(t, note, noteShort, noteTip)
  FitLine(bl, buyTag)

  -- sell line (the ticket's title already names the food)
  local sl = t.sell
  if e.sell then
    sl.text:SetText(e.sell.count .. " in your bags")
    sl.value:SetText(e.sell.value and U.Money(e.sell.value) or "?")
    sl.button:SetLabel("Sell")
    sl.button:SetActive(atVendor and not busy)
    sl.button:SetScript("OnClick", nil)
    UI.OnClick(sl.button, function() V.Sell(e) end)
    UI.Tip(sl.button, atVendor and ("Sell all " .. e.sell.count .. " " .. r.name .. " for " .. U.Money(e.sell.value) .. ". Nothing else is sold.")
      or "Selling happens at a vendor.")
    sl.button:Show()
  else
    sl.text:SetText(e.cookable > 0 and "Nothing cooked yet" or "-")
    sl.value:SetText("")
    sl.button:Hide()
  end
  FitLine(sl, "SELL")

  -- auto boxes (session only)
  local a = V.Auto(r.key)
  t.autoBuy.recipe, t.autoSell.recipe = r, r
  t.autoBuy:SetChecked(a.buy and true or false)
  t.autoSell:SetChecked(a.sell and true or false)
  t.autoBuy:SetScript("OnClick", ns.Wrap(function(cb)
    local on = cb:GetChecked() and true or false
    ns.Sound(on and "check" or "uncheck")
    V.Auto(r.key).buy = on or nil
  end))
  t.autoSell:SetScript("OnClick", ns.Wrap(function(cb)
    local on = cb:GetChecked() and true or false
    ns.Sound(on and "check" or "uncheck")
    V.Auto(r.key).sell = on or nil
  end))
  local order = OrderProfit(e)
  t.worth:SetText(order and ns.Text("ticketOrder", ns.Signed(order, true, true)) or "")
end

---------------------------------------------------------------------------
-- The tab

local doneAt = 0
ns.Listen("JOB", function(job, why)
  if job == nil and why ~= "cancelled" then doneAt = GetTime() end
end)

-- A short note in the Kitchen's status line (what a Cook click did).
local note, noteColor, noteAt = nil, nil, 0
function UI.KitchenNote(text, color)
  note, noteColor, noteAt = text, color, GetTime()
  UI.Refresh()
end

-- A ticket keeps its place while its food is being sold (the last stack goes a step before the
-- job ends), and after the sale it stays, stamped, until it has slid away.
local recent = {}    -- [recipe key] = { at, count, value, index }: just sold
local selling = {}   -- [recipe key] = where its ticket was when the selling started
local DELIVERED_FOR = 1.6

local function PlanIndex(r)
  local k = UI.tabs.kitchen and UI.tabs.kitchen.obj
  for i, e in ipairs(k and k.plan or {}) do if e.recipe == r then return i end end
end

ns.Listen("JOB", function(job)
  if job and job.kind == "sell" and job.recipe and not selling[job.recipe.key] then
    selling[job.recipe.key] = PlanIndex(job.recipe) or 1
  elseif not job then
    ns.After(0.5, function() if not V.Job() then wipe(selling) end end)
  end
end)

ns.Listen("SOLD", function(r, count, value)
  recent[r.key] = { at = GetTime(), count = count, value = value, index = selling[r.key] or PlanIndex(r) }
  selling[r.key] = nil
  ns.After(DELIVERED_FOR + 0.1, function() UI.Refresh() end)
end)

local function Present(plan, r)
  for _, e in ipairs(plan) do if e.recipe == r then return true end end
  return false
end

local function AddDelivered(plan)
  local now = GetTime()
  for key, info in pairs(recent) do
    local r = R.Get(key)
    if now - info.at > DELIVERED_FOR or not r then
      recent[key] = nil
    elseif not Present(plan, r) then
      table.insert(plan, math.min(info.index or (#plan + 1), #plan + 1),
        { recipe = r, d = F.Profit(r, true), have = 0, cookable = 0, delivered = info })
    end
  end
  local job = V.Job()
  local r = job and job.kind == "sell" and job.recipe
  if r and selling[r.key] and not Present(plan, r) then
    table.insert(plan, math.min(selling[r.key], #plan + 1),
      { recipe = r, d = F.Profit(r, true), have = 0, cookable = 0, selling = true })
  end
  return plan
end

UI.AddTab("kitchen", 2, function(panel)
  local tab = {}
  local area = CreateFrame("Frame", nil, panel)
  area:SetPoint("TOPLEFT", 0, -6)
  area:SetSize(UI.W - 20, 2 * (TICKET_H + GAP))
  area:EnableMouseWheel(true)
  tab.area = area
  tab.offset = 0
  tab.cards = {}
  for i = 1, 4 do
    local t = MakeTicket(area)
    local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
    t:SetPoint("TOPLEFT", area, "TOPLEFT", col * (TICKET_W + 16) + 2, -row * (TICKET_H + GAP) - 4)
    t:Hide()
    tab.cards[i] = t
  end
  tab.more = UI.Text(panel, "tiny", "muted", "RIGHT")
  tab.more:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", -4, -2)
  area:SetScript("OnMouseWheel", ns.Wrap(function(_, delta)
    tab.offset = tab.offset - delta * 2
    tab:Layout()
  end))

  tab.empty = UI.Text(panel, "body", "muted", "CENTER")
  tab.empty:SetPoint("TOP", 0, -100)
  tab.empty:SetWidth(UI.W - 80)
  tab.empty:SetWordWrap(true)

  tab.stove = UI.StoveView(panel, UI.W - 20, false)
  tab.stove:SetPoint("BOTTOMLEFT", 0, 0)
  UI.stovePanel = tab.stove

  function tab:Layout()
    local list = self.plan or {}
    local maxOff = math.max(0, #list - 4)
    if maxOff % 2 == 1 then maxOff = maxOff + 1 end
    self.offset = math.max(0, math.min(self.offset, maxOff))
    wipe(tickets)
    for i, t in ipairs(self.cards) do
      local e = list[self.offset + i]
      if e then
        FillTicket(t, e)
        t:Show()
      else
        if t.slide then t.slide:Stop() end
        t:SetAlpha(1)
        t.e = nil
        t:Hide()
      end
    end
    local hidden = #list - 4
    self.more:SetText(hidden > 0 and string.format("%d more: scroll", hidden) or "")
  end

  function tab:Refresh()
    self.plan = AddDelivered(V.Plan())
    self:Layout()
    local n = #self.plan
    self.empty:SetShown(n == 0)
    if n == 0 then
      local _, forCook = R.Shopping()
      self.empty:SetText(#R.Selected() == 0 and (forCook and ns.Text("kitchenForCook", forCook)
          or (R.KnowsCooking() and ns.Text("nextNone") or ns.Text("noCooking")))
        or (V.IsOpen() and ns.Text("kitchenIdle") or ns.Text("kitchenEmpty") .. "\n" .. ns.Paint(UI.NextText(), "faint")))
    end
    self.stove:Update()
  end

  function tab:Footer()
    local job = V.Job()
    local atVendor = V.IsOpen()
    local status, color
    if job then
      local name = job.recipe and job.recipe.name or ""
      status = ns.Text(job.kind == "sell" and "statusSelling" or "statusBuying", name, job.done or 0, job.total or 0)
      color = "warn"
    elseif note and GetTime() - noteAt < 6 then
      status, color = note, noteColor
    elseif GetTime() - doneAt < 4 then
      status, color = ns.Text("statusDone"), "good"
    end
    -- otherwise nothing: the tickets and the stove say it (the line is only for what you just did)
    UI.FooterStatus(status, color)
    -- every ticket's cook time, beside Cook all
    local total, n = 0, 0
    for _, e in ipairs(self.plan or {}) do
      local s = CookSeconds(e)
      if s > 0 then total, n = total + s, n + 1 end
    end
    UI.FooterNote(n > 0 and ("Cook time: " .. Minutes(total)) or nil, function()
      GameTooltip:SetText("Cook time: " .. Minutes(total))
      GameTooltip:AddLine(string.format("Every ticket's order (%d %s, %ds): the crafts each can cook times its "
        .. "seconds a craft. Your own timed runs replace the guess.", n, n == 1 and "ticket" or "tickets", total), 1, 1, 1, true)
    end)
    -- Cook all: one click a dish, the next ticket each time
    local list = Stove.CookList()
    local cur = Stove.Run()
    local cooking = cur and cur.running and not cur.fake
    local st = Stove.CookAllState(list)
    local label = cooking and "Cooking..."
      or (st and #list > 0 and string.format("Cook next (%d/%d)", st.index, st.total))
      or (#list > 0 and string.format("Cook all (%d)", #list)) or "Cook all"
    UI.FooterButton(2, {
      label = label, style = atVendor and "secondary" or "primary",
      active = not cooking and not job and #list > 0,
      onClick = function()
        local res, msg = Stove.CookNext()
        UI.KitchenNote(msg, res and "text" or "warn")
      end,
      onShiftClick = function()
        local now = Stove.CookList()
        if #now == 0 then return UI.KitchenNote("Nothing to cook with what's in your bags.", "warn") end
        ShowCopyBox(self.area, CookTimesText(now))
      end,
      tip = function()
        GameTooltip:SetText("Cook all")
        if #list == 0 then
          GameTooltip:AddLine("Nothing to cook with what's in your bags.", 1, 1, 1, true)
        end
        local total = 0
        for i, c in ipairs(list) do
          local each = F.SecondsPerCraft(c.recipe)
          local s = math.floor(c.n * each + 0.5)
          total = total + s
          GameTooltip:AddDoubleLine((i == 1 and "Next: " or "Then: ") .. c.recipe.name, string.format("%d  (%ds)", c.n, s),
            1, 1, 1, 1, 1, 1)
        end
        if #list > 1 then GameTooltip:AddDoubleLine("All", Minutes(total), 1, 0.82, 0, 1, 1, 1) end
        if #list > 0 then
          GameTooltip:AddLine("Shift-click: copy each dish's cook time (+10s, rounded up to 10s).", 0.7, 0.7, 0.7, true)
        end
        GameTooltip:AddLine("The game starts a craft only from your own click, so each dish takes one click: "
          .. "this button cooks the next ticket every time. /bf cook does the same (put it in a macro).", 0.7, 0.7, 0.7, true)
        if not R.cookingOpen then
          GameTooltip:AddLine("The first click opens your cooking window.", 0.7, 0.7, 0.7, true)
        end
      end,
    })
    local actions = atVendor and V.AllActions(self.plan) or {}
    UI.FooterButton(1, {
      label = "Do all", active = atVendor and not job and #actions > 0,
      onClick = function() V.DoAll(V.AllActions()) end,
      tip = atVendor and "Sell all the flipped food, then buy every recipe's mats." or "At a vendor: sell all and buy all in one go.",
    })
  end

  function tab:OnUpdate()
    if Stove.Visible() then self.stove:Update() end
  end

  return tab
end)
