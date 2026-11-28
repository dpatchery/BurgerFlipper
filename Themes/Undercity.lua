-- Undercity: you're a Forsaken cook on shift in the Undercity mess, turning meat from the
-- Trade Quarter into rations for the Deathguard. The Provisioner sells you the mats, the
-- cauldron cooks, and the Quartermaster (any vendor) pays your wages.
--
-- Copy this file to make another city (Exodar, Silvermoon...): change the id and
-- name, the city and mapIDs, the words, the colours and the textures, and add it to the TOC.
-- Anything left out falls back to the base theme in Themes/Themes.lua.
local _, ns = ...

ns.Themes.Register("undercity", {
  name = "Undercity",
  city = "Undercity",
  mapIDs = { 1458, 90 },     -- the classic and the modern map numbers
  races = { "Scourge" },     -- home city of (UnitRace's second value)
  faction = "Horde",

  fonts = {
    title = { "Fonts\\MORPHEUS.TTF", 20, "" },
  },

  colors = {
    -- sewer stone, plague green, bone and Forsaken purple
    bg = { 0.065, 0.075, 0.062, 0.97 }, grain = { 0.7, 0.9, 0.6, 0.05 },
    border = { 0.36, 0.42, 0.3, 1 }, inner = { 0, 0, 0, 0.4 },
    header = { 0.22, 0.25, 0.2, 1 }, headerShade = { 0, 0, 0, 0.45 }, headerEdge = { 0.45, 0.78, 0.18, 0.95 },
    title = { 0.88, 0.86, 0.72 }, subtitle = { 0.6, 0.74, 0.45 },
    text = { 0.9, 0.89, 0.82 }, muted = { 0.6, 0.62, 0.55 }, faint = { 0.42, 0.44, 0.4 },
    heading = { 0.7, 0.86, 0.42 }, accent = { 0.62, 0.42, 0.8 }, accent2 = { 0.45, 0.78, 0.18 },
    good = { 0.47, 0.95, 0.3 }, bad = { 0.96, 0.36, 0.3 }, warn = { 1, 0.66, 0.26 }, unknown = { 0.58, 0.6, 0.56 },
    panel = { 0, 0, 0, 0.28 }, panelBorder = { 0.6, 0.8, 0.5, 0.1 },
    rowAlt = { 0.6, 0.8, 0.5, 0.04 }, rowHover = { 0.55, 0.85, 0.35, 0.11 }, divider = { 0.6, 0.8, 0.5, 0.16 },
    -- requisition slips: aged parchment, dark ink, an iron nail, a purple seal
    paper = { 0.8, 0.77, 0.62, 1 }, ink = { 0.16, 0.13, 0.09 }, inkMuted = { 0.38, 0.34, 0.27 },
    inkGood = { 0.1, 0.4, 0.06 }, inkBad = { 0.6, 0.12, 0.08 }, inkWarn = { 0.56, 0.3, 0.02 },
    pin = { 0.5, 0.5, 0.54 }, stamp = { 0.46, 0.22, 0.6, 0.92 },
    tab = { 0.11, 0.13, 0.1, 1 }, tabActive = { 0.24, 0.31, 0.18, 1 }, tabText = { 0.62, 0.66, 0.56 }, tabTextActive = { 0.92, 0.95, 0.82 },
    station = { 0.1, 0.12, 0.09, 1 }, stationLit = { 0.45, 0.78, 0.18, 1 }, stationDone = { 0.62, 0.42, 0.8, 1 },
    bar = { 0.42, 0.8, 0.2 }, barDone = { 0.62, 0.42, 0.8 }, barStopped = { 0.85, 0.55, 0.2 }, barBg = { 0, 0, 0, 0.6 },
    rating = { 0.94, 0.92, 0.8 }, ratingEmpty = { 0.24, 0.26, 0.23 },
    toast = { 0.07, 0.085, 0.065, 0.97 }, toastBorder = { 0.45, 0.78, 0.18, 1 },
    sparkle = { 0.55, 0.95, 0.3 },
    primary = { 0.2, 0.34, 0.11 }, primaryBorder = { 0.47, 0.8, 0.2 },
    secondary = { 0.15, 0.17, 0.14 }, secondaryBorder = { 0.42, 0.47, 0.38 },
    danger = { 0.38, 0.12, 0.1 }, dangerBorder = { 0.82, 0.32, 0.26 },
    buttonText = { 0.95, 0.98, 0.9 }, buttonDisabled = { 0.46, 0.48, 0.44 },
  },

  textures = {
    header = "bricks", headerEdge = "drip", rating = "skull",
    market = 12202,     -- Tiger Meat
    pantry = 2692,      -- Hot Spices
    stove = 12212,      -- Jungle Stew
    counter = "Interface\\MoneyFrame\\UI-GoldIcon",
  },
  headerTile = 32,

  stations = {
    market = { name = "Trade Quarter", hint = "meat at the AH",
      desc = "Stock up on the main ingredient: buy meat at the Trade Quarter's auction house." },
    pantry = { name = "Provisioner", hint = "buy spices",
      desc = "Visit the Provisioner (any cooking supplies vendor) for spices, water and the like." },
    stove = { name = "Cauldron", hint = "cook",
      desc = "Prepare the Deathguard's rations: cook the meat and supplies into food." },
    counter = { name = "Quartermaster", hint = "deliver",
      desc = "Hand in the rations to the Quartermaster (any vendor) and collect your wages." },
  },

  cooking = {
    stew = "Stirring %s in the cauldron", roast = "Roasting %s on the spit", egg = "Frying %s on the griddle",
    fish = "Poaching %s", bake = "Baking %s in the ovens", drink = "Brewing %s", default = "Cooking %s",
  },

  tabs = { market = "Market", kitchen = "Kitchen", recipes = "Recipes", shift = "Pay Book", settings = "Settings" },

  text = {
    subtitle = "Undercity Mess - rations for the Deathguard",
    scoreLabel = "Wages today",
    scoreTitle = "Your wages today",
    scoreEmpty = "no rations delivered today.",
    scoreNote = "Wages are paid when the Quartermaster takes your rations: what he pays, less what their meat and supplies cost you. Stock you buy waits in the larder; it isn't lost.",
    ordersLabel = "Requisitions filled",
    ordersCount = "%d requisitions filled",
    ledgerHeading = "Pay book",
    recipesHeading = "Service record, per recipe",
    pantryHeading = "In the larder",
    soldProfit = "%s in wages.",

    vendorClosed = "the Quartermaster closed the ledger (vendor closed). Stopped.",
    boughtChat = "stocked %s for %s. Ready to cook %d %s.",
    soldChat = "delivered %d %s to the Deathguard for %s.",
    cookedChat = "%d %s off the fire in %s (%s each).",

    bankStash = "Stow %d things for the shift",
    bankNothing = "Nothing to stow",
    bankTakeBack = "Fetch %d things from the vault",
    bankStashed = "stowed %d things in the vault (%d stacks) to make room at the cauldron. Fetch them here after your shift.",
    bankTookBack = "fetched %d things from the vault. Shift's over.",
    bankReminder = "%d of your things are in the vault",
    bankAtBank = "%d of your things are in the vault: Fetch brings them out.",
    bankLogin = "%d of your things are still in the bank vault from your last shift.",
    bankAfterSale = "the vault still holds %d of your things: fetch them when you're done.",

    nextMarket = "Next: meat from the Trade Quarter (the AH).",
    nextPantry = "Next: the Provisioner, for the mats.",
    nextStove = "Next: light the cauldron and cook.",
    nextCounter = "Next: deliver the rations to a vendor.",
    nextNone = "No orders yet: tick recipes in the Recipes tab.",
    nextAfterCooking = "When it's done: deliver to a vendor.",

    marketEmpty = "No rations on the board. Pick what you cook in the Recipes tab.",
    marketForCook = "Buying for %s's cauldron. Click a row to search its meat.",
    marketForCookAway = "Buying for %s's cauldron: meat from the Trade Quarter, posted from a mailbox.",
    batchHint = "Open a meat's buy screen on the AH: the order sheet fills in here.",

    kitchenEmpty = "Your pack is empty: nothing to cook or deliver.",
    kitchenForCook = "%s tends the cauldron: post the meat and mats from a mailbox.",
    kitchenAway = "Find a vendor to stock up and deliver.",
    kitchenIdle = "Nothing on the requisition list for this vendor.",
    kitchenReady = { "The Deathguard is hungry. Ready when you are.", "Requisitions are in. Ready when you are." },
    statusBuying = "Haggling for %s... %d/%d",
    statusSelling = "Hauling %s to the Quartermaster... %d/%d",
    statusDone = { "Done. The Dark Lady's armies eat tonight.", "Done. Not a crumb wasted.", "Done. Back to the cauldron." },
    stoveCold = "The cauldron's cold. Cook %d or more of a recipe to light it.",
    stoveStopped = "The fire's low: craft it again to carry on",
    stoveDone = "Rations up!",
    ticketDelivered = "%d delivered for %s. Requisition filled.",

    toastSold = "%d %s for the Deathguard!",
    toastCooked = "Rations up!",
    toastBest = "A record for the Deathguard: %s at %s a minute!",
    toastMeat = "%d %s hauled in from the Trade Quarter",
    stampSold = "DELIVERED",
    stampBought = "STOCKED",
  },
})
