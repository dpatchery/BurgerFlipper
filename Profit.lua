-- Profit maths:
--   vendorPerCraft = sum of vendor price x count;  bringPerCraft = sum of AH cheapest x count
--   Master Chef (bonus %) is the chance of one extra item: made = yield + bonus / 100
--   vendorPays = sell x yield + sell x bonus / 100   (not sell x 2.3: 100 x 2.3 = 229.999...)
--   profit = vendorPays - bringPerCraft - vendorPerCraft
--   breakEven (one bring reagent) = (vendorPays - vendorPerCraft) / its count
local _, ns = ...
local U, R, P, D = ns.U, ns.R, ns.P, ns.DATA
local F = {}
ns.F = F

---------------------------------------------------------------------------
-- Master Chef (a WoW Forever legacy talent): this character's chance of an extra item per craft.
-- The game doesn't tell addons, so it's typed in Settings (or /bf bonus). On a character that
-- cooks none of its list (an alt shopping for the cook) the cook's number; else 0.

function F.Bonus()
  local own = ns.char and ns.char.bonus
  if own then return own, "set" end
  local Stock = ns.Stock
  local c = Stock and Stock.CookChar()
  if c and c ~= ns.char and not ns.R.CooksAny() and c.bonus then return c.bonus, "cook" end
  return 0, "none"
end

function F.SetBonus(pct)
  ns.char.bonus = pct
  ns.Send("PRICES")
end

---------------------------------------------------------------------------
-- Cook time: measured from your cooking runs, else a guess.

function F.RecipeID(r)
  return r.recipeID or (ns.db.recipeIDs and ns.db.recipeIDs[r.product])
end

-- Seconds per craft, and true when measured (false: the 3.3s guess).
function F.SecondsPerCraft(r)
  local id = F.RecipeID(r)
  local each = (id and ns.db.craftTimes[id]) or ns.db.craftTimes[r.key]
  if each and each > 0 then return each, true, "measured" end
  return D.DEFAULT_EACH, false, "guess"
end

---------------------------------------------------------------------------
-- One recipe

