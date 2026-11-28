-- Ways into the window (it's the only window: these just open it or tick a recipe):
--   * a burger button on the auction house window
--   * a minimap button (and the addon compartment, from the TOC)
--   * "+ Burger Flipper" in the cooking window, left of Track Recipe: ticks the recipe selected
-- None of the AH / profession frame names have been verified in this client: each has a
-- fallback (see README.md).
local _, ns = ...
local U, UI, R, F, P = ns.U, ns.UI, ns.R, ns.F, ns.P

local LOGO = UI.MEDIA .. "burger.tga"

---------------------------------------------------------------------------
-- Burger button on the AH

local ahButton
local function SetupAHButton()
  local ah = AuctionHouseFrame
  if ahButton or not ah then return end
  local b = CreateFrame("Button", "BurgerFlipperAHButton", ah)
  b:SetSize(26, 26)
  local close = ah.CloseButton or _G.AuctionHouseFrameCloseButton
  if close then b:SetPoint("RIGHT", close, "LEFT", -4, 0)
  else b:SetPoint("TOPRIGHT", ah, "TOPRIGHT", -30, -2) end
  ns.Log("info", "AH burger button anchored to %s", close and (ah.CloseButton and "AuctionHouseFrame.CloseButton" or "AuctionHouseFrameCloseButton")
    or "the AH's top right (no close button found)")
  b:SetFrameLevel((ah:GetFrameLevel() or 0) + 20)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetAllPoints()
  b.icon:SetTexture(LOGO)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetTexture(LOGO)
  hl:SetBlendMode("ADD")
  hl:SetAlpha(0.4)
  b:SetScript("OnClick", ns.Wrap(function() ns.Sound("click"); UI.Toggle("market") end))
  b:SetScript("OnEnter", ns.Wrap(function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText("Burger Flipper")
    GameTooltip:AddLine("Open or close the window (meat prices, the batch estimate, your shift).", 1, 1, 1, true)
    GameTooltip:Show()
  end))
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  ahButton = b
end

---------------------------------------------------------------------------
-- Minimap button

local mini
local function PlaceMini()
  local a = math.rad(ns.S.minimapAngle or 205)
  local r = ((Minimap:GetWidth() or 140) / 2) + 6
  mini:ClearAllPoints()
  mini:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function SetupMinimap()
  if mini or not Minimap then return end
  local b = CreateFrame("Button", "BurgerFlipperMinimapButton", Minimap)
  b:SetSize(31, 31)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(8)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  local bg = b:CreateTexture(nil, "BACKGROUND")
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  bg:SetSize(20, 20)
  bg:SetPoint("CENTER")
  local icon = b:CreateTexture(nil, "ARTWORK")
  icon:SetTexture(LOGO)
  icon:SetSize(20, 20)
  icon:SetPoint("CENTER")
  local border = b:CreateTexture(nil, "OVERLAY")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  b:SetScript("OnClick", ns.Wrap(function(_, button)
    ns.Sound("click")
    if button == "RightButton" then UI.Open("settings", "user") else UI.Toggle() end
  end))
  b:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", ns.Wrap(function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local s = Minimap:GetEffectiveScale()
      ns.S.minimapAngle = math.deg(math.atan2(cy / s - my, cx / s - mx))
      PlaceMini()
    end))
  end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  b:SetScript("OnEnter", ns.Wrap(function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Burger Flipper")
    GameTooltip:AddLine(ns.L.Text(), 1, 1, 1)
    GameTooltip:AddLine("Click: open / close.  Right-click: settings.  Drag: move.", 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end))
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  mini = b
  PlaceMini()
  ns.Log("debug", "minimap button made")
end

function UI.UpdateLaunchers()
  if ns.S.minimap then SetupMinimap() end
  if mini then mini:SetShown(ns.S.minimap and true or false) end
  if P.ahOpen then SetupAHButton() end
  if ahButton then ahButton:SetShown(ns.S.ahButton and true or false) end
end

ns.Listen("READY", UI.UpdateLaunchers)
ns.Listen("AH", function(open) if open then ns.After(0, UI.UpdateLaunchers) end end)

-- Addon compartment (the TOC names these).
function BurgerFlipper_OnCompartmentClick(_, button)
  ns.Safe(function()
    if button == "RightButton" then UI.Open("settings", "user") else UI.Toggle() end
  end)
end
function BurgerFlipper_OnCompartmentEnter(_, frame)
  ns.Safe(function()
    GameTooltip:SetOwner(frame, "ANCHOR_LEFT")
    GameTooltip:SetText("Burger Flipper")
    GameTooltip:AddLine(ns.L.Text(), 1, 1, 1)
    GameTooltip:Show()
  end)
end
function BurgerFlipper_OnCompartmentLeave() GameTooltip:Hide() end

---------------------------------------------------------------------------
-- The cooking window button: left of Track Recipe (left of Create All covered the recipe list).

local prof

function UI.UpdateProfessionButton()
  if not prof or not prof:IsVisible() then return end
  local r, new = R.FromWindow(false)
  local on = r and not new and R.IsSelected(r)
  prof.recipe, prof.new, prof.on = r, new, on
  prof:SetLabel(on and ("Flipping " .. ns.Paint("(on)", "good")) or "+ Burger Flipper")
  prof:SetActive(r ~= nil)
end

local function ProfessionAnchor()
  local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
  if page then return page, page.SchematicForm, page.CreateAllButton end
  if TradeSkillFrame then return TradeSkillFrame, nil, _G.TradeSkillCreateAllButton end
end

local function SetupProfessionButton()
  if prof then return end
  local parent, form, createAll = ProfessionAnchor()
  if not parent then return end
  local b = UI.Button(parent, "+ Burger Flipper", 124, 22, "primary", "small")
  local track = form and form.TrackRecipeCheckbox
  local where
  if track then
    b:SetPoint("RIGHT", track, "LEFT", -12, 0)
    where = "left of SchematicForm.TrackRecipeCheckbox"
  elseif form then
    b:SetPoint("BOTTOMLEFT", form, "BOTTOMLEFT", 14, 12)
    where = "SchematicForm's bottom left (no TrackRecipeCheckbox)"
  elseif createAll then
    b:SetPoint("RIGHT", createAll, "LEFT", -8, 0)
    where = "left of Create All (no SchematicForm)"
  else
    b:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -40, -30)
    where = "the window's top right (nothing to anchor to)"
  end
  ns.Log("info", "cooking window button: %s, parent %s", where, ProfessionsFrame and "ProfessionsFrame.CraftingPage" or "TradeSkillFrame")
  b:SetFrameLevel((parent:GetFrameLevel() or 0) + 20)
  b:SetScript("OnShow", ns.Wrap(UI.UpdateProfessionButton))
  local t = 0
  b:SetScript("OnUpdate", ns.Wrap(function(_, dt)   -- follow the selected recipe
    t = t + (dt or 0)
    if t < 0.5 then return end
    t = 0
    UI.UpdateProfessionButton()
  end))
  UI.OnClick(b, function(self)
    if self.on then
      R.SetSelected(self.recipe, false)
      ns.Print(self.recipe.name .. " is off your list.")
    else
      local r, isNew = R.AddFromWindow(false)
      if r then
        ns.Print((isNew and "added " or "ticked ") .. r.name .. ". You bring "
          .. (function()
            local parts = {}
            for _, g in ipairs(r.reagents) do
              if not P.IsVendorItem(g[1]) then parts[#parts + 1] = g[2] .. " " .. U.ItemName(g[1]) end
            end
            return #parts > 0 and table.concat(parts, ", ") or "nothing"
          end)() .. "; vendors sell the rest.")
      end
    end
    UI.UpdateProfessionButton()
  end)
  UI.Tip(b, function(self)
    GameTooltip:SetText("Burger Flipper")
    local r = self.recipe
    if not r then GameTooltip:AddLine("Select a recipe.", 1, 1, 1); return end
    if self.on then
      local d = F.Profit(r)
      GameTooltip:AddLine(r.name .. " is on your list. Click to take it off.", 1, 1, 1, true)
      if d.profit then GameTooltip:AddDoubleLine("Profit per craft", ns.Signed(d.profit), 0.8, 0.8, 0.8, 1, 1, 1) end
      GameTooltip:AddDoubleLine("You can cook", tostring(F.Cookable(r)), 0.8, 0.8, 0.8, 1, 1, 1)
    else
      GameTooltip:AddLine("Click to flip " .. r.name .. ": it shows in the Market and Kitchen tabs, with its spices and "
        .. "other supplies bought and its food sold at vendors.", 1, 1, 1, true)
    end
  end)
  prof = b
  UI.UpdateProfessionButton()
end

ns.On("TRADE_SKILL_SHOW", function() ns.After(0, SetupProfessionButton) end)
ns.Listen("SELECTION", function() UI.UpdateProfessionButton() end)
