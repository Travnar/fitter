# Condition Naming Cleanup Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rename the player-facing text for emote conditions, mount conditionals and hearthstone conditions to Triggers, Mount Modifiers and Hearthstone Modifiers, leaving the Conditions page as is.

**Architecture:** Text-only change. Locale keys are the English text, so each renamed string changes its key in `Locales/enUS.lua`, at every `L[...]` that uses it, and in the controller's error return values; esMX/ruRU/zhCN swap the old key for the new one with a translation; the README is reworded. No code identifiers or saved-variable names change.

**Tech Stack:** WoW addon Lua (5.1), custom test harness `tests/run.lua`.

**Spec:** `docs/superpowers/specs/2026-12-15-condition-naming-design.md`

## Global Constraints

- Every old → new string is listed in the spec's "Exact wording (enUS)" section; use those values verbatim.
- Do not rename modules, files, functions, fields or saved-variable keys (`MountConditionals`, the emote `conditions` field, `ShiftHearthstoneCondition`, `FitterSaved.MountConditionals`, …).
- No layout or behaviour change; no new headings.
- Strings about the Conditions page (zones, holidays, activities) keep "condition".
- Old keys are removed from all four locale files; no orphaned or duplicated keys.
- Locale files stay CRLF. `README.md` stays UTF-16 LE with BOM and CRLF.
- Lua 5.1; `lua tests/run.lua` stays green (124 passing at base); `luac -p` clean on every touched Lua file.
- Commits: no Co-Authored-By or Claude attribution lines; stage explicit paths.

## Review Focus

1. A controller error string (`Controllers/MountConditionals.lua` returns plain keys that the view looks up with `L[err]`) renamed in enUS but not in the controller → the player sees the raw English key in non-English clients, or vice versa. Both sides must change together.
2. A renamed key left in one translation file under its old name → that locale silently falls back to English. Every translation file must carry the new key.
3. A string that mentions the Conditions page renamed by mistake (e.g. "Condition Types", "Choosing Conditions", the slot tooltip "Conditions") → the page loses its name. Those stay.
4. README re-encoded as UTF-8 or LF → the file shows garbled on GitHub/CurseForge.
5. Shared phrasing between the add popup title and its tooltip (both use "Add a Character …" / "Add an Account Wide …") renamed in one place only.

---

### Task 1: Rename enUS strings and every use

**Files:**
- Modify: `Locales/enUS.lua`
- Modify: `Views/Transmog/Emotes.lua` (~439), `Views/Transmog/MountConditionals.lua` (~162, 264, 307-310, 326, 368-373, 392, 397, 430, 437), `Views/Options/AccountWide.lua` (~244, 257), `Views/Options/Options.lua` (~267, 307), `Views/Transmog/Tutorial.lua` (~171, 189, 202-203)
- Modify: `Controllers/MountConditionals.lua` (~467, 475, 488 error returns; the header comment at ~5 may stay)

**Interfaces:**
- Produces: the new enUS keys from the spec, used by Task 2's translations.

- [ ] **Step 1: Replace each old enUS string with its new text** per the spec's wording list. "Add an Account Wide Condition" and "Add an Account Condition" both become "Add an Account Wide Mount Modifier": keep one entry. Reword the tutorial body ("A mount conditional makes …") and the Fitter tab overview ("… sets up mount conditionals.") as the spec says, keeping the rest of each sentence.

- [ ] **Step 2: Update every `L[...]` and controller return** to the new keys (the file:line list above is from base; grep to be sure).

- [ ] **Step 3: Verify no old key remains**

Run: `grep -rn -i "conditional\|\"Condition\"\|a condition\|%s Condition\|\"Conditions:\"\|Emote Conditions\|Account Condition\|Character Condition\|That condition" --include=*.lua Views Controllers Locales/enUS.lua`
Expected: only code identifiers (`Conditionals.`, `MountConditionals`, `condition =`, `GetConditionLabel`, comments), the Conditions-page strings, and nothing else that a player sees.

- [ ] **Step 4: Syntax and suite**

Run: `luac -p` on each touched file, then `lua tests/run.lua`
Expected: no syntax errors; `124 passed, 0 failed`.

- [ ] **Step 5: Commit**

```bash
git add Locales/enUS.lua Views/Transmog/Emotes.lua Views/Transmog/MountConditionals.lua Views/Options/AccountWide.lua Views/Options/Options.lua Views/Transmog/Tutorial.lua Controllers/MountConditionals.lua
git commit -m "feat: triggers, mount modifiers and hearthstone modifiers names"
```

### Task 2: Translations and README

**Files:**
- Modify: `Locales/esMX.lua`, `Locales/ruRU.lua`, `Locales/zhCN.lua`
- Modify: `README.md`

**Interfaces:**
- Consumes: Task 1's new enUS keys.

- [ ] **Step 1: In each translation file, replace every old key Task 1 renamed** with the new key and a translation in that file's style (use the file's existing words for "mount", "modifier"/Shift-key wording and "trigger" where it has them). Remove the old keys. Strings that file never translated stay untranslated.

- [ ] **Step 2: Verify keys line up**

Run: for each of esMX/ruRU/zhCN, every key Task 1 removed from enUS is absent, and every key Task 1 added to enUS that has an old counterpart in that file is present.
Expected: no old keys; no missing new keys; no duplicate keys.

- [ ] **Step 3: Reword README** as the spec's README list says. Convert with `iconv -f UTF-16 -t UTF-8`, edit, convert back with `iconv -f UTF-8 -t UTF-16LE` plus the BOM; confirm `file README.md` output and the first two bytes match the original.

- [ ] **Step 4: Syntax and suite**

Run: `luac -p Locales/*.lua`, then `lua tests/run.lua`
Expected: clean; `124 passed, 0 failed`.

- [ ] **Step 5: Commit**

```bash
git add Locales/esMX.lua Locales/ruRU.lua Locales/zhCN.lua README.md
git commit -m "docs: translations and readme for new feature names"
```

In game (author): the emote tooltip shows "Triggers:"; the add popup, Fitter tab rows and Options account section say Mount Modifier(s); the hearthstone rows read "Shift Modifier:"; the tutorial's emote and mount steps use the new names; errors in the add popup read with "modifier"; check one non-English client.
