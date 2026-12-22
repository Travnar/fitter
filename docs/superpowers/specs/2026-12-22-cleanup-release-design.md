# Cleanup release (2.16) — design

Work stays on `refine/code-and-ux`. This finishes what `2026-12-15-code-and-ux-refinement-design.md` started, so the branch can be released.

## Intent

Players should be able to trust Fitter's buttons: a press always does its main job, and Fitter says so when something doesn't fit. The cleanup already written should reach players before new features are added.

## Roadmap decisions

Approved by the author on 2026-12-22. Each later release gets its own design.

| Release | Decision |
|---|---|
| 2.16 Cleanup | This branch is the starting point. |
| 2.17 Filters | A Filter button with a Sources submenu, as in Blizzard's mount, pet and toy journals. |
| 2.18 Toy previews | Partial previews are fine, such as one of several possible forms. |
| 2.19 Packages | One codebase and one CurseForge project, with a separate file for Retail and Forever. |

## Goals

1. The mount macro, its key binding and the falling version always fit in 255 characters without a cut line.
2. A player is told when a mount modifier or the outfit switch is left out.
3. A player can see how full each macro is.
4. Zone situations turn on and off in every language.
5. The branch contains everything in 2.15.4 and has been checked in game on both clients.

**Non-goals:** new filters, toy previews, packaging, new translations, the rapid outfit-switching bug, the druid flight form report, the jump delay, and splitting files this release doesn't otherwise change.

**Anti-goals:** losing player macro lines or saved settings; repeated chat messages; Lua errors in combat.

## Approaches: modifiers that don't fit

- **A. Leave out modifiers one at a time, last first, and say which** (chosen, as in the plan the author approved). Most of the player's setup keeps working.
- B. Leave out all modifiers together, as the branch does now, and add a warning. Simpler, but one long name disables every modifier.
- C. Refuse to add modifiers that don't fit. This can't be enough alone: account-wide modifiers added on one character may not fit on another.

## Design

### Modifiers that don't fit

- Each modifier is one unit: its `/cast` clause and its `/stopmacro` clause are kept or left out together. A leftover stop clause would make the key do nothing.
- Character modifiers are kept before account-wide ones, in list order. That is the order they already take effect in.
- A left-out modifier behaves as if it weren't set, so the key does the normal mount action.
- The summon line keeps top priority. Modifiers still come before the outfit switch, then hunter pet, cancel lines, toys and tooltip.
- Added after the final review: in a macro, the player's own lines come before modifiers and the outfit switch, because losing them is permanent. Key bindings hold no own lines, so they may keep more.
- The falling version of the key binding is currently joined together with no length check. It uses the same fitting rule, with the falling ability as the line that is never left out.
- The 180-character check when adding a modifier stays.

### Messages

- `WarnIfFull` also reports modifiers, by name, and the outfit switch. Example: "The Outfit Mount macro is full, so Fitter left out Ctrl: Grand Expedition Yak."
- The key binding is reported too when it has no matching macro, since it has the same limit. The same loss isn't reported for both.
- The existing rule stays: each different message appears once per session.

### Space used

- Each existing macro's tooltip in the options gains a line: "Uses 212 of 255 characters." It is read when the tooltip opens and is absent while the macro doesn't exist.
- The tooltip was chosen over the row label because the label already shows the bound key.

### Zone situations

- Options are found by `option.situationID`: All Locations 3, Rest Area 4, World 5. These live in `Data/`.
- `Enum.TransmogSituation` must not be used. Its values differ from what the live clients return, and a comment says so.
- The IDs match the client's `TransmogSituation` table, and a published in-game dump from another addon uses the same numbering on Retail and Forever. They still go on the in-game checklist.
- The "All ..." options, now recognised by the English prefix "All ", are recognised by ID: 1, 3, 13, 18, 20, 32 and 37.
- One helper finds an option by ID and replaces the repeated nested loops in `ZoneSituations.lua`.
- The warning in the Conditions tooltip shows the game's own option name. If the option can't be found, it uses Fitter's current text.
- Saved data keeps its `rest` and `world` keys.
- Added while planning: on non-English clients, older versions recorded a situation as off when they couldn't find it. Those records are cleared once per character, so removing a zone can't turn off a situation the player chose.

### Bringing the branch up to date

- Merge `main` into the branch for Wild Holly and the 2.15.4 changelog. The merge has no conflicts.
- Update `dev/MACRO_HARDENING.md`, `dev/11-16.md` and `dev/UX_REVIEW.md` so "fixed" names the release that contains the fix. `dev/` is ignored by git, so these stay local.

## Testing

Automated, in the existing Lua suite:

- Modifiers are dropped last first, and cast and stop clauses always match.
- Druid (with and without Mount Form), Shaman and Monk macros with a full set of modifiers and long names stay within 255 and keep the summon line. The same tests run for Forever's druid macro.
- The falling version stays within 255 and keeps its ability.
- Messages name what was left out, once.
- Situations are found when option names are in another language, and nothing breaks when an option is missing.

In game, by the author, on Retail and Forever:

1. `/reload`, then open every outfit page, the options, loadouts, sharing and import. No Lua errors.
2. Mount, hearthstone, update, fishing and sit work from both macro and key.
3. Add your own line to a macro, switch characters and return. The line is still there.
4. Change zones with the Macro window open, then close it. The macro is correct.
5. Turn on Auto Enable, assign a city and an outdoor zone, and check Rest Area and World in the Situations tab. Remove both and check they turn off.
6. As a druid with several modifiers, check the message and the tooltip's character count.
7. If possible, repeat 2 and 5 on a non-English client.

## Left to the builder

Function names, exact string wording (added to `Locales/enUS.lua`), and how `ComposeBody` receives modifiers.

## Release

No version, changelog, tag, push or pull request is part of this work. Those follow the author's release flow after the in-game check.
