-- The one window. Header (title, the shift-pay score), the station strip (where you are in
-- the flip: meat, mats, cook, sell), tabs, and a footer with status, buttons and the session
-- line. Compact mode (the minimise button, or a cooking run while the window was closed)
-- shrinks it to the header and the stove.
local _, ns = ...
local U, UI, R, F, P, V, L = ns.U, ns.UI, ns.R, ns.F, ns.P, ns.V, ns.L
local Stove = ns.Stove
local unpack = ns.unpack

local W, H = 680, 510
local COMPACT_W = 380
UI.W, UI.H = W, H
UI.CONTENT_H = H - 126 - 56
UI.tabs, UI.tabOrder = {}, {}

-- Tabs register here: build(content) -> tab { Refresh(self), Footer(self, footer),
-- OnShow(self), OnHide(self) }.
function UI.AddTab(id, order, build)
  UI.tabs[id] = { id = id, order = order, build = build }
  table.insert(UI.tabOrder, id)
  table.sort(UI.tabOrder, function(a, b) return UI.tabs[a].order < UI.tabs[b].order end)
end

---------------------------------------------------------------------------
-- Stations: what's done, what's next, where you are.

local recentSale = 0
ns.Listen("SOLD", function() recentSale = time() end)

function UI.StationState()
  local haveMeat, haveFood, needMats = false, false, false
  for _, r in ipairs(R.Selected()) do
    local c = F.Cookable(r)
    if c > 0 then
      haveMeat = true
      for _, g in ipairs(r.reagents) do
        if P.IsVendorItem(g[1]) and U.Count(g[1]) < c * g[2] then needMats = true end
      end
    end
    if U.Count(r.product) > 0 then haveFood = true end
  end
  local run = Stove.Run()
  local cooking = run and run.running and not run.fake or (run and run.fake and run.running)
  local s = { done = {} }
  s.done.market = haveMeat or haveFood
  s.done.pantry = haveMeat and not needMats
  s.done.stove = (haveFood and not haveMeat) or (run and run.finished and Stove.Visible()) or false
  s.done.counter = (time() - recentSale < 90) and not haveFood
  if cooking then s.current = "stove"
  elseif V.IsOpen() then
    local job = V.Job()
    if job then s.current = job.kind == "sell" and "counter" or "pantry"
    elseif haveMeat and needMats then s.current = "pantry"
    elseif haveFood then s.current = "counter"
    else s.current = "pantry" end
  elseif P.ahOpen then s.current = "market" end
  s.cooking = cooking and true or false
  if #R.Selected() == 0 then s.next = nil
  elseif cooking then s.next = "counter"     -- what comes after this batch
  elseif haveMeat and needMats then s.next = "pantry"
  elseif haveMeat then s.next = "stove"
  elseif haveFood then s.next = "counter"
  else s.next = "market" end
  return s
end

local NEXT_TEXT = { market = "nextMarket", pantry = "nextPantry", stove = "nextStove", counter = "nextCounter" }
function UI.NextText(state)
  state = state or UI.StationState()
  if state.cooking then return ns.Text("nextAfterCooking") end
  if not state.next and not ns.R.KnowsCooking() then return ns.Text("noCooking") end
  return ns.Text(state.next and NEXT_TEXT[state.next] or "nextNone")
end

-- Short, for the narrow spot right of the tabs: "Next: Buy spices"; while cooking, what comes
-- after the batch ("Next: Sell food").
function UI.NextShort(state)
  state = state or UI.StationState()
  if not state.next then return "" end
  local st = ns.Theme.stations[state.next] or {}
  return "Next: " .. (st.action or st.name or state.next)
end

---------------------------------------------------------------------------
-- Building

local frame

