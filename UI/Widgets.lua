-- Widgets for the window. Every colour, texture and font comes from the theme through
-- UI.Skin, so switching themes re-dresses everything without a reload.
local _, ns = ...
local U = ns.U
local unpack = ns.unpack
local UI = { skins = {} }
ns.UI = UI

local MEDIA = "Interface\\AddOns\\BurgerFlipper\\Media\\"
UI.MEDIA = MEDIA

---------------------------------------------------------------------------
-- Skins: fn(theme) runs now and again whenever the theme changes.

function UI.Skin(fn)
  UI.skins[#UI.skins + 1] = fn
  ns.Safe(fn, ns.Theme)
end

---------------------------------------------------------------------------
-- Fonts: one Font object per use, re-set when the theme changes. "ink_<use>" is the same
-- font without a shadow, for dark ink on paper.

UI.fonts = {}

local function SetFont(key)
  local f = UI.fonts[key]
  local base = key:gsub("^ink_", "")
  local spec = ns.Theme.fonts[base] or ns.Themes.base.fonts[base] or ns.Themes.base.fonts.body
  if f.CopyFontObject and GameFontNormal then pcall(f.CopyFontObject, f, GameFontNormal) end
  local flags = key:find("^ink_") and "" or (spec[3] or "")   -- no outline on paper
  local ok = pcall(f.SetFont, f, spec[1], spec[2], flags)
  if not ok or (f.GetFont and not f:GetFont()) then
    -- the theme's font isn't in this client: the game's own at the same size
    local path = GameFontNormal and GameFontNormal.GetFont and GameFontNormal:GetFont()
    ns.Log("warn", "font %s (%s) didn't load: using %s", key, tostring(spec[1]), tostring(path))
    if path then pcall(f.SetFont, f, path, spec[2], flags) end
  end
  if key:find("^ink_") then
    f:SetShadowOffset(0, 0)
  else
    f:SetShadowOffset(1, -1)
    f:SetShadowColor(0, 0, 0, 0.85)
  end
end

function UI.Font(key)
  local f = UI.fonts[key]
  if not f then
    f = CreateFont("BurgerFlipperFont_" .. key)
    UI.fonts[key] = f
    SetFont(key)
  end
  return f
end

ns.Listen("THEME", function()
  for key in pairs(UI.fonts) do ns.Safe(SetFont, key) end
  for _, fn in ipairs(UI.skins) do ns.Safe(fn, ns.Theme) end
  if UI.Refresh then UI.Refresh(true) end
end)

---------------------------------------------------------------------------
-- Text

-- A font string. font: a UI.Font key; color: a theme colour name (change it with UI.SetColor).
function UI.Text(parent, font, color, justify, layer)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY")
  fs:SetFontObject(UI.Font(font or "body"))
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  fs.colorKey = color
  UI.Skin(function() if fs.colorKey then fs:SetTextColor(unpack(ns.Color(fs.colorKey))) end end)
  return fs
end

function UI.SetColor(fs, key)
  if fs.colorKey == key then return end
  fs.colorKey = key
  if key then fs:SetTextColor(unpack(ns.Color(key))) end
end

---------------------------------------------------------------------------
-- Textures and panels

-- A solid colour texture.
function UI.Fill(parent, layer, color, sub)
  local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub)
  t.colorKey = color
  UI.Skin(function() t:SetColorTexture(unpack(ns.Color(t.colorKey))) end)
  return t
end

-- A theme texture (by name) tinted with a theme colour.
function UI.Tex(parent, layer, texKey, color, sub)
  local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub)
  t.texKey, t.colorKey = texKey, color
  UI.Skin(function()
    local path = t.texKey and ns.Tex(t.texKey)
    if path then t:SetTexture(path) end
    if t.colorKey then t:SetVertexColor(unpack(ns.Color(t.colorKey))) end
  end)
  return t
end

-- A texture repeated across w x h pixels (tile: the size one copy is drawn at).
function UI.Tile(parent, layer, texKey, color, tile, sub)
  local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub)
  t.texKey, t.colorKey, t.tile = texKey, color, tile
  function t:Retile(w, h)
    self.w, self.h = w or self.w or 64, h or self.h or 64
    local size = (type(self.tile) == "function" and self.tile()) or self.tile or 32
    self:SetTexCoord(0, self.w / size, 0, (self.vertical == false) and 1 or self.h / size)
  end
  UI.Skin(function()
    local path = t.texKey and ns.Tex(t.texKey)
    if path then t:SetTexture(path, "REPEAT", "REPEAT") end
    if t.colorKey then t:SetVertexColor(unpack(ns.Color(t.colorKey))) end
    t:Retile()
  end)
  return t
