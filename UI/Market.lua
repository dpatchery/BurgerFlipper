-- Market tab: one row per recipe you shop for (R.Shopping: yours, and on an alt the cook's), with live prices. Profitable first, then the ones
-- with no price yet, then the losers (greyed, still with their numbers). Click a row to search
-- its meat; hover for the full breakdown. While a meat's buy screen is open on the AH (Blizzard's
-- or Auctionator's), the order sheet at the bottom works out that batch.
local _, ns = ...
local U, UI, R, F, P, L = ns.U, ns.UI, ns.R, ns.F, ns.P, ns.L
local Shop = ns.Shop

local ROW_H, ROW_W = 36, 652
local NAME_W = 200
local COLS = {           -- right edge, width
  { key = "meat", label = "Meat (AH)", right = 318, w = 76 },
  { key = "mats", label = "Vendor mats", right = 398, w = 76 },
  { key = "pays", label = "Vendor pays", right = 478, w = 76 },
  { key = "profit", label = "Profit", right = 576, w = 94 },
  { key = "even", label = "Break-even", right = 650, w = 68 },
}
local SHEET_H, HINT_H = 92, 24

local M = {}
local searchNote, searchAt = nil, 0
local searchIndex = {}   -- [recipe key] = which bring reagent the next click searches

local function PerHourShort(c)
  if not c then return "" end
  local a = math.abs(c)
  local s
  if a >= 10000 then s = string.format("%dg", math.floor(a / 10000 + 0.5))
  elseif a >= 100 then s = string.format("%ds", math.floor(a / 100 + 0.5))
  else s = string.format("%dc", math.floor(a + 0.5)) end
  return (c < 0 and "-" or "") .. s .. "/h"
end
UI.PerHourShort = PerHourShort

---------------------------------------------------------------------------
-- The breakdown tooltip

function UI.RecipeTooltip(owner, d, clickHint)
  local r = d.recipe
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:SetText(r.name)
  for _, p in ipairs(d.parts) do
    GameTooltip:AddDoubleLine(p.n .. " " .. U.ItemName(p.id) .. "  " .. ns.Paint(p.note or "no price", "muted"),
      p.unit and U.Money(p.unit * p.n) or "?", 1, 1, 1, 1, 1, 1)
  end
  local each = d.each
  local yieldText = U.Num(d.yield) .. (d.yieldSource == "guess" and "?" or "")
  GameTooltip:AddDoubleLine(string.format("Vendor pays %s x %s%s", U.Money(each), U.Num(d.made, 2),
      d.bonus > 0 and string.format(" (%s made + Master Chef %s%%)", yieldText, U.Num(d.bonus)) or string.format(" (%s made)", yieldText)),
    d.sell and U.Money(d.sell) or "?", 1, 1, 1, 1, 1, 1)
  if d.profit then
    GameTooltip:AddDoubleLine("Profit per craft", ns.Signed(d.profit), 1, 0.82, 0, 1, 1, 1)
  else
    GameTooltip:AddLine("Profit: waiting for a price.", 0.7, 0.7, 0.7)
  end
  local cook = F.Cookable(r)
  if cook > 0 and d.profit then
    GameTooltip:AddDoubleLine("For the " .. cook .. " you can cook", ns.Signed(d.profit * cook), 1, 0.82, 0, 1, 1, 1)
  end
  if d.maxMeat and d.meat then
    GameTooltip:AddLine("Break even at " .. U.Money(d.maxMeat) .. " per " .. U.ItemName(d.meat.id) .. ".", 0.85, 0.85, 0.85)
  end
  if d.perMinute then
    GameTooltip:AddDoubleLine(string.format("Cooking: %.1fs a craft%s", d.secs, d.measured and "" or " (guess)"),
      ns.Signed(d.perMinute) .. "/min  " .. ns.Signed(d.perHour, true) .. "/h", 0.8, 0.8, 0.8, 1, 1, 1)
  end
  if d.yieldSource == "guess" then
    GameTooltip:AddLine(U.Num(d.yield) .. "? made per craft is a guess: set it in Recipes.", 0.6, 0.6, 0.6, true)
  end
  if d.estimated then
    GameTooltip:AddLine("~ vendor price not seen yet.", 0.6, 0.6, 0.6, true)
  end
  local st = L.Stats(r)
  if st.crafts > 0 then
    local line = string.format("You've cooked %d", st.crafts)
    if st.madeCrafts > 0 then line = line .. string.format(" (%.2f made each)", st.made / st.madeCrafts) end
    if st.bestGPM then line = line .. ", best " .. U.Money(st.bestGPM) .. "/min" end
    GameTooltip:AddLine(line .. ".", 0.6, 0.75, 0.6, true)
  end
  if clickHint then GameTooltip:AddLine(clickHint, 0.5, 0.8, 1, true) end
  GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Rows

local function Cell(row, col, font)
  local fs = UI.Text(row, font or "body", "text", "RIGHT")
  fs:SetPoint("TOPRIGHT", row, "TOPLEFT", col.right, -5)
  fs:SetWidth(col.w)
  return fs
end

local function MakeRow(list, i)
  local row = CreateFrame("Button", nil, list)
  row:SetSize(ROW_W, ROW_H)
  if i % 2 == 0 then
    row.bg = UI.Fill(row, "BACKGROUND", "rowAlt")
    row.bg:SetAllPoints()
  end
  local hl = UI.Fill(row, "HIGHLIGHT", "rowHover")
  hl:SetAllPoints()
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(28, 28)
  row.icon:SetPoint("LEFT", 2, 0)
  row.name = UI.Text(row, "body", "text")
  row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 6, -2)
  row.name:SetWidth(NAME_W)
  row.sub = UI.Text(row, "tiny", "muted")
  row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
  row.sub:SetWidth(NAME_W + 30)
  row.cells = {}
  for k, col in ipairs(COLS) do row.cells[col.key] = Cell(row, col, col.key == "profit" and "number" or "body") end
  row.cells.profit:SetPoint("TOPRIGHT", row, "TOPLEFT", COLS[4].right, -3)
  row.rating = UI.Rating(row, 9)
  row.rating:SetPoint("TOPLEFT", row, "TOPLEFT", COLS[4].right - COLS[4].w + 2, -22)
  row.perHour = UI.Text(row, "tiny", "muted", "RIGHT")
  row.perHour:SetPoint("TOPRIGHT", row, "TOPLEFT", COLS[4].right, -22)
  row.perHour:SetWidth(60)
  row:RegisterForClicks("LeftButtonUp")
  row:SetScript("OnClick", ns.Wrap(function(self) if self.item then M.Search(self.item) end end))
  row:SetScript("OnEnter", ns.Wrap(function(self)
    if not self.item then return end
    local hint
    if self.item.meat then
      hint = P.ahOpen and ("Click: search " .. U.ItemName(M.NextMeat(self.item).id) .. " on the AH.") or "At the AH, click to search its meat."
    end
    UI.RecipeTooltip(self, self.item, hint)
  end))
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return row
end