local function MakeStation(parent, key, x)
  local s = UI.Panel(parent, "station", "secondaryBorder", 10)
  s:SetSize(148, 40)
  s:SetPoint("TOPLEFT", parent, "TOPLEFT", x, 0)
  s.key = key
  s.icon = s:CreateTexture(nil, "ARTWORK")
  s.icon:SetSize(26, 26)
  s.icon:SetPoint("LEFT", 7, 0)
  s.name = UI.Text(s, "small", "text")
  s.name:SetPoint("TOPLEFT", s.icon, "TOPRIGHT", 6, -1)
  s.name:SetPoint("RIGHT", -18, 0)
  s.hint = UI.Text(s, "tiny", "muted")
  s.hint:SetPoint("TOPLEFT", s.name, "BOTTOMLEFT", 0, -2)
  s.hint:SetPoint("RIGHT", -6, 0)
  s.tick = s:CreateTexture(nil, "OVERLAY")
  s.tick:SetSize(14, 14)
  s.tick:SetPoint("TOPRIGHT", -4, -4)
  s.tick:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
  s.tick:Hide()
  UI.Skin(function()
    local st = ns.Theme.stations[key]
    s.name:SetText(st.name)
    s.hint:SetText(st.hint)
    local tex = ns.Tex(key)
    if tex then s.icon:SetTexture(tex) end
  end)
  s:EnableMouse(true)
  UI.Tip(s, function()
    local st = ns.Theme.stations[key]
    GameTooltip:SetText(st.name)
    -- what this station is for, whatever you're doing right now
    GameTooltip:AddLine(st.desc or st.hint, 1, 1, 1, true)
  end)
  return s
end

local function PaintStation(s, state)
  local lit, done, nxt = state.current == s.key, state.done[s.key], state.next == s.key and state.current ~= s.key
  s.borderKey = lit and "stationLit" or (nxt and "accent" or "secondaryBorder")
  s.bgKey = lit and "tabActive" or "station"
  if s.SetBackdropBorderColor then s:SetBackdropBorderColor(unpack(ns.Color(s.borderKey))) end
  if s.SetBackdropColor then s:SetBackdropColor(unpack(ns.Color(s.bgKey))) end
  s.icon:SetDesaturated(not lit and not done and not nxt)
  s.icon:SetAlpha((lit or done or nxt) and 1 or 0.55)
  UI.SetColor(s.name, lit and "heading" or (nxt and "accent" or "text"))
  s.tick:SetShown(done and true or false)
  if lit and s.wasLit == false then ns.Safe(ns.FX.Pulse, s) end
  s.wasLit = lit
end

function UI.PulseStation(key)
  if frame and frame.stations[key] then ns.FX.Pulse(frame.stations[key]) end
end

local function MakeTab(parent, id, x)
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetSize(104, 22)
  b:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", x, 0)
  UI.Backdrop(b, "tab", "secondaryBorder", 10)
  b.label = UI.Text(b, "small", "tabText", "CENTER")
  b.label:SetPoint("CENTER", 0, 0)
  b.id = id
  UI.Skin(function() b.label:SetText(ns.Theme.tabs[id] or id) end)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetPoint("TOPLEFT", 3, -3)
  hl:SetPoint("BOTTOMRIGHT", -3, 3)
  hl:SetColorTexture(1, 1, 1, 0.07)
  b:SetScript("OnClick", ns.Wrap(function()
    ns.Sound("tab")
    UI.ShowTab(id)
  end))
  return b
end