end

local BACKDROP = {
  bgFile = "Interface\\Buttons\\WHITE8X8",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = false, edgeSize = 12,
  insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
local backdrops = {}
local function Backdrop(edge)
  if not backdrops[edge] then
    local b = {}
    for k, v in pairs(BACKDROP) do b[k] = v end
    b.edgeSize = edge
    local i = math.max(2, math.floor(edge / 4))
    b.insets = { left = i, right = i, top = i, bottom = i }
    backdrops[edge] = b
  end
  return backdrops[edge]
end

-- Gives a frame (made with "BackdropTemplate") a themed background and border.
function UI.Backdrop(f, bg, border, edge)
  if not f.SetBackdrop then return end
  f:SetBackdrop(Backdrop(edge or 12))
  f.bgKey, f.borderKey = bg, border
  UI.Skin(function()
    if f.bgKey then f:SetBackdropColor(unpack(ns.Color(f.bgKey))) else f:SetBackdropColor(0, 0, 0, 0) end
    if f.borderKey then f:SetBackdropBorderColor(unpack(ns.Color(f.borderKey))) else f:SetBackdropBorderColor(0, 0, 0, 0) end
  end)
end

function UI.Panel(parent, bg, border, edge, name)
  local f = CreateFrame("Frame", name, parent, "BackdropTemplate")
  UI.Backdrop(f, bg, border, edge)
  return f
end

-- A thin line across a frame at y (from the top).
function UI.Divider(parent, y, x1, x2, color)
  local t = UI.Fill(parent, "ARTWORK", color or "divider")
  t:SetHeight(1)
  t:SetPoint("TOPLEFT", parent, "TOPLEFT", x1 or 0, y)
  t:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -(x2 or 0), y)
  return t
end

---------------------------------------------------------------------------
-- Tooltips: fn(owner) fills GameTooltip, or a plain string.

function UI.Tip(frame, tip, anchor)
  frame.tip = tip
  frame:SetScript("OnEnter", ns.Wrap(function(self)
    if self.OnHover then self:OnHover(true) end
    local t = self.tip
    if not t then return end
    GameTooltip:SetOwner(self, anchor or "ANCHOR_TOP")
    if type(t) == "function" then t(self) else
      GameTooltip:SetText(t, 1, 1, 1, 1, true)
    end
    GameTooltip:Show()
  end))
  frame:SetScript("OnLeave", ns.Wrap(function(self)
    if self.OnHover then self:OnHover(false) end
    GameTooltip:Hide()
  end))
end

---------------------------------------------------------------------------
-- Buttons: themed plates. style: "primary" | "secondary" | "danger"

function UI.Button(parent, text, w, h, style, font)
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetSize(w, h)
  b.style = style or "secondary"
  if b.SetBackdrop then b:SetBackdrop(Backdrop(10)) end
  b.label = UI.Text(b, font or "small", nil, "CENTER")
  b.label:SetPoint("CENTER", 0, 0)
  b.label:SetText(text or "")
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetPoint("TOPLEFT", 3, -3)
  hl:SetPoint("BOTTOMRIGHT", -3, 3)
  hl:SetColorTexture(1, 1, 1, 0.1)
  b.active = true
  function b:Paint()
    local bg, edge = ns.Color(self.style), ns.Color(self.style .. "Border")
    if self.active then
      if self.SetBackdropColor then self:SetBackdropColor(bg[1], bg[2], bg[3], 1) end
      if self.SetBackdropBorderColor then self:SetBackdropBorderColor(unpack(edge)) end
      self.label:SetTextColor(unpack(ns.Color("buttonText")))
    else
      if self.SetBackdropColor then self:SetBackdropColor(bg[1] * 0.5, bg[2] * 0.5, bg[3] * 0.5, 0.8) end
      if self.SetBackdropBorderColor then self:SetBackdropBorderColor(edge[1] * 0.5, edge[2] * 0.5, edge[3] * 0.5, 0.8) end
      self.label:SetTextColor(unpack(ns.Color("buttonDisabled")))
    end
  end
  function b:SetLabel(t) self.label:SetText(t) end
  function b:SetStyle(s) self.style = s; self:Paint() end
  -- enabled + painted (use this rather than SetEnabled)
  function b:SetActive(on)
    on = on and true or false
    self.active = on
    self:SetEnabled(on)
    self:Paint()
  end
  b:SetScript("OnMouseDown", function(self) if self.active then self.label:SetPoint("CENTER", 1, -1) end end)
  b:SetScript("OnMouseUp", function(self) self.label:SetPoint("CENTER", 0, 0) end)
  UI.Skin(function() b:Paint() end)
  return b
end

