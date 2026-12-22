# Cleanup Release (2.16) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fitter's macros always fit and say what they left out, and zone situations work in every language.

**Architecture:** `MountConditionals` fits its own lines into a given length and reports what it left out; `BuildMountSpec` gives it the room beside the summon line, so `ComposeBody`'s section rules stay as they are. Zone situations are found by ID through one helper in `Controllers/Zones.lua`.

**Tech Stack:** World of Warcraft Lua 5.1; the repo's own test runner (`lua tests/run.lua [filter]`).

**Spec:** `docs/superpowers/specs/2026-12-22-cleanup-release-design.md`

## Global Constraints

- Work on `refine/code-and-ux`. No push, pull request, version, changelog or tag changes of our own.
- No attribution lines in commits. Commit by path.
- Macro and `macrotext` limit: 255, measured with `#body` as today.
- Logic in `Controllers/`, interface in `Views/`, constants in `Data/`, strings in `Locales/enUS.lua` only.
- Comments only for a workaround or behaviour that isn't obvious.
- Saved variable shapes stay; new keys are additive.
- Do not use `Enum.TransmogSituation`.

## Review Focus

1. **A player on a non-English client who turned Rest Area on themselves.** Old versions recorded it as off because they couldn't find it. Removing a zone must not turn it off (Task 5).
2. **No mount macro and no mount key.** Nothing is printed about a key the player doesn't use (Task 3).
3. **A situation the client doesn't offer.** Nothing is switched on, saved or reset (Task 5).
4. **Accented or Cyrillic form names.** The druid macro still fits and stays whole (Task 2).
5. **A macro edited after the options were opened.** The tooltip shows its current length (Task 4).

---

### Task 1: Bring the branch up to date

**Files:** merge only.

- [ ] **Step 1:** `git merge main -m "Merge main into refine/code-and-ux"`. Expected: no conflicts.
- [ ] **Step 2:** `grep -n "Wild Holly" Data/Toys.lua` prints one line; `lua tests/run.lua` prints `176 passed, 0 failed`.

### Task 2: Modifiers that don't fit are left out one at a time

**Files:** Modify `Controllers/MountConditionals.lua`, `Controllers/Macro/Body.lua`, `Controllers/Macro/Mount.lua`; Test `tests/mount_conditionals_test.lua`, `tests/mount_macro_test.lua`

**Interfaces — Produces:**
- `Macro.MAX_BODY_LENGTH = 255` (replaces the local in `Body.lua`).
- `Conditionals.GetMacroLines(maxLength) -> text, leftOut`. `text` keeps its trailing newline, which counts toward `maxLength`. Without `maxLength` everything is kept. `leftOut` is a list of labels in list order, such as `"Alt: Blink"`: the localized condition label, `": "`, then the entry's name (`entry.name` for toys, otherwise the text used after `/cast`).
- `Conditionals.BuildFallingBody() -> body, leftOut`; `nil` when no falling entry is in effect. `SetFallingActive` uses it.
- `spec.leftOutModifiers` on the mount spec. `Macro.ComposeBody` copies it to `dropped.modifiers`.

- [ ] **Step 1: Write the failing tests** in `mount_conditionals_test.lua`

```lua
local function ThreeBlinks(extra)
    local list = {}
    for _, key in ipairs({"shift", "ctrl", "alt"}) do
        list[#list + 1] = {condition = key, kind = "spell", id = 1953, name = "Blink"}
    end
    list[#list + 1] = extra
    local w, Conditionals = Setup(list)
    w.knownSpells[1953], w.knownSpells[130] = true, true
    return w, Conditionals
end

T.test("modifiers that do not fit are left out last first", function()
    local _, Conditionals = ThreeBlinks()
    local text, leftOut = Conditionals.GetMacroLines(72)
    T.eq(text, "/cast [mod:shift]Blink;[mod:ctrl]Blink\n/stopmacro [mod:shift][mod:ctrl]\n")
    T.eq(table.concat(leftOut, ","), "Alt: Blink")
    text, leftOut = Conditionals.GetMacroLines(71)
    T.eq(text, "/cast [mod:shift]Blink\n/stopmacro [mod:shift]\n")
    T.eq(table.concat(leftOut, ","), "Ctrl: Blink,Alt: Blink")
    text, leftOut = Conditionals.GetMacroLines(10)
    T.eq(text, "")
    T.eq(#leftOut, 3)
end)

T.test("the falling body fits and keeps its ability", function()
    local name = string.rep("s", 200)
    local _, Conditionals = ThreeBlinks({condition = "falling", kind = "spell", id = 130, name = name})
    local body, leftOut = Conditionals.BuildFallingBody()
    T.eq(body, "/cast [mod:shift]Blink\n/stopmacro [mod:shift]\n/cast " .. name)
    T.eq(#leftOut, 2)
end)
```

