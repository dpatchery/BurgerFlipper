-- Recipes tab: pick what you flip. Every cooking recipe this character knows, with a tick box
-- (ticked ones show in Market and Kitchen, the rest stay out of the way), the profit per
-- craft, the skill, and how many it makes (click to set it yourself). "All recipes" also lists
-- the ones you haven't learned, so you can see what a recipe would earn.
local _, ns = ...
local U, UI, R, F, P = ns.U, ns.UI, ns.R, ns.F, ns.P

local ROW_H, ROW_W = 24, 652
local search = ""

local function MakesText(d)
  local y = U.Num(d.yield)
  if d.yieldSource == "set" then return ns.Paint(y .. "*", "accent") end
  if d.yieldSource == "guess" then return ns.Paint(y .. "?", "warn") end
  return y
end

local SOURCE = {
  set = "set by you", confirmed = "confirmed in game", game = "from the game's recipe",
  known = "as far as we know", added = "from the recipe you added", data = "from ForeverGuide's data",
  guess = "a guess: Forever makes more than Classic's 1",
}

local function MakeRow(list, i)
  local row = CreateFrame("Frame", nil, list)
  row:SetSize(ROW_W, ROW_H)
  row:EnableMouse(true)
  if i % 2 == 0 then
    local bg = UI.Fill(row, "BACKGROUND", "rowAlt")
    bg:SetAllPoints()
  end
  local hl = UI.Fill(row, "HIGHLIGHT", "rowHover")
  hl:SetAllPoints()
  row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
  row.check:SetSize(22, 22)
  row.check:SetPoint("LEFT", 0, 0)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(20, 20)
  row.icon:SetPoint("LEFT", 26, 0)
  row.name = UI.Text(row, "body", "text")
  row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
  row.name:SetWidth(232)
  row.skill = UI.Text(row, "small", "muted", "RIGHT")
  row.skill:SetPoint("RIGHT", row, "LEFT", 316, 0)
  row.skill:SetWidth(40)
  row.makes = CreateFrame("Button", nil, row)
  row.makes:SetSize(44, ROW_H)
  row.makes:SetPoint("LEFT", row, "LEFT", 330, 0)
  row.makes.text = UI.Text(row.makes, "body", "text", "CENTER")
  row.makes.text:SetAllPoints()
  row.makes:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row.profit = UI.Text(row, "body", "text", "RIGHT")
  row.profit:SetPoint("RIGHT", row, "LEFT", 486, 0)
  row.profit:SetWidth(100)
  row.rating = UI.Rating(row, 10)
  row.rating:SetPoint("LEFT", row, "LEFT", 500, 0)
  row.perHour = UI.Text(row, "small", "muted", "RIGHT")
  row.perHour:SetPoint("RIGHT", row, "LEFT", ROW_W - 4, 0)
  row.perHour:SetWidth(100)
  row:SetScript("OnEnter", ns.Wrap(function(self)
    if not self.item then return end
    local d = self.item
    UI.RecipeTooltip(self, d)
    local r = d.recipe
    if not R.IsKnown(r) then
      GameTooltip:AddLine(" ")
      if r.recipeItem then
        local price = P.AH(r.recipeItem)
        GameTooltip:AddLine("Not learned. Taught by " .. U.ItemName(r.recipeItem)
          .. (price and (" (AH " .. U.Money(price) .. ")") or "") .. ".", 1, 0.6, 0.3, true)
        if price and d.profit and d.profit > 0 then
          GameTooltip:AddLine("The recipe pays for itself in " .. math.ceil(price / d.profit) .. " crafts.", 0.8, 0.8, 0.8)
        end
      else
        GameTooltip:AddLine("Not learned. Taught by a cooking trainer.", 1, 0.6, 0.3, true)
      end
    end
    GameTooltip:Show()
  end))
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  UI.Tip(row.makes, function(self)
    local d = self:GetParent().item
    if not d then return end
    GameTooltip:SetText("Made per craft: " .. U.Num(d.yield))
    GameTooltip:AddLine(SOURCE[d.yieldSource] or "", 1, 1, 1, true)
    GameTooltip:AddLine("Click to set it yourself: the first click keeps this number, each next click adds one "
      .. "(after 5, back to 1). Right-click: back to automatic.", 0.7, 0.7, 0.7, true)
  end)
  return row
