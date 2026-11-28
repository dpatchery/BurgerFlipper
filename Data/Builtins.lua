-- Hand-made data that goes with the generated Data/Cooking.lua.
--
-- Adding a new hustle: tick it in the Recipes tab (every Forever cooking recipe is there), or
-- for a recipe that isn't, select it in your cooking window and click "+ Burger Flipper" (or
-- type /bf add). Those are saved in BurgerFlipperDB.custom, in the same shape as these:
--   { name = "Jungle Stew", product = 12212, yield = 2, recipeID = 15861,
--     reagents = { { 12202, 1 }, { 159, 1 }, { 4536, 2 } } }
local _, ns = ...
local D = ns.DATA

-- Reagents bought from vendors. Every item in D.vendorPrices counts too, and more are learned
-- when you open a vendor that sells them (/bf vendor <item> marks one by hand).
D.vendorItems = {
  [159] = true,    -- Refreshing Spring Water
  [4536] = true,   -- Shiny Red Apple
  [2678] = true,   -- Mild Spices
  [2692] = true,   -- Hot Spices
  [3713] = true,   -- Soothing Spices
  [30817] = true,  -- Simple Flour
  [1179] = true,   -- Ice Cold Milk
}

-- Vendor prices ForeverGuide doesn't have: estimates (shown with ~) until seen at a vendor.
D.vendorPriceExtra = {
  [2678] = 10,     -- Mild Spices
  [30817] = 25,    -- Simple Flour
}

-- Made per craft you've confirmed in game: wins over the game's schematic and the data.
D.confirmedYield = {
  [15861] = 2,     -- Jungle Stew makes 2
}

-- Made per craft as far as we know: used when the game's schematic doesn't say.
D.knownYield = {
  [15855] = 1,     -- Roast Raptor
  [3376] = 1,      -- Curiously Tasty Omelet
}

-- Ticked in the Recipes tab on a character's first visit (if known).
D.mainFlips = { 15861, 15855, 3376 }   -- Jungle Stew, Roast Raptor, Curiously Tasty Omelet

D.DEFAULT_EACH = 3.3   -- seconds per craft until a run is timed (most cooking measured 3.1-3.4s)
D.AUCTIONATOR_MAX_AGE = 7   -- days
D.STALE = 600          -- seconds: AH prices older than this are looked up when the AH opens