- [ ] **Step 2: Write the failing tests** in `mount_macro_test.lua`: "class macros fit with a full set of modifiers". Use `SetupUpdate()` with the three Blink modifiers and `outfits`/`currentZoneOutfitID` as in the existing "summon line survives" test. For each case set the class, its option and the listed spell names, call `UpdateMacroForMount`, then assert on both the macro and the key binding.

| Case | Setup |
|---|---|
| Druid with Mount Form | `knownSpells[210053] = true` |
| Druid with Mount Form, Cyrillic | as above, with 768 "Облик кошки", 783 "Походный облик", 210053 "Облик скакуна" |
| Druid without Mount Form | none |
| Forever druid | `Features.DruidMountForm = false`, `shapeshiftForms = {5487, 1066, 768, 783}` |
| Shaman | 2645 named `string.rep("w", 60)` |
| Monk | 125883 named `string.rep("z", 60)` |

```lua
T.atMost(#body, 255, "length")
T.truthy(body:sub(-#classBody) == classBody, "class body is whole")
local _, casts = (body:match("/cast (%[mod:[^\n]+)") or ""):gsub("%[mod:", "")
local _, stops = (body:match("/stopmacro (%[mod:[^\n]+)") or ""):gsub("%[mod:", "")
T.eq(casts, stops, "every cast has its stop")
```

`classBody` is the matching `Macro.Get…MacroBody()`. For the first case also assert that the body contains `[mod:ctrl]Blink` and not `[mod:alt]`.

- [ ] **Step 3: Run** `lua tests/run.lua mount_` — the new tests fail.
- [ ] **Step 4: Implement** the interfaces. Drop from the end of the castable entries until the built text fits. `BuildMountSpec` passes `Macro.MAX_BODY_LENGTH - #action`; `BuildFallingBody` passes the same, less its own `/cast` line. `Conditionals.Add` keeps its 180 check on the unlimited text.
- [ ] **Step 5: Run** `lua tests/run.lua` — 0 failed. The existing "summon line survives long conditionals" test must pass unchanged.
- [ ] **Step 6: Commit** `fix: leave out mount modifiers one at a time when a macro is full`

### Task 3: Say what was left out

**Files:** Modify `Controllers/Macro/Body.lua`, `Controllers/Macro/Mount.lua`, `Controllers/Macro/Update.lua`, `Controllers/MountConditionals.lua`, `Locales/enUS.lua`; Test `tests/macro_core_test.lua`, `tests/mount_macro_test.lua`, `tests/outfit_update_macro_test.lua`

**Interfaces:**
- Consumes: `dropped.modifiers`, `BuildFallingBody` (Task 2).
- Produces: `Macro.WarnIfFull(name, dropped, playerLinesDropped, isBinding)`.

Exact strings: `"switching outfits"` and `"The %s key binding is full, so Fitter left out %s."`. Order in a message: modifiers, outfit, then the existing entries.

- [ ] **Step 1: Write the failing tests**

```lua
-- macro_core_test.lua
T.test("a full macro names the modifiers and the outfit switch", function()
    local w, Macro = Setup()
    Macro.WarnIfFull("Outfit Mount", {"outfit", "toys", modifiers = {"Ctrl: Blink", "Alt: Blink"}})
    Macro.WarnIfFull("Outfit Mount", {"outfit", "toys", modifiers = {"Ctrl: Blink", "Alt: Blink"}})
    T.eq(#w.printed, 1)
    T.contains(w.printed[1], "left out Ctrl: Blink, Alt: Blink, switching outfits, cosmetic toys.")
end)
```

In `mount_macro_test.lua`, using `SetupUpdate()` with 30 toys on outfit 7:

