-- The recipe registry: every cooking recipe from the generated data plus the ones you added,
-- which of them this character knows, and which you flip (the Recipes tab's ticks).
--
-- A recipe: { key, recipeID, product, name, skill, dataYield, yieldGuess, reagents = {{id, n}},
--             recipeItem, trainer, custom }
-- key is the recipe spell ID, or "item:<product>" for an added recipe without one.
local _, ns = ...
local U = ns.U
local R = {}
ns.R = R

local list, byKey, byProduct, byItem
local knownCache = {}     -- [key] = true/false this session
local gameYield = {}      -- [recipeID] = number or false this session

local function Add(r)
  if byKey[r.key] then return end
  byKey[r.key] = r
  if not byProduct[r.product] then byProduct[r.product] = r end
  if r.recipeItem then byItem[r.recipeItem] = r end
  list[#list + 1] = r
end

function R.Build()
  list, byKey, byProduct, byItem = {}, {}, {}, {}
  for spell, e in pairs(ns.DATA.recipes) do
    if e.p then
      local reagents = {}
      for i = 1, #e.r, 2 do reagents[#reagents + 1] = { e.r[i], e.r[i + 1] } end
      Add({ key = spell, recipeID = spell, product = e.p, name = e.n, skill = e.l or 0,
            dataYield = e.y or 1, yieldGuess = e.guess or false, reagents = reagents,
            recipeItem = e.item, trainer = e.trainer })
    end
  end
  for key, c in pairs(ns.db and ns.db.custom or {}) do
    if type(c) == "table" and c.product and c.reagents then
      local reagents = {}
      for _, g in ipairs(c.reagents) do reagents[#reagents + 1] = { g[1], g[2] } end
      Add({ key = key, recipeID = c.recipeID, product = c.product, name = c.name or U.ItemName(c.product),
            skill = c.skill or 0, dataYield = c.yield or 1, yieldGuess = false, reagents = reagents,
            custom = true })
    end
  end
  table.sort(list, function(a, b) return a.name < b.name end)
  wipe(knownCache)
end

local function Ensure() if not list then R.Build() end end

function R.All() Ensure(); return list end
function R.Get(key) Ensure(); return byKey[key] end
function R.ByProduct(id) Ensure(); return byProduct[id] end
function R.ByRecipeItem(id) Ensure(); return byItem[id] end

function R.KeyFor(recipeID, product)
  Ensure()
  if recipeID and byKey[recipeID] then return recipeID end
  local r = product and byProduct[product]
  if r then return r.key end
  return recipeID or (product and ("item:" .. product))
end

-- The recipe a crafted spell belongs to, if it's one of ours.
function R.ForSpell(recipeID)
  Ensure()
  if byKey[recipeID] then return byKey[recipeID] end
  for _, r in ipairs(list) do
    if r.recipeID == recipeID then return r end
  end
  -- a recipe not in the data, matched by the food it was seen to make
  for product, id in pairs(ns.db and ns.db.recipeIDs or {}) do
    if id == recipeID and byProduct[product] then return byProduct[product] end
  end
end

---------------------------------------------------------------------------
-- Known recipes

local function Learned(id)
  if not id then return false end
  if IsPlayerSpell then
    local ok, k = pcall(IsPlayerSpell, id)
    if ok and k then return true end
  end
  if C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo then
    local ok, info = pcall(C_TradeSkillUI.GetRecipeInfo, id)
    if ok and type(info) == "table" and info.learned then return true end
  end
  return false
end

function R.IsKnown(r)
  if r.custom then return true end
  local k = knownCache[r.key]
  if k == nil then
    k = (ns.char and ns.char.known[r.recipeID]) and true or Learned(r.recipeID)
    knownCache[r.key] = k
  end
  return k
end

function R.Known()
  local out = {}
  for _, r in ipairs(R.All()) do if R.IsKnown(r) then out[#out + 1] = r end end
  return out
end

function R.ForgetKnown() wipe(knownCache) end

-- Is the cooking window open? (The game only crafts for an addon while it is.)
R.cookingOpen = false
function R.SetCookingOpen(open)
  open = open and true or false
  if R.cookingOpen == open then return end
  R.cookingOpen = open
  ns.Log("info", "cooking window %s", open and "open" or "closed")
  ns.Send("PROFESSION", open)
end

-- With the cooking window open: note what this character knows, which recipe makes which
-- food, and what the game says each makes per craft.
function R.ScanProfession()
  if not (C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs) then return end
  local ok, ids = pcall(C_TradeSkillUI.GetAllRecipeIDs)
  if not ok or type(ids) ~= "table" then return end
  Ensure()
  local known, cooking = {}, false
  for _, id in ipairs(ids) do
    local r = byKey[id]
    if r then
      cooking = true
      local okI, info = pcall(C_TradeSkillUI.GetRecipeInfo, id)
      if okI and type(info) == "table" and info.learned then known[id] = true end
      ns.db.recipeIDs[r.product] = id
      gameYield[id] = nil
      R.GameYield(r)
    end
  end
  R.SetCookingOpen(cooking)
  if cooking then
    -- the list updates after every craft: only act (and log) when what you know changed
    local n, changed = 0, false
    for id in pairs(known) do
      n = n + 1
      if not ns.char.known[id] then changed = true end
    end
    for id in pairs(ns.char.known) do if not known[id] then changed = true end end
    if not changed then
      ns.Log("debug", "cooking window: %d recipe IDs, %d learned, unchanged", #ids, n)
      return
    end
    ns.Log("info", "cooking window: %d recipe IDs, %d of them learned cooking recipes we know about", #ids, n)
    ns.char.known = known
    wipe(knownCache)
    R.SeedSelection()
    ns.Send("RECIPES")
  else
    ns.Log("debug", "profession window with %d recipe IDs: not cooking", #ids)
  end
end

---------------------------------------------------------------------------
-- Made per craft

-- The game's own number, when its schematic is for the right food (cached).
function R.GameYield(r)
  local id = r.recipeID
  if not id then return nil end
  local v = gameYield[id]
  if v == nil then
    v = false
    if C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic then
      local ok, s = pcall(C_TradeSkillUI.GetRecipeSchematic, id, false)
      if ok and type(s) == "table" and s.outputItemID == r.product and (s.quantityMin or 0) > 0 then
        v = s.quantityMin
        ns.db.yields[id] = v
      end
    end
    if not v and ns.db.yields[id] then v = ns.db.yields[id] end
    gameYield[id] = v
  end
  return v or nil
end

-- Made per craft and where it's from: "set" (you), "confirmed", "game", "known", "added",
-- "data" or "guess" (Forever probably makes more than Classic's 1: shown as "2?").
function R.Yield(r)
  local D = ns.DATA
  local o = ns.db.yieldOverride[r.key]
  if o then return o, "set" end
  if r.recipeID and D.confirmedYield[r.recipeID] then return D.confirmedYield[r.recipeID], "confirmed" end
  local g = R.GameYield(r)
  if g then return g, "game" end
  if r.recipeID and D.knownYield[r.recipeID] then return D.knownYield[r.recipeID], "known" end
  if r.custom then return r.dataYield or 1, "added" end
  return r.dataYield or 1, r.yieldGuess and "guess" or "data"
end

function R.SetYield(r, n)
  ns.db.yieldOverride[r.key] = n
  ns.Send("RECIPES")
end

---------------------------------------------------------------------------
-- Selection (per character)

function R.IsSelected(r) return ns.char and ns.char.selected[r.key] and true or false end

function R.SetSelected(r, on)
  ns.char.selected[r.key] = on and true or nil
  ns.Send("SELECTION")
end

-- Known, ticked recipes that make something.
function R.Selected()
  local out = {}
  for _, r in ipairs(R.All()) do
    if R.IsSelected(r) and R.IsKnown(r) then out[#out + 1] = r end
  end
  return out
end

-- The recipes you shop for at the AH (the Market tab, price checks, the order sheet, the meat
-- tooltips): the ones you flip, and on any character but the cook the cook's flips too, so an
-- alt with no cooking at all can check meat prices and stock the larder while the cook is out.
-- With no cook set and nothing known: this character's own ticks. Second value: the cook's
-- name when some of the list is there for them.
function R.Shopping()
  local own = R.Selected()
  local Stock = ns.Stock
  local cook = Stock and Stock.Cook()
  if cook and cook:lower() == (ns.charName or ""):lower() then return own end
  local out, seen, theirs = {}, {}, false
  local function Add(r, forCook)
    if r and not seen[r.key] then
      seen[r.key] = true
      out[#out + 1] = r
      if forCook then theirs = true end
    end
  end
  for _, r in ipairs(own) do Add(r) end
  local c = Stock and Stock.CookChar()
  if c and c ~= ns.char then
    for key in pairs(c.selected or {}) do Add(R.Get(key), true) end
  end
  if #out > #own then table.sort(out, function(a, b) return a.name < b.name end) end
  return out, theirs and cook or nil
end

-- Does this character cook any of what it ticked?
function R.CooksAny()
  for _, r in ipairs(R.All()) do
    if R.IsSelected(r) and R.IsKnown(r) then return true end
  end
  return false
end

-- A character's first recipes: once it knows some, tick the main flips it knows, or (a new cook
-- with none of them yet) everything it knows. Until then nothing is ticked.
function R.SeedSelection()
  local c = ns.char
  if not c or c.seeded then return end
  local known = {}
  for _, r in ipairs(R.All()) do if not r.custom and R.IsKnown(r) then known[#known + 1] = r end end
  if #known == 0 then return end
  c.seeded = true
  local any = false
  for _, key in ipairs(ns.DATA.mainFlips) do
    local r = R.Get(key)
    if r and R.IsKnown(r) then c.selected[key] = true; any = true end
  end
  if not any then for _, r in ipairs(known) do c.selected[r.key] = true end end
  ns.Log("info", "recipes ticked for a new cook: %d known, %s", #known, any and "the main flips" or "all of them")
end

-- Does this character know any cooking recipe (from the game, not one added by hand)?
function R.KnowsCooking()
  for _, r in ipairs(R.All()) do if not r.custom and R.IsKnown(r) then return true end end
  return false
end

---------------------------------------------------------------------------
-- Adding recipes that aren't in the data (from the cooking window)

function R.FromSchematic(recipeID)
  if not (C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic) then return end
  local ok, sch = pcall(C_TradeSkillUI.GetRecipeSchematic, recipeID, false)
  if not ok or type(sch) ~= "table" or not sch.outputItemID then return end
  local reagents = {}
  for _, slot in ipairs(sch.reagentSlotSchematics or {}) do
    local basic = slot.reagentType == nil or slot.reagentType == 1
    local first = slot.reagents and slot.reagents[1]
    if basic and first and first.itemID and (slot.quantityRequired or 0) > 0 then
      reagents[#reagents + 1] = { first.itemID, slot.quantityRequired }
    end
  end
  if #reagents == 0 then return end
  return { name = U.ItemName(sch.outputItemID, sch.name), product = sch.outputItemID,
           yield = sch.quantityMin or 1, reagents = reagents, recipeID = recipeID }
end

local function IDFromLink(link) return link and tonumber(link:match("item:(%d+)")) end

-- Old-style profession window (TradeSkillFrame), in case this client uses it.
local function FromClassicWindow()
  if not (TradeSkillFrame and TradeSkillFrame:IsShown() and GetTradeSkillSelectionIndex) then return end
  local i = GetTradeSkillSelectionIndex()
  local product = i and IDFromLink(GetTradeSkillItemLink(i))
  if not product then return end
  local reagents = {}
  for j = 1, GetTradeSkillNumReagents(i) do
    local id = IDFromLink(GetTradeSkillReagentItemLink(i, j))
    local need = select(3, GetTradeSkillReagentInfo(i, j))
    if id and need then reagents[#reagents + 1] = { id, need } end
  end
  return { name = U.ItemName(product, GetTradeSkillInfo(i)), product = product,
           yield = GetTradeSkillNumMade and GetTradeSkillNumMade(i) or 1, reagents = reagents }
end

-- The recipe spell selected in the Professions window.
function R.SelectedInWindow()
  local form = ProfessionsFrame and ProfessionsFrame:IsShown() and ProfessionsFrame.CraftingPage
    and ProfessionsFrame.CraftingPage.SchematicForm
  if form and form.GetRecipeInfo then
    local ok, info = pcall(form.GetRecipeInfo, form)
    if ok and type(info) == "table" and info.recipeID then return info.recipeID end
  end
end

R.lastCrafted = nil   -- set by Stove.lua's CraftRecipe hook

-- The recipe selected in the profession window, or (fallback) the last one crafted:
-- returns the registry recipe if we have it, else a new recipe description.
function R.FromWindow(fallback)
  local id = R.SelectedInWindow()
  if not id and fallback then id = R.lastCrafted end
  if id then
    local r = R.Get(id)
    if r then return r end
    local s = R.FromSchematic(id)
    if s then
      local known = R.ByProduct(s.product)
      if known then return known end
      return s, true
    end
  end
  local c = FromClassicWindow()
  if c then
    local known = R.ByProduct(c.product)
    if known then return known end
    return c, true
  end
end

-- Adds (if new) and ticks the recipe in the profession window. Returns the registry recipe.
function R.AddFromWindow(fallback)
  local r, new = R.FromWindow(fallback)
  if not r then return nil end
  if new then
    local key = r.recipeID or ("item:" .. r.product)
    ns.db.custom[key] = r
    R.Build()
    r = R.Get(key)
    ns.Log("info", "added recipe %s (key %s, makes %s, %d reagents)", r.name, tostring(key), tostring(r.dataYield), #r.reagents)
  end
  R.SetSelected(r, true)
  ns.Log("info", "ticked %s from the cooking window", r.name)
  return r, new
end

-- Unticks a recipe; an added one is deleted.
function R.Remove(r)
  ns.char.selected[r.key] = nil
  if r.custom then
    ns.db.custom[r.key] = nil
    R.Build()
  end
  ns.Send("SELECTION")
end

-- Finds a recipe by (part of) its name, a food link/ID, or a recipe spell ID.
function R.Find(text)
  text = (text or ""):lower()
  if text == "" then return nil end
  local id = U.ItemIDFromText(text)
  for _, r in ipairs(R.All()) do
    if id and (r.product == id or r.recipeID == id) then return r end
  end
  -- prefer ticked, then known recipes
  local best, rank
  for _, r in ipairs(R.All()) do
    if r.name:lower():find(text, 1, true) then
      local k = (R.IsSelected(r) and 3 or 0) + (R.IsKnown(r) and 1 or 0) + (r.name:lower() == text and 4 or 0)
      if not best or k > rank then best, rank = r, k end
    end
  end
  return best
end

---------------------------------------------------------------------------
-- Events

ns.Listen("LOGIN", function()
  R.Build()
  R.SeedSelection()
  -- how known recipes were found (IsPlayerSpell / GetRecipeInfo / the cooking window's list)
  local known, ticked, missing = 0, 0, {}
  for _, r in ipairs(list) do
    if R.IsKnown(r) then known = known + 1 end
    if R.IsSelected(r) then
      ticked = ticked + 1
      if not R.IsKnown(r) then missing[#missing + 1] = r.name .. " (" .. tostring(r.key) .. ")" end
    end
  end
  local how = {}
  for _, key in ipairs(ns.DATA.mainFlips) do
    local okS, spell = pcall(IsPlayerSpell or function() end, key)
    local okI, info = pcall(C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo or function() end, key)
    how[#how + 1] = string.format("%d: IsPlayerSpell=%s learned=%s", key, ns.Str(okS and spell),
      ns.Str(okI and type(info) == "table" and info.learned))
  end
  ns.Log("info", "recipes: %d in the registry, %d known, %d ticked. Main flips: %s", #list, known, ticked, table.concat(how, "; "))
  if #missing > 0 then ns.Log("warn", "ticked but not known (hidden from Market/Kitchen): %s", table.concat(missing, ", ")) end
end)

local function Rescan() ns.Soon("scanProfession", 0.5, R.ScanProfession) end
ns.On("TRADE_SKILL_SHOW", Rescan)
ns.On("TRADE_SKILL_LIST_UPDATE", Rescan)
ns.On("TRADE_SKILL_CLOSE", function() R.SetCookingOpen(false) end)
-- (LEARNED_SPELL_IN_TAB isn't in this client: the log showed it)
for _, ev in ipairs({ "NEW_RECIPE_LEARNED", "SKILL_LINES_CHANGED" }) do
  ns.On(ev, function()
    wipe(knownCache)
    ns.Soon("recipesChanged", 0.5, function() R.SeedSelection(); ns.Send("RECIPES") end)
  end)
end