local function Age(d)
  local m = d.meat
  if not m then return "" end
  local current = P.Status()
  if current == m.id then return ns.Paint("checking...", "warn") end
  local rec = ns.db.ahPrices[m.id]
  if rec and rec.none then return ns.Paint("sold out " .. U.Ago(rec.time), "warn") end
  if rec and rec.time then return "price " .. U.Ago(rec.minTime or rec.time) end
  if m.source == "auctionator" then return m.note end
  return ns.Paint("no price yet", "warn")
end

local function FillRow(row, d)
  local r = d.recipe
  local loser = d.profit ~= nil and d.profit <= 0
  local dim = loser and "faint" or "text"
  row.icon:SetTexture(U.ItemIcon(r.product))
  row.icon:SetDesaturated(loser)
  row.icon:SetAlpha(loser and 0.6 or 1)
  row.name:SetText(r.name)
  UI.SetColor(row.name, loser and "faint" or "text")
  local cook = F.Cookable(r)
  local age = Age(d)
  if cook > 0 and d.profit then
    row.sub:SetText("You have " .. cook .. ": " .. ns.Signed(d.profit * cook, true) .. "   " .. age)
  else
    row.sub:SetText(age)
  end
  local c = row.cells
  for _, fs in pairs(c) do UI.SetColor(fs, dim) end
  local q = ns.Paint("?", "unknown")
  c.meat:SetText(d.meat and d.meat.unit and (U.Money(d.meat.unit) .. (#d.brings > 1 and "+" or "")) or (d.meat and q or "-"))
  c.mats:SetText(d.missingVendor and q or (U.Money(d.vendor) .. (d.estimated and ns.Paint("~", "muted") or "")))
  c.pays:SetText(d.sell and (U.Money(d.sell) .. (d.yieldSource == "guess" and ns.Paint("?", "muted") or "")) or q)
  if d.profit then
    c.profit:SetText(loser and ns.Paint(U.MoneyShort(d.profit), "bad") or ns.Signed(d.profit, true))
  else
    c.profit:SetText(q)
  end
  c.even:SetText(d.maxMeat and U.Money(d.maxMeat) or "-")
  row.rating:Set(d.rating)
  row.perHour:SetText(d.perHour and PerHourShort(d.perHour) or "")
end

-- The meat a click searches: the first bring reagent, then the next on each click.
function M.NextMeat(d)
  local brings = d.brings
  if #brings <= 1 then return brings[1] end
  local i = searchIndex[d.recipe.key] or 1
  return brings[((i - 1) % #brings) + 1]
end

function M.Search(d)
  local meat = M.NextMeat(d)
  if not meat then return end
  if not P.ahOpen then
    searchNote, searchAt = "Open the auction house to search " .. U.ItemName(meat.id) .. ".", GetTime()
    UI.Refresh()
    return
  end
  if #d.brings > 1 then searchIndex[d.recipe.key] = (searchIndex[d.recipe.key] or 1) + 1 end
  local ok, where = Shop.Search(meat.id)
  searchNote = ok and ns.Text("searching", U.ItemName(meat.id), where or "the AH") or ("Couldn't search: " .. tostring(where))
  searchAt = GetTime()
  UI.Refresh()
end

---------------------------------------------------------------------------
-- The order sheet: the batch on the buy screen

local function SheetBlock(sheet, x, label, w, font, justify)
  local b = {}
  b.label = UI.Text(sheet, "ink_tiny", "inkMuted", justify or "LEFT")
  b.label:SetPoint("TOPLEFT", sheet, "TOPLEFT", x, -46)
  b.label:SetWidth(w)
  b.label:SetText(label)
  b.value = UI.Text(sheet, font or "ink_body", "ink", justify or "LEFT")
  b.value:SetPoint("TOPLEFT", b.label, "BOTTOMLEFT", 0, -2)
  b.value:SetWidth(w)
  return b
end

local function MakeSheet(parent)
  local s = UI.Paper(parent, ROW_W, SHEET_H)
  s.pin:Hide()
  s.icon = s:CreateTexture(nil, "ARTWORK")
  s.icon:SetSize(30, 30)
  s.icon:SetPoint("TOPLEFT", 8, -7)
  s.title = UI.Text(s, "ink_heading", "ink")
  s.title:SetPoint("TOPLEFT", s.icon, "TOPRIGHT", 7, -1)
  s.title:SetWidth(440)
  s.sub = UI.Text(s, "ink_tiny", "inkMuted")
  s.sub:SetPoint("TOPLEFT", s.title, "BOTTOMLEFT", 0, -3)
  s.sub:SetWidth(440)
  s.rating = UI.Rating(s, 14)
  s.rating:SetPoint("TOPRIGHT", -10, -9)
  s.ratingText = UI.Text(s, "ink_tiny", "inkMuted", "RIGHT")
  s.ratingText:SetPoint("TOPRIGHT", s.rating, "BOTTOMRIGHT", 0, -2)
  s.blocks = {
    meat = SheetBlock(s, 10, "Meat", 84),
    mats = SheetBlock(s, 98, "Vendor mats", 84),
    pays = SheetBlock(s, 186, "Vendor pays", 90),
    profit = SheetBlock(s, 286, "Profit", 150, "ink_big"),
    time = SheetBlock(s, 446, "Cook time", 64),
    minute = SheetBlock(s, 514, "Per minute", 66),
    hour = SheetBlock(s, 584, "Per hour", 64),
  }
  -- ink on paper: the colour is set on the text, not in it
  s.profitRoll = UI.Rolling(s.blocks.profit.value, function(v)
    if not v then return "?" end
    local r = U.Round(v)
    return (r >= 0 and "+" or "-") .. U.Money(math.abs(r))
  end)
  return s
end

local function FillSheet(s, b)
  local r, d = b.recipe, b.d
  s.icon:SetTexture(U.ItemIcon(r.product))
  s.title:SetText(ns.Text("batchTitle", b.qty, U.ItemName(b.itemID), b.crafts, r.name))
  local made = U.Num(b.made, 1)
  local sub = string.format("%s food, %.1fs a craft%s", made, b.each, b.measured and "" or " (guess)")
  if b.left > 0 then sub = sub .. ", " .. b.left .. " meat spare" end
  if not b.total then sub = sub .. ". Total not known yet." end
  s.sub:SetText(sub)
  local B = s.blocks
  B.meat.value:SetText(b.total and U.Money(b.total) or "?")
  B.mats.value:SetText(U.Money(b.mats) .. (d.estimated and "~" or ""))
  B.pays.value:SetText(b.sell and U.Money(b.sell) or "?")
  if b.profit then
    UI.SetColor(B.profit.value, b.profit >= 0 and "inkGood" or "inkBad")
    s.profitRoll:Set(b.profit)
  else
    s.profitRoll:Set(nil)
  end
  B.time.value:SetText((b.measured and "" or "~") .. U.Duration(b.seconds))
  B.minute.value:SetText(b.perMinute and U.Money(b.perMinute) or "?")
  B.hour.value:SetText(b.perHour and U.MoneyShort(b.perHour) or "?")
  for _, k in ipairs({ "minute", "hour" }) do
    UI.SetColor(B[k].value, (b.perMinute or 0) >= 0 and "ink" or "inkBad")
  end
  s.rating:Set(b.rating)
  s.ratingText:SetText(b.perHour and PerHourShort(b.perHour) or "")
end

---------------------------------------------------------------------------
-- The tab

UI.AddTab("market", 1, function(panel)
  local tab = {}

  -- column headings (click: sort)
  local head = CreateFrame("Frame", nil, panel)
  head:SetSize(ROW_W, 16)
  head:SetPoint("TOPLEFT", 0, 0)
  tab.headings = {}
  local function Heading(text, x, w, justify, sortKey)
    local b = CreateFrame("Button", nil, head)
    tab.headings[#tab.headings + 1] = b
    b:SetSize(w, 16)
    b:SetPoint("TOPLEFT", x, 0)
    b.text = UI.Text(b, "small", "heading", justify)
    b.text:SetAllPoints()
    b.text:SetText(text)
    b.base = text
    if sortKey then
      UI.OnClick(b, function()
        if sortKey == "profit" then ns.S.sort = ns.S.sort == "profit" and "gpm" or "profit"
        else ns.S.sort = sortKey end
        UI.Refresh(true)
      end)
      UI.Tip(b, sortKey == "profit" and "Sort by profit per craft, or (click again) by gold per minute of cooking."
        or "Sort by name.")
    end
    return b
  end
  tab.hRecipe = Heading("Recipe", 34, NAME_W, "LEFT", "name")
  tab.hProfit = nil
  for _, col in ipairs(COLS) do
    local h = Heading(col.label, col.right - col.w, col.w, "RIGHT", col.key == "profit" and "profit" or nil)
    if col.key == "profit" then tab.hProfit = h end
  end
  UI.Divider(panel, -17, 0, 6)

  tab.list = UI.List(panel, ROW_H, 8, MakeRow, FillRow)
  tab.list:SetPoint("TOPLEFT", 0, -19)
  tab.list:SetSize(ROW_W + 6, ROW_H * 8)

  tab.empty = UI.Text(panel, "body", "muted", "CENTER")
  tab.empty:SetPoint("TOP", 0, -90)
  tab.empty:SetWidth(ROW_W - 40)
  tab.empty:SetWordWrap(true)

  tab.sheet = MakeSheet(panel)
  tab.sheet:SetPoint("BOTTOMLEFT", 0, 0)
  tab.sheet:Hide()
  tab.hint = UI.Text(panel, "small", "muted", "CENTER")
  tab.hint:SetPoint("BOTTOM", 0, 6)
  tab.hint:SetWidth(ROW_W)

  local mode   -- "sheet" | "hint" | "none"
  local function SetMode(m)
    if m == mode then return end
    mode = m
    tab.sheet:SetShown(m == "sheet")
    tab.hint:SetShown(m == "hint")
    local room = UI.CONTENT_H - 19 - (m == "sheet" and (SHEET_H + 6) or (m == "hint" and HINT_H or 0))
    local n = math.max(3, math.floor(room / ROW_H))
    tab.list:SetSize(ROW_W + 6, n * ROW_H)
    tab.list:SetVisible(n)
  end
  SetMode("none")

  function tab:UpdateSheet()
    if not (ns.S.batch and P.ahOpen) then return SetMode("none") end
    local id, qty, total = Shop.ReadBuyScreen()
    local b = id and F.Batch(id, qty, total)
    if b then
      SetMode("sheet")
      tab.batch = b
      FillSheet(tab.sheet, b)
    else
      tab.batch = nil
      SetMode("hint")
      tab.hint:SetText(ns.Text("batchHint"))
    end
  end

  function tab:Refresh()
    local sort = ns.S.sort
    tab.hRecipe.text:SetText("Recipe" .. (sort == "name" and " v" or ""))
    tab.hProfit.text:SetText(sort == "gpm" and "Profit (/min) v" or (sort == "profit" and "Profit v" or "Profit"))
    local list, forCook = R.Shopping()
    tab.forCook = forCook
    local rows = F.Ranked(list, sort)
    tab.rows = rows
    tab.list:SetData(rows)
    tab.empty:SetShown(#rows == 0)
    tab.empty:SetText((not forCook and not R.KnowsCooking()) and ns.Text("noCooking") or ns.Text("marketEmpty"))
    self:UpdateSheet()
  end

  function tab:Footer()
    local current, left = P.Status()
    local status
    if current then status = ns.Text("checking", U.ItemName(current), left)
    elseif searchNote and GetTime() - searchAt < 6 then status = searchNote
    elseif tab.forCook then status = ns.Text(P.ahOpen and "marketForCook" or "marketForCookAway", tab.forCook)
    elseif P.ahOpen then status = ns.Text("marketHint")
    else status = ns.Text("marketAway") end
    UI.FooterStatus(status, current and "warn" or "text")
    UI.FooterButton(1, {
      label = current and "Checking..." or "Check AH prices",
      active = P.ahOpen and not current and #P.Tracked() > 0,
      onClick = function() P.Check() end,
      tip = P.ahOpen and "Look up the cheapest listing of every meat you flip." or "Open the auction house first.",
    })
  end

  local acc = 0
  function tab:OnUpdate(dt)
    acc = acc + dt
    if acc < 0.25 then return end
    acc = 0
    ns.Safe(self.UpdateSheet, self)
  end

  return tab
end)