| Test | Setup | Expected `#w.printed` |
|---|---|---|
| "a full key binding is reported when there is no macro" | macro deleted, `CLICK FitterMountButton:LeftButton` bound | 1, containing `Summon Mount` and `key binding is full` |
| "an unused mount key is not reported" | macro deleted, nothing bound | 0 |
| "the macro and the key are not both reported" | macro present, key bound | 1, containing `macro is full` |

In `outfit_update_macro_test.lua`: the first and third rows again for `Update Outfit` and its binding.

In `mount_conditionals_test.lua`: "a full falling key is reported once", calling the falling report below twice with two modifiers left out and `state.mountLeftOutCount = 0`: 1 message. With `state.mountLeftOutCount = 2`: 0 messages.

- [ ] **Step 2: Run** `lua tests/run.lua` — the new tests fail.
- [ ] **Step 3: Implement.** The key is reported only when it is bound and no macro of that name exists. `UpdateMacroForMount` stores `ns.state.mountLeftOutCount` (add it to `State.lua`, default 0). `Conditionals.WarnFallingFull(leftOut)` reports the Summon Mount key only when `#leftOut` is greater than that count, since both lists drop from the same end. `SetFallingActive` calls it.
- [ ] **Step 4: Run** `lua tests/run.lua` — 0 failed.
- [ ] **Step 5: Commit** `feat: say when mount modifiers or the outfit switch do not fit`

### Task 4: Show the space used

**Files:** Modify `Views/Options/Macros.lua`, `Locales/enUS.lua`; Test `tests/options_test.lua`

**Interfaces — Produces:** each macro row's `tooltip` becomes a function returning text. Blizzard's `Settings.InitTooltip` calls it when the tooltip opens.

- [ ] **Step 1: Write the failing test**

```lua
T.test("a macro row's tooltip shows the space used", function()
    local w, fake = Setup()
    local row = FindInitializer(fake, "button", "Outfit Mount Macro")
    T.notContains(row.data.tooltip(), "of 255")
    w:AddMacro(w.ns.Macro.MOUNT_MACRO_NAME, string.rep("a", 212))
    T.contains(row.data.tooltip(), "\n\nUses 212 of 255 characters.")
    w.MacroAt(w.ns.Macro.MOUNT_MACRO_NAME).body = "/run FitM()"
    T.contains(row.data.tooltip(), "Uses 11 of 255 characters.")
end)
```

- [ ] **Step 2: Run** `lua tests/run.lua options_test` — fails.
- [ ] **Step 3: Implement** with `FindIndex(row)`, `GetMacroBody` and the string `"Uses %d of %d characters."`. A missing body counts as 0.
- [ ] **Step 4: Run** `lua tests/run.lua` — 0 failed.
- [ ] **Step 5: Commit** `feat: show how full each macro is in its tooltip`

### Task 5: Find zone situations by ID

**Files:** Modify `Data/Zones.lua`, `Controllers/Zones.lua`, `Controllers/Settings.lua`, `Controllers/CharacterExport.lua`, `Views/Transmog/ZoneSituations.lua`, `Views/Transmog/Zones.lua`, `tests/harness.lua`, `tests/run.lua`; Create `tests/zone_situations_test.lua`

**Interfaces — Produces:**
- `ns.Constants.SITUATION_IDS = {allLocations = 3, rest = 4, world = 5}`, with a comment that these are the live clients' values and `Enum.TransmogSituation` differs.
- `ns.Constants.DEFAULT_SITUATION_IDS`: set of 1, 3, 13, 18, 20, 32, 37 (the "All ..." options).
- `Zones.ForEachSituationOption(categoryData, fn)`: calls `fn(optionData, categoryIndex)`; accepts nil data.
- `Zones.FindSituationOption(categoryData, situationID) -> optionData | nil`.
- `Zones.GetSituationName(situation) -> string`: the game's option name, or `"Rest Area"` / `"World"`.
- `Settings.ClearUnreliableSituationBaselines()`, run in `Settings.Initialize` after `MigrateEmptyHearthstoneDefaults()`; marker `FitterCharacterSaved.SituationBaselinesByID`, added to `LOCAL_KEYS` in `CharacterExport.lua`.

