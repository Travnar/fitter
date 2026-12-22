local addonName, ns = ...

local Macro = {}
ns.Macro = Macro

-- Constants (exposed for sub-modules)
Macro.MOUNT_MACRO_NAME = "Outfit Mount"
Macro.MOUNT_MACRO_ICON = 1769015
Macro.HEARTHSTONE_MACRO_NAME = "Outfit Hearth"
Macro.HEARTHSTONE_MACRO_ICON = 134414
Macro.DEFAULT_HEARTHSTONE_ITEM_ID = 6948
Macro.MAX_ACCOUNT_MACROS = 120
Macro.MAX_CHARACTER_MACROS = 18
Macro.OUTFIT_UPDATE_MACRO_NAME = "Outfit Update"
Macro.OUTFIT_UPDATE_MACRO_ICON = 4624566
Macro.OUTFIT_SETTINGS_MACRO_NAME = "Outfit Window"
Macro.OUTFIT_SETTINGS_MACRO_ICON = 1602705
Macro.FISHING_MACRO_NAME = "Outfit Fishing"
Macro.FISHING_MACRO_ICON = 134400
Macro.SIT_MACRO_NAME = "Outfit Sit"
Macro.SIT_MACRO_ICON = 135805

-- Macro names used through 2.5.2.
local LEGACY_MACRO_NAMES = {
    ["FitterMount"] = Macro.MOUNT_MACRO_NAME,
    ["FitterHearthstone"] = Macro.HEARTHSTONE_MACRO_NAME,
    ["Fitter Update"] = Macro.OUTFIT_UPDATE_MACRO_NAME,
}

local function FindIndexInRange(name, first, last)
    for i = first, last do
        if GetMacroInfo(i) == name then return i end
    end
end

local function MacroNameExistsInRange(name, first, last)
    return FindIndexInRange(name, first, last) ~= nil
end

-- Indexes of the account macro and the character macro with this name; each
-- is nil when there is none.
function Macro.FindIndexes(name)
    local numAccount, numCharacter = GetNumMacros()
    return FindIndexInRange(name, 1, numAccount),
        FindIndexInRange(name, Macro.MAX_ACCOUNT_MACROS + 1,
            Macro.MAX_ACCOUNT_MACROS + numCharacter)
end

-- scope: "account", "character", or nil for either.
function Macro.Exists(name, scope)
    local numAccount, numCharacter = GetNumMacros()
    if scope ~= "character" and MacroNameExistsInRange(name, 1, numAccount) then
        return true
    end
    return scope ~= "account" and MacroNameExistsInRange(name,
        Macro.MAX_ACCOUNT_MACROS + 1, Macro.MAX_ACCOUNT_MACROS + numCharacter)
end

-- Renames legacy macros in place so action bar placement and player edits
-- carry over. Renaming re-sorts the macro list, so the scan restarts after
-- each rename. A legacy macro is left alone if its scope (account or
-- character) already has one with the new name.
function Macro.MigrateLegacyNames()
    if Macro.legacyNamesMigrated or InCombatLockdown() or Macro.IsEditorOpen() then return end
    local renamed
    repeat
        renamed = false
        local numAccount, numCharacter = GetNumMacros()
        local ranges = {
            { 1, numAccount },
            { Macro.MAX_ACCOUNT_MACROS + 1, Macro.MAX_ACCOUNT_MACROS + numCharacter },
        }
        for _, range in ipairs(ranges) do
            for i = range[1], range[2] do
                local name, icon, body = GetMacroInfo(i)
                local newName = name and LEGACY_MACRO_NAMES[name]
                if newName and not MacroNameExistsInRange(newName, range[1], range[2]) then
                    EditMacro(i, newName, icon, body)
                    renamed = true
                    break
                end
            end
            if renamed then break end
        end
    until not renamed
    Macro.legacyNamesMigrated = true
end

local CAT_FORM_SPELL_ID = 768
local TRAVEL_FORM_SPELL_ID = 783
local MOUNT_FORM_SPELL_ID = 210053
local AQUATIC_FORM_SPELL_ID = 1066
local GHOST_WOLF_SPELL_ID = 2645
local ZEN_FLIGHT_SPELL_ID = 125883

-- /cast only accepts the client's localized spell name, so class macro bodies
-- are built on demand; the English name is a fallback if the lookup fails.
local function SpellName(spellID, fallback)
    local info = C_Spell.GetSpellInfo(spellID)
    return (info and info.name) or fallback
end
Macro.SpellName = SpellName

-- On Forever, form numbers follow the stance bar, which grows as forms are
-- learned, so each form's number is looked up when the macro is built.
local function GetFormIndex(spellID)
    for i = 1, GetNumShapeshiftForms() do
        if select(4, GetShapeshiftFormInfo(i)) == spellID then return i end
    end
