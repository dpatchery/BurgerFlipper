-- A fake World of Warcraft for Burger Flipper's tests: bags, a vendor, the auction house,
-- frames (with real show/hide/visibility and OnUpdate), timers on a fake clock, tooltips.
-- A test does:
--   local E = {}; LoadAddonFile("BurgerFlipper/tools/test/env.lua", "env", E)
--   E.Load()      -- loads the addon from its TOC and logs in
-- then drives it with E.Advance(seconds), E.Fire(event, ...), E.OpenVendor(), ...
local _, E = ...

unpack = unpack or table.unpack
E.printed = {}
function print(...)
  local parts = {}
  for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
  E.printed[#E.printed + 1] = table.concat(parts, " ")
end
function E.Last() return E.printed[#E.printed] or "" end
function E.Clear() for i = #E.printed, 1, -1 do E.printed[i] = nil end end
function E.Logged(pattern)
  for _, l in ipairs(BurgerFlipperDB and BurgerFlipperDB.log or {}) do if l:find(pattern) then return l end end
end
function E.Printed(pattern)
  for _, p in ipairs(E.printed) do if p:find(pattern) then return p end end
end
function E.Check(c, msg) if not c then error("FAIL: " .. tostring(msg), 2) end end
function E.Errors()
  local out = {}
  for _, p in ipairs(E.printed) do if p:find("error:") then out[#out + 1] = p end end
  return out
end
-- no Lua errors were caught by the addon's error printer, and no game global was tainted
function E.NoErrors(where)
  local errs = E.Errors()
  if #errs > 0 then error("FAIL: errors " .. (where or "") .. ":\n" .. table.concat(errs, "\n"), 2) end
  if E.globalWrites and #E.globalWrites > 0 then
    error("FAIL: Burger Flipper assigned game globals (this taints them; the game then blocks actions) "
      .. (where or "") .. ":\n" .. table.concat(E.globalWrites, "\n"), 2)
  end
end

function wipe(t) for k in pairs(t) do t[k] = nil end return t end
date = os.date
math.atan2 = math.atan2 or math.atan

---------------------------------------------------------------------------
-- Clock and timers

E.T = 1000          -- GetTime()
E.now = 1795550000  -- time()
function GetTime() return E.T end
function time() return E.now end

local afters, tickers, updaters, anims = {}, {}, {}, {}
C_Timer = {
  After = function(sec, f) afters[#afters + 1] = { at = E.T + (sec or 0), f = f } end,
  NewTicker = function(sec, f, n)
    local t = { every = sec, at = E.T + sec, f = f, left = n }
    t.Cancel = function() t.dead = true end
    t.IsCancelled = function() return t.dead end
    tickers[#tickers + 1] = t
    return t
  end,
  NewTimer = function(sec, f)
    local t = { Cancel = function(self) self.dead = true end }
    afters[#afters + 1] = { at = E.T + sec, f = function() if not t.dead then f(t) end end }
    return t
  end,
}

-- Moves the clock forward in steps, running due timers and the OnUpdate of visible frames.
function E.Advance(sec, step)
  step = step or 0.05
  local target = E.T + (sec or 0)
  repeat
    local dt = math.min(step, target - E.T)
    if dt < 0 then dt = 0 end
    E.T = E.T + dt
    E.now = E.now + dt
    for _ = 1, 50 do
      local due, rest = {}, {}
      for _, a in ipairs(afters) do if a.at <= E.T + 1e-9 then due[#due + 1] = a else rest[#rest + 1] = a end end
      afters = rest
      if #due == 0 then break end
      for _, a in ipairs(due) do a.f() end
    end
    for _, t in ipairs(tickers) do
      if not t.dead and t.at <= E.T + 1e-9 then
        t.at = t.at + t.every
        t.f(t)
        if t.left then t.left = t.left - 1; if t.left <= 0 then t.dead = true end end
      end
    end
    for f, fn in pairs(updaters) do
      if f:IsVisible() then fn(f, dt) end
    end
    for g in pairs(anims) do
      if g.finishAt and g.finishAt <= E.T then
        anims[g] = nil
        g.playing = false
        local fin = g.scripts.OnFinished
        if fin then fin(g) end
      end
    end
  until E.T >= target - 1e-9
end

-- Runs everything due now (timers set to 0s etc.).
function E.Pump() E.Advance(0) end

---------------------------------------------------------------------------
-- Frames

E.frames = {}
local NOOP = function() end
local METHODS = {}
local Obj

local function strip(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
E.Strip = strip

function METHODS.SetScript(self, name, fn)
  self.scripts[name] = fn
  if name == "OnUpdate" then updaters[self] = fn end
end
function METHODS.GetScript(self, name) return self.scripts[name] end
function METHODS.HookScript(self, name, fn)
  local old = self.scripts[name]
  METHODS.SetScript(self, name, function(...) if old then old(...) end fn(...) end)
end
function METHODS.SetText(self, t) self.text = t end
function METHODS.GetText(self) return self.text end
function METHODS.SetFormattedText(self, fmt, ...) self.text = string.format(fmt, ...) end
function METHODS.Show(self) self.shown = true; local s = self.scripts.OnShow; if s then s(self) end end
function METHODS.Hide(self) local was = self.shown; self.shown = false; local s = self.scripts.OnHide; if was and s then s(self) end end
function METHODS.SetShown(self, on) if on then METHODS.Show(self) else METHODS.Hide(self) end end
function METHODS.IsShown(self) return self.shown end
function METHODS.IsVisible(self)
  if not self.shown then return false end
  local p = self.parent
  if p == nil then return true end
  return p:IsVisible()
end
function METHODS.SetPoint(self, ...) self.points[#self.points + 1] = { ... } end
function METHODS.ClearAllPoints(self) self.points = {} end
function METHODS.GetPoint(self, i)
  local p = self.points[i or 1]
  if not p then return nil end
  return p[1], p[2], p[3], p[4], p[5]
end
function METHODS.SetAllPoints(self, other) self.points = { { "ALL", other } } end
function METHODS.SetSize(self, w, h) self.width, self.height = w, h end
function METHODS.SetWidth(self, w) self.width = w end
function METHODS.SetHeight(self, h) self.height = h end
function METHODS.GetWidth(self) return self.width end
function METHODS.GetHeight(self) return self.height end
function METHODS.GetSize(self) return self.width, self.height end
function METHODS.CreateTexture(self) return Obj("Texture", nil, self) end
function METHODS.CreateFontString(self) return Obj("FontString", nil, self) end
function METHODS.CreateAnimationGroup(self) return Obj("AnimationGroup", nil, self) end
function METHODS.CreateLine(self) return Obj("Line", nil, self) end
function METHODS.SetStartPoint(self, ...) self.startPoint = { ... } end
function METHODS.SetEndPoint(self, ...) self.endPoint = { ... } end
function METHODS.CreateAnimation(self) return Obj("Animation", nil, self) end
function METHODS.Play(self)
  if self.kind == "AnimationGroup" then self.playing = true; self.finishAt = E.T + 2; anims[self] = true end
end
function METHODS.Stop(self) self.playing = false; anims[self] = nil end
function METHODS.IsPlaying(self) return self.playing end
function METHODS.SetTexture(self, path) self.texture = path; return true end
function METHODS.GetTexture(self) return self.texture end
function METHODS.SetChecked(self, v) self.checked = v and true or false end
function METHODS.GetChecked(self) return self.checked end
function METHODS.SetEnabled(self, v) self.enabled = v and true or false end
function METHODS.Enable(self) self.enabled = true end
function METHODS.Disable(self) self.enabled = false end
function METHODS.IsEnabled(self) return self.enabled ~= false end
function METHODS.SetValue(self, v) self.value = v end
function METHODS.GetValue(self) return self.value end
function METHODS.GetStringWidth(self) return #strip(self.text) * 6 end
function METHODS.GetFrameLevel(self) return self.level or 1 end
function METHODS.SetFrameLevel(self, l) self.level = l end
function METHODS.GetEffectiveScale() return 1 end
function METHODS.GetLeft() return 100 end
function METHODS.GetRight() return 900 end
function METHODS.GetTop() return 700 end
function METHODS.GetBottom() return 100 end
function METHODS.GetCenter() return 500, 400 end
function METHODS.IsMouseOver(self) return self.mouseOver or false end
function METHODS.RegisterEvent(self, e)
  if E.missingEvents and E.missingEvents[e] then error("unknown event " .. e) end
  self.events[e] = true
end
function METHODS.RegisterUnitEvent(self, e) self.events[e] = true end
function METHODS.UnregisterEvent(self, e) self.events[e] = nil end
function METHODS.GetParent(self) return self.parent end
function METHODS.SetParent(self, p) self.parent = p end
function METHODS.SetFont(self, path) self.font = path; return true end
function METHODS.GetFont(self) return self.font or "Fonts\\FRIZQT__.TTF", 12, "" end
function METHODS.SetFontObject(self, f) self.fontObject = f end
function METHODS.HasFocus(self) return self.focus or false end
function METHODS.GetNumber(self) return tonumber(self.text) or 0 end
function METHODS.SetTextColor(self, r, g, b) self.color = { r, g, b } end
function METHODS.SetVertexColor(self, r, g, b, a) self.vertex = { r, g, b, a } end
function METHODS.SetAlpha(self, a) self.alpha = a end
function METHODS.GetAlpha(self) return self.alpha end
function METHODS.SetDesaturated(self, v) self.desaturated = v and true or false end
function METHODS.Click(self, button) local s = self.scripts.OnClick; if s then s(self, button or "LeftButton") end end
function METHODS.GetObjectType(self) return self.kind end
function METHODS.SetBackdropColor(self, r, g, b, a) self.backdropColor = { r, g, b, a } end
function METHODS.StartMoving() end
function METHODS.StopMovingOrSizing() end
-- tooltips
function METHODS.AddLine(self, text) self.lines[#self.lines + 1] = strip(text) end
function METHODS.AddDoubleLine(self, a, b) self.lines[#self.lines + 1] = strip(a) .. " | " .. strip(b) end
function METHODS.SetOwner(self) self.lines = {}; self.owned = true end
function METHODS.ClearLines(self) self.lines = {} end

function Obj(kind, name, parent)
  local o = { kind = kind, name = name, parent = parent, shown = true, points = {}, events = {}, scripts = {},
              width = 100, height = 20, lines = {} }
  setmetatable(o, { __index = function(_, k)
    if type(k) ~= "string" or not k:match("^%u") then return nil end   -- fields are nil, like on real frames
    return METHODS[k] or NOOP
  end })
  E.frames[#E.frames + 1] = o
  if name then _G[name] = o end
  return o
end
E.Obj = Obj

function CreateFrame(kind, name, parent) return Obj(kind or "Frame", name, parent) end
function CreateFont(name) return Obj("Font", name) end
UIParent = Obj("Frame", "UIParent")
WorldFrame = Obj("Frame", "WorldFrame")
Minimap = Obj("Frame", "Minimap")
GameFontNormal = Obj("Font", "GameFontNormal")
GameTooltip = Obj("GameTooltip", "GameTooltip")
GameTooltip.shown = false
ItemRefTooltip = Obj("GameTooltip", "ItemRefTooltip")
ItemRefTooltip.shown = false
UISpecialFrames = {}
StaticPopupDialogs = {}
E.popups = {}
function StaticPopup_Show(which) E.popups[#E.popups + 1] = which; local d = StaticPopupDialogs[which]; return d end
YES, NO = "Yes", "No"
E.cursor = { 0, 0 }
function GetCursorPosition() return E.cursor[1], E.cursor[2] end
E.flashes = 0
function FlashClientIcon() E.flashes = E.flashes + 1 end

-- Fires a game event at every frame registered for it.
function E.Fire(event, ...)
  for _, f in ipairs(E.frames) do
    if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
  end
end

-- The tooltip lines as one string.
function E.TipText(tt) return table.concat((tt or GameTooltip).lines, "\n") end

-- Frames whose text matches a pattern (visible ones only unless all).
function E.FindText(pattern, all)
  local out = {}
  for _, f in ipairs(E.frames) do
    if type(f.text) == "string" and strip(f.text):find(pattern) and (all or f:IsVisible()) then out[#out + 1] = f end
  end
  return out
end

---------------------------------------------------------------------------
-- Game data

E.names = {
  [12202] = "Tiger Meat", [159] = "Refreshing Spring Water", [4536] = "Shiny Red Apple",
  [12212] = "Jungle Stew", [12184] = "Raptor Flesh", [2692] = "Hot Spices", [12210] = "Roast Raptor",
  [3685] = "Raptor Egg", [3665] = "Curiously Tasty Omelet", [117] = "Tough Jerky", [2589] = "Linen Cloth",
  [12231] = "Recipe: Jungle Stew", [12228] = "Recipe: Roast Raptor", [5504] = "Tangy Clam Meat", [5527] = "Goblin Deviled Clams",
  [2678] = "Mild Spices",
}
E.sell = { [12212] = 100, [12210] = 75, [3665] = 50, [5527] = 30 }
E.stack = {}

function E.Name(id) return E.names[id] end
C_Item = {
  GetItemNameByID = function(id) return E.names[id] end,
  GetItemIconByID = function(id) return 1000 + id end,
  GetItemMaxStackSizeByID = function(id) return E.stack[id] or 20 end,
  GetItemInfo = function(id)
    if not E.names[id] then return nil end
    return E.names[id], nil, nil, nil, nil, nil, nil, E.stack[id] or 20, nil, nil, E.sell[id] or 0
  end,
  GetItemCount = function(id, includeBank) return E.Count(id) + (includeBank and ((E.bank[id] or 0) + E.BankCount(id)) or 0) end,
  GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, (E.class or {})[id] or 7 end,
  GetItemFamily = function(id) return (E.itemFamily or {})[id] or 0 end,
  RequestLoadItemDataByID = function() end,
}
GetItemInfo = C_Item.GetItemInfo

-- Bags: 5 bags x 16 slots, stacks of 20.
E.bags = {}
for b = 0, 4 do E.bags[b] = {} end
E.bags[-1] = {}     -- the bank's main slots (E.bankSlots of them, seen while the bank is open)
E.bankSlots = 24
E.extraSlots = {}   -- [bank bag] = slots (seen while the bank is open); make E.bags[bag] = {} too
E.family = {}       -- [bag] = bag family (0 = takes anything)
E.serverRefuse = {} -- [bag] = true: a put-down looks fine, then the server sends the item back
function E.BankCount(id)
  local n = 0
  for b, slots in pairs(E.extraSlots or {}) do
    for s = 1, slots do local it = E.bags[b] and E.bags[b][s]; if it and it.itemID == id then n = n + it.stackCount end end
  end
  for s = 1, E.bankSlots do local it = E.bags[-1][s]; if it and it.itemID == id then n = n + it.stackCount end end
  return n
end
function E.Add(id, n)
  local max = E.stack[id] or 20
  for b = 0, 4 do for s = 1, 16 do
    local it = E.bags[b][s]
    if n > 0 and it and it.itemID == id and it.stackCount < max then
      local k = math.min(n, max - it.stackCount); it.stackCount = it.stackCount + k; n = n - k
    end
  end end
  for b = 0, 4 do for s = 1, 16 do
    if n > 0 and not E.bags[b][s] then local k = math.min(n, max); E.bags[b][s] = { itemID = id, stackCount = k }; n = n - k end
  end end
  if n > 0 then error("bags full") end
end
function E.Take(id, n)
  for b = 0, 4 do for s = 1, 16 do
    local it = E.bags[b][s]
    if it and it.itemID == id and n > 0 then
      local k = math.min(n, it.stackCount); it.stackCount = it.stackCount - k; n = n - k
      if it.stackCount == 0 then E.bags[b][s] = nil end
    end
  end end
end
function E.Count(id)
  local n = 0
  for b = 0, 4 do for s = 1, 16 do local it = E.bags[b][s]; if it and it.itemID == id then n = n + it.stackCount end end end
  return n
end
function E.Empty() for b = 0, 4 do E.bags[b] = {} end end

E.money = 1000000
E.eaten = 0
E.merchantOpen = false
C_Container = {
  PickupContainerItem = function(b, s) E.Pickup(b, s) end,
  GetContainerNumFreeSlots = function(b)
    local f = 0
    for s = 1, C_Container.GetContainerNumSlots(b) do if not E.bags[b][s] then f = f + 1 end end
    return f, E.family[b] or 0
  end,
  GetContainerNumSlots = function(b)
    if b >= 0 and b <= 4 then return 16 end
    if b == -1 and BankFrame.shown then return E.bankSlots end
    if E.extraSlots[b] and BankFrame.shown then return E.extraSlots[b] end
    return 0
  end,
  GetContainerItemInfo = function(b, s)
    local it = E.bags[b] and E.bags[b][s]
    return it and { itemID = it.itemID, stackCount = it.stackCount, isLocked = it.locked or false }
  end,
  SplitContainerItem = function(b, s, n) E.Split(b, s, n) end,
  UseContainerItem = function(b, s)
    local it = E.bags[b][s]
    if not it then return end
    if not E.merchantOpen then E.eaten = E.eaten + 1; return end
    E.money = E.money + (E.sell[it.itemID] or 0) * it.stackCount
    E.bags[b][s] = nil
  end,
}
function GetMoney() return E.money end
function GetMoneyString(c) return string.format("%dc", c) end
E.me = "Brakka"
function UnitName() return E.me end
function GetRealmName() return "Emberfall" end
E.known = {}
function IsPlayerSpell(id) return E.known[id] or false end
E.shift, E.ctrl = false, false
function IsShiftKeyDown() return E.shift end
function IsControlKeyDown() return E.ctrl end
E.casting = false
function UnitCastingInfo() if E.casting then return "Cooking", nil, nil, (E.T - 1) * 1000, (E.T + 2) * 1000 end end
C_Spell = { GetSpellName = function(id) return "spell " .. id end, GetSpellTexture = function() return 1 end }
-- Where you are: Undercity (classic map numbers). E.maps[mapID] = parent map for sub-maps.
E.zone, E.mapID, E.faction, E.maps = "Undercity", 1458, "Horde", {}
E.race = nil   -- UnitRace's second value ("Orc", "Scourge"...), nil = unknown
function UnitRace() return E.race, E.race end
function GetRealZoneText() return E.zone end
function UnitFactionGroup() return E.faction end
C_Map = {
  GetBestMapForUnit = function() return E.mapID end,
  GetMapInfo = function(id) return { mapID = id, parentMapID = E.maps[id] or 0 } end,
}
-- Walks somewhere else (a zone change).
function E.GoTo(zone, mapID)
  E.zone, E.mapID = zone, mapID
  E.Fire("ZONE_CHANGED_NEW_AREA")
end

E.bank = {}   -- [itemID] = count in this character's bank

-- Rulesets: RP-PvP by default (E.rules[Enum.GameRule.X] = true/false)
E.rules = { [1] = true, [2] = true }
C_GameRules = { IsGameRuleActive = function(rule) return E.rules[rule] or false end }
function RegionalUniqueNamesEnabled() return true end

-- The mailbox: E.inbox = { { {itemID, count}, ... } } (one entry per mail)
E.inbox, E.sendItems, E.mailsSent = {}, {}, {}
MailFrame = Obj("Frame", "MailFrame")
MailFrame.shown = false
SendMailFrame = Obj("Frame", "SendMailFrame", MailFrame)
SendMailFrame.shown = false
MailFrameTab2 = Obj("Button", "MailFrameTab2", MailFrame)
MailFrameTab2.scripts.OnClick = function() SendMailFrame.shown = true end
SendMailNameEditBox = Obj("EditBox", "SendMailNameEditBox", SendMailFrame)
SendMailSubjectEditBox = Obj("EditBox", "SendMailSubjectEditBox", SendMailFrame)
ATTACHMENTS_MAX_SEND, ATTACHMENTS_MAX_RECEIVE = 12, 16
local cursor
function GetInboxNumItems() return #E.inbox end
function GetInboxItem(i, a)
  local it = E.inbox[i] and E.inbox[i][a]
  if it then return E.names[it[1]], it[1], 1, it[2] end
end
function GetSendMailItem(i)
  local it = E.sendItems[i]
  if it then return E.names[it.itemID], it.itemID, 1, it.stackCount end
end
-- Picks up a stack, or with one on the cursor puts it down: an empty slot takes it, the same item
-- takes what fits, another item swaps. E.refuse[bag] = true: that bag takes nothing.
E.refuse = {}
function E.Pickup(b, s)
  local it = E.bags[b] and E.bags[b][s]
  if not cursor then
    if it then cursor = { itemID = it.itemID, stackCount = it.stackCount, from = { b, s } }; E.bags[b][s] = nil end
    return
  end
  if not E.bags[b] or E.refuse[b] then return end
  if not it and E.serverRefuse[b] then
    local c = cursor
    cursor = nil
    E.bags[b][s] = { itemID = c.itemID, stackCount = c.stackCount, locked = true }
    C_Timer.After(0.1, function()
      E.bags[b][s] = nil
      local f = c.from
      local src = E.bags[f[1]][f[2]]
      if src then src.stackCount = src.stackCount + c.stackCount
      else E.bags[f[1]][f[2]] = { itemID = c.itemID, stackCount = c.stackCount } end
      E.Fire("UI_ERROR_MESSAGE", 1, "That item doesn't go in that container.")
    end)
    return
  end
  if not it then
    E.bags[b][s] = { itemID = cursor.itemID, stackCount = cursor.stackCount }; cursor = nil
  elseif it.itemID == cursor.itemID then
    local k = math.min(cursor.stackCount, (E.stack[it.itemID] or 20) - it.stackCount)
    it.stackCount, cursor.stackCount = it.stackCount + k, cursor.stackCount - k
    if cursor.stackCount == 0 then cursor = nil end
  else
    E.bags[b][s], cursor = { itemID = cursor.itemID, stackCount = cursor.stackCount }, { itemID = it.itemID, stackCount = it.stackCount, from = { b, s } }
  end
end
function E.Split(b, s, n)
  local it = E.bags[b] and E.bags[b][s]
  if cursor or not it or n >= it.stackCount then return end
  it.stackCount = it.stackCount - n
  cursor = { itemID = it.itemID, stackCount = n, from = { b, s } }
end
function E.Cursor() return cursor end
function ClickSendMailItemButton(i)
  if cursor and not E.sendItems[i] then E.sendItems[i] = cursor; cursor = nil end
end
function CursorHasItem() return cursor ~= nil end
function ClearCursor()
  if not cursor then return end
  local f = cursor.from
  local src = f and E.bags[f[1]] and E.bags[f[1]][f[2]]
  if f and not src then E.bags[f[1]][f[2]] = { itemID = cursor.itemID, stackCount = cursor.stackCount }
  elseif f and src.itemID == cursor.itemID then src.stackCount = src.stackCount + cursor.stackCount
  else E.Add(cursor.itemID, cursor.stackCount) end
  cursor = nil
end

-- The bank
BankFrame = Obj("Frame", "BankFrame")
BankFrame.shown = false
function E.OpenBank()
  BankFrame.shown = true
  E.Fire("BANKFRAME_OPENED")
  E.Advance(1)
end
function E.CloseBank()
  BankFrame.shown = false
  E.Fire("BANKFRAME_CLOSED")
  E.Pump()
end
-- E.mailNoAnswer: a wrong name. true = nothing comes back; a string = that error message only.
function SendMail(to, subject)
  if E.mailNoAnswer then
    local msg = E.mailNoAnswer
    if type(msg) == "string" then C_Timer.After(0.2, function() E.Fire("UI_ERROR_MESSAGE", 1, msg) end) end
    return
  end
  local items = {}
  for i, it in pairs(E.sendItems) do items[#items + 1] = it end
  E.mailsSent[#E.mailsSent + 1] = { to = to, subject = subject, items = items }
  C_Timer.After(0.2, function()
    E.sendItems = {}
    if E.mailFails then E.Fire("MAIL_FAILED") else E.Fire("MAIL_SEND_SUCCESS") end
  end)
end
function E.OpenMail()
  MailFrame.shown = true
  SendMailFrame.shown = false
  E.Fire("MAIL_SHOW")
  E.Fire("MAIL_INBOX_UPDATE")
  E.Advance(1.5)
end
function E.CloseMail()
  MailFrame.shown = false
  E.Fire("MAIL_CLOSED")
  E.Pump()
end
-- Takes everything out of the mailbox into the bags.
function E.TakeMail()
  for _, mail in ipairs(E.inbox) do for _, it in ipairs(mail) do E.Add(it[1], it[2]) end end
  E.inbox = {}
  E.Fire("MAIL_INBOX_UPDATE")
  E.Fire("BAG_UPDATE_DELAYED")
  E.Advance(1.5)
end
-- Logs out and in as another character (same account and saved variables).
function E.Relog(name, keepBags)
  E.Fire("PLAYER_LOGOUT")
  E.me = name
  if not keepBags then E.Empty() end
  E.bank = {}
  if not keepBags then E.bags[-1] = {} end
  E.Fire("PLAYER_LOGIN")
  E.Advance(1.5)
end

-- A vendor: water 5c, apples 5c, jerky; set E.vendor before opening.
E.vendor = { { id = 159, price = 5 }, { id = 4536, price = 5 }, { id = 117, price = 25 } }
function GetMerchantNumItems() return #E.vendor end
function GetMerchantItemID(i) return E.vendor[i] and E.vendor[i].id end
function GetMerchantItemMaxStack(i) return E.vendor[i] and E.vendor[i].maxStack or 20 end
C_MerchantFrame = { GetItemInfo = function(i)
  local v = E.vendor[i]
  return v and { price = v.price * (v.bundle or 1), stackCount = v.bundle or 1, numAvailable = v.available or -1, hasExtendedCost = v.extended or false }
end }
E.bought, E.buyCalls, E.refused, E.pending = {}, {}, {}, {}
-- Would n more of id fit, after the purchases still on their way?
function E.Fits(id, n)
  local max, room = E.stack[id] or 20, 0
  for _, x in ipairs(E.pending) do if x.id == id then n = n + x.n end end
  local others = 0
  for _, x in ipairs(E.pending) do if x.id ~= id then others = others + math.ceil(x.n / (E.stack[x.id] or 20)) end end
  for b = 0, 4 do for s = 1, 16 do
    local it = E.bags[b][s]
    if not it then room = room + max
    elseif it.itemID == id then room = room + max - it.stackCount end
  end end
  return n <= room - others * max
end
function BuyMerchantItem(i, q)
  local v = E.vendor[i]
  if not E.merchantOpen then E.buyCalls[#E.buyCalls + 1] = "closed"; return end
  local n = q or (v.bundle or 1)
  if (v.bundle or 1) > 1 then n = v.bundle end
  E.Check((q or 0) <= (v.maxStack or 20), "bought more than a stack in one call: " .. tostring(q))
  E.buyCalls[#E.buyCalls + 1] = n
  -- like the server: what doesn't fit is refused ("Inventory is full") and costs nothing
  if not E.Fits(v.id, n) then
    E.refused[#E.refused + 1] = n
    E.Fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
    return
  end
  E.bought[v.id] = (E.bought[v.id] or 0) + n
  E.money = E.money - v.price * n
  if (E.buyLag or 0) > 0 then
    E.pending[#E.pending + 1] = { id = v.id, n = n }
    local p = E.pending[#E.pending]
    C_Timer.After(E.buyLag, function()
      for i, x in ipairs(E.pending) do if x == p then table.remove(E.pending, i) end end
      E.Add(v.id, n); E.Fire("BAG_UPDATE_DELAYED")
    end)
  else
    E.Add(v.id, n)
  end
end
MerchantFrame = Obj("Frame", "MerchantFrame")
MerchantFrame.shown = false
function E.OpenVendor()
  E.merchantOpen = true
  MerchantFrame.shown = true
  E.Fire("MERCHANT_SHOW")
  E.Advance(0.5)
end
function E.CloseVendor()
  E.merchantOpen = false
  MerchantFrame.shown = false
  E.Fire("MERCHANT_CLOSED")
end

---------------------------------------------------------------------------
-- The auction house

E.listings = {}      -- [itemID] = { { unitPrice, quantity, numOwnerItems } } (commodities)
E.itemListings = {}  -- [itemID] = { { buyoutAmount, quantity, containsOwnerItem } }
E.sent = {}
E.ahReady = true
local shown = {}
C_AuctionHouse = {
  MakeItemKey = function(id) return { itemID = id } end,
  IsThrottledMessageSystemReady = function() return E.ahReady end,
  SendSearchQuery = function(key)
    E.sent[#E.sent + 1] = key.itemID
    if E.silentAH then return end
    if E.itemListings[key.itemID] then
      E.Fire("ITEM_SEARCH_RESULTS_UPDATED", key)
    else
      shown[key.itemID] = E.listings[key.itemID] or {}
      E.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", key.itemID)
    end
  end,
  GetNumCommoditySearchResults = function(id) return #(shown[id] or E.listings[id] or {}) end,
  HasFullCommoditySearchResults = function() return E.ahFull ~= false end,   -- E.ahFull = false: still coming in
  GetCommoditySearchResultInfo = function(id, i) return (shown[id] or E.listings[id] or {})[i] end,
  GetNumItemSearchResults = function(key) return #(E.itemListings[key.itemID] or {}) end,
  GetItemSearchResultInfo = function(key, i) return E.itemListings[key.itemID][i] end,
  GetBrowseResults = function() return E.browse or {} end,
  GetItemKeyInfo = function(key) return { isCommodity = E.itemListings[key.itemID] == nil } end,
  StartCommoditiesPurchase = function() end,
  ConfirmCommoditiesPurchase = function() end,
}
AuctionHouseFrame = Obj("Frame", "AuctionHouseFrame")
AuctionHouseFrame.shown = false
AuctionHouseFrame.CloseButton = Obj("Button", nil, AuctionHouseFrame)
AuctionHouseFrame.SearchBar = Obj("Frame", nil, AuctionHouseFrame)
AuctionHouseFrame.SearchBar.SearchBox = Obj("EditBox", nil, AuctionHouseFrame.SearchBar)
AuctionHouseFrame.SearchBar.StartSearch = function(self) E.blizzardSearches = (E.blizzardSearches or 0) + 1; E.lastBlizzardSearch = self.SearchBox.text end
AuctionHouseFrame.SelectBrowseResult = function(self, r) E.selectedBrowse = r.itemKey.itemID end
AuctionHouseFrame.CommoditiesBuyFrame = Obj("Frame", nil, AuctionHouseFrame)
AuctionHouseFrame.CommoditiesBuyFrame.shown = false
function E.OpenAH()
  AuctionHouseFrame.shown = true
  E.Fire("AUCTION_HOUSE_SHOW")
  E.Pump()
end
function E.CloseAH()
  AuctionHouseFrame.shown = false
  E.Fire("AUCTION_HOUSE_CLOSED")
  E.Pump()
end
function E.BuyOnAH(id, qty, total, fail)
  C_AuctionHouse.StartCommoditiesPurchase(id, qty)
  E.Fire("COMMODITY_PRICE_UPDATED", total / qty, total)
  C_AuctionHouse.ConfirmCommoditiesPurchase(id, qty)
  E.Fire(fail and "COMMODITY_PURCHASE_FAILED" or "COMMODITY_PURCHASE_SUCCEEDED")
  E.Pump()
end

---------------------------------------------------------------------------
-- Professions

E.schematics = {}   -- [recipeID] = { outputItemID, quantityMin, reagentSlotSchematics }
E.recipeInfo = {}   -- [recipeID] = { learned }
E.allRecipeIDs = {}
E.crafts, E.opened, E.requirements = {}, {}, {}
C_TradeSkillUI = {
  CraftRecipe = function(id, n) E.crafts[#E.crafts + 1] = { id = id, n = n } end,
  OpenTradeSkill = function(skillLine) E.opened[#E.opened + 1] = skillLine; return true end,
  GetRecipeRequirements = function(id) return E.requirements[id] or {} end,
  GetRecipeSchematic = function(id) return E.schematics[id] end,
  GetRecipeInfo = function(id) return E.recipeInfo[id] end,
  GetAllRecipeIDs = function() return E.allRecipeIDs end,
}

-- One cast of a recipe: the cast bar, then UNIT_SPELLCAST_SUCCEEDED.
function E.Cast(spell, seconds, product, made)
  E.casting = true
  E.Advance((seconds or 3) - 0.05)
  E.casting = false
  if product then E.Add(product, made or 1) end
  E.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", spell)
  E.Advance(0.05)
end

---------------------------------------------------------------------------
-- Everything else

function hooksecurefunc(t, name, fn)
  if type(t) == "string" then t, name, fn = _G, t, name end
  local orig = t[name]
  if not orig then return end
  t[name] = function(...) local r = { orig(...) }; fn(...); return unpack(r) end
end
Enum = { TooltipDataType = { Item = 0 }, AuctionHouseSortOrder = { Price = 0 }, GameRule = { PvPRuleset = 1, RPRuleset = 2, HardcoreRuleset = 3 } }
E.tooltipHooks = {}
TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) E.tooltipHooks[#E.tooltipHooks + 1] = fn end }
function E.HoverItem(id, tt)
  tt = tt or GameTooltip
  tt.lines = {}
  local s = tt.scripts.OnTooltipCleared
  if s then s(tt) end
  for _, fn in ipairs(E.tooltipHooks) do fn(tt, { id = id }) end
  return E.TipText(tt)
end
SOUNDKIT = { LOOT_WINDOW_COIN_SOUND = 120, IG_QUEST_LIST_COMPLETE = 878, IG_CHARACTER_INFO_TAB = 841,
             IG_MAINMENU_OPTION_CHECKBOX_ON = 856, U_CHAT_SCROLL_BUTTON = 1115 }
E.sounds = {}
function PlaySound(id) E.sounds[#E.sounds + 1] = id end
SlashCmdList = {}
C_AddOns = { GetAddOnMetadata = function() return "1.0.0-test" end, IsAddOnLoaded = function() return false end }

---------------------------------------------------------------------------
-- Loading the addon

E.ns = {}
function E.Files()
  local toc = ReadFile and ReadFile("BurgerFlipper/BurgerFlipper.toc")
  if not toc then error("run with BurgerFlipper/tools/test/run.js (it provides ReadFile)") end
  local files = {}
  for line in toc:gmatch("[^\r\n]+") do
    if line:match("%.lua%s*$") and not line:match("^#") then files[#files + 1] = (line:gsub("\\", "/"):gsub("%s+$", "")) end
  end
  return files
end

-- Taint guard: from here on, every global that already exists (the game's) lives in a shadow
-- table, so assigning one goes through __newindex, where we see who did it. Burger Flipper's own
-- globals (BurgerFlipper*, SLASH_BURGERFLIPPER*) are fine; anything else from its files is
-- recorded, and the game's issecurevariable() answers "tainted" for it, like the real one would.
E.globalWrites, E.tainted = {}, {}
local rawset, pairs, type, tostring, setmetatable, debugInfo = rawset, pairs, type, tostring, setmetatable, debug.getinfo
local function WatchGlobals()
  local shadow = {}
  for k, v in pairs(_G) do
    if type(k) == "string" and k ~= "_G" then shadow[k] = v end
  end
  for k in pairs(shadow) do rawset(_G, k, nil) end
  setmetatable(_G, {
    __index = shadow,
    __newindex = function(t, k, v)
      local info = debugInfo(2, "Sl")
      local src = info and info.source or "?"
      local mine = src:find("^@BurgerFlipper/") and not src:find("tools/test")
      if shadow[k] ~= nil then
        if mine and not (type(k) == "string" and (k:find("^BurgerFlipper") or k:find("^SLASH_BURGERFLIPPER"))) then
          E.globalWrites[#E.globalWrites + 1] = tostring(k) .. " assigned at " .. src:sub(2) .. ":" .. tostring(info.currentline)
          E.tainted[k] = "BurgerFlipper"
        end
        shadow[k] = v
      else
        rawset(t, k, v)
      end
    end,
  })
end
function issecurevariable(t, k)
  if k == nil then t, k = nil, t end
  if t == nil and E.tainted[k] then return false, E.tainted[k] end
  return true, nil
end

-- Loads the addon (saved variables as given) and logs in.
function E.Load(saved)
  WatchGlobals()
  BurgerFlipperDB = saved
  for _, f in ipairs(E.Files()) do LoadAddonFile("BurgerFlipper/" .. f, "BurgerFlipper", E.ns) end
  E.Fire("ADDON_LOADED", "BurgerFlipper")
  E.Fire("PLAYER_LOGIN")
  E.Pump()
  return E.ns
end
