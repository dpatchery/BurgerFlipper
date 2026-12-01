-- Burger Flipper: buy meat at the AH, buy the vendor mats, cook in bulk, sell the food to a
-- vendor. Everything lives in one window (UI/Window.lua), dressed up as a shift in a capital
-- city's kitchen (Themes/).
--
-- This file: the namespace, error-safe calls (this client hides Lua errors), events, internal
-- messages, timers and the saved variables.
local ADDON, ns = ...
BurgerFlipper = ns   -- global: handy for /dump

ns.name = ADDON
ns.unpack = unpack or table.unpack
local unpack = ns.unpack

local meta = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
ns.version = (meta and meta(ADDON, "Version")) or "1.0.0"

---------------------------------------------------------------------------
-- The diagnostic log: BurgerFlipperDB.log in WTF\Account\<account>\SavedVariables\BurgerFlipper.lua
-- (one log for the account; everything else is per ruleset, see "Saved variables" below)
-- (written when you log out or /reload). Errors with their stack, actions the game blocked,
-- logins, and what each part did (AH searches, buy screens read, vendor jobs, cooking runs...).
-- ns.Log(level, fmt, ...): level "error" | "warn" | "info" | "debug" (debug only with /bf debug).
-- /bf log shows the end of it in chat.

local MAX_LOG = 1500
local preLog = {}   -- lines from before the saved variables loaded

local function Str(v)
  if issecretvalue and issecretvalue(v) then return "<secret>" end
  local ok, s = pcall(tostring, v)
  return ok and s or "<?>"
end
ns.Str = Str

