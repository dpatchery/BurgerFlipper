# Burger Flipper

Cooking for profit in WoW Forever: buy meat on the auction house, buy the spices and water from a
cooking supplies vendor, cook it in bulk, and sell the food to any vendor. Burger Flipper works out
which recipes pay, buys exactly the mats your meat needs, follows your cooking runs, and keeps the
books, all in one window dressed as a shift in a capital city's kitchen.

## Getting started

1. Install: put the `BurgerFlipper` folder in `Interface\AddOns` (the path should be
   `Interface\AddOns\BurgerFlipper\BurgerFlipper.toc`) and enable it at character select.
2. Learn some cooking recipes. Burger Flipper ticks the ones you know (or the classic money-makers:
   Jungle Stew, Roast Raptor, Curiously Tasty Omelet, if you know them). Change the list in the
   **Recipes** tab.
3. Open the auction house: the window opens beside it on the **Market** tab. **Check AH prices**
   looks up every meat; click a row to search for it.
4. At a cooking supplies vendor, the **Kitchen** tab's tickets **Buy** the mats your meat needs and
   **Cook** them. Sell the food at any vendor with **Sell**.
5. If you have the **Master Chef** legacy talent, put its % in Settings: the game doesn't tell
   addons, and it changes the profit.

`/bf` opens and closes the window. There's also a minimap button, a burger button on the auction
house, and an entry in the addon compartment.

## The window

- **Market**: every recipe you flip with live prices: the meat (the cheapest listing, and how many
  are listed at that price), the vendor mats, what a vendor pays, profit per craft, break-even, and
  a rating by gold per hour of cooking. Profitable recipes first. While a meat's buy screen is open
  (Blizzard's or Auctionator's), the order sheet at the bottom works out that batch.
- **Kitchen**: an order ticket per recipe with something to do. At a vendor: **Buy** the exact
  mats (a mat several recipes use is bought once), **Sell** that recipe's food and nothing else.
  **Cook** cooks as many as your bags allow (the first click opens your cooking window, the next
  cooks). **Do all** does every ticket; **Cook all** cooks them one after another, a click each
  (the game only starts a craft from a click; `/bf cook` works in a macro). Below, the stove
  follows the run: a progress bar, time left, seconds per craft.
- **Recipes**: tick what you flip (per character). Search, known or all recipes, tick the
  profitable ones. Click **Makes** to set how many a craft makes.
- **Ledger** (each city names it its own way): profit for today, 7 days, 30 days or all time,
  what's waiting in the pantry, and the same per recipe.
- **Settings**: when the window opens, the kitchen, celebrations and sounds, Master Chef, your
  cook, bag slots kept free, sorting, the AH search, rating thresholds.

A big countdown board shows while you cook, readable across the room. When the run ends it
flashes, and the game's taskbar icon blinks, until you move the mouse. Its x puts it away;
`/bf clock` or the stove's Clock button brings it back.

## Kitchens

The window dresses as the capital you're in: **Undercity**, **Orgrimmar**, **Thunder Bluff**,
**Stormwind**, **Ironforge** or **Darnassus**. Each has its own stations, words, colours and art:
the Deathguard's rations in Undercity, a fire pit for the Warchief's grunts, the cookfire on the
bluffs, the Pig and Whistle's kitchen, the Great Forge, a bower under Teldrassil. Out in the world
it keeps the last city you were in (a new character starts with their race's home city).
Settings > Kitchen, or `/bf theme <city>`, keeps one everywhere; `/bf theme auto` goes back.

## How profit is counted

Profit counts **when food sells, against what that food cost to make**. Buying stock isn't a
loss: meat you buy on the AH goes into the pantry at what you paid (on any of your characters,
oldest purchase first), mats at what the vendor charged. Cooking moves that cost into the food;
selling books the difference. Meat you didn't buy is valued at today's AH price. A day runs from
4 a.m.; days are kept 120 days, all-time records for good.

## Alts and your cook

**Your cook** (Settings) is the character who does the cooking; the first one to cook gets it.

- On your other characters, the Market shops for the cook's recipes too (even with no Cooking),
  so you can stock the larder while the cook is away. Meat bought there keeps what it cost.
- A button above the mailbox sends the meat and vendor mats for the cook's recipes in one click
  (up to 12 stacks a mail, more mails as needed). Nothing else goes.
- WoW Forever names have a surname, and mail needs it. Type the cook's full name in Settings
  (like "Brakka Emberfall"), or send them one mail by hand: Burger Flipper learns it.

## Stash for the shift

At the bank, on a character that cooks, **Stow N things for the shift** puts everything you don't
need for cooking in the bank to make room. Your hearthstone, the meat, mats and food of your
recipes, and your keep list (`/bf keep <item>`) stay in your bags. Afterwards **Take back N things**
brings back exactly those. Chat reminds you while anything is stashed.

## Settings are per ruleset

Each ruleset (RP-PvP, PvP, ...) has its own settings, recipes, prices, purchases and cook, since
characters on different rulesets share no auction house and can't mail each other. Master Chef and
ticked recipes are per character.

## Commands

| Command | What it does |
| --- | --- |
| `/bf` | open or close the window (`/burgerflipper` too) |
| `/bf market`, `kitchen`, `recipes`, `ledger`, `settings` | open that tab |
| `/bf check` | look up the AH prices of your meat |
| `/bf cook` | cook the next ticket (for a macro: one press a dish) |
| `/bf clock` | show or put away the countdown board |
| `/bf bonus <pct>` | this character's Master Chef % (`/bf bonus clear` to unset) |
| `/bf add` | tick the recipe selected in your cooking window |
| `/bf remove <name>` | untick a recipe |
| `/bf vendor <item>` | mark an item as bought at vendors (again to undo) |
| `/bf keep <item>` | keep an item in your bags when stashing (no item: the list) |
| `/bf theme <auto or city>` | pick the kitchen |
| `/bf errors`, `/bf log [n]` | this session's errors; the last lines of the log |
| `/bf help` | all commands |

## Something wrong?

The game hides Lua errors in WoW Forever, so Burger Flipper prints its own in chat (once each)
and keeps a log: the last 600 lines, in `WTF\Account\<account>\SavedVariables\BurgerFlipper.lua`
(written when you log out or `/reload`). `/bf log` shows it in game; `/bf debug` makes it more
detailed. When reporting a problem, say what you were doing and include the log.

Optional: [Auctionator](https://www.curseforge.com/wow/addons/auctionator). Burger Flipper reads its
buy screen and searches with its Shopping tab when it's installed; Blizzard's auction house works too.
