-- The Ledger tab (Undercity: the Pay Book): profit for a period (today, 7 days, 30 days, all
-- time), counted when food sells against what that food cost; what's waiting in the pantry;
-- and the same per recipe. Buying stock never shows as a loss here: see Ledger.lua.
local _, ns = ...
local U, UI, R, L = ns.U, ns.UI, ns.R, ns.L

local LEFT_W = 250
local ROW_H = 22

-- The "clear records?" question. Defined the first time it's needed, as our own entry in
-- Blizzard's popup table. Never assign Blizzard's globals themselves (StaticPopupDialogs = ...):
-- that taints them, and the game then blocks Blizzard's own protected actions, blaming us.
-- (That line was here in 1.0.0 and caused the "blocked" warning at login.)
local function AskResetStats()
  if not (StaticPopupDialogs and StaticPopup_Show) then
    ns.Log("warn", "no StaticPopupDialogs: clearing records without asking is refused")
    return ns.Print("can't ask for confirmation in this client; records not cleared.")
  end
  if not StaticPopupDialogs.BURGERFLIPPER_RESET_STATS then
    StaticPopupDialogs.BURGERFLIPPER_RESET_STATS = {
      text = "Clear Burger Flipper's books: every day's profit and every recipe's all-time records? "
        .. "What your stock cost is kept. This can't be undone.",
      button1 = YES or "Yes", button2 = NO or "No",
      OnAccept = function() ns.Safe(L.ResetStats) end,
      timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
  end
  StaticPopup_Show("BURGERFLIPPER_RESET_STATS")
end

local function Period() return ns.S.ledgerPeriod or "today" end

local function StatRow(parent, y, label, tip)
  local l = UI.Text(parent, "small", "muted")
  l:SetPoint("TOPLEFT", 12, y)
  l:SetText(label)
  local v = UI.Text(parent, "body", "text", "RIGHT")
  v:SetPoint("TOPRIGHT", -12, y)
  v:SetWidth(150)
  if tip then
    local hover = CreateFrame("Frame", nil, parent)
    hover:SetPoint("TOPLEFT", 6, y + 2)
    hover:SetPoint("TOPRIGHT", -6, y + 2)
    hover:SetHeight(16)
    hover:EnableMouse(true)
    UI.Tip(hover, tip)
  end
  return v
end

local function Minus(c) return c > 0 and ns.Paint("-" .. U.Money(U.Round(c)), "bad") or "-" end
local function Plus(c) return c > 0 and ns.Paint("+" .. U.Money(U.Round(c)), "good") or "-" end

-- the pantry's tooltip: each meat and food, what it cost, what the food will fetch
local function PantryTip()
  local p = ns.Stock.Pantry()
  GameTooltip:SetText(ns.Text("pantryHeading"))
  for _, m in ipairs(p.meat) do
    GameTooltip:AddDoubleLine(string.format("%d %s", m.qty, U.ItemName(m.id)), "paid " .. U.Money(U.Round(m.cost)), 1, 1, 1, 1, 1, 1)
  end
  for _, f in ipairs(p.food) do
    GameTooltip:AddDoubleLine(string.format("%d %s (cost %s)", U.Round(f.qty), U.ItemName(f.id), U.Money(U.Round(f.cost))),
      ns.Signed(f.value - f.cost) .. " to come", 1, 1, 1, 1, 1, 1)
  end
  if #p.meat + #p.food == 0 then GameTooltip:AddLine("Empty.", 0.7, 0.7, 0.7) end
  GameTooltip:AddLine("Stock you've paid for, across your characters on this ruleset. Its cost comes off "
    .. "the profit when the food sells, not when you buy it.", 0.6, 0.6, 0.6, true)
end

local COLS = {   -- x of the right edge (within the list), width, heading
  { "crafts", 164, 42, "Cooked" },
  { "sold", 210, 44, "Sold" },     -- (was 36: 5 digits were cut off)
  { "profit", 280, 68, "Profit" },
  { "each", 338, 56, "Each" },
  { "hour", 392, 52, "/hour" },
}

-- Gold an hour: whole gold from 1g (silver there is noise), else as money.
local function Hourly(c)
  if math.abs(c) >= 10000 then
    local g = U.Round(c / 10000) * 10000
    return ns.Signed(g, true)
  end
  return ns.Signed(c, true)
end

local function MakeRow(list, i)
  local row = CreateFrame("Frame", nil, list)
  row:SetSize(392, ROW_H)
  row:EnableMouse(true)
  if i % 2 == 0 then local bg = UI.Fill(row, "BACKGROUND", "rowAlt"); bg:SetAllPoints() end
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(18, 18)
  row.icon:SetPoint("LEFT", 2, 0)
  row.name = UI.Text(row, "small", "text")
  row.name:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
  row.name:SetWidth(96)
  row.cells = {}
  for _, c in ipairs(COLS) do
    local fs = UI.Text(row, "small", "text", "RIGHT")
    fs:SetPoint("RIGHT", row, "LEFT", c[2], 0)
    fs:SetWidth(c[3])
    row.cells[c[1]] = fs
  end
  row:SetScript("OnEnter", ns.Wrap(function(self)
    local it = self.item
    if not it then return end
    local rec, r, s = it.rec, it.recipe, L.Stats(it.recipe)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(r.name .. ": " .. L.PeriodName(Period()))
    if rec.sold > 0 then
      GameTooltip:AddDoubleLine(string.format("Sold %d, vendors paid", rec.sold), U.Money(rec.revenue), 1, 1, 1, 1, 1, 1)
      GameTooltip:AddDoubleLine("Cost of food sold", "-" .. U.Money(U.Round(rec.cost)), 1, 1, 1, 1, 1, 1)
      GameTooltip:AddDoubleLine("Profit", ns.Signed(rec.profit), 1, 0.82, 0, 1, 1, 1)
    end
    if rec.crafts > 0 then
      GameTooltip:AddDoubleLine("Cooked", string.format("%d crafts in %s", rec.crafts, U.Duration(rec.cookTime)), 1, 1, 1, 1, 1, 1)
    end
    if rec.perHour then
      GameTooltip:AddDoubleLine("At the stove", ns.Signed(rec.perHour, true) .. "/h", 1, 1, 1, 1, 1, 1)
    end
    local f = ns.Stock.Food(r.product)
    if f and f.qty >= 0.5 then
      local value = (U.SellPrice(r.product) or 0) * f.qty
      GameTooltip:AddDoubleLine(string.format("In the pantry: %d (cost %s)", U.Round(f.qty), U.Money(U.Round(f.cost))),
        ns.Signed(value - f.cost) .. " to come", 0.8, 0.8, 0.8, 1, 1, 1)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("All time", 1, 0.82, 0)
    GameTooltip:AddDoubleLine("Crafts cooked", string.format("%d in %d runs", s.crafts, s.runs), 0.8, 0.8, 0.8, 1, 1, 1)
    if s.madeCrafts > 0 then
      GameTooltip:AddDoubleLine("Made per craft (counted)", string.format("%.2f over %d crafts", s.made / s.madeCrafts, s.madeCrafts), 0.8, 0.8, 0.8, 1, 1, 1)
    end
    if s.soldCount > 0 then
      GameTooltip:AddDoubleLine(string.format("Sold %d", s.soldCount), ns.Signed(s.earned - (s.cost or 0)) .. " profit",
        0.8, 0.8, 0.8, 1, 1, 1)
    end
    if s.bestGPM then
      GameTooltip:AddDoubleLine("Best run", U.Money(s.bestGPM) .. "/min" .. (s.bestAt and ("  (" .. date("%d %b", s.bestAt) .. ")") or ""), 1, 0.82, 0, 1, 1, 1)
    end
    GameTooltip:Show()
  end))
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return row
end

local function FillRow(row, it)
  local rec, r = it.rec, it.recipe
  row.icon:SetTexture(U.ItemIcon(r.product))
  row.name:SetText(r.name)
  row.cells.crafts:SetText(rec.crafts > 0 and tostring(rec.crafts) or "-")
  row.cells.sold:SetText(rec.sold > 0 and tostring(rec.sold) or "-")
  row.cells.profit:SetText(rec.sold > 0 and ns.Signed(rec.profit, true) or "-")
  row.cells.each:SetText(rec.sold > 0 and ns.Signed(rec.profit / rec.sold, true) or "-")
  row.cells.hour:SetText(rec.perHour and Hourly(rec.perHour) or "-")
end

UI.AddTab("shift", 4, function(panel)
  local tab = {}

  -- The period
  local left = UI.Panel(panel, "panel", "panelBorder", 10)
  left:SetPoint("TOPLEFT", 0, 0)
  left:SetSize(LEFT_W, UI.CONTENT_H - 4)
  tab.heading = UI.Text(left, "heading", "heading")
  tab.heading:SetPoint("TOPLEFT", 12, -10)
  tab.periods = {}
  local bw = math.floor((LEFT_W - 24 - 6) / #L.PERIODS)
  for i, p in ipairs(L.PERIODS) do
    local b = UI.Button(left, p[2], bw, 18, "secondary", "tiny")
    b:SetPoint("TOPLEFT", 12 + (i - 1) * (bw + 2), -30)
    UI.OnClick(b, function()
      ns.S.ledgerPeriod = p[1]
      ns.Log("debug", "ledger period: %s", p[1])
      UI.Refresh(true)
    end)
    b.period = p[1]
    tab.periods[#tab.periods + 1] = b
  end
  tab.net = UI.Text(left, "huge", "good")
  tab.net:SetPoint("TOPLEFT", 12, -56)
  tab.netRoll = UI.Rolling(tab.net, function(v) return v and ns.Signed(v) or ns.Paint("--", "faint") end)
  tab.rate = UI.Text(left, "small", "muted")
  tab.rate:SetPoint("TOPLEFT", 12, -86)
  tab.rate:SetWidth(LEFT_W - 24)
  local hover = CreateFrame("Frame", nil, left)
  hover:SetPoint("TOPLEFT", 6, -52)
  hover:SetSize(LEFT_W - 12, 46)
  hover:EnableMouse(true)
  hover:SetScript("OnEnter", ns.Wrap(function(self) L.Tooltip(self, Period()) end))
  hover:SetScript("OnLeave", function() GameTooltip:Hide() end)

  UI.Divider(left, -102, 10, 10)
  tab.sold = StatRow(left, -110, "Food sold")
  tab.paid = StatRow(left, -127, "Vendors paid")
  tab.cost = StatRow(left, -144, "Cost of food sold", "What the food you sold cost to make: its meat as you paid for it, its mats at the vendor.")
  UI.Divider(left, -162, 10, 10)
  tab.crafts = StatRow(left, -169, "Cooked")
  tab.orders = StatRow(left, -186, ns.Text("ordersLabel"))
  tab.bests = StatRow(left, -203, "Records broken")
  -- what you bought in the period (with the other things you did in it, not in the larder: it
  -- isn't what the larder holds)
  tab.spent = StatRow(left, -220, "Spent on stock", "Meat and mats you bought in this period, whether "
    .. "you've cooked and sold them since or not. It isn't a loss: what the food cost comes off the profit "
    .. "when it sells.")
  UI.Divider(left, -237, 10, 10)
  tab.pantryHead = UI.Text(left, "small", "heading")
  tab.pantryHead:SetPoint("TOPLEFT", 12, -242)
  tab.meat = StatRow(left, -258, "Meat to cook", PantryTip)
  tab.food = StatRow(left, -274, "Food to sell", PantryTip)
  tab.note = UI.Text(left, "tiny", "faint")
  tab.note:SetPoint("BOTTOMLEFT", 12, 8)
  tab.note:SetWidth(LEFT_W - 24)
  tab.note:SetWordWrap(true)

  -- Per recipe
  local right = UI.Panel(panel, "panel", "panelBorder", 10)
  right:SetPoint("TOPLEFT", LEFT_W + 8, 0)
  right:SetSize(UI.W - 20 - LEFT_W - 8, UI.CONTENT_H - 4)
  tab.heading2 = UI.Text(right, "heading", "heading")
  tab.heading2:SetPoint("TOPLEFT", 12, -10)
  local head = CreateFrame("Frame", nil, right)
  head:SetPoint("TOPLEFT", 10, -30)
  head:SetSize(392, 14)
  local rh = UI.Text(head, "small", "heading")
  rh:SetPoint("LEFT", 24, 0)
  rh:SetText("Recipe")
  for _, c in ipairs(COLS) do
    local fs = UI.Text(head, "small", "heading", "RIGHT")
    fs:SetPoint("RIGHT", head, "LEFT", c[2], 0)
    fs:SetWidth(c[3])
    fs:SetText(c[4])
  end
  local visible = math.floor((UI.CONTENT_H - 4 - 50) / ROW_H)
  tab.list = UI.List(right, ROW_H, visible, MakeRow, FillRow)
  tab.list:SetPoint("TOPLEFT", 10, -46)
  tab.list:SetSize(398, visible * ROW_H)
  tab.empty = UI.Text(right, "small", "muted", "CENTER")
  tab.empty:SetPoint("TOP", 0, -80)
  tab.empty:SetWidth(360)
  tab.empty:SetWordWrap(true)

  function tab:Refresh()
    local which = Period()
    local t = L.Period(which)
    self.heading:SetText(ns.Text("ledgerHeading"))
    self.heading2:SetText(ns.Text("recipesHeading") .. ": " .. L.PeriodName(which))
    for _, b in ipairs(self.periods) do b:SetStyle(b.period == which and "primary" or "secondary") end
    if t.sold == 0 then self.netRoll:Set(nil) else self.netRoll:Set(t.profit) end
    self.rate:SetText(t.perHour and (Hourly(t.perHour) .. " an hour at the stove") or "")
    self.sold:SetText(t.sold > 0 and tostring(t.sold) or "-")
    self.paid:SetText(Plus(t.revenue))
    self.cost:SetText(Minus(t.cost))
    self.crafts:SetText(t.crafts > 0 and string.format("%d in %s", t.crafts, U.Duration(t.cookTime)) or "-")
    self.orders:SetText(t.orders > 0 and tostring(t.orders) or "-")
    self.bests:SetText(t.bests > 0 and tostring(t.bests) or "-")
    local p = ns.Stock.Pantry()
    self.pantryHead:SetText(ns.Text("pantryHeading"))
    self.spent:SetText(t.meat + t.mats > 0 and U.Money(U.Round(t.meat + t.mats)) or "-")
    self.meat:SetText(p.meatQty > 0 and string.format("%d, paid %s", p.meatQty, U.MoneyShort(U.Round(p.meatCost))) or "-")
    self.food:SetText(p.foodQty >= 0.5 and string.format("%d, %s to come", U.Round(p.foodQty), ns.Signed(p.foodValue - p.foodCost, true)) or "-")
    self.note:SetText("Profit counts when the food sells, less what it cost. Buying stock isn't a loss.")
    local items = {}
    for key, rec in pairs(t.r) do
      local r = R.Get(key)
      if r and (rec.crafts > 0 or rec.sold > 0) then items[#items + 1] = { recipe = r, rec = rec } end
    end
    table.sort(items, function(a, b)
      if a.rec.profit ~= b.rec.profit then return a.rec.profit > b.rec.profit end
      return a.recipe.name < b.recipe.name
    end)
    self.list:SetData(items)
    self.empty:SetShown(#items == 0)
    self.empty:SetText(which == "all"
      and "Nothing cooked or sold yet. Cook a batch (5 or more) and sell it at a vendor: every run lands here."
      or ("Nothing cooked or sold: " .. L.PeriodName(which):lower() .. ". Profit lands here when Burger Flipper sells your food."))
  end

  function tab:Footer()
    UI.FooterStatus("A day runs from 4 a.m. Days are kept 120 days; all-time records for good.", "muted")
    UI.FooterButton(1, { label = "Clear records", style = "danger", width = 110,
      onClick = AskResetStats,
      tip = "Clear the books: every day and every recipe's all-time records (asks first)." })
  end

  return tab
end)
