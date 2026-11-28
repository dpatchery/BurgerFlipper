-- Settings tab.
local _, ns = ...
local U, UI, F, L = ns.U, ns.UI, ns.F, ns.L

local COL2 = 340

UI.AddTab("settings", 5, function(panel)
  local tab = { checks = {}, inputs = {}, cycles = {} }

  local function Heading(text, x, y)
    local fs = UI.Text(panel, "heading", "heading")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetText(text)
    return fs
  end

  local function Check(key, label, tip, x, y, after)
    local cb = UI.Check(panel, label, tip, function(_, on)
      ns.S[key] = on
      if after then after(on) end
      UI.Refresh()
    end)
    cb:SetPoint("TOPLEFT", x, y)
    cb.key = key
    tab.checks[#tab.checks + 1] = cb
    return cb
  end

  -- numeric input: get() -> number, set(number) (return false to reject)
  local function Number(label, x, y, w, get, set, tip, suffix)
    local fs = UI.Text(panel, "small", "text")
    fs:SetPoint("TOPLEFT", x + 4, y - 4)
    fs:SetText(label)
    local e = UI.Input(panel, w or 44, true, function(text)
      local n = tonumber((text or ""):match("[%d%.]+"))
      if n then set(n) end
      tab:Refresh()
      UI.Refresh()
    end)
    e:SetPoint("TOPLEFT", x + (fs:GetStringWidth() or 120) + 14, y)
    e.get = get
    if suffix then
      local s = UI.Text(panel, "small", "muted")
      s:SetPoint("LEFT", e, "RIGHT", 6, 0)
      s:SetText(suffix)
      e.suffix = s
    end
    if tip then UI.Tip(e, tip, "ANCHOR_RIGHT") end
    tab.inputs[#tab.inputs + 1] = e
    return e, fs
  end

  local function Cycle(label, x, y, w, choices, key, tip, after)
    local fs = UI.Text(panel, "small", "text")
    fs:SetPoint("TOPLEFT", x + 4, y - 4)
    fs:SetText(label)
    local b = UI.Cycle(panel, w, 20, choices, function() return ns.S[key] end,
      function(v) ns.S[key] = v; if after then after(v) end; UI.Refresh() end, tip)
    b:SetPoint("TOPLEFT", x + (fs:GetStringWidth() or 100) + 10, y)
    tab.cycles[#tab.cycles + 1] = b
    return b
  end

  -- Left: the window
  local x, y = 6, -4
  Heading("The window", x, y)
  y = y - 22
  Check("autoAH", "Open with the auction house", "Opens beside the auction house, on the Market tab, when you have recipes ticked.", x, y); y = y - 22
  Check("autoVendor", "Open at a vendor with work to do", "Opens beside the vendor, on the Kitchen tab, when there's something to buy or sell.", x, y); y = y - 22
  Check("batch", "Batch estimate on the Market tab", "While a meat's buy screen is open on the AH, the Market tab works out that batch.", x, y); y = y - 22
  Check("stove", "Follow cooking runs (the stove)", "Shows the cooking progress (in compact form if the window was closed) and celebrates the end of a run.", x, y); y = y - 22
  Check("tooltip", "Profits on recipe tooltips", "Unlearned cooking recipes get a \"Burger Flipper: if you learn it\" section on their tooltip.", x, y); y = y - 22
  Check("ahButton", "Burger button on the auction house", "A small burger button on the AH window opens and closes this window.", x, y,
    function() if UI.UpdateLaunchers then UI.UpdateLaunchers() end end); y = y - 22
  Check("minimap", "Minimap button", nil, x, y, function() if UI.UpdateLaunchers then UI.UpdateLaunchers() end end); y = y - 30

  Heading("Shift", x, y)
  y = y - 24
  local themes, cities = { { "auto", "Where you are" } }, {}
  for _, t in ipairs(ns.Themes.Choices()) do themes[#themes + 1] = { t.id, t.name }; cities[#cities + 1] = t.name end
  tab.theme = Cycle("Kitchen:", x, y, 130, themes, "theme", "Which capital's kitchen you work in. Where you are: the kitchen of the "
    .. "city you're in (" .. table.concat(cities, ", ") .. "); out in the world, the last one you were in. Or pick a city "
    .. "to keep its kitchen everywhere.", function() ns.Themes.Apply(true) end); y = y - 26
  Cycle("Celebrations:", x, y, 100, { { "full", "Full" }, { "subtle", "Subtle" }, { "off", "Off" } }, "celebrate",
    "Full: coins, toasts and stamps. Subtle: quiet toasts. Off: chat lines only."); y = y - 24
  Check("sounds", "Sounds", nil, x, y); y = y - 24
  Number("Follow runs of", x, y, 36, function() return ns.S.stoveMin end,
    function(n) ns.S.stoveMin = math.max(1, math.floor(n)) end, "The smallest cooking run the stove follows.", "crafts or more"); y = y - 26

  -- the cook: where your other characters mail the meat
  local cl = UI.Text(panel, "small", "text")
  cl:SetPoint("TOPLEFT", x + 4, y - 4)
  cl:SetText("Your cook:")
  tab.cook = UI.Input(panel, 160, false, function(text) ns.Stock.SetCook(text); tab:Refresh() end)
  tab.cook:SetPoint("TOPLEFT", x + (cl:GetStringWidth() or 60) + 14, y)
  UI.Tip(tab.cook, "The character your others mail their meat and mats to (a button above the mailbox does it in one "
    .. "click). First and last name, like Brakka Emberfall: the mail needs both. The first character to cook gets it "
    .. "(a mail you send them by hand teaches the last name). This ruleset only.", "ANCHOR_RIGHT")
  y = y - 30

  tab.resetPos = UI.Button(panel, "Reset window position", 160, 20, "secondary", "small")
  tab.resetPos:SetPoint("TOPLEFT", x + 4, y)
  UI.OnClick(tab.resetPos, function() UI.ResetPosition(); ns.Print("the window docks beside the AH / vendor again.") end)
  UI.Tip(tab.resetPos, "Dragged windows stay where you put them. This docks it beside the auction house or vendor again.")

  -- Right: the numbers
  x, y = COL2, -4
  Heading("Numbers", x, y)
  y = y - 24
  tab.chef, tab.chefLabel = Number("Master Chef for " .. (ns.charName or "you") .. ":", x, y, 40,
    function() return (F.Bonus()) end,
    function(n) if n <= 100 then F.SetBonus(n) end end,
    "Master Chef (a legacy talent) gives a chance (in %) of one extra item per craft. The game doesn't tell addons, "
    .. "so type yours here: 0 if you don't have it.", "%")
  tab.chefFrom = UI.Text(panel, "tiny", "muted")
  tab.chefFrom:SetPoint("TOPLEFT", x + 4, y - 20)
  y = y - 40
  Number("Keep bag slots free", x, y, 36, function() return ns.S.keepSlots end,
    function(n) ns.S.keepSlots = math.max(0, math.floor(n)) end,
    "When buying mats, leave this many bag slots empty for the cooked food."); y = y - 28
  Cycle("Sort recipes by", x, y, 130, { { "profit", "Profit per craft" }, { "gpm", "Gold per minute" }, { "name", "Name" } }, "sort",
    "Profitable recipes always come first and losers last; this orders them."); y = y - 26
  Cycle("Search the AH with", x, y, 110, { { "auto", "Auto" }, { "auctionator", "Auctionator" }, { "blizzard", "Blizzard" } }, "searchWith",
    "Auto: Blizzard's search when its Buy tab is on show, else Auctionator's Shopping tab (if installed)."); y = y - 30
  local ratingIcon = UI.Rating(panel, 12)
  ratingIcon:SetPoint("TOPLEFT", x + 4, y - 3)
  ratingIcon:Set(3)
  local rl = UI.Text(panel, "small", "text")
  rl:SetPoint("LEFT", ratingIcon, "RIGHT", 6, 0)
  rl:SetText("Ratings, in gold per hour of cooking:")
  y = y - 22
  Number("2 marks from", x, y, 40, function() return ns.S.star2 end,
    function(n) ns.S.star2 = n end, nil, "g/h"); y = y - 24
  Number("3 marks from", x, y, 40, function() return ns.S.star3 end,
    function(n) ns.S.star3 = math.max(n, ns.S.star2 or 0) end, nil, "g/h"); y = y - 30

  Check("countdown", "Big countdown while cooking", "A large clock for the cooking run that you can read across the room. "
    .. "When the run ends it flashes (and the taskbar icon blinks) until you move the mouse, with a Cook next button. "
    .. "Its X puts it away; the stove's Clock button or /bf clock brings it back.", x, y,
    function() if UI.Countdown then UI.Countdown.Update() end end); y = y - 26
  Check("debugLog", "Verbose diagnostic log", "Logs every price, purchase step and vendor call too (the normal log "
    .. "always has errors, blocked actions and what each part did). /bf log shows it; it's saved in "
    .. "SavedVariables\\BurgerFlipper.lua.", x, y)
  y = y - 26
  tab.info = UI.Text(panel, "tiny", "faint")
  tab.info:SetPoint("TOPLEFT", x + 4, y)
  tab.info:SetWidth(UI.W - 20 - COL2 - 10)
  tab.info:SetWordWrap(true)

  function tab:Refresh()
    for _, cb in ipairs(self.checks) do cb:SetChecked(ns.S[cb.key] and true or false) end
    for _, e in ipairs(self.inputs) do
      if not (e.HasFocus and e:HasFocus()) then e:SetText(U.Num(e.get() or 0)) end
    end
    for _, b in ipairs(self.cycles) do b:Update() end
    local _, from = F.Bonus()
    self.chefFrom:SetText(from == "set" and "Set for this character."
      or (from == "cook" and ("Your cook " .. tostring(ns.Stock.Cook()) .. "'s: prices here are for their kitchen.")
      or "Your extra-item chance, if you have the talent."))
    self.chefLabel:SetText("Master Chef for " .. (ns.charName or "you") .. ":")
    if not (self.cook.HasFocus and self.cook:HasFocus()) then self.cook:SetText((ns.Stock.CookAddress()) or "") end
    self.info:SetText(string.format("Burger Flipper %s, ruleset %s (its own settings, recipes and prices). Errors print in "
      .. "chat (the game hides them). /bf help lists the commands.", ns.version, tostring(ns.ruleset)))
  end

  function tab:Footer()
    UI.FooterStatus("Settings are shared by your characters on this ruleset; Master Chef and ticked recipes are per character.", "muted")
  end

  return tab
end)