- [ ] **Step 1:** add `env.GetLocale = function() return w.locale or "enUS" end` to the harness and `zone_situations_test` to `run.lua`.
- [ ] **Step 2: Write the failing tests.** The file's `Setup()` loads `Data/Zones.lua`, `Controllers/Zones.lua` and `Views/Transmog/ZoneSituations.lua` with `ns.UI_Transmog = {_s = {}, IsOffVendor = function() return false end}`. It fakes `C_TransmogOutfitInfo` with outfit 7 viewed, `active[situationID]` read by `GetOutfitSituation(option)`, pending updates applied to `active` on commit, and `enabledCalls` / `resetCalls` counters. Options: `{name = "Alle Orte", option = {situationID = 3}}`, `{name = "Erholungsgebiet", option = {situationID = 4}}`, `{name = "Welt", option = {situationID = 5}}`. Map 2393 is `rest`, 2395 is `world`.

| Test | Expected |
|---|---|
| "a city turns on Rest Area in another language" | `Zones = {2393}`, Auto Enable on: `active[4]` true, `SituationBaseline.rest == false` |
| "removing the last city turns it off again" | then `UpdateZoneSituation(2393, false)` with Auto Disable on: `active[4]` false, `active[3]` true, `resetCalls == 1` |
| "Rest Area the player turned on stays on" | `active[4]` true before adding: still true after removing |
| "the viewed outfit's state is cached in another language" | `active[5]` true: `ZoneSituationState.world == true`, `.rest == false` |
| "Uncheck all and Check all use the same IDs" | `ApplyBiomeSelection("all")` with both kinds shown: `active[4]` and `active[5]` true |
| "a situation the client lacks changes nothing" | option 4 removed: `enabledCalls == 0`, no commit, `SituationBaseline` holds no `rest` |
| "GetSituationName uses the game's name" | `"Erholungsgebiet"`; with option 4 removed, `"Rest Area"` |

- [ ] **Step 3: Write the failing tests** for the saved data, in `settings_test.lua`

```lua
T.test("baselines recorded by English name are cleared once on other clients", function()
    local w = T.NewWorld()
    w.locale = "deDE"
    w.env.FitterSaved = {}
    w.env.FitterCharacterSaved = {Outfit3 = {SituationBaseline = {rest = false}}}
    w.ns.Settings.ClearUnreliableSituationBaselines()
    T.eq(w.env.FitterCharacterSaved.Outfit3.SituationBaseline, nil)
    w.env.FitterCharacterSaved.Outfit3.SituationBaseline = {rest = false}
    w.ns.Settings.ClearUnreliableSituationBaselines()
    T.eq(w.env.FitterCharacterSaved.Outfit3.SituationBaseline.rest, false)
end)
```

and the same with `w.locale = "enUS"`, where the first call keeps the baseline.

- [ ] **Step 4: Run** `lua tests/run.lua` — the new tests fail.
- [ ] **Step 5: Implement.** Replace every name comparison and nested option loop in `ZoneSituations.lua` with the helpers. A missing option returns before `SetOutfitSituationsEnabled`, before a baseline is stored and before any commit; bulk selection skips only that kind. An option without a baseline is left alone when the zone is removed, as today. In `Zones.lua`, `targetName` becomes `ns.Zones.GetSituationName(situation)`.
- [ ] **Step 6: Run** `lua tests/run.lua` — 0 failed. `grep -nE '"(Rest Area|World|All Locations)"|\^All ' Views/Transmog/*.lua` prints nothing.
- [ ] **Step 7: Commit** `fix: zone situations work in every language`

### Task 6: Notes and hand-over

**Files:** `docs/superpowers/plans/2026-12-22-cleanup-release-checklist.md`; local only: `dev/MACRO_HARDENING.md`, `dev/11-16.md`, `dev/UX_REVIEW.md`, `dev/MIGRATIONS.md`

- [ ] **Step 1:** write the spec's seven in-game steps as a checkbox list with a Retail and a Forever column. Add: hover a macro row and compare the count with the Macro window; confirm the IDs with `/dump C_TransmogOutfitInfo.GetUISituationCategoriesAndOptions()`.
- [ ] **Step 2:** in the local notes, mark fixes on this branch as "2.16, not released". Add the Task 5 cleanup to `MIGRATIONS.md`.
- [ ] **Step 3:** `lua tests/run.lua` prints 0 failed; `luac -p` passes on every Lua file changed since `main`; `git status` is clean.
- [ ] **Step 4: Commit** the checklist: `docs: in-game checklist for 2.16`
