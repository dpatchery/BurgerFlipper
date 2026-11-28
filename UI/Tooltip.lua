-- Item tooltips:
--   * a cooking recipe you haven't learned: what it would earn ("Burger Flipper: if you learn it")
--   * the meat of a recipe you flip: what it turns into and the most it's worth paying
-- Added once per tooltip show, to GameTooltip and ItemRefTooltip only. Settings > "Profits on
-- recipe tooltips" turns them off.
local _, ns = ...
local U, UI, R, F, P = ns.U, ns.UI, ns.R, ns.F, ns.P

local function Rgb(key) local c = ns.Color(key); return c[1], c[2], c[3] end

function UI.AddRecipeTooltip(tt, itemID)
  local v = F.RecipeItemValue(itemID)
  if not v or v.known then return false end
  local d, r = v.d, v.recipe
  tt:AddLine(" ")
  tt:AddDoubleLine("Burger Flipper", "if you learn it", 1, 0.82, 0, 0.6, 0.6, 0.6)
  if not d.sell or d.sell <= 0 then
    tt:AddLine("Vendors don't buy " .. U.ItemName(r.product, r.name) .. ".", 0.6, 0.6, 0.6)
    return true
  end
  local made = U.Num(d.yield) .. (d.yieldSource == "guess" and "?" or "")
  local chef = d.bonus > 0 and string.format(" + Master Chef %s%%", U.Num(d.bonus)) or ""
  tt:AddDoubleLine("Mats per craft", U.Money(d.bring + d.vendor) .. (#v.missing > 0 and "+?" or ""), 1, 1, 1, 1, 1, 1)
  tt:AddDoubleLine(string.format("Vendor pays (%s made%s)", made, chef), U.Money(d.sell), 1, 1, 1, 1, 1, 1)
  if d.profit then
    tt:AddDoubleLine("Profit per craft", (d.profit >= 0 and "+" or "") .. U.Money(d.profit), 1, 0.82, 0, Rgb(d.profit >= 0 and "good" or "bad"))
    if d.perHour then
      tt:AddDoubleLine(string.format("Per hour of cooking%s", d.measured and "" or " (~3.3s a craft)"),
        (d.perHour >= 0 and "+" or "") .. U.Money(d.perHour), 1, 1, 1, Rgb(d.perHour >= 0 and "good" or "bad"))
    end
    if v.payback then tt:AddDoubleLine("Recipe pays for itself in", v.payback .. " crafts", 1, 1, 1, 1, 1, 1) end
  end
  if d.maxMeat and d.meat then
    tt:AddLine("Break even at " .. U.Money(d.maxMeat) .. " per " .. U.ItemName(d.meat.id) .. ".", 0.8, 0.8, 0.8)
  end
  if #v.missing > 0 then
    tt:AddLine("No price yet for " .. table.concat(v.missing, ", ") .. " (search it on the AH).", 0.6, 0.6, 0.6, true)
  end
  if d.yieldSource == "guess" then
    tt:AddLine("Made per craft is a guess: Forever makes more of it than Classic did.", 0.6, 0.6, 0.6, true)
  end
  if v.flipping then tt:AddLine("Already in your list.", 0.6, 0.6, 0.6) end
  return true
end

-- The meat of recipes you flip: one line per recipe.
function UI.AddMeatTooltip(tt, itemID)
  if P.IsVendorItem(itemID) then return false end
  local any = false
  for _, r in ipairs((R.Shopping())) do
    for _, g in ipairs(r.reagents) do
      if g[1] == itemID then
        local d = F.Profit(r)
        if not any then tt:AddLine(" "); any = true end
        local right = d.maxMeat and ("break-even " .. U.Money(d.maxMeat)) or ""
        local left = "Burger Flipper: " .. r.name .. (d.profit and ("  " .. ns.Signed(d.profit) .. "/craft") or "")
        tt:AddDoubleLine(left, right, 1, 0.82, 0, 0.8, 0.8, 0.8)
      end
    end
  end
  return any
end

-- Only lines are added here. No tt:Show() and no hooks on the tooltip's own scripts: those run
-- inside Blizzard's code for the bag and character buttons, and taint from them can make the
-- game block using an item (a sharpening stone, 1.0.9). Blizzard's code shows and sizes the
-- tooltip after this.
local function OnItem(tt, id)
  if not ns.ready or not ns.S.tooltip or type(id) ~= "number" or U.IsSecret(id) then return end
  ns.Trail("tooltip", id)
  if R.ByRecipeItem(id) then UI.AddRecipeTooltip(tt, id) else UI.AddMeatTooltip(tt, id) end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
  ns.Log("info", "tooltips: hooked with TooltipDataProcessor")
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt, data)
    if tt ~= GameTooltip and tt ~= ItemRefTooltip then return end   -- not the comparison / embedded ones
    local id = type(data) == "table" and data.id
    ns.Safe(OnItem, tt, id)
  end)
elseif GameTooltip and GameTooltip.HookScript then
  -- older clients: the item is set once per show, so no extra hooks are needed
  ns.Log("info", "tooltips: hooked with OnTooltipSetItem (no TooltipDataProcessor)")
  local function OnSet(tt)
    local _, link = tt:GetItem()
    if U.IsSecret(link) then return end
    ns.Safe(OnItem, tt, link and tonumber(link:match("item:(%d+)")))
  end
  GameTooltip:HookScript("OnTooltipSetItem", OnSet)
  if ItemRefTooltip then ItemRefTooltip:HookScript("OnTooltipSetItem", OnSet) end
end
