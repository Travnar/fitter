# Condition naming cleanup — design

## Intent

"Condition" means four different things in Fitter today. A player who sees one of these names should know which feature it means, and the tutorial should be able to explain each one without saying "not that kind of condition".

## Names

| Feature | Today | New name |
|---|---|---|
| Zones, holidays and activities that apply an outfit | Conditions page and slot | **Conditions**, unchanged |
| Events that make an emote play | "Conditions:" / "Emote Conditions" | **Triggers:** / **Emote Triggers** |
| Use another ability, toy or mount while Shift/Ctrl/Alt is held, falling, in combat, indoors or swimming | Mount conditionals | **Mount Modifiers** |
| Which teleport the hearthstone macro uses while Shift/Ctrl/Alt is held | Shift / Ctrl / Alt Condition | **Hearthstone Modifiers** |

Inside a mount modifier, the thing chosen (Shift, Falling, Combat…) is the **modifier**; what it uses is the ability, toy or mount.

## Goals, non-goals, anti-goals

- Goal: every player-facing use of "condition" or "conditional" outside the Conditions page names its own feature.
- Non-goal: renaming code. Modules, files, functions and fields (`MountConditionals`, the emote `conditions` field, `ShiftHearthstoneCondition` and so on) keep their names.
- Non-goal: any change in behaviour or layout. No new headings.
- Anti-goal: changing saved setting names. Existing players' mount modifiers and hearthstone choices must survive the update untouched.

## Approaches

- **A. Player-facing text only** (chosen): labels, tooltips, popups, errors, tutorial, README and the four locale files. Low risk; the code's names no longer match the UI.
- B. Text plus code renames (saved names kept, with lookups from old names). The code would read like the UI, but about a dozen renamed files and functions across controllers, views, tests and the toc add risk that only shows in game.
- Renaming saved settings was ruled out: it would drop players' settings on update unless migrated, and no player sees those names.

## Exact wording (enUS)

Emotes
- "Conditions:" → "Triggers:" (emote button tooltip header)
- "Emote Conditions" → "Emote Triggers" (tutorial step title)

Mount Modifiers
- "Condition" (add popup field) → "Modifier"
- "Select a condition" → "Select a modifier"; "Choose a condition." → "Choose a modifier."
- "Add a Character Condition" → "Add a Character Mount Modifier"
- "Add an Account Wide Condition" and "Add an Account Condition" → "Add an Account Wide Mount Modifier"
- "Current Character Conditionals" → "Character Mount Modifiers"; "Current Account Conditionals" → "Account Wide Mount Modifiers"
- "Manage Conditionals" → "Manage Mount Modifiers"; "No conditionals added" → "No mount modifiers added"
- "Remove the conditional |cffffd200%s|r?" → "Remove the mount modifier |cffffd200%s|r?"
- "That condition already has an ability or item." → "That modifier already has an ability or item."
- "Too many conditionals to fit in the mount macro." → "Too many mount modifiers to fit in the mount macro."
- "Choose a condition and an ability or item." → "Choose a modifier and an ability or item."
- "…used while a condition is met." → "…used while a modifier is active."
- "Applies to every character. A character's own conditional for the same condition takes priority, …" → "Applies to every character. A character's own mount modifier for the same modifier takes priority, …"
- Tutorial: "Mount Conditionals" → "Mount Modifiers"; its body reworded the same way ("A mount modifier makes Fitter's mount action use … while a modifier is active: holding Shift, Ctrl or Alt, falling, in combat, indoors or swimming."; "This dropdown lists your mount modifiers"); the Fitter tab overview "sets up mount conditionals" → "sets up mount modifiers".

Hearthstone Modifiers
- Options rows under the existing Hearthstones heading: "%s Condition:" → "%s Modifier:" (Shift, Ctrl, Alt)
- Row tooltip title: "%s Condition" → "%s Modifier"
- The phrase "Hearthstone Modifiers" appears only in the README; no on-screen heading is added.

README (UTF-16 LE with BOM, CRLF — keep the encoding)
- "## Conditionals" → "## Mount Modifiers", bullets reworded to match.
- Emote bullets: "Choose conditions such as…" → "Choose triggers such as…"; "match a condition" → "match a trigger".
- Hearthstone bullet: "Choose a Shift, Ctrl or Alt Condition…" → "Choose a Shift, Ctrl or Alt Hearthstone Modifier…"
- "## Conditions" section unchanged.

## Constraints

- Locale keys are the English text, so changed strings change their keys in `Locales/enUS.lua` and at every `L[...]` that uses them; old keys are removed from all four locale files.
- esMX, ruRU and zhCN get every changed string translated in each file's existing style; locale files stay CRLF.
- Lua 5.1; the test suite stays green.

## Left to the builder

- Translations' exact wording.
- Any other enUS string found to say "condition" or "conditional" about emotes, mount modifiers or hearthstones gets the same treatment; strings about the Conditions page stay.
