# Developing Burger Flipper

Everything in `tools/` is for development: none of it ships to players (`.pkgmeta` and
`tools/package.js` leave it out).

## Ground rules

- Lua 5.1, ASCII only, LF line endings.
- WoW Forever hides Lua errors: wrap every handler, click, timer and slash command in `ns.Safe` /
  `ns.Wrap`, which print each error once and log it with its stack.
- Never assign a game global (it taints it, and the game then blocks Blizzard's own actions,
  blaming this addon). The tests fail if the addon assigns one.
- Log what each part does (`ns.Log`) so a player's saved log explains a problem.
- No game input automation: crafting starts only from a player's click.

## Tests

Once: `npm install` in `BurgerFlipper/tools` (installs fengari, Lua in Node). Then, from the AddOns
folder:

    node BurgerFlipper/tools/test/run-all.js
    node BurgerFlipper/tools/test/run.js BurgerFlipper/tools/test/logic.lua

`tools/test/env.lua` is a fake game: bags, bank, mailbox, vendors, the auction house (commodity,
item and browse results, the purchase flow), frames with real visibility and OnUpdate, timers on a
fake clock, tooltips, zones and map numbers. The suites:

- `fresh.lua`: a new account and character, no saved data, no Cooking; then the first recipe.
- `logic.lua`: profit maths (Master Chef, the 229.999 trap), yields, prices, the lookup queue,
  buy planning (shared mats, gold, bag space, bundles), selling, the ledger, tooltips.
- `stove.lua`: following cooking runs, the smoothing, stops and resumes, cook times, records.
- `ui.lua`: opening and docking, Market rows, the order sheet, Kitchen tickets, Recipes, every
  kitchen theme (by zone name and map number; each keeps the base `%s`/`%d` order), slash commands.
- `stock.lua`: purchase batches across characters, the mail to your cook (surnames), rulesets,
  an alt shopping for the cook.
- `books.lua`: profit when food sells, at what it cost; the day line; saved-data upgrades.
- `bank.lua`: stash for the shift and take back.
- `log.lua`: the diagnostic log, errors, blocked actions.

## Data and art

- `Data/Cooking.lua` is generated from ForeverGuide's profession data:
  `node BurgerFlipper/tools/build-data.js`. Made-per-craft numbers it lacks are guessed at 2 for
  recipes Classic made 1+ of ("2?" on screen); the game's schematic wins, then the player's number.
  Hand-made data (vendor reagents, price estimates, confirmed yields, the default recipes) is in
  `Data/Builtins.lua`.
- `Media/*.tga` are drawn by `node BurgerFlipper/tools/build-media.js [previewDir]` (with a
  folder, also writes enlarged PNG previews).

## Adding a city

1. Copy `Themes/Undercity.lua` to `Themes/<City>.lua`.
2. Change the id in `ns.Themes.Register(...)`, `name`, `city` (the zone's name), `mapIDs` (classic
   and modern map numbers), `races` (whose home city it is, `UnitRace`'s second value), `faction`,
   and whatever differs: `colors`, `textures` (Media file names, texture paths, or item IDs),
   `fonts`, `sounds`, `stations`, `cooking`, `tabs`, `text`. Anything left out falls back to
   `Themes/Themes.lua`, which lists every key. Keep each text's `%s` / `%d` in the base order.
3. Add it to `BurgerFlipper.toc` after the other themes.

## Releasing

1. Bump `## Version` in `BurgerFlipper.toc` and add a `CHANGELOG.md` entry.
2. Run the tests.
3. `node BurgerFlipper/tools/package.js` writes `tools/dist/BurgerFlipper-<version>.zip`: one
   `BurgerFlipper` folder with the TOC, the files it lists, `Media`, README and CHANGELOG.

## To check in game

Confirmed in play so far: the window docks beside the AH and prices meat; buying mats and cooking
at a supplies vendor (with the vendor still open); the mail button sending meat and mats to the
cook; the bank buttons appearing.

Not yet confirmed:

- [ ] Using an item from the bags (a sharpening stone) no longer reports "the game blocked
      UNKNOWN()" (1.0.10 changed the item tooltip hook).
- [ ] Stashing at the bank fills the character's bank tabs (1.2.10 skips the keyring at -1).
- [ ] The mail to "First Last": the login log's "names:" line shows whether any API gives the
      surname; a wrong name stops within 8 seconds.
- [ ] Each capital re-dresses the window when you walk in; the log's "kitchen theme:" line shows
      the map number and zone name the game gave. The Alliance cities have never run in game.
- [ ] The textures load and tile (`SetTexture(path, "REPEAT", "REPEAT")`): the header bands,
      edges, rating marks and ticket edges.
- [ ] Market rows search on Auctionator's Shopping tab and on Blizzard's Buy tab; the order sheet
      fills in on both buy screens.
- [ ] Cook all / `/bf cook` from a macro starts each craft (`C_TradeSkillUI.CraftRecipe`).
- [ ] The countdown board flashes and the taskbar icon blinks at the end of a run.
- [ ] A new character: nothing ticked until it learns a recipe; no stash button until it cooks.