end

local function FillRow(row, d)
  local r = d.recipe
  local known = R.IsKnown(r)
  local loser = d.profit and d.profit <= 0
  row.check:SetChecked(R.IsSelected(r))
  row.check:SetEnabled(known)
  row.check:SetAlpha(known and 1 or 0.35)
  row.check:SetScript("OnClick", ns.Wrap(function(cb)
    local on = cb:GetChecked() and true or false
    ns.Sound(on and "check" or "uncheck")
    R.SetSelected(r, on)
  end))
  row.icon:SetTexture(U.ItemIcon(r.product))
  row.icon:SetDesaturated(not known or loser)
  row.name:SetText(r.name .. (known and "" or ns.Paint("  (not learned)", "faint")) .. (r.custom and ns.Paint("  added", "accent") or ""))
  UI.SetColor(row.name, (not known or loser) and "faint" or "text")
  row.skill:SetText(r.skill and r.skill > 0 and tostring(r.skill) or "")
  row.makes.text:SetText(MakesText(d))
  row.makes:SetScript("OnClick", ns.Wrap(function(_, button)
    if button == "RightButton" then
      R.SetYield(r, nil)
    else
      -- the first click keeps the number shown (confirming it); each next one adds one
      local cur = ns.db.yieldOverride[r.key]
      R.SetYield(r, cur and (cur % 5 + 1) or math.max(1, math.floor(d.yield)))
    end
    ns.Sound("click")
  end))
  if d.profit then
    row.profit:SetText(loser and ns.Paint(U.MoneyShort(d.profit), "bad") or ns.Signed(d.profit, true))
  elseif d.each == 0 then
    row.profit:SetText(ns.Paint("vendors won't buy", "faint"))
  else
    row.profit:SetText(ns.Paint("?", "unknown"))
  end
  row.rating:Set(d.rating)
  row.perHour:SetText(d.perHour and UI.PerHourShort(d.perHour) or "")
end