end

local FOREVER_DRUID_FORMS = {
    {condition = "indoors", spellID = CAT_FORM_SPELL_ID, fallback = "Cat Form"},
    {condition = "swimming", spellID = AQUATIC_FORM_SPELL_ID, fallback = "Aquatic Form"},
    {condition = "outdoors", spellID = TRAVEL_FORM_SPELL_ID, fallback = "Travel Form"},
}

-- Identifies the known forms and their numbers, so the macro is only rebuilt
-- when they change.
function Macro.GetDruidFormLayout()
    local parts = {}
    for _, form in ipairs(FOREVER_DRUID_FORMS) do
        parts[#parts + 1] = tostring(GetFormIndex(form.spellID) or 0)
    end
    return table.concat(parts, ",")
end

local function GetForeverDruidMacroBody()
    local clauses = {}
    for _, form in ipairs(FOREVER_DRUID_FORMS) do
        local index = GetFormIndex(form.spellID)
        if index then
            clauses[#clauses + 1] = "[" .. form.condition .. ",noform:" .. index .. "]"
                .. SpellName(form.spellID, form.fallback)
        end
    end
    local body = "/stopmacro [flying,combat]\n/run FitM()"
    if #clauses > 0 then
        body = body .. "\n/cast " .. table.concat(clauses, ";")
    end
    return body
end

function Macro.GetDruidMacroBody()
    if not ns.Features.DruidMountForm then return GetForeverDruidMacroBody() end
    local travel = SpellName(TRAVEL_FORM_SPELL_ID, "Travel Form")
    local head = "/stopmacro [flying,combat]\n"
        .. "/run FitM()\n"
        .. "/cast [indoors,noform:2]" .. SpellName(CAT_FORM_SPELL_ID, "Cat Form") .. ";"
    -- Mount Form comes from a tome, so without it Travel Form covers every
    -- outdoor case.
    if not IsPlayerSpell(MOUNT_FORM_SPELL_ID) then
        return head .. "[swimming,noform:3][outdoors,noform:3]" .. travel
    end
    return head
        .. "[nocombat,outdoors,advflyable,noform:3][swimming,noform:3]" .. travel .. ";"
        .. "[outdoors,noform:3]" .. SpellName(MOUNT_FORM_SPELL_ID, "Mount Form")
end

function Macro.GetShamanMacroBody()
    return "/stopmacro [flying,combat]\n"
        .. "/run FitM()\n"
        .. "/cast [noform:1]" .. SpellName(GHOST_WOLF_SPELL_ID, "Ghost Wolf")
end

function Macro.GetMonkMacroBody()
    return "/stopmacro [flying,combat]\n"
        .. "/run FitM()\n"
        .. "/cast [nochanneling]" .. SpellName(ZEN_FLIGHT_SPELL_ID, "Zen Flight")
end

-- Account macros are shared by every character, so the body Fitter last wrote
-- to one is remembered account-wide; only the character Outfit Update macro
-- keeps its record per character.
local CHARACTER_STORAGE_KEYS = {LastCharacterOutfitUpdateMacroBody = true}

function Macro.GetLastGenerated(storageKey)
    if CHARACTER_STORAGE_KEYS[storageKey] then
        return FitterCharacterSaved and FitterCharacterSaved[storageKey]
    end
    local bodies = FitterSaved and FitterSaved.LastMacroBodies
    return bodies and bodies[storageKey]
end

function Macro.SetLastGenerated(storageKey, body)
    if CHARACTER_STORAGE_KEYS[storageKey] then
        if not FitterCharacterSaved then FitterCharacterSaved = {} end
        FitterCharacterSaved[storageKey] = body
    elseif FitterSaved then
        FitterSaved.LastMacroBodies = FitterSaved.LastMacroBodies or {}
        FitterSaved.LastMacroBodies[storageKey] = body
    end
end

-- Older versions kept every record per character, so one can belong to
-- another character's version of a shared macro. It is trusted only while the
-- macro still holds it word for word.
local function GetRecord(storageKey, currentBody)
    local record = Macro.GetLastGenerated(storageKey)
    if record or CHARACTER_STORAGE_KEYS[storageKey] then return record end
    local legacy = FitterCharacterSaved and FitterCharacterSaved[storageKey]
    if legacy and currentBody:find(legacy, 1, true) then return legacy end
end

local function GetUserAdditions(macroName, storageKey, index)
    index = index or GetMacroIndexByName(macroName)
    if not index or index == 0 then return nil end
    local currentBody = GetMacroBody(index)
    if not currentBody then return nil end
    local lastGenerated = GetRecord(storageKey, currentBody)
    if not lastGenerated or currentBody == lastGenerated then return nil end

    -- Try to find the last-generated body as a contiguous substring
    local startIdx, endIdx = currentBody:find(lastGenerated, 1, true)
    if startIdx then
        local prefix = currentBody:sub(1, startIdx - 1)
        local suffix = currentBody:sub(endIdx + 1)
        local additions = prefix .. suffix
        if additions ~= "" then return additions end
        return nil
    end

    -- Fallback: line-based diff
    local generatedSet, missing = {}, 0
    for line in lastGenerated:gmatch("[^\n]+") do
        generatedSet[line] = (generatedSet[line] or 0) + 1
        missing = missing + 1
    end
    local lines, recorded = {}, {}
    for line in currentBody:gmatch("[^\n]+") do
        lines[#lines + 1] = line
        if generatedSet[line] and generatedSet[line] > 0 then
            generatedSet[line] = generatedSet[line] - 1
            missing = missing - 1
            recorded[#lines] = true
        end
    end
    -- With every recorded line still there, the rest was put between them by
    -- the player. Otherwise the macro can hold a body from another computer.
    local generated = missing > 0 and Macro.FindGeneratedLines(macroName, lines) or {}
    local additions = {}
    for index, line in ipairs(lines) do
        if not recorded[index] and not generated[index] then
            table.insert(additions, line)
        end
    end
    if #additions > 0 then
        return "\n" .. table.concat(additions, "\n")
    end
    return nil
end

local function IsGeneratedToyUseLine(line)
    local toyID = line:match("^%s*/use%s+item:(%d+)%s*$")
    return toyID and ns.Toy and ns.Toy.IsCatalogToy(tonumber(toyID)) == true
end

-- Blizzard's Macro window can save an older generated body back over a newer
-- one, so a line Fitter writes itself is never kept as a player edit.
-- Only the kinds of line Fitter writes into that macro count, so the player
-- can still add, say, their own #showtooltip to the Outfit Update macro.
local GENERATED_LINES = {
    [Macro.MOUNT_MACRO_NAME] = {
        tooltip = function() return Macro.ShouldShowMountTooltip() end,
        outfit = true, run = true, toys = true,
    },
    [Macro.OUTFIT_UPDATE_MACRO_NAME] = {outfit = true, run = true, toys = true},
    [Macro.HEARTHSTONE_MACRO_NAME] = {
        tooltip = function() return Macro.ShouldShowHearthstoneTooltip() end,
    },
    [Macro.FISHING_MACRO_NAME] = {tooltip = true, outfit = true},
    [Macro.SIT_MACRO_NAME] = {outfit = true, run = true},
}

local function IsGeneratedLine(macroName, line)
    local kinds = GENERATED_LINES[macroName]
    if not kinds then return false end
    if line:match("^%s*#showtooltip") then
        return kinds.tooltip == true or (kinds.tooltip and kinds.tooltip()) or false
    end
    return (kinds.outfit and line:match("^%s*/outfit%s+!?%d+%s*$") ~= nil)
        or (kinds.run and line:match("^%s*/run%s.*Fit%a*%(%)") ~= nil)
        or (kinds.toys and (line:match("^%s*/cancelaura%s") ~= nil
            or IsGeneratedToyUseLine(line)))
        or false
end

local function CleanPreservedAdditions(macroName, additions)
    if not additions then return nil end

    local filtered = {}
    for line in additions:gmatch("[^\n]+") do
        if not IsGeneratedLine(macroName, line) then
            table.insert(filtered, line)
        end
    end

    if #filtered == 0 then return nil end
    local text = table.concat(filtered, "\n")
    if additions:sub(1, 1) == "\n" then
        return "\n" .. text
    end
    return text
end

-- index selects one macro when an account and a character macro share the name.
function Macro.GetUserAdditionsLength(macroName, storageKey, index)
    if not FitterSaved or FitterSaved.RemoveMacroChangesOnUpdate then return 0 end
    local additions = CleanPreservedAdditions(macroName,
        GetUserAdditions(macroName, storageKey, index))
    if not additions then return 0 end
    -- +1 for the newline separator that ApplyPreservation inserts
    return #additions + 1
end

function Macro.ApplyPreservation(macroName, newBody, storageKey, index)
    local generated = newBody:sub(1, 255)
    local additions
    if FitterSaved and not FitterSaved.RemoveMacroChangesOnUpdate then
        additions = CleanPreservedAdditions(macroName,
            GetUserAdditions(macroName, storageKey, index))
    end
    Macro.SetLastGenerated(storageKey, generated)
    if not additions then return generated end

    local separator = ""
    if additions:sub(1, 1) ~= "\n" and generated:sub(-1) ~= "\n" then
        separator = "\n"
    end
    local available = 255 - #generated - #separator
    if available <= 0 then return generated, true end
    local preserved = additions:sub(1, available)
    local cut = #additions > available
    if cut then
        -- Never leave a partial command at the end of a truncated macro.
        preserved = preserved:match("^(.*)\n[^\n]*$") or ""
    end
    if preserved == "" then return generated, cut end
    return generated .. separator .. preserved, cut
end

local function GetOutfitPosition(outfitID)
    if not outfitID or not C_TransmogOutfitInfo or not C_TransmogOutfitInfo.GetOutfitsInfo then
        return nil
    end
    local outfits = C_TransmogOutfitInfo.GetOutfitsInfo()
    if not outfits then return nil end
    for index, info in ipairs(outfits) do
        if info and info.outfitID == outfitID then
            -- The array can include event entries such as Trial of Style, so its
            -- index is not necessarily the number accepted by /outfit.
            return info.playerFacingOutfitIndex or index
        end
    end
    return nil
end

function Macro.GetOutfitMacroPrefix(outfitID)
    outfitID = outfitID or ns.state.currentZoneOutfitID
    if not outfitID or not C_TransmogOutfitInfo then return "" end

    local activeOutfitID = C_TransmogOutfitInfo.GetActiveOutfitID
        and C_TransmogOutfitInfo.GetActiveOutfitID()
    if activeOutfitID and activeOutfitID == outfitID then return "" end

    if activeOutfitID and C_TransmogOutfitInfo.IsLockedOutfit
        and C_TransmogOutfitInfo.IsLockedOutfit(activeOutfitID) then
        return ""
    end

    local position = GetOutfitPosition(outfitID)
    if not position then return "" end
    return "/outfit " .. position .. "\n"
end

function Macro.ShouldShowMountTooltip()
    return not FitterSaved or FitterSaved.ShowTooltipMount ~= false
end

function Macro.ShouldShowHearthstoneTooltip()
    return not FitterSaved or FitterSaved.ShowTooltipHearthstone ~= false
end

function Macro.IsDruidMacroEnabled()
    return FitterSaved
        and FitterSaved.UseDruidMacro
        and ns.state.playerClass == "DRUID"
end

function Macro.IsShamanMacroEnabled()
    return FitterSaved
        and FitterSaved.UseShamanMacro
        and ns.state.playerClass == "SHAMAN"
end

function Macro.IsMonkMacroEnabled()
    return ns.Features.MonkMacro
        and FitterSaved
        and FitterSaved.UseMonkMacro
        and ns.state.playerClass == "MONK"
end

-- Lua check, positive and negative macro modifiers for the modifier keys set
-- to the Ground Mount conditional; nil when there are none.
function Macro.GetModifierCondition()
    if not ns.MountConditionals then return nil end
    local checks, mods = {}, {}
    for _, condition in ipairs(ns.MountConditionals.GetGroundModifiers()) do
        checks[#checks + 1], mods[#mods + 1] = condition.check, condition.key
    end
    if #checks == 0 then return nil end
    local positive = table.concat(mods, "][mod:")
    local negativeParts = {}
    for _, mod in ipairs(mods) do negativeParts[#negativeParts + 1] = "nomod:" .. mod end
    return table.concat(checks, "or"), positive, table.concat(negativeParts, ",")
end

function Macro.UpdateForCurrentState()
    if InCombatLockdown() then
        ns.MarkMacroRefreshPending()
        return
    end
    Macro.MigrateLegacyNames()
    ns.state.nextMountToSummon = ns.Mount.SelectNext(false, ns.GetMountOutfitID())
    Macro.UpdateMacroForMount(ns.state.nextMountToSummon)
    Macro.UpdateOutfitUpdateMacro()
end

-- Returns the macro index, creating the macro if needed; nil when it cannot
-- be created.
function Macro.EnsureOutfitSettings()
    Macro.MigrateLegacyNames()
    local index = GetMacroIndexByName(Macro.OUTFIT_SETTINGS_MACRO_NAME)
    if index and index > 0 then return index end
    if InCombatLockdown() or GetNumMacros() >= Macro.MAX_ACCOUNT_MACROS then
        return nil
    end
    CreateMacro(Macro.OUTFIT_SETTINGS_MACRO_NAME,
        Macro.OUTFIT_SETTINGS_MACRO_ICON, "/run FitO()", nil)
    index = GetMacroIndexByName(Macro.OUTFIT_SETTINGS_MACRO_NAME)
    return index and index > 0 and index or nil
end

function Macro.RebuildForCurrentCharacter()
    if InCombatLockdown() then return end

    Macro.MigrateLegacyNames()
    Macro.UpdateHearthstone()
    Macro.UpdateActivities()
    Macro.UpdateForCurrentState()
end
