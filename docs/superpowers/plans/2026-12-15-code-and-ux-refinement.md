# Code and UX refinement Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fix the review bugs, move the options to Blizzard's Settings layout, and make Fitter easier to find, understand and maintain, with no change in features or look.

**Architecture:** Behaviour changes land in `Controllers/` with tests in the existing Lua harness (`tests/harness.lua`). Interface changes land in `Views/` using Blizzard templates and the Settings API. Every task ends green on `lua tests/run.lua` and is one commit.

**Tech Stack:** WoW Lua 5.1 (retail 120107, Forever 16001), Blizzard Settings and HelpTip APIs, the repo's Lua test harness (any Lua 5.1+ locally; CI runs `lua5.1`).

**Spec:** `docs/superpowers/specs/2026-12-15-code-and-ux-refinement-design.md`

## Global Constraints

- Saved variable names and shapes stay; new keys are additive and created lazily or with `ACCOUNT_DEFAULTS` values. All migrations stay.
- Only Blizzard templates and Settings controls; no custom fonts, colours or textures.
- Features Forever lacks stay behind `ns.Features`.
- Every new player-facing string is added to `Locales/enUS.lua`; other locales are not touched.
- No CHANGELOG, version, tag or release changes. No push or PR without the author's OK.
- Commit messages: `fix:`, `feat:`, `refactor:`, `chore:`, `docs:`, `test:`; no attribution lines.
- Comments only for workarounds or behaviour that is not obvious.

## Review Focus

- A player who switches characters keeps their own lines in the shared account macros (Task 2 test "player lines survive a rebuild for another character").
- The first login after the update, with only old per-character records, neither duplicates another character's class lines nor wipes the player's lines when the record matches (Task 2 tests).
- A change made in combat (loadout, active mount, a setting) reaches the macros after combat and the player is told once (Task 5 tests).
- Settings Defaults resets every registered option to its `ACCOUNT_DEFAULTS` value and runs its side effect (Task 10 test "Defaults restores every option").
- An unknown `/fitter` word or a compartment click from either menu API does something sensible (Task 11 tests).

---

### Task 1: Load check

**Files:**
- Create: `tests/load_test.lua`
- Modify: `tests/run.lua` (add `"load_test"` first in `TEST_FILES`)

- [ ] **Step 1: Write the tests**
  - "every Lua file the TOC lists compiles": read `Fitter.toc` (strip the BOM), take each non-comment line; `.lua` entries must `loadfile` without error; `.xml` entries must exist, and each `<Script file="…"/>` / `<Include file="…"/>` they name must exist (and compile when `.lua`).
  - "no Lua file is left out of the TOC": every `*.lua` under `Controllers/ Views/ Data/ Locales/` is listed in the TOC or included by a listed XML.
  - "only ns.Print writes to chat": no source file except `Controllers/State.lua` contains `print(` outside `ns.Print(` (pattern `[^%.%w_]print%(`).
- [ ] **Step 2: Run** `lua tests/run.lua load` — the third test fails until Task 8; mark it pending by committing it in Task 8 instead.
- [ ] **Step 3: Commit** `test: check every listed file loads`

### Task 2: Keep player edits across characters

**Files:** Modify `Controllers/Macro.lua`, `Controllers/Macro/Body.lua`; Test `tests/macro_core_test.lua`

**Interfaces:**
- Produces: `Macro.GetLastGenerated(storageKey) -> string|nil`, `Macro.SetLastGenerated(storageKey, body)`. Account macros store under `FitterSaved.LastMacroBodies[storageKey]`; `LastCharacterOutfitUpdateMacroBody` stays in `FitterCharacterSaved`. `Macro.rebuildForCharacter` is removed.

