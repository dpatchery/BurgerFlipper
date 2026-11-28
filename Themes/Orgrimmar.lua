-- Orgrimmar: you work the fire pit in the Valley of Strength, filling the bellies of the
-- Warchief's grunts. Meat from the Valley's auction house, spices from the supply hut, the fire
-- pit cooks, and the trade hut (any vendor) pays out; the spoils go in the war chest.
--
-- Picked by itself while you're in Orgrimmar (Settings > Kitchen: Where you are).
-- Anything left out falls back to the base theme in Themes/Themes.lua.
local _, ns = ...

ns.Themes.Register("orgrimmar", {
  name = "Orgrimmar",
  city = "Orgrimmar",
  mapIDs = { 1454, 85 },     -- the classic and the modern map numbers
  races = { "Orc", "Troll" }, -- home city of (UnitRace's second value)
  faction = "Horde",

  fonts = {
    title = { "Fonts\\MORPHEUS.TTF", 20, "" },
    stamp = { "Fonts\\SKURRI.TTF", 24, "OUTLINE" },
  },

  colors = {
    -- red Durotar rock, rusted iron, black spikes and fire
    bg = { 0.09, 0.05, 0.04, 0.97 }, grain = { 1, 0.7, 0.5, 0.06 },
    border = { 0.5, 0.26, 0.16, 1 }, inner = { 0, 0, 0, 0.4 },
    header = { 1, 1, 1, 1 }, headerShade = { 0.05, 0.01, 0, 0.35 }, headerEdge = { 1, 1, 1, 1 },
    title = { 1, 0.84, 0.55 }, subtitle = { 0.95, 0.6, 0.38 },
    text = { 0.94, 0.88, 0.82 }, muted = { 0.66, 0.56, 0.5 }, faint = { 0.45, 0.37, 0.33 },
    heading = { 1, 0.6, 0.25 }, accent = { 0.92, 0.3, 0.16 }, accent2 = { 1, 0.62, 0.2 },
    good = { 0.45, 0.92, 0.3 }, bad = { 1, 0.36, 0.3 }, warn = { 1, 0.7, 0.25 }, unknown = { 0.6, 0.56, 0.54 },
    panel = { 0, 0, 0, 0.28 }, panelBorder = { 1, 0.6, 0.4, 0.1 },
    rowAlt = { 1, 0.6, 0.4, 0.04 }, rowHover = { 1, 0.5, 0.25, 0.11 }, divider = { 1, 0.6, 0.4, 0.15 },
    -- orders scrawled on rough parchment, a black iron spike, a red war mark
    paper = { 0.88, 0.76, 0.6, 1 }, ink = { 0.16, 0.08, 0.05 }, inkMuted = { 0.42, 0.28, 0.2 },
    inkGood = { 0.12, 0.38, 0.06 }, inkBad = { 0.66, 0.1, 0.06 }, inkWarn = { 0.6, 0.3, 0.02 },
    pin = { 0.28, 0.26, 0.26 }, stamp = { 0.72, 0.1, 0.06, 0.92 },
    tab = { 0.16, 0.08, 0.06, 1 }, tabActive = { 0.48, 0.16, 0.08, 1 }, tabText = { 0.72, 0.58, 0.5 }, tabTextActive = { 1, 0.86, 0.66 },
    station = { 0.14, 0.07, 0.05, 1 }, stationLit = { 1, 0.5, 0.15, 1 }, stationDone = { 0.45, 0.92, 0.3, 1 },
    bar = { 1, 0.46, 0.14 }, barDone = { 0.45, 0.85, 0.3 }, barStopped = { 0.76, 0.42, 0.24 }, barBg = { 0, 0, 0, 0.6 },
    rating = { 0.86, 0.84, 0.82 }, ratingEmpty = { 0.3, 0.2, 0.17 },
    toast = { 0.1, 0.05, 0.04, 0.97 }, toastBorder = { 0.92, 0.3, 0.16, 1 },
    sparkle = { 1, 0.66, 0.3 },
    primary = { 0.55, 0.15, 0.08 }, primaryBorder = { 1, 0.5, 0.22 },
    secondary = { 0.2, 0.12, 0.1 }, secondaryBorder = { 0.52, 0.36, 0.3 },
    danger = { 0.45, 0.1, 0.08 }, dangerBorder = { 0.92, 0.32, 0.26 },
    buttonText = { 1, 0.94, 0.86 }, buttonDisabled = { 0.5, 0.44, 0.42 },
  },

  textures = {
    header = "warplate", headerEdge = "spikes", rating = "axe",
    market = 12184,     -- Raptor Flesh
    pantry = 2692,      -- Hot Spices
    stove = 5473,       -- Scorpid Surprise
    counter = "Interface\\MoneyFrame\\UI-GoldIcon",
  },
  headerTile = 42,      -- the iron plates are drawn once from top to bottom

  stations = {
    market = { name = "Valley of Strength", hint = "meat at the AH",
      desc = "Stock up on the main ingredient: buy meat at the auction house in the Valley of Strength." },
    pantry = { name = "Supply Hut", hint = "buy spices",
      desc = "Visit a supply hut (any cooking supplies vendor) for spices, water and the like." },
    stove = { name = "Fire Pit", hint = "cook",
      desc = "Feed the Warchief's grunts: cook the meat and supplies over the fire pit." },
    counter = { name = "Trade Hut", hint = "sell",
      desc = "Sell the grub at a trade hut (any vendor) and add the spoils to the war chest." },
  },

  cooking = {
    stew = "Boiling %s in the war pot", roast = "Charring %s over the fire pit", egg = "Frying %s on a shield",
    fish = "Searing %s", bake = "Baking %s in the coals", drink = "Brewing %s", default = "Cooking %s",
  },

  tabs = { market = "Market", kitchen = "Kitchen", recipes = "Recipes", shift = "War Chest", settings = "Settings" },

  text = {
    subtitle = "Orgrimmar - grub for the Warchief's grunts",
    scoreLabel = "Spoils today",
    scoreTitle = "Your spoils today",
    scoreEmpty = "no grub sold today.",
    scoreNote = "Spoils count when a vendor takes your grub: what they pay, less what the meat and spices cost you. Stock you buy waits in the stores; it isn't lost.",
    ordersLabel = "Warbands fed",
    ordersCount = "%d warbands fed",
    ledgerHeading = "The war chest",
    recipesHeading = "The war chest, per recipe",
    pantryHeading = "In the stores",
    soldProfit = "%s in spoils.",

    vendorClosed = "the trader turned you away (vendor closed). Stopped.",
    boughtChat = "took %s for %s. Ready to cook %d %s.",
    soldChat = "sold %d %s for %s. Lok'tar!",
    cookedChat = "%d %s off the fire pit in %s (%s each).",

    bankStash = "Stow %d things for the shift",
    bankNothing = "Nothing to stow",
    bankTakeBack = "Take back %d things",
    bankStashed = "stowed %d things in the bank (%d stacks) to make room by the fire pit. Take them back here when you're done.",
    bankTookBack = "took back %d things from the bank. Back to the fight.",
    bankReminder = "%d of your things are in the bank",
    bankAtBank = "%d of your things are in the bank: Take back brings them out.",
    bankLogin = "%d of your things are still in the bank from your last shift.",
    bankAfterSale = "the bank still holds %d of your things: take them back when you're done.",

    nextMarket = "Next: meat from the Valley of Strength (the AH).",
    nextPantry = "Next: a supply hut, for the mats.",
    nextStove = "Next: stoke the fire pit and cook.",
    nextCounter = "Next: sell the grub to a vendor.",
    nextNone = "No grunts to feed yet: tick recipes in the Recipes tab.",
    nextAfterCooking = "When it's done: sell the grub to a vendor.",

    marketEmpty = "Nothing for the fire pit. Pick what you cook in the Recipes tab.",
    marketForCook = "Buying for %s's fire pit. Click a row to search its meat.",
    marketForCookAway = "Buying for %s's fire pit: meat from the Valley of Strength, sent from a mailbox.",
    batchHint = "Open a meat's buy screen on the AH: the order sheet fills in here.",

    kitchenEmpty = "Your pack is empty: nothing to cook or sell.",
    kitchenForCook = "%s works the fire pit: send the meat and mats from a mailbox.",
    kitchenAway = "Find a vendor to stock up and sell.",
    kitchenIdle = "Nothing to buy or sell with this trader.",
    kitchenReady = { "The grunts are hungry. Ready when you are.", "Zug zug. Ready when you are." },
    statusBuying = "Bargaining for %s... %d/%d",
    statusSelling = "Hauling %s to the trader... %d/%d",
    statusDone = { "Done. For the Horde!", "Done. Strength and honor.", "Done. Back to the fire pit." },
    stoveCold = "The fire pit's cold. Cook %d or more of a recipe to light it.",
    stoveStopped = "The fire's dying down: craft it again to carry on",
    stoveDone = "Grub's up!",
    ticketDelivered = "%d sold for %s. Warband fed.",

    toastSold = "%d %s for the grunts!",
    toastCooked = "Grub's up!",
    toastBest = "A feat worth a song: %s at %s a minute!",
    toastMeat = "%d %s hauled in from the Valley",
    stampSold = "LOK'TAR!",
    stampBought = "TAKEN",
  },
})
