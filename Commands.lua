-- /bf (also /burgerflipper)
local _, ns = ...
local U, R, F, P, L = ns.U, ns.R, ns.F, ns.P, ns.L

local commands, order = {}, {}
local function Add(word, usage, help, fn)
  commands[word] = { usage = usage, help = help, fn = fn }
  order[#order + 1] = word
end

local function Help()
  ns.Print("commands:")
  print("  /bf  - open or close the window")
  for _, w in ipairs(order) do
    local c = commands[w]
    if c.help then print("  /bf " .. (c.usage or w) .. "  - " .. c.help) end
  end
end

for _, tab in ipairs({ "market", "kitchen", "recipes", "shift", "settings" }) do
  Add(tab, nil, tab == "market" and "market | kitchen | recipes | shift | settings: open that tab" or nil,
    function() ns.UI.Open(tab, "user") end)
end
Add("ledger", nil, nil, function() ns.UI.Open("shift", "user") end)

Add("bonus", "bonus <pct>", "set this character's Master Chef % (the chance of an extra item per craft)", function(arg)
  if arg == "auto" or arg == "clear" then
    F.SetBonus(nil)
  else
    local n = tonumber((arg or ""):match("[%d%.]+"))
    if n and n >= 0 and n <= 100 then F.SetBonus(n) end
  end
  local b, from = F.Bonus()
  ns.Print(string.format("%s: %s%% chance of an extra cooked item%s.", ns.charName or "you", U.Num(b),
    from == "cook" and (" (your cook " .. tostring(ns.Stock.Cook()) .. "'s)") or ""))
end)

Add("add", nil, "tick the recipe selected in your cooking window (or the last one crafted)", function()
  local r, new = R.AddFromWindow(true)
  if not r then return ns.Print("select the recipe in your cooking window (or craft it once), then /bf add.") end
  local bring, buy = {}, {}
  for _, g in ipairs(r.reagents) do
    local t = P.IsVendorItem(g[1]) and buy or bring
    t[#t + 1] = g[2] .. " " .. U.ItemName(g[1])
  end
  ns.Print((new and "added " or "ticked ") .. r.name .. ". You bring: " .. (#bring > 0 and table.concat(bring, ", ") or "nothing")
    .. ". Bought at vendors: " .. (#buy > 0 and table.concat(buy, ", ") or "none yet")
    .. ". (Other vendor reagents are picked up when you open a vendor that sells them; /bf vendor <item> marks one.)")
end)

Add("remove", "remove <name>", "untick a recipe (an added one is deleted)", function(arg)
  local r = R.Find(arg)
  if not r then return ns.Print("no recipe matching \"" .. (arg or "") .. "\".") end
  R.Remove(r)
  ns.Print((r.custom and "deleted " or "unticked ") .. r.name .. ".")
end)

Add("vendor", "vendor <item>", "mark an item as bought at vendors (again: as one you bring)", function(arg)
  local id = U.ItemIDFromText(arg)
  if not id then return ns.Print("usage: /bf vendor <shift-click the item, or its ID>") end
  local now = P.ToggleVendor(id)
  ns.Print(U.ItemName(id) .. (now and " is bought at vendors." or " is one you bring (priced on the AH)."))
end)

Add("keep", "keep <item>", "keep an item in your bags when stashing for the shift (again: let it go); no item: the list", function(arg)
  local B = ns.Bank
  local id = U.ItemIDFromText(arg)
  if not id then
    local t = {}
    for k in pairs(ns.S.keep or {}) do t[#t + 1] = U.ItemName(k) end
    table.sort(t)
    return ns.Print("kept in your bags when stashing: your hearthstone and the meat, mats and food of every recipe you know"
      .. (#t > 0 and (", " .. table.concat(t, ", ")) or "") .. ". /bf keep <item link> adds one.")
  end
  local on = B.ToggleKeep(id)
  ns.Print(U.ItemName(id) .. (on and " stays in your bags when you stash." or " goes in the bank again when you stash."))
end)
Add("check", nil, "look up the AH prices of your meat", function()
  if P.Check() then ns.Print("checking the AH...") end
end)

-- (not in the help: 1.1 and earlier had shifts to reset)
Add("reset", nil, nil, function()
  ns.Print("nothing to reset: the books count profit per day, and only when food sells. The Ledger tab shows today, 7 days, 30 days or all time.")
end)

Add("clock", nil, "show or put away the big countdown board while cooking", function()
  ns.UI.Countdown.Toggle()
  ns.Print("the countdown board is " .. (ns.UI.Countdown.On() and "on." or "off."))
end)
Add("cook", nil, "cook the next ticket (Cook all), one dish a time: put it in a macro", function()
  local _, msg = ns.Stove.CookNext()
  ns.Print(msg)
end)

-- (not in the help: a testing aid; it never replaces a real cooking run)
Add("demo", nil, nil, function()
  if ns.Stove.Demo(nil, 12, 0.4) == false then
    return ns.Print("you're cooking for real: no demo now.")
  end
  ns.UI.Open("kitchen", "user")
end)

Add("theme", "theme <auto | name>", "pick the kitchen you work in (auto: the city you're in)", function(arg)
  arg = (arg or ""):lower():gsub("%s", "")
  if arg == "auto" or ns.Themes.list[arg] then
    ns.S.theme = arg
    ns.Themes.Apply(true)
    if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
  end
  local names = { "auto" }
  for _, t in ipairs(ns.Themes.Choices()) do names[#names + 1] = t.id end
  ns.Print("kitchen: " .. ns.Themes.Describe() .. ". Available: " .. table.concat(names, ", ") .. ".")
end)

Add("errors", nil, "list the errors seen this session", function()
  if #ns.errors == 0 then return ns.Print("no errors this session.") end
  for i, e in ipairs(ns.errors) do print(i .. ". " .. e) end
end)

Add("log", "log [n | clear]", "show the last n lines of the diagnostic log (saved in BurgerFlipper.lua)", function(arg)
  local log = ns.root.log
  if arg == "clear" then
    wipe(log)
    ns.Log("info", "log cleared")
    return ns.Print("log cleared.")
  end
  local n = tonumber(arg) or 20
  ns.Print(string.format("last %d of %d log lines (all of them are in WTF\\Account\\<account>\\SavedVariables\\BurgerFlipper.lua after a /reload):",
    math.min(n, #log), #log))
  for i = math.max(1, #log - n + 1), #log do print("  " .. log[i]) end
end)

Add("debug", nil, "verbose diagnostic log on / off", function()
  ns.S.debugLog = not ns.S.debugLog
  ns.Log("info", "verbose log %s", ns.S.debugLog and "on" or "off")
  ns.Print("verbose log " .. (ns.S.debugLog and "on: every price, purchase step and vendor call is logged." or "off."))
end)

Add("taint", nil, "turn the game's taint log on / off (Logs\\taint.log: who tainted what)", function()
  local on = GetCVar and GetCVar("taintLog") or "0"
  local new = (on == "0" or on == nil) and "1" or "0"
  local ok, err = pcall(SetCVar, "taintLog", new)
  ns.Log("info", "taintLog CVar %s -> %s (%s)", tostring(on), new, ok and "ok" or tostring(err))
  if not ok then return ns.Print("couldn't change taintLog: " .. tostring(err)) end
  ns.Print(new == "1" and "the game's taint log is on: /reload, do what triggered the warning, then /reload again. "
    .. "It's written to Logs\\taint.log in the game folder. /bf taint again turns it off."
    or "the game's taint log is off.")
  ns.TaintCheck("asked")
end)

Add("help", nil, nil, Help)

SLASH_BURGERFLIPPER1 = "/bf"
SLASH_BURGERFLIPPER2 = "/burgerflipper"
SlashCmdList.BURGERFLIPPER = function(msg)
  ns.Safe(function()
    if not ns.ready then return end
    local word, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    word = (word or ""):lower()
    if word == "" then return ns.UI.Toggle() end
    local c = commands[word]
    if c then return c.fn(rest) end
    Help()
  end)
end