- [ ] **Step 1: Replace the test "preservation is skipped while rebuilding for a new character"** with:
  - "player lines survive a rebuild for another character": account record `/run FitM()`, macro body `/run FitM()\n/say hi`, empty `FitterCharacterSaved`; after `Macro.RebuildForCurrentCharacter()` the mount macro contains `/say hi` once.
  - "an old per-character record is used when the macro still holds it": no account record, `FitterCharacterSaved.LastMountMacroBody` equals the generated part; player line kept and `FitterSaved.LastMacroBodies.LastMountMacroBody` written.
  - "a stale per-character record keeps another character's lines out": no account record, record not contained in the body, body has druid lines; rebuilt body has no druid lines.
  - "the character Outfit Update macro keeps its record per character".
- [ ] **Step 2: Run** `lua tests/run.lua macro_core` — new tests fail.
- [ ] **Step 3: Implement** the two accessors; `GetUserAdditions` takes the record from `GetLastGenerated`, and with no account record falls back to the per-character record only when the current body contains it verbatim (otherwise no preservation for that write). `Macro.Create` and `ApplyPreservation` write through `SetLastGenerated`.
- [ ] **Step 4: Run** `lua tests/run.lua` — all pass.
- [ ] **Step 5: Commit** `fix: keep macro edits when logging in or switching characters`

### Task 3: Localized Call Pet

**Files:** Modify `Controllers/HunterPet.lua`; Test: new `tests/hunter_pet_test.lua` (add to `run.lua`)

- [ ] **Step 1: Tests** "Call Pet uses the client's spell name" (`w.spells[83242] = {name = "Llamar a mascota 2"}` → `GetMacroLine` for slot 2 is `/cast [nopet] Llamar a mascota 2`) and "Call Pet falls back to English" (`/cast [nopet] Call Pet 2`).
- [ ] **Step 2: Run** — fails.
- [ ] **Step 3: Implement** with `CALL_PET_SPELL_IDS = {883, 83242, 83243, 83244, 83245}` and `ns.Macro.SpellName(id, "Call Pet " .. slot)`.
- [ ] **Step 4: Run** — passes.
- [ ] **Step 5: Commit** `fix: use the client's Call Pet names`

### Task 4: Soar and Running Wild survive loadouts and shares

**Files:** Modify `Controllers/OutfitConfiguration.lua`, `Views/Transmog/Loadouts.lua` (mount summary); Test `tests/outfit_configuration_test.lua`

- [ ] **Step 1: Tests** "Apply keeps Soar and Running Wild when the character knows them" (`knownSpells[369536]`, `knownSpells[87840]`) and "Apply drops Soar for a character without it".
- [ ] **Step 2: Run** — fails.
- [ ] **Step 3: Implement**: `IsMountAvailable` accepts `"soar"`/`"runningwild"` via `IsPlayerSpell` with the spell IDs `Mount.lua` already uses; the loadout tooltip names them with `Macro.SpellName`.
- [ ] **Step 4: Run** — passes.
- [ ] **Step 5: Commit** `fix: keep Soar and Running Wild in loadouts and shared outfits`

### Task 5: Changes made in combat

**Files:** Modify `Controllers/State.lua`, `Controllers/Core.lua`, `Views/Transmog/Loadouts.lua`, `Views/Transmog/Transmog.lua`; Test: new `tests/combat_test.lua`

**Interfaces:**
- Produces: `ns.NotifyCombatDeferral()` — prints `L["Fitter will update your macros when combat ends."]` once per combat (`ns.state.combatDeferralNotified`, cleared when combat ends). Player-initiated paths use `if not ns.RunOutOfCombat(fn) then ns.NotifyCombatDeferral() end`.

- [ ] **Step 1: Tests** "the combat notice prints once per combat" and "applying a loadout in combat marks the macro refresh pending".
- [ ] **Step 2: Run** — fails.
- [ ] **Step 3: Implement**; check `OnCombatEnded`'s pending refresh rebuilds every macro the loadout and active-mount paths touch.
- [ ] **Step 4: Run** — passes.
- [ ] **Step 5: Commit** `fix: finish combat-time changes after combat and say so`