local function Build()
  ns.Log("info", "building the window (tabs: %s)", table.concat(UI.tabOrder, ", "))
  local f = CreateFrame("Frame", "BurgerFlipperFrame", UIParent, "BackdropTemplate")
  frame = f
  UI.frame = f
  f:SetSize(W, H)
  f:SetFrameStrata("HIGH")
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", ns.Wrap(function(self)
    self:StopMovingOrSizing()
    local point, _, _, x, y = self:GetPoint()
    ns.S.pos = { point, x, y }
  end))
  UI.Backdrop(f, "bg", "border", 16)
  f:Hide()
  table.insert(UISpecialFrames, "BurgerFlipperFrame")

  f.grain = UI.Tile(f, "BACKGROUND", "grain", "grain", 128, 1)
  f.grain:SetPoint("TOPLEFT", 4, -4)
  f.grain:SetPoint("BOTTOMRIGHT", -4, 4)
  f.grain:Retile(W, H)

  -- Header band
  local head = CreateFrame("Frame", nil, f)
  head:SetPoint("TOPLEFT", 4, -4)
  head:SetPoint("TOPRIGHT", -4, -4)
  head:SetHeight(42)
  f.head = head
  head.band = UI.Tile(head, "BACKGROUND", "header", "header", function() return ns.Theme.headerTile or 32 end, 2)
  head.band:SetAllPoints()
  head.band:Retile(W - 8, 42)
  head.shade = UI.Fill(head, "BACKGROUND", "headerShade", 3)
  head.shade:SetAllPoints()
  head.edge = UI.Tile(head, "ARTWORK", "headerEdge", "headerEdge", 64)
  head.edge.vertical = false
  head.edge:SetHeight(12)
  head.edge:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, 2)
  head.edge:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT", 0, 2)
  head.edge:Retile(W - 8, 12)
  UI.Skin(function() head.edge:SetShown(ns.Theme.textures.headerEdge ~= nil) end)

  f.logo = UI.Tex(head, "ARTWORK", "logo")
  f.logo:SetSize(34, 34)
  f.logo:SetPoint("LEFT", 6, 0)
  f.title = UI.Text(head, "title", "title")
  f.title:SetPoint("TOPLEFT", f.logo, "TOPRIGHT", 6, -1)
  f.subtitle = UI.Text(head, "tiny", "subtitle")
  f.subtitle:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 1, -1)
  UI.Skin(function()
    f.title:SetText(ns.Text("title"))
    f.subtitle:SetText(ns.Text("subtitle"))
  end)

  f.close = CreateFrame("Button", nil, head, "UIPanelCloseButton")
  f.close:SetSize(26, 26)
  f.close:SetPoint("RIGHT", -2, 0)
  f.close:SetScript("OnClick", ns.Wrap(function() UI.Close(true) end))
  f.mini = UI.Button(head, "-", 20, 20, "secondary", "body")
  f.mini:SetPoint("RIGHT", f.close, "LEFT", -2, 0)
  UI.OnClick(f.mini, function() UI.SetCompact(not UI.compact) end)
  UI.Tip(f.mini, function()
    GameTooltip:SetText(UI.compact and "Open the window" or "Fold to the header (and the stove while cooking)")
  end)

  -- The score: today's profit, rolling
  local score = CreateFrame("Button", nil, head)
  score:SetSize(190, 36)
  score:SetPoint("RIGHT", f.mini, "LEFT", -8, 0)
  score.label = UI.Text(score, "tiny", "muted", "RIGHT")
  score.label:SetPoint("TOPRIGHT", 0, -2)
  score.value = UI.Text(score, "big", "good", "RIGHT")
  score.value:SetPoint("TOPRIGHT", score.label, "BOTTOMRIGHT", 0, -2)
  score.roll = UI.Rolling(score.value, function(v) return v and ns.Signed(v) or "" end)
  UI.Tip(score, function(self) L.Tooltip(self) end, "ANCHOR_BOTTOM")
  score:SetScript("OnClick", ns.Wrap(function() UI.SetCompact(false); UI.ShowTab("shift") end))
  f.score = score

  -- Stations
  local strip = CreateFrame("Frame", nil, f)
  strip:SetPoint("TOPLEFT", 12, -54)
  strip:SetSize(W - 24, 40)
  f.strip = strip
  f.stations = {}
  local keys = { "market", "pantry", "stove", "counter" }
  for i, key in ipairs(keys) do
    f.stations[key] = MakeStation(strip, key, (i - 1) * 166)
    if i < #keys then
      local arrow = UI.Text(strip, "heading", "faint", "CENTER")
      arrow:SetPoint("LEFT", strip, "LEFT", (i - 1) * 166 + 150, 0)
      arrow:SetWidth(16)
      arrow:SetText(">")
    end
  end

  -- Tabs
  local tabs = CreateFrame("Frame", nil, f)
  tabs:SetPoint("TOPLEFT", 12, -100)
  tabs:SetSize(W - 24, 22)
  f.tabBar = tabs
  f.tabButtons = {}
  for i, id in ipairs(UI.tabOrder) do
    f.tabButtons[id] = MakeTab(tabs, id, (i - 1) * 108)
  end
  f.nextHint = UI.Text(tabs, "tiny", "muted", "RIGHT")
  f.nextHint:SetPoint("BOTTOMRIGHT", tabs, "BOTTOMRIGHT", 0, 5)
  f.nextHint:SetWidth(W - 24 - #UI.tabOrder * 108 - 4)

  f.tabLine = UI.Fill(f, "ARTWORK", "tabActive")
  f.tabLine:SetHeight(2)
  f.tabLine:SetPoint("TOPLEFT", tabs, "BOTTOMLEFT", 0, 0)
  f.tabLine:SetPoint("TOPRIGHT", tabs, "BOTTOMRIGHT", 0, 0)

  -- Content
  local content = CreateFrame("Frame", nil, f)
  content:SetPoint("TOPLEFT", 10, -126)
  content:SetSize(W - 20, UI.CONTENT_H)
  f.content = content

  -- Footer
  local foot = CreateFrame("Frame", nil, f)
  foot:SetPoint("BOTTOMLEFT", 10, 6)
  foot:SetSize(W - 20, 50)
  f.foot = foot
  UI.Divider(foot, 0, 0, 0)
  foot.buttons = {}
  for i = 1, 2 do
    local b = UI.Button(foot, "", 130, 22, "primary")
    b:SetPoint("TOPRIGHT", foot, "TOPRIGHT", -(i - 1) * 136, -4)
    b:Hide()
    foot.buttons[i] = b
  end
  foot.note = CreateFrame("Frame", nil, foot)
  foot.note:SetPoint("RIGHT", foot.buttons[2], "LEFT", -8, 0)
  foot.note:SetSize(1, 18)
  foot.note:EnableMouse(true)
  foot.note.text = UI.Text(foot.note, "small", "muted", "RIGHT")
  foot.note.text:SetPoint("RIGHT", 0, 0)
  foot.note:Hide()
  foot.status = UI.Text(foot, "small", "text")
  foot.status:SetPoint("TOPLEFT", 2, -9)
  foot.status:SetPoint("RIGHT", foot.buttons[2], "LEFT", -8, 0)
  local session = CreateFrame("Frame", nil, foot)
  session:SetPoint("BOTTOMLEFT", 2, 2)
  session:SetSize(420, 18)          -- (its right edge is the Master Chef note's left: see below)
  session:EnableMouse(true)
  session.text = UI.Text(session, "small", "text")
  session.text:SetPoint("LEFT", 0, 0)
  session.text:SetPoint("RIGHT", 0, 0)
  session:SetScript("OnEnter", ns.Wrap(function(self) L.Tooltip(self) end))
  session:SetScript("OnLeave", function() GameTooltip:Hide() end)
  foot.session = session
  foot.chef = CreateFrame("Button", nil, foot)
  foot.chef:SetSize(200, 18)
  foot.chef:SetPoint("BOTTOMRIGHT", 0, 2)
  foot.chef.text = UI.Text(foot.chef, "tiny", "muted", "RIGHT")
  foot.chef.text:SetAllPoints()
  session:SetPoint("RIGHT", foot.chef, "LEFT", -12, 0)
  foot.chef:SetScript("OnClick", ns.Wrap(function() UI.ShowTab("settings") end))
  UI.Tip(foot.chef, function()
    local b, from = F.Bonus()
    GameTooltip:SetText("Master Chef")
    GameTooltip:AddLine(string.format("%s%% chance of one extra item per craft, %s.", U.Num(b),
      from == "cook" and ("your cook " .. tostring(ns.Stock.Cook()) .. "'s: this character cooks none of it")
        or (from == "set" and "set for this character" or "not set: 0 unless you have the talent")), 1, 1, 1, true)
    GameTooltip:AddLine("Click to change it in Settings.", 0.7, 0.7, 0.7)
  end)

  -- Compact stove strip (shown in compact mode while cooking)
  f.miniStove = UI.StoveView and UI.StoveView(f, COMPACT_W - 16, true)
  if f.miniStove then
    f.miniStove:SetPoint("TOPLEFT", 8, -50)
    f.miniStove:Hide()
  end

  f:SetScript("OnUpdate", ns.Wrap(function(self, dt)
    if self:IsMouseOver() and Stove.Visible() then Stove.Hold() end
    local tab = UI.current and UI.tabs[UI.current].obj
    if tab and tab.OnUpdate and not UI.compact then tab:OnUpdate(dt or 0) end
  end))
  f:SetScript("OnHide", ns.Wrap(function()
    for _, t in pairs(UI.tabs) do if t.obj and t.obj.OnHide then t.obj:OnHide() end end
    if not UI.closing then
      -- closed with Escape: like the close button (a running stove doesn't reopen it)
      ns.Log("debug", "window hidden (Escape or the close button)")
      UI.closedRun = Stove.Run()
      UI.openedBy = nil
    end
  end))
  return f
end

local function Frame() return frame or Build() end
UI.Frame = Frame

---------------------------------------------------------------------------
-- Tabs

function UI.ShowTab(id)
  local f = Frame()
  if not UI.tabs[id] then id = "market" end
  local t = UI.tabs[id]
  if not t.obj then
    t.panel = CreateFrame("Frame", nil, f.content)
    t.panel:SetAllPoints(f.content)
    t.obj = t.build(t.panel) or {}
  end
  for tid, other in pairs(UI.tabs) do
    if other.panel then
      if tid ~= id and other.panel:IsShown() and other.obj.OnHide then other.obj:OnHide() end
      other.panel:SetShown(tid == id)
    end
    local b = f.tabButtons[tid]
    if b then
      local active = tid == id
      b.bgKey = active and "tabActive" or "tab"
      b.borderKey = active and "stationLit" or "secondaryBorder"
      if b.SetBackdropColor then b:SetBackdropColor(unpack(ns.Color(b.bgKey))) end
      if b.SetBackdropBorderColor then b:SetBackdropBorderColor(unpack(ns.Color(b.borderKey))) end
      UI.SetColor(b.label, active and "tabTextActive" or "tabText")
    end
  end
  UI.current = id
  ns.S.tab = id
  if t.obj.OnShow then t.obj:OnShow() end
  if not f:IsShown() then return end
  UI.Refresh(true)
end

---------------------------------------------------------------------------
-- Footer: tabs set it on each refresh.

-- i: 1 (right) or 2. opts: { label, style, onClick, active, tip }
local FitFooter
function UI.FooterButton(i, opts)
  local b = frame.foot.buttons[i]
  if not opts then b:Hide(); FitFooter(); return end
  b:SetLabel(opts.label)
  b:SetStyle(opts.style or "primary")
  b:SetActive(opts.active ~= false)
  b:SetWidth(opts.width or 130)
  b:SetScript("OnClick", nil)
  UI.OnClick(b, function(self, ...)
    if opts.onShiftClick and IsShiftKeyDown and IsShiftKeyDown() then return opts.onShiftClick(self, ...) end
    return opts.onClick(self, ...)
  end)
  UI.Tip(b, opts.tip)
  b:Show()
  FitFooter()
end

-- The status line runs to the note, else the leftmost button shown, else the footer's edge.
-- (It stopped at the second button even when that was hidden: the Pay Book's and Settings'
-- lines were cut off with half the footer empty.)
FitFooter = function()
  local foot = frame.foot
  local b1, b2, n = foot.buttons[1], foot.buttons[2], foot.note
  local button = (b2:IsShown() and b2) or (b1:IsShown() and b1) or nil
  n:ClearAllPoints()
  if button then n:SetPoint("RIGHT", button, "LEFT", -8, 0) else n:SetPoint("RIGHT", foot, "RIGHT", -2, 0) end
  local right = (n:IsShown() and n) or button
  foot.status:ClearAllPoints()
  foot.status:SetPoint("TOPLEFT", 2, -9)
  if right then foot.status:SetPoint("RIGHT", right, "LEFT", -10, 0)
  else foot.status:SetPoint("RIGHT", foot, "RIGHT", -2, 0) end
end
UI.FitFooter = FitFooter

-- A short note beside the footer buttons (the Kitchen's cook time); nil clears it.
function UI.FooterNote(text, tip)
  local n = frame.foot.note
  if not text or text == "" then
    n:Hide()
  else
    n.text:SetText(text)
    n:SetWidth((n.text:GetStringWidth() or 60) + 2)
    UI.Tip(n, tip)
    n:Show()
  end
  FitFooter()
end

function UI.FooterStatus(text, color)
  frame.foot.status:SetText(text or "")
  UI.SetColor(frame.foot.status, color or "text")
end

---------------------------------------------------------------------------
-- Refresh: header, stations and the tab on show. Batched: many triggers, one redraw.

local function DoRefresh()
  local f = frame
  if not f or not f:IsShown() then return end
  local today = L.Today()
  f.score.label:SetText(ns.Text("scoreLabel")
    .. ((today.orders > 0 and not UI.compact) and ("  -  " .. ns.Text("ordersCount", today.orders)) or ""))
  if today.sold == 0 then
    f.score.roll:Set(nil)
    f.score.value:SetText(ns.Paint("--", "faint"))
  else
    f.score.roll:Set(today.profit)
  end
  if UI.compact then
    if f.miniStove then
      local show = Stove.Visible() and ns.S.stove ~= false
      f.miniStove:SetShown(show)
      f:SetHeight(show and 96 or 52)
      if show then f.miniStove:Update() end
    end
    return
  end
  local state = UI.StationState()
  for _, s in pairs(f.stations) do PaintStation(s, state) end
  f.nextHint:SetText(UI.NextShort(state))
  for i = 1, 2 do f.foot.buttons[i]:Hide() end
  UI.FooterStatus("")
  UI.FooterNote(nil)
  local b, from = F.Bonus()
  local chef = f.foot.chef
  chef.text:SetText(string.format("Master Chef %s%%%s", U.Num(b),
    from == "cook" and (" (" .. tostring(ns.Stock.Cook()) .. "'s)") or ""))
  chef:SetWidth((chef.text:GetStringWidth() or 120) + 4)
  -- the wages line: the short form when the whole of it won't fit (hover it for all of it)
  local st = f.foot.session.text
  st:SetText(L.Text())
  local room = f.foot.session:GetWidth() or 0
  if room > 0 and (st:GetStringWidth() or 0) > room then st:SetText(L.Text(nil, true)) end
  local t = UI.current and UI.tabs[UI.current]
  if t and t.obj then
    if t.obj.Refresh then ns.Safe(t.obj.Refresh, t.obj) end
    if t.obj.Footer then ns.Safe(t.obj.Footer, t.obj, f.foot) end
  end
  -- stashed things: a reminder when the footer has nothing else to say
  if ns.Bank and (f.foot.status:GetText() or "") == "" then
    local n = ns.Bank.Count()
    if n > 0 then UI.FooterStatus(ns.Text("bankReminder", n), "warn") end
  end
end

function UI.Refresh(now)
  if not frame or not frame:IsShown() then return end
  if now then return DoRefresh() end
  ns.Soon("uiRefresh", 0.05, DoRefresh)
end

for _, msg in ipairs({ "PRICES", "LEDGER", "SELECTION", "RECIPES", "VENDOR", "BAGS", "JOB", "AH", "STOVE", "LOOKUPS_DONE", "PROFESSION", "BANK" }) do
  ns.Listen(msg, function() UI.Refresh() end)
end
ns.On("GET_ITEM_INFO_RECEIVED", function() ns.Soon("itemInfo", 0.5, function() UI.Refresh() end) end)
ns.On("PLAYER_MONEY", function() UI.Refresh() end)

---------------------------------------------------------------------------
-- Placing, opening, closing

local function Place(dockTo)
  local f = Frame()
  f:ClearAllPoints()
  local pos = ns.S.pos
  if pos then
    f:SetPoint(pos[1], UIParent, pos[1], pos[2], pos[3])
    ns.Log("debug", "window placed where you left it (%s %.0f, %.0f)", tostring(pos[1]), pos[2] or 0, pos[3] or 0)
  elseif dockTo and dockTo:IsShown() and dockTo:GetRight() then
    -- beside the AH / vendor (only while it's on show: a hidden frame has no place on screen)
    f:SetPoint("TOPLEFT", dockTo, "TOPRIGHT", 4, 0)
    ns.Log("debug", "window docked beside %s", ns.Str((dockTo.GetName and dockTo:GetName())))
  else
    f:SetPoint("TOP", UIParent, "TOP", 0, -120)
    ns.Log("debug", "window placed at the top of the screen (dock target %s)", dockTo and "hidden" or "none")
  end
end

-- Keeps the window where it is on screen but no longer hanging off another frame.
local function Unhook()
  local f = frame
  if not f or ns.S.pos then return end
  local left, top = f:GetLeft(), f:GetTop()
  if not left or not top then return end
  local s = (f:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * s, top * s)
end

function UI.SetCompact(on)
  local f = Frame()
  UI.compact = on and true or false
  f.strip:SetShown(not on)
  f.tabBar:SetShown(not on)
  f.tabLine:SetShown(not on)
  f.content:SetShown(not on)
  f.foot:SetShown(not on)
  f.subtitle:SetShown(not on)
  f.mini:SetLabel(on and "+" or "-")
  f.score:SetWidth(on and 140 or 190)
  if on then
    f:SetSize(COMPACT_W, 52)
  else
    f:SetSize(W, H)
    if f.miniStove then f.miniStove:Hide() end
    UI.ShowTab(UI.current or ns.S.tab)
  end
  UI.Refresh(true)
end

-- Opens the window. tab: which tab (nil: keep); by: "user" | "ah" | "vendor" | "stove".
function UI.Open(tab, by, dockTo)
  local f = Frame()
  local wasShown = f:IsShown()
  -- the compact stove growing into the full window (at a vendor, say) counts as a fresh open
  local fresh = not wasShown or (UI.compact and by ~= "stove")
  if fresh then
    UI.openedBy = by or "user"
    Place(dockTo)
  elseif by == "user" then
    UI.openedBy = "user"
  end
  if fresh then ns.Log("info", "window opened by %s on %s", tostring(by or "user"), tostring(tab or UI.current or ns.S.tab)) end
  f:Show()
  if by ~= "stove" and UI.compact then UI.SetCompact(false) end
  if by == "stove" and not wasShown then UI.SetCompact(true) end
  if tab or not UI.current then UI.ShowTab(tab or ns.S.tab or "market") end
  UI.Refresh(true)
end

-- userClosed: the close button / Escape (then a running stove doesn't pop it open again).
function UI.Close(userClosed)
  if not frame then return end
  if userClosed then UI.closedRun = Stove.Run() end
  ns.Log("info", "window closed (%s)", userClosed and "by you" or ("with the " .. tostring(UI.openedBy)))
  UI.closing = not userClosed
  frame:Hide()
  UI.closing = false
  UI.openedBy = nil
  if UI.compact then UI.SetCompact(false) end
end

function UI.Toggle(tab)
  local f = Frame()
  if f:IsShown() and (not tab or tab == UI.current) and not UI.compact then
    UI.Close(true)
  else
    UI.Open(tab, "user", (P.ahOpen and AuctionHouseFrame) or (V.IsOpen() and MerchantFrame) or nil)
  end
end

function UI.ResetPosition()
  ns.S.pos = nil
  if frame and frame:IsShown() then
    Place((P.ahOpen and AuctionHouseFrame) or (V.IsOpen() and MerchantFrame) or nil)
  end
end

---------------------------------------------------------------------------
-- Opening by itself

ns.Listen("AH", function(open)
  if open then
    if ns.S.autoAH and #R.Shopping() > 0 then
      ns.After(0, function() UI.Open("market", "ah", AuctionHouseFrame) end)
    end
  else
    if frame and frame:IsShown() then
      if UI.openedBy == "ah" then UI.Close() else Unhook() end
    end
  end
end)

-- At a vendor the Kitchen tab is where the Buy and Sell buttons are: switch to it (however the
-- window was opened), and open the window if there's something to buy or sell.
local function ToKitchen(why)
  if not ns.S.autoVendor then return end
  local f = Frame()
  if not f:IsShown() or UI.compact then
    UI.Open("kitchen", "vendor", MerchantFrame)
    ns.Log("info", "kitchen: opened for the vendor (%s)", why)
  elseif UI.current ~= "kitchen" then
    local from = UI.current
    UI.ShowTab("kitchen")
    ns.Log("info", "kitchen: switched from %s for the vendor (%s)", tostring(from), why)
  end
end

ns.Listen("VENDOR_WORK", function() ToKitchen("something to buy or sell") end)

local suppliesVendor = false   -- the vendor that just closed sold your recipes' mats
ns.Listen("VENDOR", function(what, supplies)
  if what == "show" then suppliesVendor = supplies and true or false end
  -- a cooking supplies vendor: the window, if it's up, goes to Kitchen straight away
  if what == "show" and supplies and frame and frame:IsShown() then ToKitchen("sells your supplies") end
  if what == "close" and frame and frame:IsShown() then
    if UI.openedBy == "vendor" and suppliesVendor then
      -- leaving the supplies vendor is when you cook: the window stays, where it is (1.2.6)
      Unhook()
      UI.openedBy = "user"
      ns.Log("info", "window stays open after the supplies vendor")
    elseif UI.openedBy == "vendor" then
      if Stove.Visible() then UI.openedBy = "stove"; UI.SetCompact(true) else UI.Close() end
    else
      Unhook()
    end
  end
end)

ns.Listen("STOVE", function(what, run)
  if ns.S.stove == false then return end
  local f = Frame()
  if what == "start" and run and UI.closedRun ~= run then
    if not f:IsShown() then UI.Open(nil, "stove") end
  elseif what == "hide" then
    if f:IsShown() and UI.openedBy == "stove" and UI.compact then UI.Close() end
  end
end)

ns.Listen("STOVE_TICK", function()
  if frame and frame:IsShown() and UI.compact and frame.miniStove and frame.miniStove:IsShown() then
    frame.miniStove:Update()
  end
end)

-- Celebrations
ns.Listen("SOLD", function(r, count, value, profit)
  -- a moment later, once the Kitchen tab has put up the sold ticket to stamp
  ns.After(0, function()
    UI.Refresh(true)
    local t = UI.TicketFor and UI.TicketFor(r)
    ns.FX.Sold(r, count, value, t and (t.sellButton:IsVisible() and t.sellButton or t) or nil, profit)
  end)
end)
ns.Listen("BOUGHT", function(e)
  local t = UI.TicketFor and UI.TicketFor(e.recipe)
  ns.FX.Bought(e, t)
  -- the other recipes a shared mat was bought for: once the Kitchen has re-planned, stamp each
  -- ticket that now has nothing left to buy
  local others, seen = {}, { [e.recipe] = true }
  for _, it in ipairs(e.buy and e.buy.items or {}) do
    for _, r in ipairs(it.withRecipes or {}) do
      if not seen[r] then seen[r] = true; others[#others + 1] = r end
    end
  end
  if #others == 0 then return end
  ns.After(0, function()
    UI.Refresh(true)
    local n = 0
    for _, r in ipairs(others) do
      local o = UI.TicketFor and UI.TicketFor(r)
      local left = o and o.e and o.e.buy and #o.e.buy.items > 0
      if o and not left then ns.FX.Stamp(o, ns.Text("stampBought"), "accent2"); n = n + 1 end
    end
    ns.Log("debug", "bought for %s: %d other tickets stocked too", e.recipe.name, n)
  end)
end)
ns.Listen("COOKED", function(run, info)
  local from = frame and (UI.compact and frame.miniStove or (UI.stovePanel and UI.stovePanel:IsVisible() and UI.stovePanel)) or nil
  ns.FX.Cooked(run, info, from)
end)
ns.Listen("MEAT_BOUGHT", function(id, qty, total) ns.FX.Meat(id, qty, total) end)
