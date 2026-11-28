-- Darnassus: you keep a cook's bower under Teldrassil's boughs, filling baskets for the
-- Sentinels on watch. Meat from the auction house, spices from the herb bower, the ember grove
-- cooks, and any trader takes the baskets; the silver earned is kept on the leaf tally.
--
-- Picked by itself while you're in Darnassus (Settings > Kitchen: Where you are).
-- Anything left out falls back to the base theme in Themes/Themes.lua.
local _, ns = ...

ns.Themes.Register("darnassus", {
  name = "Darnassus",
  city = "Darnassus",
  mapIDs = { 1457, 89 },     -- the classic and the modern map numbers
  races = { "NightElf" },    -- home city of (UnitRace's second value)
  faction = "Alliance",

  fonts = {
    title = { "Fonts\\MORPHEUS.TTF", 20, "" },
  },

  colors = {
    -- night violet, moonlight silver, moonwell teal and leaf green
    bg = { 0.06, 0.05, 0.1, 0.97 }, grain = { 0.85, 0.85, 1, 0.05 },
    border = { 0.5, 0.46, 0.68, 1 }, inner = { 0, 0, 0, 0.35 },
    header = { 1, 1, 1, 1 }, headerShade = { 0.03, 0.02, 0.08, 0.3 }, headerEdge = { 1, 1, 1, 1 },
    title = { 0.9, 0.92, 1 }, subtitle = { 0.6, 0.86, 0.85 },
    text = { 0.9, 0.9, 0.95 }, muted = { 0.6, 0.6, 0.7 }, faint = { 0.4, 0.4, 0.48 },
    heading = { 0.72, 0.8, 1 }, accent = { 0.45, 0.85, 0.82 }, accent2 = { 0.7, 0.55, 0.95 },
    good = { 0.45, 0.92, 0.5 }, bad = { 1, 0.4, 0.45 }, warn = { 1, 0.7, 0.35 }, unknown = { 0.6, 0.6, 0.66 },
    panel = { 0, 0, 0, 0.25 }, panelBorder = { 0.8, 0.8, 1, 0.1 },
    rowAlt = { 0.8, 0.8, 1, 0.04 }, rowHover = { 0.45, 0.85, 0.82, 0.1 }, divider = { 0.8, 0.8, 1, 0.14 },
    -- orders on pale birch bark, a silver pin, a violet leaf mark
    paper = { 0.9, 0.9, 0.86, 1 }, ink = { 0.14, 0.12, 0.22 }, inkMuted = { 0.38, 0.36, 0.46 },
    inkGood = { 0.08, 0.42, 0.22 }, inkBad = { 0.62, 0.12, 0.18 }, inkWarn = { 0.58, 0.34, 0.04 },
    pin = { 0.82, 0.84, 0.9 }, stamp = { 0.48, 0.3, 0.75, 0.9 },
    tab = { 0.1, 0.09, 0.16, 1 }, tabActive = { 0.26, 0.2, 0.44, 1 }, tabText = { 0.66, 0.66, 0.78 }, tabTextActive = { 0.9, 0.95, 1 },
    station = { 0.09, 0.08, 0.15, 1 }, stationLit = { 0.45, 0.85, 0.82, 1 }, stationDone = { 0.7, 0.55, 0.95, 1 },
    bar = { 0.45, 0.85, 0.82 }, barDone = { 0.7, 0.55, 0.95 }, barStopped = { 0.7, 0.5, 0.4 }, barBg = { 0, 0, 0, 0.55 },
    rating = { 0.9, 0.93, 1 }, ratingEmpty = { 0.24, 0.23, 0.32 },
    toast = { 0.07, 0.06, 0.12, 0.97 }, toastBorder = { 0.45, 0.85, 0.82, 1 },
    sparkle = { 0.75, 0.9, 1 },
    primary = { 0.28, 0.2, 0.5 }, primaryBorder = { 0.55, 0.85, 0.85 },
    secondary = { 0.13, 0.12, 0.2 }, secondaryBorder = { 0.46, 0.44, 0.6 },
    danger = { 0.42, 0.12, 0.18 }, dangerBorder = { 0.9, 0.36, 0.44 },
    buttonText = { 0.95, 0.96, 1 }, buttonDisabled = { 0.48, 0.48, 0.56 },
  },

  textures = {
    header = "leafband", headerEdge = "vines", rating = "moon",
    market = 5469,      -- Strider Meat
    pantry = 1645,      -- Moonberry Juice
    stove = 5477,       -- Strider Stew
    counter = "Interface\\MoneyFrame\\UI-GoldIcon",
  },
  headerTile = 42,      -- the leaf band is drawn once from top to bottom

  stations = {
    market = { name = "Market", hint = "meat at the AH",
      desc = "Stock up on the main ingredient: buy meat at the auction house." },
    pantry = { name = "Herb Bower", hint = "buy spices",
      desc = "Visit the herb bower (any cooking supplies vendor) for spices, juice and the like." },
    stove = { name = "Ember Grove", hint = "cook",
      desc = "Fill the Sentinels' baskets: cook the meat and supplies over the grove's embers." },
    counter = { name = "Trader's Glade", hint = "sell",
      desc = "Trade the baskets to any vendor and note the silver on the leaf tally." },
  },

  cooking = {
    stew = "Simmering %s over the embers", roast = "Roasting %s on a moonwood spit", egg = "Coddling %s",
    fish = "Grilling %s on a river stone", bake = "Baking %s in leaves", drink = "Steeping %s", default = "Cooking %s",
  },

  tabs = { market = "Market", kitchen = "Kitchen", recipes = "Recipes", shift = "Leaf Tally", settings = "Settings" },

  text = {
    subtitle = "Darnassus - baskets for the Sentinels on watch",
    scoreLabel = "Silver today",
    scoreTitle = "Your silver today",
    scoreEmpty = "no baskets traded today.",
    scoreNote = "Silver is counted when a trader takes your baskets: what they pay, less what the meat and supplies cost you. Stock you buy waits in the store-hollow; it isn't lost.",
    ordersLabel = "Baskets filled",
    ordersCount = "%d baskets filled",
    ledgerHeading = "Leaf tally",
    recipesHeading = "The tally, per recipe",
    pantryHeading = "In the store-hollow",
    soldProfit = "%s in silver.",

    vendorClosed = "the trader has gone into the trees (vendor closed). Stopped.",
    boughtChat = "gathered %s for %s. Ready to cook %d %s.",
    soldChat = "traded %d %s for %s.",
    cookedChat = "%d %s from the embers in %s (%s each).",

    bankStash = "Leave %d things in the vault",
    bankNothing = "Nothing to leave",
    bankTakeBack = "Take back %d things",
    bankStashed = "left %d things in the vault (%d stacks) to make room by the embers. Take them back here when you're done.",
    bankTookBack = "took back %d things from the vault. Elune guide you.",
    bankReminder = "%d of your things are in the vault",
    bankAtBank = "%d of your things are in the vault: Take back brings them out.",
    bankLogin = "%d of your things are still in the vault from your last shift.",
    bankAfterSale = "the vault still holds %d of your things: take them back when you're done.",

    nextMarket = "Next: meat from the market (the AH).",
    nextPantry = "Next: the herb bower, for the mats.",
    nextStove = "Next: wake the embers and cook.",
    nextCounter = "Next: trade the baskets to a vendor.",
    nextNone = "No baskets to fill yet: tick recipes in the Recipes tab.",
    nextAfterCooking = "When it's done: trade the baskets to a vendor.",

    marketEmpty = "No baskets to fill. Pick what you cook in the Recipes tab.",
    marketForCook = "Gathering for %s's bower. Click a row to search its meat.",
    marketForCookAway = "Gathering for %s's bower: meat from the market, sent from a mailbox.",
    batchHint = "Open a meat's buy screen on the AH: the order sheet fills in here.",

    kitchenEmpty = "Your pack is empty: nothing to cook or trade.",
    kitchenForCook = "%s tends the embers: send the meat and mats from a mailbox.",
    kitchenAway = "Find a vendor to stock up and trade.",
    kitchenIdle = "Nothing to trade with this vendor.",
    kitchenReady = { "The Sentinels change watch at moonrise. Ready when you are.", "Ishnu-alah. Ready when you are." },
    statusBuying = "Trading for %s... %d/%d",
    statusSelling = "Carrying %s to the trader... %d/%d",
    statusDone = { "Done. Elune's blessings on the meal.", "Done. The watch is fed.", "Done. Back to the embers." },
    stoveCold = "The embers are asleep. Cook %d or more of a recipe to wake them.",
    stoveStopped = "The embers are fading: craft it again to carry on",
    stoveDone = "Baskets full!",
    ticketDelivered = "%d traded for %s. Basket filled.",

    toastSold = "%d %s for the Sentinels!",
    toastCooked = "Baskets full!",
    toastBest = "Worthy of the moon's light: %s at %s a minute!",
    toastMeat = "%d %s gathered from the market",
    stampSold = "TRADED",
    stampBought = "GATHERED",
  },
})