### Task 6: Macro length warning

**Files:** Modify `Controllers/Macro/Body.lua`, `Controllers/Macro.lua`; Test `tests/macro_core_test.lua`

**Interfaces:**
- Produces: `Macro.ComposeBody(spec, reserved) -> body, dropped` (`dropped`: list of section keys, one per left-out part); `Macro.ApplyPreservation(...) -> body, playerLinesDropped`; `Macro.WarnIfFull(name, dropped, playerLinesDropped)` prints once per session per distinct set.

- [ ] **Step 1: Tests** "ComposeBody reports what it leaves out" and "a full macro warns once for each new set of left-out lines".
- [ ] **Step 2: Run** — fails.
- [ ] **Step 3: Implement**; `WriteSpec` and `Write` call `WarnIfFull`.
- [ ] **Step 4: Run** — passes.
- [ ] **Step 5: Commit** `feat: say when a macro runs out of room`

### Task 7: Skipped summary

**Files:** Modify `Controllers/OutfitConfiguration.lua`, `Controllers/OutfitShare.lua`, `Views/Transmog/Loadouts.lua`; Test `tests/outfit_configuration_test.lua`

**Interfaces:**
- Produces: `OutfitConfiguration.Apply(source, outfitID) -> oldZones, newZones, skipped` with `skipped = {missing = n, taken = n}`; `OutfitConfiguration.DescribeSkipped(skipped) -> string|nil`.

- [ ] **Step 1: Tests** "Apply counts what the character does not have" and "Apply counts conditions another outfit uses"; "DescribeSkipped is nil when nothing was skipped".
- [ ] **Step 2: Run** — fails.
- [ ] **Step 3: Implement**; Apply Loadout and share import print the description (import also confirms which outfit it applied to).
- [ ] **Step 4: Run** — passes.
- [ ] **Step 5: Commit** `feat: report what an applied loadout or shared outfit skipped`

### Task 8: One chat helper

**Files:** every file with a direct `print(`; Test: the third test of Task 1.

- [ ] **Step 1:** add the "only ns.Print writes to chat" test; run — fails.
- [ ] **Step 2:** replace direct prints and hand-made prefixes with `ns.Print`.
- [ ] **Step 3:** run — passes. Commit `refactor: send every chat message through ns.Print`

### Task 9: Fitter pages registry and dead code

**Files:** Modify `Views/Transmog/Transmog.lua`; Create `Views/Transmog/Pages.lua` (listed in the TOC before `Transmog.lua`); Modify `Views/Transmog/MountIcons.lua`, `Data/Defaults.lua`, `Controllers/Title.lua` and `Views/Bindings_Frames.xml` only if the dead code is confirmed unused.

**Interfaces:**
- Produces: `UI_Transmog:CreatePage(def) -> frame` (`def = {key, name, template, initialize, initializedField, pagePrev, pageNext}`), `UI_Transmog:GetPages() -> {frame}`; `UI_Transmog:HidePages(keep)` iterates the registry.

- [ ] **Step 1:** grep proves each dead-code candidate unused (`FitterTitleButton`, `DefaultFlying`, `DefaultGround`, `WardrobeCollectionFrameTab`).
- [ ] **Step 2:** move the paged-frame creations into `CreatePage` calls; `Transmog.lua` ends under 500 lines.
- [ ] **Step 3:** run `lua tests/run.lua` (load check covers the new file). Commit `refactor: one registry for Fitter's pages` and, separately, `chore: remove unused code`.

### Task 10: Settings on Blizzard's vertical layout

**Files:**
- Create: `Views/Options/Settings.lua` (registration helpers and the main category), `Views/Options/Pages.lua` (subpages), `tests/options_test.lua` (with a fake Settings API)
- Modify: `Views/Options/Macros.lua` (macro rows), `Views/Options/AccountWide.lua` (canvas subpage), `Fitter.toc`, `Locales/enUS.lua`
- Delete: `Views/Options/Options.lua`

