-- Stormwind: you run the kitchen at the Pig and Whistle in Old Town, cooking for the City Watch
-- coming off shift. Meat from the Trade District, spices from the grocer, the hearth cooks, and
-- the counter (any vendor) takes the dishes; the takings go in the accounts.
--
-- Picked by itself while you're in Stormwind (Settings > Kitchen: Where you are).
-- Anything left out falls back to the base theme in Themes/Themes.lua.
local _, ns = ...

ns.Themes.Register("stormwind", {
  name = "Stormwind",
  city = "Stormwind City",
  mapIDs = { 1453, 84 },     -- the classic and the modern map numbers
  races = { "Human" },       -- home city of (UnitRace's second value)
  faction = "Alliance",

  fonts = {
    title = { "Fonts\\MORPHEUS.TTF", 20, "" },
  },

  colors = {
    -- white stone, Stormwind blue and gold, a tavern's oak and brass
    bg = { 0.06, 0.07, 0.1, 0.97 }, grain = { 0.8, 0.88, 1, 0.05 },
    border = { 0.7, 0.58, 0.3, 1 }, inner = { 0, 0, 0, 0.35 },
    header = { 1, 1, 1, 1 }, headerShade = { 0.02, 0.03, 0.08, 0.3 }, headerEdge = { 1, 1, 1, 1 },
    title = { 1, 0.88, 0.5 }, subtitle = { 0.78, 0.84, 0.95 },
    text = { 0.92, 0.92, 0.9 }, muted = { 0.6, 0.62, 0.66 }, faint = { 0.4, 0.42, 0.46 },
    heading = { 0.98, 0.8, 0.36 }, accent = { 0.42, 0.6, 0.95 }, accent2 = { 0.98, 0.8, 0.36 },
    good = { 0.38, 0.92, 0.38 }, bad = { 1, 0.38, 0.32 }, warn = { 1, 0.66, 0.25 }, unknown = { 0.6, 0.6, 0.62 },
    panel = { 0, 0, 0, 0.25 }, panelBorder = { 0.75, 0.82, 1, 0.1 },
    rowAlt = { 0.75, 0.82, 1, 0.04 }, rowHover = { 1, 0.85, 0.45, 0.1 }, divider = { 0.75, 0.82, 1, 0.14 },
    -- order slips: cream paper, black ink, a brass tack, a blue wax seal
    paper = { 0.95, 0.92, 0.84, 1 }, ink = { 0.1, 0.1, 0.14 }, inkMuted = { 0.36, 0.36, 0.42 },
    inkGood = { 0.08, 0.42, 0.12 }, inkBad = { 0.65, 0.12, 0.08 }, inkWarn = { 0.6, 0.34, 0.02 },
    pin = { 0.9, 0.72, 0.3 }, stamp = { 0.16, 0.3, 0.68, 0.9 },
    tab = { 0.09, 0.11, 0.17, 1 }, tabActive = { 0.16, 0.26, 0.52, 1 }, tabText = { 0.64, 0.68, 0.76 }, tabTextActive = { 1, 0.9, 0.62 },
    station = { 0.08, 0.1, 0.15, 1 }, stationLit = { 0.98, 0.8, 0.36, 1 }, stationDone = { 0.42, 0.6, 0.95, 1 },
    bar = { 0.98, 0.76, 0.3 }, barDone = { 0.42, 0.62, 0.98 }, barStopped = { 0.78, 0.5, 0.28 }, barBg = { 0, 0, 0, 0.55 },
    rating = { 1, 0.82, 0.34 }, ratingEmpty = { 0.24, 0.26, 0.32 },
    toast = { 0.06, 0.075, 0.12, 0.97 }, toastBorder = { 0.98, 0.8, 0.36, 1 },
    sparkle = { 1, 0.88, 0.5 },
    primary = { 0.15, 0.26, 0.55 }, primaryBorder = { 0.98, 0.8, 0.36 },
    secondary = { 0.12, 0.14, 0.2 }, secondaryBorder = { 0.48, 0.52, 0.62 },
    danger = { 0.45, 0.12, 0.1 }, dangerBorder = { 0.9, 0.35, 0.28 },
    buttonText = { 1, 0.97, 0.9 }, buttonDisabled = { 0.48, 0.5, 0.54 },
  },

  textures = {
    header = "heraldry", headerEdge = "pennant", rating = "crown",
    market = 769,       -- Chunk of Boar Meat
    pantry = 2678,      -- Mild Spices
    stove = 733,        -- Westfall Stew
    counter = "Interface\\MoneyFrame\\UI-GoldIcon",
  },
  headerTile = 42,      -- the tabard band is drawn once from top to bottom

  stations = {
    market = { name = "Trade District", hint = "meat at the AH",
      desc = "Stock up on the main ingredient: buy meat at the Trade District's auction house." },
    pantry = { name = "Grocer", hint = "buy spices",
      desc = "Visit the grocer (any cooking supplies vendor) for spices, water and the like." },
    stove = { name = "Hearth", hint = "cook",
      desc = "Feed the Watch coming off shift: cook the meat and supplies into dishes." },
    counter = { name = "Counter", hint = "sell",
      desc = "Sell the dishes across the counter (any vendor) and count the takings." },
  },

  cooking = {
    stew = "Simmering %s in the copper pot", roast = "Roasting %s over the hearth", egg = "Frying %s in a skillet",
    fish = "Pan-frying %s", bake = "Baking %s in the bread oven", drink = "Mulling %s", default = "Cooking %s",
  },

  tabs = { market = "Market", kitchen = "Kitchen", recipes = "Recipes", shift = "Accounts", settings = "Settings" },

  text = {
    subtitle = "Stormwind - the Pig and Whistle's kitchen, Old Town",
    scoreLabel = "Takings today",
    scoreTitle = "The takings today",
    scoreEmpty = "nothing sold across the counter today.",
    scoreNote = "The takings count when a vendor buys your dishes: what they pay, less what the meat and spices cost you. Stock you buy waits in the cellar; it isn't lost.",
    ordersLabel = "Platters served",
    ordersCount = "%d platters served",
    ledgerHeading = "The accounts",
    recipesHeading = "The accounts, per dish",
    pantryHeading = "In the cellar",
    soldProfit = "%s in takings.",

    vendorClosed = "the shopkeep shut the shutters (vendor closed). Stopped.",
    boughtChat = "bought in %s for %s. Ready to cook %d %s.",
    soldChat = "sold %d %s across the counter for %s.",
    cookedChat = "%d %s out of the kitchen in %s (%s each).",

    bankStash = "Deposit %d things for the shift",
    bankNothing = "Nothing to deposit",
    bankTakeBack = "Withdraw %d things",
    bankStashed = "deposited %d things at the bank (%d stacks) to make room in your pack. Withdraw them here when your shift ends.",
    bankTookBack = "withdrew %d things from the bank. Shift's over.",
    bankReminder = "%d of your things are at the bank",
    bankAtBank = "%d of your things are at the bank: Withdraw brings them out.",
    bankLogin = "%d of your things are still at the bank from your last shift.",
    bankAfterSale = "the bank still holds %d of your things: withdraw them when you're done.",

    nextMarket = "Next: meat from the Trade District (the AH).",
    nextPantry = "Next: the grocer, for the mats.",
    nextStove = "Next: stoke the hearth and cook.",
    nextCounter = "Next: sell the dishes to a vendor.",
    nextNone = "No orders on the slate: tick recipes in the Recipes tab.",
    nextAfterCooking = "When it's done: sell the dishes to a vendor.",

    marketEmpty = "No orders on the slate. Pick what you cook in the Recipes tab.",
    marketForCook = "Buying in for %s's kitchen. Click a row to search its meat.",
    marketForCookAway = "Buying in for %s's kitchen: meat from the Trade District, posted from a mailbox.",
    batchHint = "Open a meat's buy screen on the AH: the order sheet fills in here.",

    kitchenEmpty = "Your pack is empty: nothing to cook or sell.",
    kitchenForCook = "%s runs the kitchen: post the meat and mats from a mailbox.",
    kitchenAway = "Find a vendor to buy in and sell.",
    kitchenIdle = "Nothing to buy or sell with this shopkeep.",
    kitchenReady = { "The Watch changes at sundown, and they'll be hungry. Ready when you are.", "Orders on the slate. Ready when you are." },
    statusBuying = "Haggling for %s... %d/%d",
    statusSelling = "Carrying %s to the counter... %d/%d",
    statusDone = { "Done. Light, that smells good.", "Done. The Watch eats well tonight.", "Done. Back to the hearth." },
    stoveCold = "The hearth's cold. Cook %d or more of a recipe to light it.",
    stoveStopped = "The fire's burning low: craft it again to carry on",
    stoveDone = "Order up!",
    ticketDelivered = "%d sold for %s. Order served.",

    toastSold = "%d %s for the Watch!",
    toastCooked = "Order up!",
    toastBest = "Fit for the king's table: %s at %s a minute!",
    toastMeat = "%d %s bought in from the Trade District",
    stampSold = "SERVED",
    stampBought = "STOCKED",
  },
})
