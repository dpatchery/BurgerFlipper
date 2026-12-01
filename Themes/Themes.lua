-- Themes: the whole window is dressed as a shift in a capital city's kitchen. A theme is a
-- table of colours, textures, fonts, sounds and words; it only lists what differs from the
-- base below (missing keys fall back to it).
--
-- Adding a city (e.g. Orgrimmar):
--   1. copy Themes/Undercity.lua to Themes/Orgrimmar.lua and change its id, words and colours,
--      its city (the zone's name) and mapIDs (the map numbers: classic 1454, modern 85)
--   2. add the file to BurgerFlipper.toc after the other themes
--   3. it's used while you're in that city (Settings > Kitchen: Where you are), or pick it there
--      (or /bf theme orgrimmar) to keep it everywhere
-- Textures are names of files in Media/ (drawn by tools/build-media.js) or full paths.
local _, ns = ...
local U = ns.U
local T = { list = {}, order = {} }
ns.Themes = T

local MEDIA = "Interface\\AddOns\\BurgerFlipper\\Media\\"

T.base = {
  id = "base",
  name = "Kitchen",
  city = "",
  faction = "neutral",

  -- Fonts: paths of game fonts, with sizes for each use.
  fonts = {
    title = { "Fonts\\MORPHEUS.TTF", 19, "" },
    heading = { "Fonts\\FRIZQT__.TTF", 12, "" },
    body = { "Fonts\\FRIZQT__.TTF", 11, "" },
    small = { "Fonts\\FRIZQT__.TTF", 10, "" },
    tiny = { "Fonts\\FRIZQT__.TTF", 9, "" },
    number = { "Fonts\\FRIZQT__.TTF", 13, "" },
    big = { "Fonts\\FRIZQT__.TTF", 16, "OUTLINE" },
    huge = { "Fonts\\FRIZQT__.TTF", 22, "OUTLINE" },
    clock = { "Fonts\\FRIZQT__.TTF", 54, "OUTLINE" },   -- the countdown board, read across the room
    stamp = { "Fonts\\SKURRI.TTF", 22, "OUTLINE" },
  },

  colors = {
    bg = { 0.09, 0.07, 0.05, 0.97 }, grain = { 1, 0.9, 0.7, 0.05 },
    border = { 0.55, 0.38, 0.22, 1 }, inner = { 0, 0, 0, 0.35 },
    header = { 0.35, 0.12, 0.1, 1 }, headerShade = { 0, 0, 0, 0.35 }, headerEdge = { 0.85, 0.2, 0.15, 0 },
    title = { 1, 0.86, 0.5 }, subtitle = { 0.85, 0.75, 0.6 },
    text = { 0.93, 0.9, 0.84 }, muted = { 0.62, 0.58, 0.52 }, faint = { 0.42, 0.4, 0.36 },
    heading = { 1, 0.82, 0.3 }, accent = { 1, 0.75, 0.2 }, accent2 = { 0.85, 0.25, 0.2 },
    good = { 0.3, 0.95, 0.35 }, bad = { 1, 0.36, 0.3 }, warn = { 1, 0.62, 0.22 }, unknown = { 0.6, 0.6, 0.6 },
    panel = { 0, 0, 0, 0.25 }, panelBorder = { 1, 1, 1, 0.08 },
    rowAlt = { 1, 1, 1, 0.035 }, rowHover = { 1, 0.85, 0.5, 0.1 }, divider = { 1, 1, 1, 0.12 },
    paper = { 0.97, 0.93, 0.82, 1 }, ink = { 0.16, 0.12, 0.08 }, inkMuted = { 0.42, 0.36, 0.28 },
    inkGood = { 0.08, 0.45, 0.1 }, inkBad = { 0.65, 0.12, 0.08 }, inkWarn = { 0.62, 0.32, 0.02 },
    pin = { 0.9, 0.25, 0.2 }, stamp = { 0.78, 0.12, 0.1, 0.9 },
    tab = { 0.16, 0.12, 0.09, 1 }, tabActive = { 0.42, 0.18, 0.12, 1 }, tabText = { 0.7, 0.64, 0.55 }, tabTextActive = { 1, 0.9, 0.7 },
    station = { 0.15, 0.11, 0.08, 1 }, stationLit = { 1, 0.75, 0.2, 1 }, stationDone = { 0.3, 0.95, 0.35, 1 },
    bar = { 1, 0.55, 0.15 }, barDone = { 0.3, 0.85, 0.35 }, barStopped = { 0.8, 0.5, 0.25 }, barBg = { 0, 0, 0, 0.55 },
    rating = { 1, 0.82, 0.2 }, ratingEmpty = { 0.3, 0.26, 0.2 },
    toast = { 0.1, 0.07, 0.05, 0.96 }, toastBorder = { 1, 0.75, 0.2, 1 },
    sparkle = { 1, 0.9, 0.4 },
    primary = { 0.55, 0.2, 0.12 }, primaryBorder = { 1, 0.6, 0.3 },
    secondary = { 0.2, 0.15, 0.11 }, secondaryBorder = { 0.55, 0.42, 0.3 },
    danger = { 0.45, 0.12, 0.1 }, dangerBorder = { 0.9, 0.35, 0.3 },
    buttonText = { 1, 0.95, 0.88 }, buttonDisabled = { 0.5, 0.48, 0.45 },
  },

  textures = {
    logo = "burger", header = "checker", headerEdge = nil, grain = "grain", rating = "star",
    ticketEdge = "zigzag", pin = "pin", stamp = "stamp", sparkle = "sparkle", glow = "glow",
    -- station icons: item IDs (their game icons) or texture paths
    market = 12202, pantry = 2692, stove = 12212, counter = "Interface\\MoneyFrame\\UI-GoldIcon",
  },
  headerTile = 16,   -- header texture tile size in pixels

  -- Sound kits by name (SOUNDKIT.<name>); the first one this client has plays.
  sounds = {
    click = { "U_CHAT_SCROLL_BUTTON", "IG_MAINMENU_OPTION" },
    tab = { "IG_CHARACTER_INFO_TAB" },
    check = { "IG_MAINMENU_OPTION_CHECKBOX_ON" },
    uncheck = { "IG_MAINMENU_OPTION_CHECKBOX_OFF" },
    coin = { "LOOT_WINDOW_COIN_SOUND", "IG_BACKPACK_COIN_OK" },
    bought = { "IG_BACKPACK_COIN_OK", "LOOT_WINDOW_COIN_SOUND" },
    cooked = { "IG_QUEST_LIST_COMPLETE", "READY_CHECK" },
    big = { "UI_EPICLOOT_TOAST", "ACHIEVEMENT_MENU_OPEN", "IG_QUEST_LIST_COMPLETE" },
    best = { "ACHIEVEMENT_MENU_OPEN", "UI_EPICLOOT_TOAST" },
  },

  -- name, hint (under the name), action ("Next: <action>", top right) and desc (the tooltip:
  -- what the station is for, whatever you're doing now)
  stations = {
    market = { name = "Market", hint = "buy meat", action = "Buy meat",
      desc = "Stock up on the main ingredient: buy the meat for your recipes at the auction house." },
    pantry = { name = "Pantry", hint = "buy spices", action = "Buy spices",
      desc = "Visit a cooking supplies vendor for the spices, water and other supplies your recipes need." },
    stove = { name = "Stove", hint = "cook", action = "Cook",
      desc = "Prepare the orders: cook the meat and supplies into food." },
    counter = { name = "Counter", hint = "sell", action = "Sell food",
      desc = "Turn in the food you cooked: sell it to any vendor and get paid." },
  },

  -- The stove's line while cooking, by the kind of dish (worked out from the recipe's name:
  -- see ns.CookText). %s is the food. byRecipe = { [recipe spell ID] = "..." } overrides.
  cooking = {
    stew = "Simmering %s", roast = "Roasting %s", egg = "Frying %s", fish = "Grilling %s",
    bake = "Baking %s", drink = "Brewing %s", default = "Cooking %s",
    byRecipe = {},
  },

  tabs = { market = "Market", kitchen = "Kitchen", recipes = "Recipes", shift = "Ledger", settings = "Settings" },

  -- Words. %s / %d placeholders are filled in order. A list picks one at random.
  text = {
    title = "Burger Flipper",
    subtitle = "Kitchen",
    -- the books (Ledger.lua): profit counts when food sells, against what that food cost
    scoreLabel = "Profit today",
    scoreTitle = "Profit today",
    scoreEmpty = "nothing sold yet today.",
    scoreNote = "Profit counts when Burger Flipper sells your food: what the vendor paid, less what that food's meat and mats cost. Buying stock isn't a loss: it waits in the pantry.",
    ordersLabel = "Orders completed",
    ordersCount = "%d orders done",
    ledgerHeading = "The books",
    recipesHeading = "Per recipe",
    pantryHeading = "In the pantry",
    soldProfit = "%s profit.",

    -- chat
    vendorClosed = "vendor closed, stopped.",
    boughtChat = "bought %s for %s. Ready to cook %d %s.",
    soldChat = "sold %d %s for %s.",
    cookedChat = "cooked %d %s in %s (%s each).",

    -- the bank: stash for the shift, take it back after
    bankStash = "Stash %d things for the shift",                -- the button
    bankNothing = "Nothing to stash",                           -- the button, when all you carry is kept
    bankTakeBack = "Take back %d things",                      -- the button
    bankStashed = "put %d things in the bank (%d stacks) to make room. Take them back here when you're done.",
    bankTookBack = "took %d things back from the bank.",
    bankReminder = "%d of your things are in the bank",        -- the window's footer
    bankAtBank = "%d of your things are in the bank: Take back brings them out.",
    bankLogin = "%d of your things are still in the bank from your last shift.",
    bankAfterSale = "don't forget: %d of your things are in the bank.",

    -- the station strip
    nextMarket = "Next: buy meat at the auction house.",
    nextPantry = "Next: a vendor for the mats.",
    nextStove = "Next: cook it.",
    nextCounter = "Next: sell the food to a vendor.",
    nextNone = "Tick some recipes in the Recipes tab to get started.",
    noCooking = "No cooking recipes on this character yet. Learn some from a cooking trainer, or set Your cook in Settings to shop for another character.",
    nextAfterCooking = "When it's done: sell the food to a vendor.",

    -- Market tab
    marketEmpty = "No recipes ticked. Pick what you flip in the Recipes tab.",
    marketHint = "Click a row to search its meat. Hover for the breakdown.",
    marketAway = "Prices update from any AH search, Auctionator's too.",
    marketForCook = "Shopping for %s's kitchen. Click a row to search its meat.",
    marketForCookAway = "Shopping for %s's kitchen: buy the meat at the AH, mail it from a mailbox.",
    checking = "Checking %s... (%d more)",
    searching = "Searching %s in %s.",
    batchHint = "Open a meat's buy screen on the AH: the batch estimate shows here.",
    batchTitle = "Buying %d %s: %d %s",

    -- Kitchen tab
    kitchenEmpty = "Nothing to cook or sell in your bags.",
    kitchenForCook = "%s does the cooking: mail the meat and mats from a mailbox.",
    kitchenAway = "Buying and selling happen at a vendor.",
    kitchenIdle = "Nothing to buy or sell here.",
    kitchenReady = "Ready when you are.",
    statusBuying = "Buying for %s... %d/%d",
    statusSelling = "Selling %s... %d/%d",
    statusDone = "Done.",
    notSoldHere = "This vendor doesn't sell %s",
    shortfall = "Only %d of %d: not enough %s",
    shortRoom = "Bag room for mats for %d of %d: cook some to make room",   -- crafts, wanted
    sharedShort = "%d more %s to cook %s too",                        -- count, mat, other recipes
    sharedShorter = "%d more %s for other recipes",                   -- count, mat (when the above won't fit)
    sharedTip = "You have enough %s to cook this. To cook %s too, you need %d more.",   -- mat, other recipes, count
    sharedBuy = "One Buy covers %s for all recipes",                  -- mat(s)
    stoveCold = "The stove is cold. Cook %d or more of a recipe to fire it up.",
    stoveStopped = "Stopped: craft it again to carry on",
    stoveDone = "Done!",
    stoveLast = "Last: %d %s in %s (%s each)",
    ticketDelivered = "Sold %d for %s.",            -- count, money
    ticketOrder = "order %s",                       -- the order's profit (crafts left + food cooked)

    -- celebrations (every theme must keep the same %s/%d order: Lua can't reorder them)
    toastSold = "%d %s sold!",                      -- count, food
    toastCooked = "Order up!",
    toastCookedSub = "%d %s in %s (%s each)",
    toastBest = "New best for %s: %s a minute!",
    toastMeat = "%d %s in the basket",
    stampSold = "ORDER UP!",
    stampBought = "STOCKED",
  },
}

---------------------------------------------------------------------------
-- Registry

-- Colours (arrays) and lists are replaced whole; other tables merge key by key.
local function IsArray(t) return type(t) == "table" and t[1] ~= nil end

local function Merge(base, over)
  local out = {}
  for k, v in pairs(base) do
    out[k] = (type(v) == "table" and not IsArray(v)) and Merge(v, {}) or v
  end
  for k, v in pairs(over or {}) do
    if type(v) == "table" and not IsArray(v) and type(out[k]) == "table" and not IsArray(out[k]) then
      out[k] = Merge(out[k], v)
    else
      out[k] = v
    end
  end
  return out
end

function T.Register(id, def)
  def.id = id
  if not T.list[id] then T.order[#T.order + 1] = id end
  T.list[id] = def
end

-- "base" is the plain kitchen (no city).
function T.Activate(id, why)
  local def = (id == "base") and { id = "base" } or T.list[id] or T.list[T.order[1]]
  ns.Theme = Merge(T.base, def)
  ns.Theme.id = def and def.id or "base"
  ns.Log("info", "kitchen theme: %s%s%s", ns.Theme.id, why and (" (" .. why .. ")") or "",
    (id and id ~= ns.Theme.id) and (" (asked for " .. tostring(id) .. ", not registered)") or "")
  ns.Send("THEME")
  return ns.Theme
end

local function Call(fn, ...)
  if not fn then return nil end
  local ok, v = pcall(fn, ...)
  if ok and (not issecretvalue or not issecretvalue(v)) then return v end
end

-- The city the player stands in, if a theme is registered for it: its id, the map number and
-- the zone's name. Map numbers first (they don't depend on the client's language), the map and
-- its parents; then the zone's name.
function T.Here()
  local mapID = C_Map and Call(C_Map.GetBestMapForUnit, "player")
  local zone = Call(GetRealZoneText)
  if type(zone) ~= "string" then zone = nil end
  local m, hops = mapID, 0
  while type(m) == "number" and m > 0 and hops < 4 do
    for _, id in ipairs(T.order) do
      for _, want in ipairs(T.list[id].mapIDs or {}) do
        if want == m then return id, mapID, zone end
      end
    end
    local info = C_Map and Call(C_Map.GetMapInfo, m)
    m, hops = type(info) == "table" and info.parentMapID or nil, hops + 1
  end
  if zone and zone ~= "" then
    for _, id in ipairs(T.order) do
      if T.list[id].city == zone then return id, mapID, zone end
    end
  end
  return nil, mapID, zone
end

-- The theme the Kitchen setting asks for, and why. "auto" (Where you are): the city you're in;
-- out in the world, the last city this character was in, else their race's home city, else the
-- first city of their faction, else the plain kitchen.
function T.Choose()
  local want = ns.S and ns.S.theme or "auto"
  if want ~= "auto" then return want, "picked in Settings" end
  local here, mapID, zone = T.Here()
  if here then
    if ns.char then ns.char.lastCity = here end
    return here, string.format("where you are: %s, map %s", tostring(zone), tostring(mapID))
  end
  local last = ns.char and ns.char.lastCity
  local where = string.format("not in a city: %s, map %s", tostring(zone), tostring(mapID))
  if last and T.list[last] then return last, where .. "; the last city you were in" end
  local race = UnitRace and Call(function() return (select(2, UnitRace("player"))) end)
  if type(race) == "string" then
    for _, id in ipairs(T.order) do
      for _, r in ipairs(T.list[id].races or {}) do
        if r == race then return id, where .. "; home city of the " .. race end
      end
    end
  end
  local faction = Call(UnitFactionGroup, "player")
  for _, id in ipairs(T.order) do
    if faction and T.list[id].faction == faction then return id, where .. "; a " .. faction .. " city" end
  end
  return "base", where
end

-- Puts on the theme the setting asks for. Only re-dresses the window when that changes (or force).
function T.Apply(force)
  local id, why = T.Choose()
  if not force and T.applied == id then return ns.Theme end
  T.applied = id
  return T.Activate(id, why)
end

-- The setting's name for the current theme: "Where you are (Thunder Bluff)" or "Undercity".
function T.Describe()
  local name = ns.Theme.id == "base" and "no city" or ns.Theme.name
  if (ns.S and ns.S.theme or "auto") == "auto" then return "where you are (" .. name .. ")" end
  return name
end

-- Names to pick from in Settings, in the order they were added.
function T.Choices()
  local out = {}
  for _, id in ipairs(T.order) do out[#out + 1] = { id = id, name = T.list[id].name or id } end
  return out
end

ns.Theme = Merge(T.base, {})

---------------------------------------------------------------------------
-- Lookups used everywhere

-- A colour { r, g, b, a } by name.
function ns.Color(key)
  return ns.Theme.colors[key] or T.base.colors[key] or { 1, 0, 1 }
end

-- A texture path by name (a Media/ file, a full path, or an item ID's icon).
function ns.Tex(key)
  local v = ns.Theme.textures[key]
  if type(v) == "number" then return U.ItemIcon(v) end
  if type(v) ~= "string" then return nil end
  if v:find("\\", 1, true) then return v end
  return MEDIA .. v .. ".tga"
end

-- Words by name, with %s / %d filled from the arguments.
function ns.Text(key, ...)
  local v = ns.Theme.text[key]
  if v == nil then v = T.base.text[key] end
  if type(v) == "table" then v = v[math.random(#v)] end
  if v == nil then return key end
  if select("#", ...) == 0 then return v end
  local ok, s = pcall(string.format, v, ...)
  return ok and s or v
end

function ns.Paint(text, key) return U.Paint(text, ns.Color(key)) end

-- "+1s 75c" in green, "-50c" in red. onPaper: the darker ink greens and reds, for tickets.
function ns.Signed(c, short, onPaper)
  if not c then return ns.Paint("?", onPaper and "inkMuted" or "unknown") end
  local r = U.Round(c)
  local m = short and U.MoneyShort or U.Money
  if r == 0 then return m(0) end
  local key = r > 0 and (onPaper and "inkGood" or "good") or (onPaper and "inkBad" or "bad")
  return ns.Paint((r > 0 and "+" or "-") .. m(math.abs(r)), key)
end

-- What kind of dish a recipe is, from its name (first match wins).
local KINDS = {
  { "drink", { "tea", "smoothie", "smrrthle", "nog", "juice", "brew" } },
  { "stew", { "stew", "soup", "chowder", "bisque", "gumbo", "chili", "goulash", "linguine", "jam" } },
  { "bake", { "baked", "cookie", "cake", "pie", "bread", "souffle", "dumpling", "feast", "banquet" } },
  { "egg", { "omelet", "egg" } },
  { "fish", { "fish", "salmon", "trout", "bass", "squid", "snapper", "cod", "mackerel", "catfish", "albacore",
              "yellowtail", "redgill", "sagefish", "halibut", "lobster", "crab", "clam", "armorfish", "fin " } },
  { "roast", { "roast", "rib", "steak", "chop", "kabob", "sausage", "brisket", "wing", "meat", "venison", "flank",
               "slice", "slider", "rouladen", "bites", "raptor", "paletusk", "tail", "pamplona", "hachee", "bruscitti" } },
}
function ns.DishKind(name)
  name = (name or ""):lower() .. " "
  for _, k in ipairs(KINDS) do
    for _, word in ipairs(k[2]) do
      if name:find(word, 1, true) then return k[1] end
    end
  end
  return "default"
end

-- The stove's line for a recipe being cooked: "Stirring Jungle Stew in the cauldron".
function ns.CookText(recipe, name)
  local c = ns.Theme.cooking or T.base.cooking
  name = name or (recipe and recipe.name) or "?"
  local fmt = (recipe and recipe.recipeID and c.byRecipe and c.byRecipe[recipe.recipeID])
    or c[ns.DishKind(name)] or c.default or T.base.cooking.default
  local ok, s = pcall(string.format, fmt, name)
  return ok and s or name
end

-- Plays a theme sound by use ("coin", "cooked", ...), if sounds are on.
function ns.Sound(key)
  if not (ns.S and ns.S.sounds) or not PlaySound or not SOUNDKIT then return end
  for _, name in ipairs(ns.Theme.sounds[key] or {}) do
    local id = SOUNDKIT[name]
    if id then pcall(PlaySound, id); return end
  end
end

ns.Listen("LOGIN", function() T.Apply(true) end)
-- walking into (or out of) a city, a loading screen, a hearthstone
local function Moved() if ns.S and ns.S.theme == "auto" then T.Apply() end end
ns.On("ZONE_CHANGED_NEW_AREA", Moved)
ns.On("PLAYER_ENTERING_WORLD", Moved)
