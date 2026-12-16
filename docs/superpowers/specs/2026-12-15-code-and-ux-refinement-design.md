# Code and UX refinement — design

Branch `refine/code-and-ux`, cut from `main` at 2.15.3.

## Intent

Make Fitter easier to find your way around, easier to trust and easier to work on, without changing what it does or how it looks. It should still read as part of the default Blizzard UI, with Fitter's extra outfit features on top.

## Goals, non-goals, anti-goals

- Goal: the fixes stranded on `chore/fixes` ship (merged in 544d723; main's later druid, Scarlet Hearthstone and moving-summon fixes kept).
- Goal: the bugs found in review are fixed and covered by tests (see Bugs).
- Goal: the options page uses Blizzard's own Settings layout, with subpages, search and a working Defaults button.
- Goal: players can find Fitter's commands, settings, macros and tutorial without reading the README.
- Goal: Fitter says so in chat when it defers, skips or drops something the player asked for.
- Goal: the code is easier to change: one list of Fitter pages, one chat helper, files kept under about 500 lines.
- Non-goal: new features beyond the above. Undo and a status tooltip were considered and left out.
- Non-goal: translations, CHANGELOG, version and release. Those stay with the author's release flow; new strings go into the enUS inventory only.
- Anti-goal: losing saved settings, outfits or the player's own macro edits.
- Anti-goal: taint, combat errors or Lua errors on either client.
- Anti-goal: custom-looking UI. Only Blizzard templates and Settings controls.

## Constraints

- No in-game testing is possible from here. Behaviour goes through the Lua test harness; what only the game can show goes on an in-game checklist for the author.
- Lua 5.1 on retail (120107) and Forever (16001); features Forever lacks stay behind `ns.Features`.
- Saved variable names and shapes stay. New keys are additive with defaults. All migrations stay (`dev/MIGRATIONS.md`).
- Small commits that each pass the tests. No pushing or PR without the author's OK.

## Approaches (options page)

- **A. Blizzard vertical layout with subpages** (chosen): Blizzard's checkboxes, sliders, dropdowns and buttons, settings search, a working Defaults button and no hand-placed offsets. Costs a rewrite of the options view and a custom row for macros; the Account Wide lists stay on a canvas subpage.
- B. Tidy the current canvas: smaller change, but keeps the hand-placed layout, the custom title and the no-op Defaults.
- C. One long vertical page (the abandoned `settings-vertical-layout` branch): simpler registration, but too long to scan.

## Design

### Settings

- Main page **Fitter**: Getting Started (Tutorial and Open Outfit Window buttons) and Macros: Remove Macro Changes On Update, then one row per macro (Mount, Hearthstone, Outfit Update, Outfit Window, Fishing, Sit, character Outfit Update). A row shows the bound key when there is one and a Create button while the macro is missing, Pick Up once it exists.
- Subpages: Mounts, Hearthstones (the Shift/Ctrl/Alt modifier dropdowns and Reset Default Hearthstones), Pets (Hunter Pets header on retail), Cosmetic Toys, Titles, Emotes (Emote Cooldown, 5–60 seconds, with a tooltip), Conditions (Auto Enable; Auto Disable as its child) and Account Wide (the current lists on a canvas subpage, untouched by Defaults).
- Each `FitterSaved` option registers as an add-on setting named `Fitter_<key>` with its `ACCOUNT_DEFAULTS` value. Side effects (macro rebuilds, event toggles) run from value-changed callbacks.
- "Zones" becomes "Conditions" and "Global Cooldown" becomes "Emote Cooldown", in line with the condition naming design.

### Finding things

- `/fitter` still toggles the outfit window. `/fitter options`, `/fitter tutorial` and `/fitter help` are added; an unknown word prints the help.
- Addon compartment: left-click as now, right-click opens Settings; the tooltip says both.
- A one-time help tip on the Fitter tab offers the tutorial.
- Outfit window away from a transmogrifier: one line says gear slots need a transmogrifier.
- An empty page or search shows a "no results" line.

### Feedback

- One chat helper, `ns.Print`, for every message.
- Once per combat, a line when a change the player made waits for combat to end.
- Share import and Apply Loadout say what was skipped and why (not collected, used by another outfit).
- A line when the 255-character limit drops toys, cancels or the player's own lines from a macro, only when what is dropped changes.

### Bugs

- Loadouts and shared outfits drop Soar and Running Wild; keep them when known and name them in the loadout tooltip.
- The hunter pet "Call Pet N" line is English only; use the client's spell names.
- Player edits to account macros are wiped on every login and reload; remember the last generated body account-wide so a rebuild for the character keeps them.
- Applying a loadout in combat, or changing the active mount in combat, drops the macro update; mark it pending instead.
- The Account Wide section's errors are hidden by a `pcall`; let them surface.

### Code

- One registry of Fitter pages in the transmog view: one hide-all, one frame factory for the paged frames.
- Remove dead code once verified unused (the unused title secure button, `DefaultFlying`/`DefaultGround` defaults, the legacy tab lookup).
- README in UTF-8 and current.
- Tests gain a load check: every Lua file the TOC lists compiles under the test interpreter; CI runs it under Lua 5.1.

## Left to the builder

Exact wording of new strings (added to `Locales/enUS.lua`), file splits, test shapes, and which existing tooltips each setting reuses.