**Interfaces:**
- Produces: `UI_Options:Register()` (called once on `ADDON_LOADED` after `ns.Settings.ApplyDefaults()`), `UI_Options:Open(pageKey)` (`nil` for the main page), `UI_Options.categories[pageKey]`.
- Each option: `Settings.RegisterAddOnSetting(category, "Fitter_" .. key, key, FitterSaved, type(default), label, ACCOUNT_DEFAULTS[key])`, a `CreateCheckbox`/`CreateSlider`/`CreateDropdown`, and `SetValueChangedCallback` for its side effect.
- Hearthstone modifiers: proxy settings of type String over `Shift/Ctrl/AltHearthstoneCondition` (numbers stored as numbers).
- Macro rows: `CreateSettingsButtonInitializer(name, buttonTextFn, onClick, tooltipFn, true)`; name includes the bound key; button text is Create or Pick Up.

- [ ] **Step 1: Tests** "every account option registers once with its default", "Defaults restores every option" (calls each setting's `SetValueToDefault`, compares with `ACCOUNT_DEFAULTS`), "turning off Show Tooltip in Mount Macro rebuilds the mount macro", "Emote Cooldown is limited to 5–60".
- [ ] **Step 2: Run** — fails.
- [ ] **Step 3: Implement**, reusing current labels and tooltips; "Zones" → "Conditions", "Global Cooldown" → "Emote Cooldown" (tooltip: the shortest time between two Fitter emotes). No `pcall` around Account Wide.
- [ ] **Step 4: Run** — passes; no file over 500 lines.
- [ ] **Step 5: Commit** `feat: options on Blizzard's settings layout with subpages`

### Task 11: Commands, compartment and tutorial offer

**Files:** Create `Views/Commands.lua` (slash command and compartment, moved out of `OffVendor.lua`); Modify `Views/Transmog/OffVendor.lua`, `Views/Transmog/Tutorial.lua`, `Fitter.toc`, `Locales/enUS.lua`; Test: new `tests/commands_test.lua`

**Interfaces:**
- Consumes: `UI_Options:Open(pageKey)`, `UI_Transmog:StartTutorial()`.
- Produces: `SlashCmdList.FITTER(msg)`; `FitterOutfitSettings(addonName, buttonOrMenuInput)` accepts a button name or a table with `buttonName`; `UI_Transmog:OfferTutorial()` shows a one-time HelpTip on the Fitter tab (`FitterSaved.TutorialOffered`).

- [ ] **Step 1: Tests** "/fitter toggles the outfit window", "/fitter options opens settings", "/fitter tutorial starts the tour", "/fitter help and unknown words print the commands", "right-click on the compartment opens settings (both call styles)".
- [ ] **Step 2: Run** — fails.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** — passes.
- [ ] **Step 5: Commit** `feat: /fitter options, tutorial and help; compartment right-click opens settings`, then `feat: offer the tutorial once on the Fitter tab`

### Task 12: Empty pages and the transmogrifier note

**Files:** Modify `Views/Transmog/PagedShared.lua` and the paged views that render lists; `Views/Transmog/OffVendor.lua`; `Locales/enUS.lua`

- [ ] **Step 1:** a shared "No results" `FontString` (GameFontDisable) centred in the paged area, shown when the filtered list is empty.
- [ ] **Step 2:** off-vendor mode shows one GameFontHighlightSmall line: "Gear slots can only be changed at a transmogrifier."
- [ ] **Step 3:** run tests; commit `feat: no-results line and transmogrifier note`

### Task 13: README and wrap-up

- [ ] **Step 1:** convert `README.md` from UTF-16 to UTF-8 (LF), refresh for current features, settings layout and commands. Commit `docs: README in UTF-8 and up to date`
- [ ] **Step 2:** `lua tests/run.lua` green, `luac -p` over every Lua file, `git diff --stat main` reviewed; in-game checklist written for the author.
