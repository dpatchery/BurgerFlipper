-- Thunder Bluff: you keep the cookfire on the bluffs, turning meat from the traders into meals
-- for the braves back from the hunt. A supplies vendor sells you the spices, the cookfire cooks,
-- and any trader pays for the meals; the takings go on the tally hide.
--
-- Picked by itself while you're in Thunder Bluff (Settings > Kitchen: Where you are).
-- Anything left out falls back to the base theme in Themes/Themes.lua.
local _, ns = ...

ns.Themes.Register("thunderbluff", {
  name = "Thunder Bluff",
  city = "Thunder Bluff",
  mapIDs = { 1456, 88 },     -- the classic and the modern map numbers
  races = { "Tauren" },      -- home city of (UnitRace's second value)
  faction = "Horde",

  fonts = {
    title = { "Fonts\\MORPHEUS.TTF", 20, "" },
  },

  colors = {
    -- tanned hide, sandstone, totem red, turquoise beads and the open sky over Mulgore
    bg = { 0.1, 0.074, 0.05, 0.97 }, grain = { 1, 0.85, 0.6, 0.06 },
    border = { 0.62, 0.45, 0.26, 1 }, inner = { 0, 0, 0, 0.35 },
    header = { 0.92, 0.88, 0.82, 1 }, headerShade = { 0.08, 0.04, 0.02, 0.42 }, headerEdge = { 1, 1, 1, 1 },
    title = { 1, 0.91, 0.72 }, subtitle = { 0.6, 0.82, 0.9 },
    text = { 0.94, 0.9, 0.82 }, muted = { 0.66, 0.6, 0.5 }, faint = { 0.45, 0.4, 0.33 },
    heading = { 0.96, 0.72, 0.36 }, accent = { 0.32, 0.74, 0.76 }, accent2 = { 0.82, 0.3, 0.18 },
    good = { 0.45, 0.92, 0.35 }, bad = { 1, 0.38, 0.3 }, warn = { 1, 0.66, 0.25 }, unknown = { 0.6, 0.58, 0.54 },
    panel = { 0, 0, 0, 0.25 }, panelBorder = { 1, 0.85, 0.6, 0.1 },
    rowAlt = { 1, 0.85, 0.6, 0.04 }, rowHover = { 0.4, 0.8, 0.85, 0.1 }, divider = { 1, 0.85, 0.6, 0.14 },
    -- order slips on a scrap of hide: brown ink, a turquoise bead, a red ochre mark
    paper = { 0.86, 0.75, 0.57, 1 }, ink = { 0.2, 0.12, 0.06 }, inkMuted = { 0.44, 0.32, 0.2 },
    inkGood = { 0.12, 0.4, 0.08 }, inkBad = { 0.62, 0.14, 0.08 }, inkWarn = { 0.58, 0.32, 0.02 },
    pin = { 0.3, 0.72, 0.74 }, stamp = { 0.72, 0.22, 0.12, 0.9 },
    tab = { 0.17, 0.12, 0.08, 1 }, tabActive = { 0.46, 0.28, 0.15, 1 }, tabText = { 0.72, 0.64, 0.52 }, tabTextActive = { 1, 0.92, 0.75 },
    station = { 0.15, 0.11, 0.07, 1 }, stationLit = { 0.98, 0.62, 0.22, 1 }, stationDone = { 0.32, 0.74, 0.76, 1 },
    bar = { 0.96, 0.56, 0.18 }, barDone = { 0.32, 0.74, 0.76 }, barStopped = { 0.76, 0.46, 0.25 }, barBg = { 0, 0, 0, 0.55 },
    rating = { 0.98, 0.94, 0.86 }, ratingEmpty = { 0.3, 0.24, 0.18 },
    toast = { 0.1, 0.074, 0.05, 0.97 }, toastBorder = { 0.32, 0.74, 0.76, 1 },
    sparkle = { 1, 0.8, 0.42 },
    primary = { 0.52, 0.26, 0.12 }, primaryBorder = { 0.96, 0.62, 0.3 },
    secondary = { 0.2, 0.15, 0.1 }, secondaryBorder = { 0.56, 0.42, 0.28 },
    danger = { 0.45, 0.12, 0.1 }, dangerBorder = { 0.9, 0.35, 0.28 },
    buttonText = { 1, 0.95, 0.86 }, buttonDisabled = { 0.5, 0.46, 0.42 },
  },

  textures = {
    header = "totem", headerEdge = "fringe", rating = "feather",
    market = 5467,      -- Kodo Meat
    pantry = 2678,      -- Mild Spices
    stove = 12215,      -- Heavy Kodo Stew
    counter = "Interface\\MoneyFrame\\UI-GoldIcon",
  },
  headerTile = 42,      -- the painted band is drawn once from top to bottom

  stations = {
    market = { name = "Traders", hint = "meat at the AH",
      desc = "Stock up on the main ingredient: trade for meat at the auction house." },
    pantry = { name = "Supply Tent", hint = "buy spices",
      desc = "Visit a cooking supplies vendor for spices, water and the like." },
    stove = { name = "Cookfire", hint = "cook",
      desc = "Feed the braves back from the hunt: cook the meat and supplies into meals." },
    counter = { name = "Trade Lodge", hint = "trade",
      desc = "Trade the meals to any vendor and take your share." },
  },

  cooking = {
    stew = "Simmering %s over the cookfire", roast = "Roasting %s on the spit", egg = "Frying %s on a hot stone",
    fish = "Smoking %s", bake = "Baking %s in the coals", drink = "Steeping %s", default = "Cooking %s",
  },

  tabs = { market = "Market", kitchen = "Kitchen", recipes = "Recipes", shift = "Tally Hide", settings = "Settings" },

  text = {
    subtitle = "Thunder Bluff - meals for the braves of the bluffs",
    scoreLabel = "Your share today",
    scoreTitle = "Your share today",
    scoreEmpty = "no meals traded today.",
    scoreNote = "Your share comes when a trader takes your meals: what they pay, less what the meat and supplies cost you. Stock you buy waits in the food stores; it isn't lost.",
    ordersLabel = "Feasts laid out",
    ordersCount = "%d feasts laid out",
    ledgerHeading = "Tally hide",
    recipesHeading = "The tally, per recipe",
    pantryHeading = "In the food stores",
    soldProfit = "%s for your share.",

    vendorClosed = "the trader rolled up the blanket (vendor closed). Stopped.",
    boughtChat = "gathered %s for %s. Ready to cook %d %s.",
    soldChat = "traded %d %s for %s.",
    cookedChat = "%d %s off the cookfire in %s (%s each).",

    bankStash = "Store %d things for the shift",
    bankNothing = "Nothing to store",
    bankTakeBack = "Take back %d things",
    bankStashed = "stored %d things in the bank (%d stacks) to make room by the cookfire. Take them back here when the cooking's done.",
    bankTookBack = "took back %d things from the bank. The fire can rest.",
    bankReminder = "%d of your things are in the bank",
    bankAtBank = "%d of your things are in the bank: Take back brings them out.",
    bankLogin = "%d of your things are still in the bank from your last shift.",
    bankAfterSale = "the bank still holds %d of your things: take them back when you're done.",

    nextMarket = "Next: meat from the traders (the AH).",
    nextPantry = "Next: the supply tent, for the mats.",
    nextStove = "Next: stoke the cookfire and cook.",
    nextCounter = "Next: trade the meals to a vendor.",
    nextNone = "Nothing for the cookfire yet: tick recipes in the Recipes tab.",
    nextAfterCooking = "When it's done: trade the meals to a vendor.",

    marketEmpty = "Nothing for the cookfire. Pick what you cook in the Recipes tab.",
    marketForCook = "Gathering for %s's cookfire. Click a row to search its meat.",
    marketForCookAway = "Gathering for %s's cookfire: meat from the traders, sent from a mailbox.",
    batchHint = "Open a meat's buy screen on the AH: the trade sheet fills in here.",

    kitchenEmpty = "Your pack is empty: nothing to cook or trade.",
    kitchenForCook = "%s keeps the cookfire: send the meat and mats from a mailbox.",
    kitchenAway = "Find a vendor to stock up and trade.",
    kitchenIdle = "Nothing to trade with this vendor.",
    kitchenReady = { "The braves are back from the hunt. Ready when you are.", "The fire's lit. Ready when you are." },
    statusBuying = "Trading for %s... %d/%d",
    statusSelling = "Carrying %s to the trader... %d/%d",
    statusDone = { "Done. The Earth Mother provides.", "Done. No one on the bluffs goes hungry.", "Done. Back to the fire." },
    stoveCold = "The cookfire's out. Cook %d or more of a recipe to light it.",
    stoveStopped = "The embers are dying: craft it again to carry on",
    stoveDone = "Meals up!",
    ticketDelivered = "%d traded for %s. Feast laid out.",

    toastSold = "%d %s for the braves!",
    toastCooked = "Meals up!",
    toastBest = "A tale for the elders: %s at %s a minute!",
    toastMeat = "%d %s brought in from the hunt",
    stampSold = "TRADED",
    stampBought = "GATHERED",
  },
})