UI.AddTab("recipes", 3, function(panel)
  local tab = {}

  local bar = CreateFrame("Frame", nil, panel)
  bar:SetPoint("TOPLEFT", 0, 0)
  bar:SetSize(ROW_W, 24)
  tab.search = UI.Input(bar, 140, false, function(text) search = (text or ""):lower(); tab:Refresh() end)
  tab.search:SetPoint("LEFT", 6, 0)
  tab.search:SetScript("OnTextChanged", ns.Wrap(function(self, user)
    if user then search = (self:GetText() or ""):lower(); tab:Refresh() end
  end))
  tab.searchHint = UI.Text(bar, "small", "faint")
  tab.searchHint:SetPoint("LEFT", tab.search, "LEFT", 4, 0)
  tab.searchHint:SetText("Search")
  tab.show = UI.Cycle(bar, 120, 20, { { false, "Known recipes" }, { true, "All recipes" } },
    function() return ns.S.allRecipes and true or false end,
    function(v) ns.S.allRecipes = v; tab:Refresh() end,
    "Known: the recipes this character has learned. All: every Forever cooking recipe, to see what one would earn.")
  tab.show:SetPoint("LEFT", tab.search, "RIGHT", 8, 0)
  local function Bulk(label, w, fn, tip)
    local b = UI.Button(bar, label, w, 20, "secondary", "tiny")
    UI.OnClick(b, fn)
    UI.Tip(b, tip)
    return b
  end
  tab.profitable = Bulk("Tick profitable", 96, function()
    for _, r in ipairs(R.Known()) do
      local d = F.Profit(r)
      ns.char.selected[r.key] = (d.profit and d.profit > 0) and true or nil
    end
    ns.Send("SELECTION")
  end, "Tick every known recipe that makes a profit right now, untick the rest.")
  tab.profitable:SetPoint("LEFT", tab.show, "RIGHT", 10, 0)
  tab.none = Bulk("Untick all", 70, function()
    wipe(ns.char.selected)
    ns.Send("SELECTION")
  end, "Untick every recipe.")
  tab.none:SetPoint("LEFT", tab.profitable, "RIGHT", 4, 0)
  tab.all = Bulk("Tick all", 62, function()
    for _, r in ipairs(R.Known()) do ns.char.selected[r.key] = true end
    ns.Send("SELECTION")
  end, "Tick every recipe you know.")
  tab.all:SetPoint("LEFT", tab.none, "RIGHT", 4, 0)
  tab.count = UI.Text(bar, "small", "muted", "RIGHT")
  tab.count:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
  tab.count:SetWidth(110)

  local head = CreateFrame("Frame", nil, panel)
  head:SetPoint("TOPLEFT", 0, -30)
  head:SetSize(ROW_W, 14)
  local function H(text, x, w, justify)
    local fs = UI.Text(head, "small", "heading", justify or "LEFT")
    fs:SetPoint("TOPLEFT", x, 0)
    fs:SetWidth(w)
    fs:SetText(text)
  end
  H("Recipe", 52, 200)
  H("Skill", 276, 40, "RIGHT")
  H("Makes", 330, 44, "CENTER")
  H("Profit", 386, 100, "RIGHT")
  H("Per hour of cooking", 500, 150, "LEFT")
  UI.Divider(panel, -45, 0, 6)

  local visible = math.floor((UI.CONTENT_H - 48) / ROW_H)
  tab.list = UI.List(panel, ROW_H, visible, MakeRow, FillRow)
  tab.list.step = 3
  tab.list:SetPoint("TOPLEFT", 0, -47)
  tab.list:SetSize(ROW_W + 6, visible * ROW_H)
  tab.empty = UI.Text(panel, "body", "muted", "CENTER")
  tab.empty:SetPoint("TOP", 0, -110)
  tab.empty:SetWidth(ROW_W - 60)
  tab.empty:SetWordWrap(true)

  function tab:Refresh()
    local list = ns.S.allRecipes and R.All() or R.Known()
    local shown = {}
    for _, r in ipairs(list) do
      if search == "" or r.name:lower():find(search, 1, true) then shown[#shown + 1] = r end
    end
    local rows = F.Ranked(shown, ns.S.sort)
    self.list:SetData(rows)
    self.searchHint:SetShown((self.search:GetText() or "") == "" and not self.search:HasFocus())
    local known, ticked = 0, 0
    for _, r in ipairs(R.Known()) do
      known = known + 1
      if R.IsSelected(r) then ticked = ticked + 1 end
    end
    self.count:SetText(string.format("%d of %d ticked", ticked, known))
    self.empty:SetShown(#rows == 0)
    self.empty:SetText(known == 0 and not ns.S.allRecipes
      and "No cooking recipes known on this character (open your cooking window once if that's wrong). \"All recipes\" lists every one."
      or "No recipe matches.")
  end

  function tab:Footer()
    local r, new = R.FromWindow(false)
    local status
    if r then
      status = "In your cooking window: " .. r.name .. (new and " (not in the data: it'll be added)" or (R.IsSelected(r) and " (ticked)" or ""))
    else
      status = "Ticked recipes show in Market and Kitchen. Hover a row for its numbers."
    end
    UI.FooterStatus(status)
    UI.FooterButton(1, {
      label = "+ Recipe in window", width = 140, active = r ~= nil and not (not new and R.IsSelected(r)),
      onClick = function()
        local added, isNew = R.AddFromWindow(false)
        if added then ns.Print((isNew and "added and ticked " or "ticked ") .. added.name .. ".") end
      end,
      tip = "Tick the recipe selected in your cooking window. A recipe that isn't in Burger Flipper's data is added, "
        .. "with its reagents read from the game.",
    })
  end

  function tab:OnShow() search = (self.search:GetText() or ""):lower() end
  return tab
end)