-- Sets what a button does (with a click sound; errors print in chat).
function UI.OnClick(b, fn)
  b:SetScript("OnClick", ns.Wrap(function(self, ...)
    if self.active == false then return end
    ns.Trail("click", self.label and self.label.GetText and self.label:GetText() or self:GetName())
    ns.Sound("click")
    fn(self, ...)
  end))
end

-- A button that cycles through choices { {value, label} }: get() -> value, set(value).
function UI.Cycle(parent, w, h, choices, get, set, tip)
  local b = UI.Button(parent, "", w, h, "secondary")
  function b:Update()
    local v, label = get(), nil
    for _, c in ipairs(choices) do if c[1] == v then label = c[2] end end
    self:SetLabel((label or tostring(v)) .. "  >")
  end
  UI.OnClick(b, function(self)
    local v, i = get(), 1
    for k, c in ipairs(choices) do if c[1] == v then i = k end end
    set(choices[i % #choices + 1][1])
    self:Update()
  end)
  if tip then UI.Tip(b, tip) end
  b:Update()
  return b
end

---------------------------------------------------------------------------
-- Check boxes and inputs

-- onClick(cb, checked). color: the label's theme colour (ink on paper tickets).
function UI.Check(parent, label, tip, onClick, color, font)
  local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  cb:SetSize(20, 20)
  cb.label = UI.Text(cb, font or "small", color or "text")
  cb.label:SetPoint("LEFT", cb, "RIGHT", 1, 1)
  cb.label:SetText(label or "")
  cb:SetHitRectInsets(0, -((cb.label:GetStringWidth() or 40) + 4), 0, 0)
  cb:SetScript("OnClick", ns.Wrap(function(self)
    local on = self:GetChecked() and true or false
    ns.Sound(on and "check" or "uncheck")
    if onClick then onClick(self, on) end
  end))
  if tip then UI.Tip(cb, tip, "ANCHOR_RIGHT") end
  return cb
end

-- A text box. onCommit(text) on Enter or losing focus.
function UI.Input(parent, w, numeric, onCommit)
  local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  e:SetSize(w, 20)
  e:SetAutoFocus(false)   -- numbers are typed as text (decimals allowed) and parsed on commit
  e:SetFontObject(UI.Font("body"))
  local function commit(self)
    if self.committing then return end
    self.committing = true
    if onCommit then ns.Safe(onCommit, self:GetText()) end
    self.committing = false
  end
  e:SetScript("OnEnterPressed", function(self) commit(self); self:ClearFocus() end)
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  e:SetScript("OnEditFocusLost", function(self) commit(self) end)
  return e
end

---------------------------------------------------------------------------
-- Rating: three theme marks (stars, skulls...). n = 0..3; 0 is a loss (marks in red).

function UI.Rating(parent, size)
  local f = CreateFrame("Frame", nil, parent)
  size = size or 12
  f:SetSize(size * 3 + 2, size)
  f.marks = {}
  for i = 1, 3 do
    local t = UI.Tex(f, "ARTWORK", "rating", "ratingEmpty")
    t:SetSize(size, size)
    t:SetPoint("LEFT", (i - 1) * (size + 1), 0)
    f.marks[i] = t
  end
  function f:Set(n)
    self.n = n
    if n == nil then self:Hide(); return end
    for i, t in ipairs(self.marks) do
      local key = n == 0 and "bad" or (i <= n and "rating" or "ratingEmpty")
      t.colorKey = key
      t:SetVertexColor(unpack(ns.Color(key)))
      t:SetAlpha(n == 0 and 0.55 or 1)
    end
    self:Show()
  end
  return f
end

---------------------------------------------------------------------------
-- Rolling numbers: the shown value counts toward the real one over 0.6s.

local rolling = {}
local animator = CreateFrame("Frame")
animator:Hide()
animator:SetScript("OnUpdate", ns.Wrap(function(self)
  local now, any = GetTime(), false
  for r in pairs(rolling) do
    if r:Step(now) then any = true else rolling[r] = nil end
  end
  if not any then self:Hide() end
end))
UI.animator = animator

-- fmt(value) -> text (value may be nil).
function UI.Rolling(fs, fmt, duration)
  local r = { fs = fs, fmt = fmt, dur = duration or 0.6 }
  function r:Set(v, instant)
    if v == nil then
      self.value, self.to = nil, nil
      rolling[self] = nil
      self.fs:SetText(self.fmt(nil))
      return
    end
    if self.to == v and self.value ~= nil then return end
    if instant or self.value == nil or ns.S.celebrate == "off" then
      self.value, self.to = v, v
      rolling[self] = nil
      self.fs:SetText(self.fmt(v))
      return
    end
    self.from, self.to, self.t0 = self.value, v, GetTime()
    rolling[self] = true
    animator:Show()
  end
  function r:Step(now)
    local p = (now - self.t0) / self.dur
    if p >= 1 then
      self.value = self.to
      self.fs:SetText(self.fmt(self.value))
      return false
    end
    local e = 1 - (1 - p) ^ 3
    self.value = self.from + (self.to - self.from) * e
    self.fs:SetText(self.fmt(self.value))
    return true
  end
  -- refresh the text without changing the value (e.g. after a theme change)
  function r:Redraw() self.fs:SetText(self.fmt(self.value)) end
  return r
end

---------------------------------------------------------------------------
-- A list showing `visible` rows at a time out of data, scrolled with the mouse wheel.
-- make(list, i) -> row frame; fill(row, item, index).

function UI.List(parent, rowH, visible, make, fill)
  local l = CreateFrame("Frame", nil, parent)
  l.rows, l.offset, l.data, l.rowH, l.visible = {}, 0, {}, rowH, visible
  l.make, l.fill = make, fill
  l:EnableMouseWheel(true)
  l:SetScript("OnMouseWheel", ns.Wrap(function(self, delta) self:Scroll(-delta * (self.step or 1)) end))
  l.track = UI.Fill(l, "BACKGROUND", "panel")
  l.track:SetWidth(3)
  l.track:SetPoint("TOPRIGHT", 0, 0)
  l.track:SetPoint("BOTTOMRIGHT", 0, 0)
  l.thumb = UI.Fill(l, "ARTWORK", "faint")
  l.thumb:SetWidth(3)
  function l:SetVisible(n) self.visible = n; self:Update() end
  function l:SetData(data) self.data = data or {}; self:Update() end
  function l:Scroll(by)
    self.offset = self.offset + by
    self:Update()
  end
  function l:Update()
    local n, data = self.visible, self.data
    local maxOff = math.max(0, #data - n)
    self.offset = math.max(0, math.min(self.offset, maxOff))
    for i = 1, n do
      local row = self.rows[i]
      if not row then
        row = self.make(self, i)
        row:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -(i - 1) * self.rowH)
        self.rows[i] = row
      end
      local item = data[self.offset + i]
      if item ~= nil then
        row.item, row.index = item, self.offset + i
        ns.Safe(self.fill, row, item, self.offset + i)
        row:Show()
      else
        row.item = nil
        row:Hide()
      end
    end
    for i = n + 1, #self.rows do self.rows[i]:Hide() end
    local scrolls = #data > n
    self.track:SetShown(scrolls)
    self.thumb:SetShown(scrolls)
    if scrolls then
      local h = n * self.rowH
      local th = math.max(12, h * n / #data)
      self.thumb:SetHeight(th)
      self.thumb:ClearAllPoints()
      self.thumb:SetPoint("TOPRIGHT", self, "TOPRIGHT", 0, -(h - th) * self.offset / maxOff)
    end
  end
  return l
end

---------------------------------------------------------------------------
-- A paper slip (order tickets): parchment with grain, a pin and a torn bottom edge.

function UI.Paper(parent, w, h)
  local p = CreateFrame("Frame", nil, parent)
  p:SetSize(w, h)
  local EDGE = 6
  p.shadow = UI.Fill(p, "BACKGROUND", "inner", -2)
  p.shadow:SetPoint("TOPLEFT", 3, -3)
  p.shadow:SetPoint("BOTTOMRIGHT", 3, EDGE - 3)
  p.bg = UI.Fill(p, "BACKGROUND", "paper", 0)
  p.bg:SetPoint("TOPLEFT", 0, 0)
  p.bg:SetPoint("BOTTOMRIGHT", 0, EDGE)
  p.grain = UI.Tex(p, "BORDER", "grain", "inkMuted")
  p.grain:SetAllPoints(p.bg)
  UI.Skin(function() p.grain:SetAlpha(0.14) end)
  p.edge = UI.Tile(p, "BACKGROUND", "ticketEdge", "paper", 16, 0)
  p.edge.vertical = false
  p.edge:SetHeight(EDGE)
  p.edge:SetPoint("TOPLEFT", p.bg, "BOTTOMLEFT", 0, 0)
  p.edge:SetPoint("TOPRIGHT", p.bg, "BOTTOMRIGHT", 0, 0)
  p.edge:Retile(w, EDGE)
  p.pin = UI.Tex(p, "OVERLAY", "pin", "pin")
  p.pin:SetSize(14, 14)
  p.pin:SetPoint("TOP", 0, 5)
  function p:SetWidthTo(nw) self:SetWidth(nw); self.edge:Retile(nw, EDGE) end
  return p
end
