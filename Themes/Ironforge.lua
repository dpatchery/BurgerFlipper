-- Ironforge: you cook at the edge of the Great Forge, feeding the miners and smiths of the
-- mountain. Meat from the Commons' auction house, spices from the stores, the forge's heat
-- cooks, and the tavern (any vendor) buys the trenchers; the earnings go on the tally stone.
--
-- Picked by itself while you're in Ironforge (Settings > Kitchen: Where you are).
-- Anything left out falls back to the base theme in Themes/Themes.lua.
local _, ns = ...

ns.Themes.Register("ironforge", {
  name = "Ironforge",
  city = "Ironforge",
  mapIDs = { 1455, 87 },     -- the classic and the modern map numbers
  races = { "Dwarf", "Gnome" }, -- home city of (UnitRace's second value)
  faction = "Alliance",

  fonts = {
    title = { "Fonts\\MORPHEUS.TTF", 20, "" },
  },

  colors = {
    -- carved granite, bronze, molten orange from the Great Forge
    bg = { 0.075, 0.072, 0.07, 0.97 }, grain = { 1, 0.9, 0.8, 0.05 },
    border = { 0.62, 0.45, 0.24, 1 }, inner = { 0, 0, 0, 0.4 },
    header = { 1, 1, 1, 1 }, headerShade = { 0, 0, 0, 0.3 }, headerEdge = { 1, 1, 1, 1 },
    title = { 1, 0.8, 0.45 }, subtitle = { 0.82, 0.74, 0.62 },
    text = { 0.92, 0.9, 0.86 }, muted = { 0.62, 0.6, 0.56 }, faint = { 0.42, 0.41, 0.39 },
    heading = { 0.95, 0.68, 0.3 }, accent = { 1, 0.5, 0.15 }, accent2 = { 0.78, 0.56, 0.28 },
    good = { 0.42, 0.92, 0.35 }, bad = { 1, 0.36, 0.3 }, warn = { 1, 0.66, 0.24 }, unknown = { 0.6, 0.6, 0.6 },
    panel = { 0, 0, 0, 0.28 }, panelBorder = { 1, 0.9, 0.75, 0.1 },
    rowAlt = { 1, 0.9, 0.75, 0.04 }, rowHover = { 1, 0.6, 0.25, 0.1 }, divider = { 1, 0.9, 0.75, 0.14 },
    -- orders chalked on slate-grey card, a bronze rivet, a forge-red seal
    paper = { 0.84, 0.82, 0.76, 1 }, ink = { 0.12, 0.11, 0.1 }, inkMuted = { 0.38, 0.36, 0.33 },
    inkGood = { 0.1, 0.4, 0.1 }, inkBad = { 0.62, 0.12, 0.08 }, inkWarn = { 0.6, 0.32, 0.02 },
    pin = { 0.78, 0.56, 0.28 }, stamp = { 0.74, 0.2, 0.08, 0.92 },
    tab = { 0.13, 0.125, 0.12, 1 }, tabActive = { 0.38, 0.26, 0.15, 1 }, tabText = { 0.68, 0.65, 0.6 }, tabTextActive = { 1, 0.86, 0.6 },
    station = { 0.12, 0.115, 0.11, 1 }, stationLit = { 1, 0.5, 0.15, 1 }, stationDone = { 0.78, 0.56, 0.28, 1 },
    bar = { 1, 0.5, 0.15 }, barDone = { 0.85, 0.65, 0.3 }, barStopped = { 0.7, 0.45, 0.28 }, barBg = { 0, 0, 0, 0.6 },
    rating = { 0.86, 0.62, 0.32 }, ratingEmpty = { 0.26, 0.25, 0.24 },
    toast = { 0.08, 0.077, 0.075, 0.97 }, toastBorder = { 1, 0.5, 0.15, 1 },
    sparkle = { 1, 0.7, 0.3 },
    primary = { 0.44, 0.24, 0.1 }, primaryBorder = { 1, 0.58, 0.22 },
    secondary = { 0.17, 0.165, 0.16 }, secondaryBorder = { 0.5, 0.47, 0.42 },
    danger = { 0.45, 0.12, 0.1 }, dangerBorder = { 0.9, 0.35, 0.28 },
    buttonText = { 1, 0.95, 0.88 }, buttonDisabled = { 0.5, 0.49, 0.47 },
  },

  textures = {
    header = "runestone", headerEdge = "chain", rating = "anvil",
    market = 3173,      -- Bear Meat
    pantry = 2894,      -- Rhapsody Malt
    stove = 6890,       -- Smoked Bear Meat
    counter = "Interface\\MoneyFrame\\UI-GoldIcon",
  },
  headerTile = 42,      -- the carved stone band is drawn once from top to bottom

  stations = {
    market = { name = "The Commons", hint = "meat at the AH",
      desc = "Stock up on the main ingredient: buy meat at the auction house in the Commons." },
    pantry = { name = "Stores", hint = "buy spices",
      desc = "Visit the stores (any cooking supplies vendor) for spices, malt, water and the like." },
    stove = { name = "Forge", hint = "cook",
      desc = "Feed the miners and smiths: cook the meat and supplies in the forge's heat." },
    counter = { name = "Tavern", hint = "sell",
      desc = "Sell the trenchers to the tavern (any vendor) and chalk up the earnings." },
  },

  cooking = {
    stew = "Bubbling %s in the iron cauldron", roast = "Roasting %s by the forge", egg = "Frying %s on the anvil",
    fish = "Smoking %s over the coals", bake = "Baking %s in the stone oven", drink = "Brewing %s", default = "Cooking %s",
  },

  tabs = { market = "Market", kitchen = "Kitchen", recipes = "Recipes", shift = "Tally Stone", settings = "Settings" },

  text = {
    subtitle = "Ironforge - trenchers for the miners by the Great Forge",
    scoreLabel = "Earnings today",
    scoreTitle = "Your earnings today",
    scoreEmpty = "no trenchers sold today.",
    scoreNote = "Earnings are chalked up when a vendor buys your food: what they pay, less what the meat and supplies cost you. Stock you buy waits in the vault; it isn't lost.",
    ordersLabel = "Trenchers served",
    ordersCount = "%d trenchers served",
    ledgerHeading = "Tally stone",
    recipesHeading = "The tally, per recipe",
    pantryHeading = "In the vault",
    soldProfit = "%s in earnings.",

    vendorClosed = "the shopkeeper barred the door (vendor closed). Stopped.",
    boughtChat = "laid in %s for %s. Ready to cook %d %s.",
    soldChat = "sold %d %s for %s.",
    cookedChat = "%d %s out of the forge's heat in %s (%s each).",

    bankStash = "Store %d things in the vault",
    bankNothing = "Nothing to store",
    bankTakeBack = "Take back %d things",
    bankStashed = "stored %d things in the vault (%d stacks) to make room at the forge. Take them back here when you're done.",
    bankTookBack = "took back %d things from the vault. Shift's done.",
    bankReminder = "%d of your things are in the vault",
    bankAtBank = "%d of your things are in the vault: Take back brings them out.",
    bankLogin = "%d of your things are still in the vault from your last shift.",
    bankAfterSale = "the vault still holds %d of your things: take them back when you're done.",

    nextMarket = "Next: meat from the Commons (the AH).",
    nextPantry = "Next: the stores, for the mats.",
    nextStove = "Next: to the forge, and cook.",
    nextCounter = "Next: sell the trenchers to a vendor.",
    nextNone = "No orders chalked up: tick recipes in the Recipes tab.",
    nextAfterCooking = "When it's done: sell the trenchers to a vendor.",

    marketEmpty = "No orders chalked up. Pick what you cook in the Recipes tab.",
    marketForCook = "Laying in for %s's kitchen. Click a row to search its meat.",
    marketForCookAway = "Laying in for %s's kitchen: meat from the Commons, sent from a mailbox.",
    batchHint = "Open a meat's buy screen on the AH: the order sheet fills in here.",

    kitchenEmpty = "Your pack is empty: nothing to cook or sell.",
    kitchenForCook = "%s works the forge: send the meat and mats from a mailbox.",
    kitchenAway = "Find a vendor to stock up and sell.",
    kitchenIdle = "Nothing to buy or sell with this shopkeeper.",
    kitchenReady = { "The miners come up hungry. Ready when you are.", "The forge is hot. Ready when you are." },
    statusBuying = "Haggling for %s... %d/%d",
    statusSelling = "Lugging %s to the tavern... %d/%d",
    statusDone = { "Done. Hearty fare for hearty folk.", "Done. Not a crumb left on the anvil.", "Done. Back to the forge." },
    stoveCold = "The forge is banked. Cook %d or more of a recipe to stoke it.",
    stoveStopped = "The coals are cooling: craft it again to carry on",
    stoveDone = "Food's up!",
    ticketDelivered = "%d sold for %s. Order chalked off.",

    toastSold = "%d %s for the miners!",
    toastCooked = "Food's up!",
    toastBest = "One for the hall of records: %s at %s a minute!",
    toastMeat = "%d %s laid in from the Commons",
    stampSold = "SOLD",
    stampBought = "LAID IN",
  },
})