function ns.Log(level, fmt, ...)
  if level == "debug" and not (ns.S and ns.S.debugLog) then return end
  local msg = Str(fmt)
  local n = select("#", ...)
  if n > 0 then
    local args = { ... }
    for i = 1, n do if type(args[i]) ~= "number" then args[i] = Str(args[i]) end end
    local ok, s = pcall(string.format, msg, unpack(args, 1, n))
    msg = ok and s or (msg .. " | " .. table.concat(args, ", "))
  end
  local line = (date and date("%m-%d %H:%M:%S") or "") .. " " .. level:upper() .. " " .. msg
  local log = ns.root and ns.root.log
  if log then
    log[#log + 1] = line
    while #log > MAX_LOG do table.remove(log, 1) end
  else
    preLog[#preLog + 1] = line
  end
end

-- The trail: the last things Burger Flipper's code did (events handled, hooks run, buttons
-- clicked), kept in memory only. When the game blocks an action, the log gets the last 15
-- seconds of it, so a block says what ran just before it.
local TRAIL = 40
local trailT, trailW, trailA, trailN = {}, {}, {}, 0
function ns.Trail(what, arg)
  trailN = trailN % TRAIL + 1
  trailT[trailN], trailW[trailN], trailA[trailN] = GetTime and GetTime() or 0, what, arg
end
function ns.TrailSince(sec)
  local now, out = GetTime and GetTime() or 0, {}
  for k = 0, TRAIL - 1 do
    local i = (trailN - k - 1) % TRAIL + 1
    local t = trailT[i]
    if not t or now - t > sec then break end
    out[#out + 1] = string.format("-%.1fs %s%s", now - t, Str(trailW[i]), trailA[i] ~= nil and (" " .. Str(trailA[i])) or "")
  end
  return out
end

local function Stack(skip)
  if debugstack then return debugstack(skip or 3, 10, 0) or "" end
  if debug and debug.traceback then return debug.traceback("", skip or 3) end
  return ""
end

---------------------------------------------------------------------------
-- Chat and errors

local PREFIX = "|cff9fd36bBurger Flipper|r: "
function ns.Print(msg) print(PREFIX .. tostring(msg)) end

-- Errors print in chat once per session (the game hides Lua errors) and go in the log with
-- their stack; repeats are counted and logged at logout.
ns.errors = {}
local seen = {}
local function OnError(err)
  err = Str(err)
  if seen[err] then
    seen[err] = seen[err] + 1
    return
  end
  seen[err] = 1
  ns.errors[#ns.errors + 1] = err
  ns.Log("error", "%s\n%s", err, Stack(3))
  print(PREFIX .. "|cffff5555error:|r " .. err .. " |cff999999(logged: /bf log)|r")
end

-- Runs fn(...) and reports any error. Returns ok, results...
function ns.Safe(fn, ...)
  return xpcall(fn, OnError, ...)
end

-- A function that runs fn safely (for SetScript, hooks, timers).
function ns.Wrap(fn)
  return function(...)
    local res = { ns.Safe(fn, ...) }
    if res[1] then return unpack(res, 2) end
  end
end

---------------------------------------------------------------------------
-- Timers (every callback runs through Safe)

function ns.After(sec, fn, ...)
  local n, args = select("#", ...), { ... }
  C_Timer.After(sec, function() ns.Safe(fn, unpack(args, 1, n)) end)
end

function ns.Ticker(sec, fn, iterations)
  local t
  t = C_Timer.NewTicker(sec, function() ns.Safe(fn, t) end, iterations)
  return t
end

-- Runs fn once, sec seconds after the last of a burst of calls with the same key.
local pendingKeys = {}
function ns.Soon(key, sec, fn)
  if pendingKeys[key] then return end
  pendingKeys[key] = true
  C_Timer.After(sec or 0.2, function()
    pendingKeys[key] = nil
    ns.Safe(fn)
  end)
end

---------------------------------------------------------------------------
-- Game events: ns.On(event, fn(event, ...)). Returns false if this client lacks the event.

local handlers = {}
-- handled before login too (blocked actions can happen while the UI loads)
local EARLY = { ADDON_LOADED = true, PLAYER_LOGIN = true, PLAYER_LOGOUT = true,
  ADDON_ACTION_BLOCKED = true, ADDON_ACTION_FORBIDDEN = true, MACRO_ACTION_BLOCKED = true, MACRO_ACTION_FORBIDDEN = true }
local eventFrame = CreateFrame("Frame")
ns.eventFrame = eventFrame

function ns.On(event, fn)
  local list = handlers[event]
  if not list then
    local ok, err = pcall(eventFrame.RegisterEvent, eventFrame, event)
    if not ok then
      ns.Log("warn", "event %s isn't in this client (%s)", event, err)
      return false
    end
    list = {}
    handlers[event] = list
  end
  list[#list + 1] = fn
  return true
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
  local list = handlers[event]
  if not list or (not ns.ready and not EARLY[event]) then return end
  ns.Trail(event)
  for i = 1, #list do ns.Safe(list[i], event, ...) end
end)

-- Unit events for one unit (UNIT_SPELLCAST_* for "player").
function ns.OnUnit(event, unit, fn)
  local f = CreateFrame("Frame")
  if not pcall(f.RegisterUnitEvent, f, event, unit) then
    ns.Log("warn", "RegisterUnitEvent(%s, %s) failed: trying RegisterEvent", event, unit)
    if not pcall(f.RegisterEvent, f, event) then
      ns.Log("warn", "event %s isn't in this client", event)
      return false
    end
  end
  f:SetScript("OnEvent", function(_, ev, u, ...)
    if not ns.ready or u ~= unit then return end
    ns.Trail(ev, (select(2, ...)))
    ns.Safe(fn, ev, u, ...)
  end)
  return true
end

---------------------------------------------------------------------------
-- Internal messages between the parts: ns.Listen("PRICES", fn), ns.Send("PRICES", ...)

local listeners = {}
function ns.Listen(msg, fn)
  listeners[msg] = listeners[msg] or {}
  table.insert(listeners[msg], fn)
end

function ns.Send(msg, ...)
  local list = listeners[msg]
  if not list then return end
  for i = 1, #list do ns.Safe(list[i], ...) end
end

---------------------------------------------------------------------------
-- Saved variables

ns.DEFAULTS = {
  version = 8,
  settings = {
    autoAH = true,         -- open the window with the auction house
    autoVendor = true,     -- open it at a vendor when there's something to buy or sell
    tooltip = true,        -- profit section on unlearned cooking recipe tooltips
    batch = true,          -- batch estimate in the Market tab while a meat's buy screen is open
    stove = true,          -- show cooking runs in the window
    stoveMin = 5,          -- smallest run the stove follows
    sounds = true,
    celebrate = "full",    -- "full" | "subtle" | "off"
    keepSlots = 1,         -- bag slots kept free when buying mats (room for the food)
    sort = "profit",       -- "profit" (per craft) | "gpm" (per minute) | "name"
    searchWith = "auto",   -- "auto" | "auctionator" | "blizzard"
    ahButton = true,       -- burger button on the auction house window
    minimap = true,        -- minimap button
    minimapAngle = 205,
    star2 = 10,            -- gold per hour for a 2-mark rating
    star3 = 15,            -- ... and for 3
    theme = "auto",        -- the kitchen's look: "auto" = the city you're in, or a theme's id
    tab = "market",
    allRecipes = false,    -- Recipes tab: list unlearned recipes too
    pos = nil,             -- { point, x, y } once dragged; nil = docked beside the AH / vendor
    debugLog = false,      -- verbose diagnostic log (/bf debug)
    keep = {},             -- [itemID] = true: never put in the bank by "stash for the shift" (/bf keep)
    ledgerPeriod = "today", -- the Ledger tab: "today" | "week" | "month" | "all"
    countdown = true,      -- the big countdown board while cooking (its X turns it off)
    countdownPos = nil,    -- { point, x, y } once dragged
  },
  chars = {},          -- ["Name-Realm"] = { bonus, selected = {[key]=true}, known = {[spellID]=true}, seeded }
  custom = {},         -- [key] = user-added recipe { name, product, yield, reagents = {{id, n}}, recipeID }
  vendorItems = {},    -- [itemID] = true (seen at a vendor / marked) or false (marked as one you bring)
  vendorPrices = {},   -- [itemID] = copper per item, as last seen at a vendor
  ahPrices = {},       -- [itemID] = { min, minQty (listed at that price), minTime, time, none (none listed now) }
  lots = {},           -- [itemID] = { {qty, unit, time, by} }: AH purchases still in stock, oldest first (Stock.lua)
  holdings = {},       -- [char key] = { name, bags = {[id]=n}, bank = {}, mail = {}, time }: meat each character holds
  transit = {},        -- [character name] = { [itemID] = n }: meat mailed to them, not yet seen in their mailbox
  stockLog = {},       -- the batches' history, newest last: "12-01 08:00 Brakka: 55 Tiger Meat bought at 7s 36c each..." (Stock.lua)
  cook = nil,          -- the character the meat is mailed to (set in Settings, or the first to cook)
  recipeIDs = {},      -- [food itemID] = recipe spell ID (learned from crafting)
  craftTimes = {},     -- [recipe spell ID] = seconds per craft, measured
  yields = {},         -- [recipe spell ID] = made per craft from the game's schematic
  yieldOverride = {},  -- [recipe key] = made per craft, set by you in the Recipes tab
  stats = {},          -- [recipe key] = lifetime { crafts, made, runs, cookTime, soldCount, earned, cost, est, margin, marginTime, bestGPM }
  days = {},           -- ["2026-11-25"] = { orders, bests, meat, mats, r = { [recipe key] = { sold, revenue, cost, ... } } } (Ledger.lua)
  food = {},           -- [food itemID] = { qty, cost, time }: what the food you cooked cost, until sold (Stock.lua)
}

local function Fill(t, defaults)
  for k, v in pairs(defaults) do
    if t[k] == nil then
      if type(v) == "table" then t[k] = {}; Fill(t[k], v) else t[k] = v end
    elseif type(v) == "table" and type(t[k]) == "table" then
      Fill(t[k], v)
    end
  end
end
ns.Fill = Fill

local CHAR_DEFAULTS = { selected = {}, known = {}, stash = {} }   -- stash: [itemID] = n put in the bank (UI/Bank.lua)

function ns.CharKey()
  local name = UnitName and UnitName("player") or "?"
  local realm = (GetRealmName and GetRealmName()) or ""
  if realm == "" and GetNormalizedRealmName then realm = GetNormalizedRealmName() or "" end
  if issecretvalue and (issecretvalue(name) or issecretvalue(realm)) then
    ns.Log("warn", "the character or realm name is a secret value: using 'player'")
    return "player", "player", ""
  end
  realm = realm:gsub("%s", "")
  return name .. (realm ~= "" and ("-" .. realm) or ""), name, realm
end

-- Saved data from older versions.
function ns.Upgrade(db)
  if (db.version or 1) < 2 then
    -- 1.0.2: no more "average of the cheapest 100": only the cheapest price is kept
    db.settings.depth = nil
    for _, rec in pairs(db.ahPrices) do
      if type(rec) == "table" then rec.avg, rec.avgTime, rec.depth, rec.qty = nil, nil, nil, nil end
    end
    db.version = 2
    ns.Log("info", "saved data upgraded to version 2 (AH averages removed)")
  end
  if db.version < 3 then
    -- 1.0.6: rating defaults 10g / 15g an hour (were 5 / 20); numbers you changed are kept
    local s = db.settings
    if s.star2 == 5 then s.star2 = 10 end
    if s.star3 == 20 then s.star3 = 15 end
    db.version = 3
    ns.Log("info", "saved data upgraded to version 3 (ratings: 2 marks from %s g/h, 3 from %s g/h)", ns.Str(s.star2), ns.Str(s.star3))
  end
  if db.version < 4 then
    -- 1.0.8: the one-time import from an earlier prototype is gone; so are its leftovers
    db.migratedFromTPU, db.migratedAt, db.legacyBonus, db.defaultSelection = nil, nil, nil, nil
    for _, c in pairs(db.chars) do if type(c) == "table" then c.bonusAdopted = nil end end
    db.version = 4
    ns.Log("info", "saved data upgraded to version 4 (import leftovers removed)")
  end
  if db.version < 5 then
    -- 1.0.9: "what you paid" becomes purchase batches (lots)
    for id, rec in pairs(db.paid or {}) do
      if type(rec) == "table" and rec.unit and (rec.qty or 0) > 0 and not db.lots[id] then
        db.lots[id] = { { qty = rec.qty, unit = rec.unit, time = rec.time or time(), by = "?" } }
      end
    end
    db.paid = nil
    db.version = 5
    ns.Log("info", "saved data upgraded to version 5 (purchase batches)")
  end
  if db.version < 6 then
    -- 1.2.0: the books count profit when food sells (what it cost to make), per day
    db.version = 6
    ns.Log("info", "saved data upgraded to version 6 (profit per day, food costs)")
  end
  if db.version < 7 then
    -- 1.2.3: the books start clean. Sales recorded before the pantry knew what food cost had their
    -- cost guessed; they're dropped (beta: no estimates shown). Cooking records stay: crafts, made
    -- per craft, time at the stove, best runs. The pantry (what your stock cost) stays too.
    local n = 0
    for _, s in pairs(db.stats or {}) do
      if type(s) == "table" then
        n = n + (s.soldCount or 0)
        s.soldCount, s.earned, s.cost, s.est, s.costLater = 0, 0, 0, nil, nil
      end
    end
    db.days = {}
    db.version = 7
    ns.Log("info", "saved data upgraded to version 7 (books cleared: %d sales with guessed costs dropped)", n)
  end
  if db.version < 8 then
    -- 1.4.0: the kitchen dresses as the city you're in. Undercity was the only choice before, so
    -- it wasn't really picked: it becomes "Where you are".
    local s = db.settings
    if s.theme == "undercity" or s.theme == nil then s.theme = "auto" end
    db.version = 8
    ns.Log("info", "saved data upgraded to version 8 (kitchen: %s)", ns.Str(s.theme))
  end
end

-- The ruleset this character plays on ("RPPvP", "PvP", ...): each has its own settings, recipes,
-- prices and stock (characters on different rulesets share no AH and can't mail each other).
-- The same grouping Auctionator uses: per ruleset with regionally unique names, else per realm.
local function RuleActive(rule)
  if not (rule and C_GameRules and C_GameRules.IsGameRuleActive) then return false end
  local ok, v = pcall(C_GameRules.IsGameRuleActive, rule)
  return ok and v == true
end

function ns.RulesetKey()
  local ok, regional = pcall(function() return RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled() end)
  if ok and regional == true and Enum and Enum.GameRule then
    local G = Enum.GameRule
    local pvp, rp = RuleActive(G.PvPRuleset), RuleActive(G.RPRuleset)
    if pvp and rp then return "RPPvP" end
    if pvp then return "PvP" end
    if rp then return "RP" end
    if RuleActive(G.HardcoreRuleset) then return "HC" end
    return "PvE"
  end
  local name = GetRealmName and GetRealmName()
  if type(name) == "string" and name ~= "" and not (issecretvalue and issecretvalue(name)) then return name end
  return "default"
end

-- 1.0.8 and before kept everything at the top of BurgerFlipperDB. It belongs to the ruleset of
-- the characters in it: moved there the first time one of them logs in.
local function MoveOldData(root, rs, key, name)
  if root.settings == nil then return end
  local chars = type(root.chars) == "table" and root.chars or {}
  if not (chars[key] or chars[name]) and next(chars) ~= nil then
    ns.Log("info", "older saved data (characters: %s) waits for one of them to log in", (function()
      local t = {}
      for k in pairs(chars) do t[#t + 1] = tostring(k) end
      return table.concat(t, ", ")
    end)())
    return
  end
  local moved = 0
  for k, v in pairs(root) do
    if k ~= "log" and k ~= "rulesets" then
      if rs[k] == nil then rs[k] = v; moved = moved + 1 end
      root[k] = nil
    end
  end
  ns.Log("info", "older saved data moved into this ruleset (%d entries)", moved)
end

-- WoW Forever characters have a surname ("Brakka Emberfall"), and mail needs it. No documented
-- API returns it (C_PlayerInfo.ShouldDisplaySurname is all the wiki lists), so this tries what
-- might, logs what each one gave, and keeps a surname that looks right: a "<name> <surname>"
-- string, or a string from a function or field with "surname" in its name.
local function ProbeSurname(name)
  local seen, sur = {}, nil
  local function Take(v, bare)
    if sur or type(v) ~= "string" or (issecretvalue and issecretvalue(v)) then return end
    local rest = v:sub(1, #name + 1) == name .. " " and v:sub(#name + 2) or nil
    if rest and rest:match("%S") then sur = rest:match("^%s*(.-)%s*$")
    elseif bare and v:match("^%a[%a' ]*$") and v ~= name then sur = v end
  end
  local function Try(label, bare, f, ...)
    if type(f) ~= "function" then return end
    local r = { pcall(f, ...) }
    if not r[1] then seen[#seen + 1] = label .. "=error"; return end
    local parts = {}
    for i = 2, math.min(#r, 5) do
      local v = r[i]
      if type(v) == "table" then
        local keys = {}
        for k, x in pairs(v) do
          if type(x) == "string" or type(x) == "boolean" then keys[#keys + 1] = tostring(k) .. ":" .. Str(x) end
          if type(k) == "string" then Take(x, k:lower():find("surname") ~= nil) end
        end
        table.sort(keys)
        parts[#parts + 1] = "{" .. table.concat(keys, ","):sub(1, 200) .. "}"
      else
        parts[#parts + 1] = Str(v)
        Take(v, bare)
      end
    end
    seen[#seen + 1] = label .. "=" .. table.concat(parts, "/")
  end
  Try("UnitName", false, UnitName, "player")
  Try("UnitFullName", false, UnitFullName, "player")
  Try("GetUnitName", false, GetUnitName, "player", true)
  Try("UnitNameUnmodified", false, UnitNameUnmodified, "player")
  if UnitGUID and GetPlayerInfoByGUID then
    local ok, guid = pcall(UnitGUID, "player")
    if ok and guid and not (issecretvalue and issecretvalue(guid)) then Try("GetPlayerInfoByGUID", false, GetPlayerInfoByGUID, guid) end
  end
  local PI = C_PlayerInfo
  if type(PI) == "table" then
    Try("C_PlayerInfo.GetPlayerCharacterData", false, PI.GetPlayerCharacterData)
    local names = {}
    for k in pairs(PI) do if type(k) == "string" and k:lower():find("surname") then names[#names + 1] = k end end
    table.sort(names)
    local loc = PlayerLocation and PlayerLocation.CreateFromUnit and select(2, pcall(PlayerLocation.CreateFromUnit, PlayerLocation, "player"))
    for _, k in ipairs(names) do
      Try("C_PlayerInfo." .. k, true, PI[k])
      if type(loc) == "table" and k:match("^Get") then Try("C_PlayerInfo." .. k .. "(player)", true, PI[k], loc) end
    end
  end
  ns.Log("info", "names: %s -> surname %s", table.concat(seen, "; "), sur and ("'" .. sur .. "'") or "not found")
  return sur
end

-- BurgerFlipperDB = { log = {...}, rulesets = { [ruleset] = { settings, chars, ... (DEFAULTS) } } }
-- ns.root is BurgerFlipperDB; ns.db is this ruleset's table (from PLAYER_LOGIN on).
ns.On("ADDON_LOADED", function(_, name)
  if name ~= ADDON then return end
  BurgerFlipperDB = BurgerFlipperDB or {}
  ns.root = BurgerFlipperDB
  ns.root.log = ns.root.log or {}
  ns.root.rulesets = ns.root.rulesets or {}
  for _, line in ipairs(preLog) do table.insert(ns.root.log, line) end
  wipe(preLog)
end)

local function Loaded(addon)
  local f = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
  local ok, loaded = pcall(f, addon)
  return ok and loaded and true or false
end

ns.On("PLAYER_LOGIN", function()
  if not ns.root then return end
  local key, name, realm = ns.CharKey()
  local ruleset = ns.RulesetKey()
  ns.ruleset = ruleset
  ns.root.rulesets[ruleset] = ns.root.rulesets[ruleset] or {}
  local rs = ns.root.rulesets[ruleset]
  MoveOldData(ns.root, rs, key, name)
  Fill(rs, ns.DEFAULTS)
  ns.db = rs
  ns.S = rs.settings
  ns.Upgrade(rs)
  -- an earlier login saved this character without a realm: keep its ticks under the full key
  if key ~= name and not ns.db.chars[key] and ns.db.chars[name] then
    ns.db.chars[key], ns.db.chars[name] = ns.db.chars[name], nil
    ns.Log("info", "moved character data from '%s' to '%s'", name, key)
  end
  ns.charKey, ns.charName = key, name
  ns.db.chars[key] = ns.db.chars[key] or {}
  ns.char = ns.db.chars[key]
  Fill(ns.char, CHAR_DEFAULTS)
  local okS, sur = pcall(ProbeSurname, name)
  if not okS then ns.Log("warn", "names: the surname probe failed: %s", Str(sur))
  elseif sur then ns.char.surname = sur end
  local version, build, _, interface = "?", "?", nil, "?"
  if GetBuildInfo then version, build, _, interface = GetBuildInfo() end
  ns.Log("info", "==== login: Burger Flipper %s, client %s (%s, interface %s), %s, ruleset %s, realm '%s', locale %s. "
    .. "Loaded: Auctionator=%s",
    ns.version, version, build, interface, key, ruleset, realm or "", GetLocale and GetLocale() or "?",
    Str(Loaded("Auctionator")))
  ns.ready = true
  ns.Send("LOGIN")     -- theme, recipe registry, selection seeding
  ns.Send("READY")     -- everything else
  ns.After(3, ns.TaintCheck, "login")
end)

---------------------------------------------------------------------------
-- Blocked actions: the game stopped an addon from calling a protected function. Logged
-- (every addon's: the blame isn't always where the taint started), and ours said in chat.

-- What was going on when the game blocked something: the frame under the mouse, the cursor,
-- spell targeting, an open popup.
local function FrameName(f)
  if not f then return "none" end
  local ok, n = pcall(function() return f.GetDebugName and f:GetDebugName() or f:GetName() end)
  return ok and Str(n) or "?"
end
local function Context()
  local parts = {}
  local focus
  if GetMouseFoci then local ok, t = pcall(GetMouseFoci); focus = ok and type(t) == "table" and t[1] or nil
  elseif GetMouseFocus then local ok, f = pcall(GetMouseFocus); focus = ok and f or nil end
  parts[#parts + 1] = "mouse over " .. FrameName(focus)
  if GetCursorInfo then
    local ok, kind, a = pcall(GetCursorInfo)
    if ok and kind then parts[#parts + 1] = "cursor " .. Str(kind) .. " " .. Str(a) end
  end
  if SpellIsTargeting then
    local ok, yes = pcall(SpellIsTargeting)
    if ok and yes then parts[#parts + 1] = "spell targeting" end
  end
  for i = 1, 4 do
    local p = _G["StaticPopup" .. i]
    if p and p.IsShown and p:IsShown() then parts[#parts + 1] = "popup " .. Str(p.which) end
  end
  return table.concat(parts, ", ")
end

local blockedSaid = {}
local function Blocked(event, addon, func)
  ns.Log("warn", "%s: addon=%s function=%s inCombat=%s", event, addon, func,
    Str(InCombatLockdown and InCombatLockdown()))
  if addon == ADDON then
    ns.Safe(function()
      ns.Log("warn", "  when blocked: %s", Context())
      local trail = ns.TrailSince(15)
      ns.Log("warn", "  Burger Flipper ran just before (newest first): %s", #trail > 0 and table.concat(trail, "; ") or "nothing")
    end)
  end
  if addon == ADDON and not blockedSaid[func or "?"] then
    blockedSaid[func or "?"] = true
    ns.Print("|cffff5555the game blocked|r " .. Str(func) .. " (logged: /bf log shows it). If it keeps happening, "
      .. "please report it with what you were doing and the log.")
    ns.After(0, ns.TaintCheck, "after a blocked action")
  end
end
for _, ev in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "MACRO_ACTION_BLOCKED", "MACRO_ACTION_FORBIDDEN" }) do
  ns.On(ev, Blocked)
end

-- Taint check: are the Blizzard globals and functions Burger Flipper touches still secure?
-- (Assigning one of them from addon code "taints" it, and the game then blocks Blizzard's own
-- protected actions that read it, blaming this addon.)
local TAINT_GLOBALS = { "StaticPopupDialogs", "UISpecialFrames", "SlashCmdList", "GameTooltip", "ItemRefTooltip",
  "TooltipDataProcessor", "C_TradeSkillUI", "C_AuctionHouse", "UIParent", "Minimap", "AuctionHouseFrame",
  "MerchantFrame", "ProfessionsFrame", "StaticPopup_Show" }
local TAINT_KEYS = { { "C_TradeSkillUI", "CraftRecipe" }, { "C_AuctionHouse", "StartCommoditiesPurchase" },
  { "C_AuctionHouse", "ConfirmCommoditiesPurchase" }, { "_G", "DoTradeSkill" } }

function ns.TaintCheck(reason)
  if not issecurevariable then return end
  local bad = {}
  for _, name in ipairs(TAINT_GLOBALS) do
    if _G[name] ~= nil then
      local ok, secure, by = pcall(issecurevariable, name)
      if ok and not secure then bad[#bad + 1] = name .. " (by " .. Str(by) .. ")" end
    end
  end
  for _, k in ipairs(TAINT_KEYS) do
    local t = k[1] == "_G" and _G or _G[k[1]]
    if type(t) == "table" and t[k[2]] ~= nil then
      local ok, secure, by = pcall(issecurevariable, t, k[2])
      if ok and not secure then bad[#bad + 1] = k[1] .. "." .. k[2] .. " (by " .. Str(by) .. ")" end
    end
  end
  if #bad > 0 then
    ns.Log("warn", "taint check (%s): NOT secure: %s", Str(reason), table.concat(bad, ", "))
  else
    -- the routine checks (AH, vendor) only in the verbose log; login and after a block always
    local routine = reason == "auction house" or reason == "vendor"
    ns.Log(routine and "debug" or "info", "taint check (%s): all clean", Str(reason))
  end
  return bad
end

ns.On("PLAYER_LOGOUT", function()
  local repeats = {}
  for err, n in pairs(seen) do if n > 1 then repeats[#repeats + 1] = n .. "x " .. err end end
  if #repeats > 0 then ns.Log("warn", "errors repeated this session: %s", table.concat(repeats, " || ")) end
  ns.Log("info", "==== logout / reload")
end)