-- Everything the Market tab shows for a recipe. Fields:
--   parts = { {id, n, unit, note, vendor, est, minQty} }, bring, vendor (per craft),
--   missing (a price is unknown), estimated (a vendor price is a guess), yield, yieldSource,
--   bonus, made, each (vendor pays for one), sell (vendor pays per craft), profit, maxMeat,
--   meat (the first bring part), secs, measured, perMinute, perHour, rating
-- usePaid: price the meat at what you paid for it (Stock.lua: your batches, oldest first, for
-- the crafts your bags allow; the Kitchen); else today's AH price (the Market).
function F.Profit(r, usePaid)
  local bonus = F.Bonus()
  local d = { recipe = r, bring = 0, vendor = 0, parts = {}, brings = {}, missing = false, estimated = false }
  for _, g in ipairs(r.reagents) do
    local id, n = g[1], g[2]
    local part = { id = id, n = n }
    if P.IsVendorItem(id) then
      local p, est = P.Vendor(id)
      part.unit, part.vendor, part.est = p, true, est
      part.note = p and (est and "vendor (estimate)" or "vendor") or "vendor, price not seen yet"
      if p then d.vendor = d.vendor + p * n else d.missing, d.missingVendor = true, true end
      if est then d.estimated = true end
    else
      local p, note, rec, source = P.AH(id)
      if usePaid and ns.Stock then
        local units = math.max(n, F.Cookable(r) * n)
        local paid, info = ns.Stock.Cost(id, units)
        if paid then
          p, source = paid, "paid"
          note = info.unbought > 0 and string.format("you paid for %d, %d at AH price", info.fromLots, info.unbought)
            or ("you paid, " .. U.Ago(info.oldest))
          part.paidInfo = info
        end
      end
      part.unit, part.note, part.source = p, note or "no price yet", source
      if rec and source == "ah" then part.minQty = rec.minQty end   -- how many at that price
      if p then d.bring = d.bring + p * n else d.missing = true end
      d.brings[#d.brings + 1] = part
    end
    d.parts[#d.parts + 1] = part
  end
  d.yield, d.yieldSource = R.Yield(r)
  d.bonus = bonus
  d.made = d.yield + bonus / 100
  d.each = U.SellPrice(r.product)
  if d.each then d.sell = d.each * d.yield + d.each * bonus / 100 end
  if d.sell and not d.missing then d.profit = d.sell - d.bring - d.vendor end
  d.meat = d.brings[1]
  if d.sell and #d.brings == 1 and not d.missingVendor then
    d.maxMeat = (d.sell - d.vendor) / d.brings[1].n
  end
  d.secs, d.measured = F.SecondsPerCraft(r)
  if d.profit then
    d.perMinute = d.profit * 60 / d.secs
    d.perHour = d.profit * 3600 / d.secs
    d.rating = F.Rating(d.perHour)
  end
  return d
end

-- How many you could cook with the meat in your bags (0 if a recipe has no bring reagent).
function F.Cookable(r)
  local n
  for _, g in ipairs(r.reagents) do
    if not P.IsVendorItem(g[1]) then
      local c = math.floor(U.Count(g[1]) / g[2])
      n = n and math.min(n, c) or c
    end
  end
  return n or 0
end

-- How many you could cook right now: every reagent (meat and supplies) is in your bags.
function F.CraftableNow(r)
  local n
  for _, g in ipairs(r.reagents) do
    local c = math.floor(U.Count(g[1]) / g[2])
    n = n and math.min(n, c) or c
  end
  return n or 0
end

-- Rating from gold per hour: 0 = a loss, 1 below the 2-mark line, 2, 3 at the top.
function F.Rating(perHour)
  if not perHour then return nil end
  if perHour <= 0 then return 0 end
  local g = perHour / 10000
  if g >= (ns.S.star3 or 20) then return 3 end
  if g >= (ns.S.star2 or 5) then return 2 end
  return 1
end

-- Sort order for lists of recipes: profitable (by profit or per minute), then no price yet,
-- then losers. Returns the profit tables in that order.
function F.Ranked(recipes, sortBy, usePaid)
  sortBy = sortBy or ns.S.sort
  local rows = {}
  for _, r in ipairs(recipes) do rows[#rows + 1] = F.Profit(r, usePaid) end
  local function group(d)
    if not d.profit then return 2 end
    return d.profit > 0 and 1 or 3
  end
  table.sort(rows, function(a, b)
    local ga, gb = group(a), group(b)
    if ga ~= gb then return ga < gb end
    if sortBy ~= "name" and a.profit and b.profit then
      local ka = sortBy == "gpm" and a.perMinute or a.profit
      local kb = sortBy == "gpm" and b.perMinute or b.profit
      if ka ~= kb then return ka > kb end
    end
    return a.recipe.name < b.recipe.name
  end)
  return rows
end

---------------------------------------------------------------------------
-- A batch: buying qty of a meat for total copper.

-- The recipe you shop for that uses this meat; if several, the one paying most per meat.
function F.RecipeForMeat(itemID)
  local best, bestD, bestPer
  for _, r in ipairs((R.Shopping())) do
    for _, g in ipairs(r.reagents) do
      if g[1] == itemID and not P.IsVendorItem(itemID) then
        local d = F.Profit(r)
        local per = d.sell and (d.sell - d.vendor) / g[2] or -math.huge
        if not best or per > bestPer then best, bestD, bestPer = r, d, per end
      end
    end
  end
  return best, bestD
end

function F.Batch(itemID, qty, total)
  local r, d = F.RecipeForMeat(itemID)
  if not r or not qty or qty <= 0 then return nil end
  local per, others = 1, 0          -- meat per craft; other AH reagents' cost per craft
  for _, p in ipairs(d.parts) do
    if p.id == itemID then per = p.n
    elseif not p.vendor then others = others + (p.unit or 0) * p.n end
  end
  local b = { recipe = r, d = d, itemID = itemID, qty = qty, total = total }
  b.crafts = math.floor(qty / per)
  b.left = qty - b.crafts * per
  b.made = b.crafts * d.made
  b.mats = b.crafts * (d.vendor + others)
  b.sell = d.sell and b.crafts * d.sell
  if b.sell and total then b.profit = b.sell - b.mats - total end
  b.each, b.measured = F.SecondsPerCraft(r)
  b.seconds = b.crafts * b.each
  if b.profit and b.seconds > 0 then
    b.perMinute = b.profit / (b.seconds / 60)
    b.perHour = b.perMinute * 60
    b.rating = F.Rating(b.perHour)
  end
  return b
end

-- The vendor mats for n crafts: { {id, qty, unit, est} }, total, estimated.
function F.MatsFor(r, n)
  local out, total, est = {}, 0, false
  for _, g in ipairs(r.reagents) do
    if P.IsVendorItem(g[1]) then
      local p, e = P.Vendor(g[1])
      out[#out + 1] = { id = g[1], qty = g[2] * n, unit = p, est = e }
      total = total + (p or 0) * g[2] * n
      if e then est = true end
    end
  end
  return out, total, est
end

---------------------------------------------------------------------------
-- An unlearned recipe item: what it would earn (the tooltip and the Recipes tab).

function F.RecipeItemValue(itemID)
  local r = R.ByRecipeItem(itemID)
  if not r then return nil end
  local v = { recipe = r, known = R.IsKnown(r), flipping = R.IsSelected(r) }
  v.d = F.Profit(r)
  v.missing = {}
  for _, p in ipairs(v.d.parts) do
    if not p.unit then v.missing[#v.missing + 1] = U.ItemName(p.id) end
  end
  v.recipePrice = P.AH(itemID)
  if v.recipePrice and v.d.profit and v.d.profit > 0 then
    v.payback = math.ceil(v.recipePrice / v.d.profit)
  end
  return v
end
