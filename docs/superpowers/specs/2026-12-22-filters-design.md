# Filters release (2.17) — design

Status: draft, waiting for the author's approval. Builds on 2.16.

## Intent

A player who knows the mount, pet or toy journal should already know how every Fitter filter works, and the results should be right.

## Goals

1. Every page's Filter menu uses the same order, wording and rules.
2. Mounts, pets, toys and hearthstones can be filtered by source.
3. The mount expansion filter is right for the mounts players reported.
4. Using Fitter doesn't change the player's own Pet Journal filters.

**Non-goals:** sorting, saving filters between sessions, color filters, a Random hearthstone card, pet expansion data, and filters on the Loadouts and Titles pages.

**Anti-goals:** slower page opening; a filter that hides something without the reset button showing.

## Approaches

- **A. A Filter button with a Sources submenu, as in the journals** (chosen by the author on 2026-12-22).
- B. A button labelled Sources, as on the transmog Items tab. It fits only pages where every filter is a source.

For where source data comes from:

- **A. Ask the game for mounts and pets, and generate a table for toys and hearthstones** (proposed). The game reports a mount's source directly and can filter pets by source. For toys it offers only the Toy Box's filters, so reading them would mean changing those filters about a dozen times.
- B. Generate tables for everything. New mounts and pets would have no source until Fitter is updated.

## Design

### Menu order

Selected, Favorites, Collected, Not Collected, boxes only that page has, then submenus: Sources, Expansions, then others.

| Page | Page-only boxes | Submenus |
|---|---|---|
| Flying, Aquatic | none | Sources, Expansions |
| Ground | Flying, Ground | Sources, Expansions |
| Pets | Hide Duplicate Names | Sources, Expansions, Pet Families |
| Toys | Added Toys | Sources, Expansions |
| Hearthstones | none | Sources |
| Hunter Pets | Active, Stabled (no Collected boxes) | none |
| Emotes | Animation, Voiceline; one choice of All, Default, Custom, Character or Account Wide (no Collected boxes) | none |
| Conditions | none (no Collected boxes) | Expansions, Continents, Biomes |

### Rules

- Selected and Favorites narrow the list to those entries.
- Collected and Not Collected work independently. Collected starts on and Not Collected starts off, so pages open as they do today.
- **Changed behavior:** submenu boxes start checked and unchecking one hides it, as in the journals. Today they start unchecked, and checking one shows only that group.
- An entry with no known source or expansion shows only while every box in that submenu is checked. This covers toys added by ID.
- A submenu lists only groups the page's full list contains. With fewer than two groups it isn't shown. This also keeps later expansions out of the menus on Forever if its collections don't have them.
- The reset button appears whenever anything differs from the defaults.
- Labels come from the game's own translated text where it exists: Sources, Collected, Not Collected, Check All, Uncheck All, source names and expansion names.
- Every menu is built from one shared definition instead of seven separate ones.

### Data

- **Toys and hearthstones:** source and expansion come from the game's `Toy` and `ItemSparse` tables through a script in `dev/scripts`, and live in `Data/`. All 180 listed toys have a source. Eight hearthstone entries, including the normal Hearthstone, have none.
- **Mount expansions:** Fitter guesses from mount ID ranges. For 180 mounts the game's item data names a different expansion, 84 of them War Within mounts shown under Midnight. A generated table corrects those. The ranges remain as the fallback, because the item data says "Classic" or nothing for most mounts from before Battle for Azeroth.
- A mount reissued later is listed under the expansion its item names. For example, 28 mounts in the War Within ID range have Mists of Pandaria items.
- **Pets:** Fitter saves the player's Pet Journal filters and search, reads the list, and restores them even if reading fails. The Toy Box reading in `MountConditionals/Suggestions.lua` already works this way.

### Code

The shared filter code moves out of `PagedShared.lua`, which is over 500 lines, into its own file. `Toys.lua`, `PetPaged.lua` and `Emotes.lua` are also over 500 lines, and lose their filter code to it.

## Testing

Automated: defaults, each rule above, entries with no known source, the reset state, small submenus hidden, and pet filters restored after an error.

In game, on Retail and Forever: compare Sources with the journals for a few mounts, pets and toys; check the reported mounts' expansions; set odd Pet Journal filters, open Fitter's Pets page, and check that they are unchanged; time opening the Pets page with a large collection.

## Left to the builder

Names, table layout, and how each page passes its entries to the shared code.
