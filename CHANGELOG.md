# Changelog

## 1.6.4

- Shift-click Cook all: each dish's cook time, plus 10 seconds and rounded up to the next 10
  ("890, 70, 630, 320"), in a box with the text selected. Ctrl+C copies it and closes the box
  (an addon can't write the clipboard itself).
- The Kitchen's total cook time is in minutes and sits beside the Cook all button (it overlapped
  the stove below the tickets); the Cook all tooltip's total is in minutes too.
- Bag space no longer counts empty slots in quivers, ammo pouches or soul bags: they can't hold
  food or mats, so tickets planned buys that didn't fit.
- Do all no longer fills the bags past the slots kept free. It planned the next ticket's buy
  while the last one's purchases were still on their way, and their slots still read as empty.
  The log's "planned again" line now gives the bag slots it counted.
- Vendor purchases go in the books as they reach your bags, not when they're sent. What the vendor
  refuses (bags full) costs nothing and is no longer booked; the log says how many never arrived.
- A ticket's shared-mat note is shorter ("307 more Hot Spices to cook Hot Wolf Ribs too"), as it
  was cut off. If it still won't fit, a shorter form is used; hover it for the whole sentence.
- What you paid for meat is no longer lost when you take it out of the mail. The meat left the
  mailbox a moment before it showed in the bags, and the batches were trimmed in that gap for
  good (priced at the AH after). Batches are now only trimmed with the mailbox and bank closed
  and the bags settled for a few seconds.
- A stock history in the saved variables (stockLog): meat bought, cooked, mailed, arrived and
  trimmed, kept apart from the log.
- Pay Book: "Spent on stock" moved up beside Cooked and Requisitions filled, out of "In the
  larder": it's what you bought in the period, not what the larder's stock cost. The wages
  tooltip puts it after Profit too.
- Text that was cut off: the Pay Book's Sold column (5 digits), the footer line on the Pay Book
  and Settings (it stopped where a hidden button would be), and the wages line at the bottom
  (it now runs to the Master Chef note, and shortens to "(546 sold)" if it still won't fit).
- The Market no longer flashes "sold out just now" while you buy meat. Right after a purchase
  the AH empties the item's results and fills them again a moment later; empty results are now
  read again 2 seconds later (longer while the AH says they're still coming in) before an item
  is called sold out.
- AH lookups go in order of what each meat earned in the last 7 days (the Pay Book's profit of
  the recipes that use it), so the prices that matter most come in first. Meat with no sales
  keeps its order, and meat that lost money goes last.
- The log keeps 1500 lines (was 600), and no longer lists vendor prices or each vendor purchase
  of mats, which filled it within a day.

## 1.6.3

- Each Kitchen ticket shows its order's cook time in seconds ("3.3s x 30 = 99s"), and the bottom
  of the Kitchen shows the total for all tickets. The Cook all tooltip lists each dish's seconds
  too. Seconds a craft come from your own timed runs (a guess until a recipe has been timed).

## 1.6.2

- The wages and Pay Book say "Cost of food sold" (what the food that sold cost to make) instead
  of "That food cost", and "Spent on stock" (meat and mats you bought) now sits under In the
  larder, not under Profit: buying stock isn't a loss. The larder rows read "Meat to cook" and
  "Food to sell".

## 1.6.1

- Kitchen tickets: a mat several recipes share now says "One Buy covers Hot Spices for all recipes"
  instead of a list of recipes that got cut off (the Buy button's tooltip still names them).
- A Buy that stocks a shared mat stamps every ticket it left with nothing to buy, not just the
  one you clicked.
- The order's profit at the bottom of each ticket is in the darker ink green and red, readable on
  the paper.

## 1.6.0

- Ready for other players: a new character with no saved data sees what to do and nothing it
  can't use.
- A new character ticks recipes once it knows some (the classic money-makers if it knows them,
  else everything it knows). Before, three high-level recipes were ticked on every new character
  and showed in the Market even when it couldn't cook them.
- With no cooking recipes and no cook set, the Market and Kitchen say how to start.
- The bank's "Stow for the shift" button shows only on characters that cook ("Take back" always
  shows while anything is stashed).
- Master Chef is Burger Flipper's own setting (Settings or `/bf bonus`); it no longer reads
  another addon's.
- A new character out in the world gets their race's home city as the kitchen.
- New README for players; the history moved here, developer notes to `tools/DEVELOPING.md`.

## 1.5.0

- Kitchens for Orgrimmar, Ironforge and Darnassus: all six old-world capitals.

## 1.4.1

- A Stormwind kitchen.

## 1.4.0

- A Thunder Bluff kitchen. The kitchen follows the city you're in (Settings > Kitchen: Where you
  are, the default), found by map number, then zone name; or pick one to keep everywhere.

## 1.3.1

- Mail goes to the cook's full name: WoW Forever names have a surname, and mail to the first
  name alone went nowhere. The surname comes from Settings, from a mail sent by hand, or from the
  cook's login. A wrong name stops the sending with a message.

## 1.3.0

- Shopping on an alt: a character that isn't the cook prices and buys meat for the cook's recipes,
  even with no Cooking.
- The mail button sends the cook's vendor mats too, meat first.

## 1.2.0 to 1.2.11

- Profit counts when food sells, against what it cost to make (1.2.0); buying is stock, not a
  loss. The books keep 120 days and all-time records.
- Mats in your bags belong to no recipe: cook any ticket first; a mat several tickets use is
  bought once (1.2.1, 1.2.5). Each Buy fits your bags as they are (1.2.8).
- Cook beside Buy while a supplies vendor is open (1.2.2); the window stays open after it closes;
  Cook all and `/bf cook` (1.2.6).
- The big countdown board while cooking (1.2.7).
- Stash for the shift fixes: the buttons show at once and only the character's bank tabs are used
  (1.2.9, 1.2.10); everything but your hearthstone and your recipes' meat, mats and food goes in
  (1.2.11).

## 1.1.0 to 1.1.1

- Stash for the shift: put what you don't need for cooking in the bank, take exactly that back.
  A move counts only once the server confirms it.

## 1.0.0 to 1.0.10

- The first versions: Market, Kitchen, Recipes, the stove, the Undercity kitchen, purchase
  batches, rulesets kept apart, the diagnostic log, the taint check, the item tooltip hook made
  safe.
