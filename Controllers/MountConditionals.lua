local addonName, ns = ...
local L = ns.L

-- Abilities, toys and mounts that the mount macro and key binding use instead
-- of the normal mount while a condition is met. Entries are saved per character
-- and account wide; a character entry overrides an account entry for the same
-- condition.
local Conditionals = {}
ns.MountConditionals = Conditionals

-- Conditions with a macro conditional are evaluated by the game at click time
-- (and so work in combat). There is no [falling] conditional, so Falling is
-- polled with IsFalling() and swaps the key binding's macrotext out of combat.
Conditionals.CONDITIONS = {
    {key = "shift", label = "Shift", macro = "mod:shift", check = "IsShiftKeyDown()"},
    {key = "ctrl", label = "Ctrl", macro = "mod:ctrl", check = "IsControlKeyDown()"},
    {key = "alt", label = "Alt", macro = "mod:alt", check = "IsAltKeyDown()"},
    {key = "falling", label = "Falling"},
    {key = "combat", label = "Combat", macro = "combat"},
    {key = "indoors", label = "Indoors", macro = "indoors"},
    {key = "swimming", label = "Swimming", macro = "swimming"},
}

local CONDITION_BY_KEY = {}
for _, condition in ipairs(Conditionals.CONDITIONS) do
    CONDITION_BY_KEY[condition.key] = condition
end

local SCOPES = {"character", "account"}

-- Keeps room in the 255-character macro for the mount summon itself.
local MAX_MACRO_LINES_LENGTH = 180

-- Jumps also report IsFalling(); raise this to ignore short jumps.
local FALL_DELAY = 0.01

local G99_BREAKNECK_SPELL_ID = 1215279
-- Zone abilities are only known inside their zone, so they are allowed anyway.
local ZONE_SPELLS = {[G99_BREAKNECK_SPELL_ID] = true}

function Conditionals.GetConditionLabel(key)
    local condition = CONDITION_BY_KEY[key]
    return condition and condition.label or key
end

function Conditionals.GetList(scope)
    if scope == "account" then
        if not FitterSaved then return {} end
        FitterSaved.MountConditionals = FitterSaved.MountConditionals or {}
        return FitterSaved.MountConditionals
    end
    if not FitterCharacterSaved then return {} end
    FitterCharacterSaved.MountConditionals = FitterCharacterSaved.MountConditionals or {}
    return FitterCharacterSaved.MountConditionals
end

local function IsKnownSpell(spellID)
    return ZONE_SPELLS[spellID] or IsPlayerSpell(spellID)
        or (IsSpellKnownOrOverridesKnown and IsSpellKnownOrOverridesKnown(spellID))
end

local function FindZoneSpell(name)
    local lowered = name:lower()
    for spellID in pairs(ZONE_SPELLS) do
        local info = C_Spell.GetSpellInfo(spellID)
        if info and info.name and info.name:lower() == lowered then return info end
    end
    return nil
end

local function SpellEntry(spell)
    local info = C_Spell.GetSpellInfo(spell)
        or (type(spell) == "string" and FindZoneSpell(spell))
    if not info or not info.spellID or not IsKnownSpell(info.spellID) then return nil end
    return {kind = "spell", id = info.spellID, name = info.name, icon = info.iconID}
end

local function MountEntry(mountID)
    local name, _, icon, _, _, _, _, _, _, _, isCollected =
        C_MountJournal.GetMountInfoByID(mountID)
    if not name or not isCollected then return nil end
    return {kind = "mount", id = mountID, name = name, icon = icon}
end

local function ToyEntry(itemID)
    if not itemID or not PlayerHasToy or not PlayerHasToy(itemID) then return nil end
    local _, name, icon = C_ToyBox.GetToyInfo(itemID)
    return {kind = "toy", id = itemID, name = name or string.format(L["Toy %d"], itemID), icon = icon}
end

local function FindMountByName(name)
    local lowered = name:lower()
    for _, mountID in ipairs(C_MountJournal.GetMountIDs() or {}) do
        local mountName = C_MountJournal.GetMountInfoByID(mountID)
        if mountName and mountName:lower() == lowered then
            local entry = MountEntry(mountID)
            if entry then return entry end
        end
    end
    return nil
end

local function MountFromSpellEntry(spellID)
    local mountID = C_MountJournal.GetMountFromSpell
        and C_MountJournal.GetMountFromSpell(spellID)
    return mountID and MountEntry(mountID) or nil
end

-- Summons the ground mount selected for the current outfit (FitG).
local function GroundEntry()
    return {kind = "ground", name = "Ground Mount", icon = 132261}
end

Conditionals.G99_BREAKNECK_SPELL_ID = G99_BREAKNECK_SPELL_ID
Conditionals.Entry = {
    Spell = SpellEntry,
    Mount = MountEntry,
    Toy = ToyEntry,
    Ground = GroundEntry,
}

-- Lookups for each type, by numeric ID and by name.
local RESOLVERS = {
    spell = {
        id = SpellEntry,
        name = SpellEntry,
    },
    toy = {
        id = ToyEntry,
        name = function(name) return ToyEntry(C_Item.GetItemInfoInstant(name)) end,
    },
    mount = {
        -- Mount journal IDs first, then the mount's summon spell ID.
        id = function(id) return MountEntry(id) or MountFromSpellEntry(id) end,
        name = FindMountByName,
    },
}

-- Resolves user input (a name or an ID) to a known spell, collected mount or
-- owned toy. kind is "spell", "toy", "mount" or "ground"; "auto" or nil tries
-- each type. Returns nil when nothing on this character matches.
function Conditionals.Resolve(input, kind)
    if kind == "ground" then return GroundEntry() end
    input = input and input:match("^%s*(.-)%s*$") or ""
    if input == "" then return nil end

    local id = tonumber(input)
    local resolver = RESOLVERS[kind]
    if resolver then
        if id then return resolver.id(id) end
        return resolver.name(input)
    end

    if id then
        return ToyEntry(id)
            or MountFromSpellEntry(id)
            or SpellEntry(id)
            or MountEntry(id)
    end
    return FindMountByName(input) or SpellEntry(input)
        or RESOLVERS.toy.name(input)
end

-- Account-wide entries may name abilities or toys this character lacks.
local function IsUsable(entry)
    if entry.kind == "spell" then
        return entry.id and IsKnownSpell(entry.id)
    elseif entry.kind == "toy" then
        return ToyEntry(entry.id) ~= nil
    elseif entry.kind == "mount" then
        return entry.id and MountEntry(entry.id) ~= nil
    end
    return entry.kind == "ground"
end

-- The entries in effect on this character: character entries first, then
-- account entries for conditions the character has not claimed.
local function GetEffectiveList()
    local list, claimed = {}, {}
    for _, scope in ipairs(SCOPES) do
        for _, entry in ipairs(Conditionals.GetList(scope)) do
            if not claimed[entry.condition] and CONDITION_BY_KEY[entry.condition]
                and IsUsable(entry) then
                claimed[entry.condition] = true
                list[#list + 1] = entry
            end
        end
    end
    return list
end

-- The text after /cast for an entry. /cast also uses items, so toys use item:ID.
local function ActionText(entry)
    if entry.kind == "toy" then
        return "item:" .. entry.id
    elseif entry.kind == "mount" then
        local _, spellID = C_MountJournal.GetMountInfoByID(entry.id)
        local info = spellID and C_Spell.GetSpellInfo(spellID)
        return (info and info.name) or entry.name
    end
    local info = C_Spell.GetSpellInfo(entry.id)
    return (info and info.name) or entry.name
end

local function BuildMacroLines(entries, count)
    if count == 0 then return "" end
    local casts, stops = {}, {}
    for index = 1, count do
        local entry = entries[index]
        local condition = CONDITION_BY_KEY[entry.condition]
        casts[index] = "[" .. condition.macro .. "]" .. ActionText(entry)
        stops[index] = "[" .. condition.macro .. "]"
    end
    return "/cast " .. table.concat(casts, ";") .. "\n"
        .. "/stopmacro " .. table.concat(stops) .. "\n"
end

local function EntryLabel(entry)
    local name = entry.kind == "toy" and entry.name or ActionText(entry)
    return L[Conditionals.GetConditionLabel(entry.condition)] .. ": " .. name
end

-- Lines placed ahead of the mount summon in the mount macro and key binding.
-- Entries that do not fit in maxLength are left out last first; the second
-- return value labels them.
function Conditionals.GetMacroLines(maxLength)
    local entries = {}
    for _, entry in ipairs(GetEffectiveList()) do
        -- Ground Mount entries are handled by FitM()/FitG() further down the macro.
        if CONDITION_BY_KEY[entry.condition].macro and entry.kind ~= "ground" then
            entries[#entries + 1] = entry
        end
    end

    local count = #entries
    local text = BuildMacroLines(entries, count)
    while maxLength and count > 0 and #text > maxLength do
        count = count - 1
        text = BuildMacroLines(entries, count)
    end

    local leftOut = {}
    for index = count + 1, #entries do
        leftOut[#leftOut + 1] = EntryLabel(entries[index])
    end
    return text, leftOut
end

-- Modifier keys ("shift", "ctrl", "alt") set to summon the outfit's ground mount.
function Conditionals.GetGroundModifiers()
    local modifiers = {}
    for _, entry in ipairs(GetEffectiveList()) do
        if entry.kind == "ground" and CONDITION_BY_KEY[entry.condition].check then
            modifiers[#modifiers + 1] = CONDITION_BY_KEY[entry.condition]
        end
    end
    return modifiers
end

function Conditionals.IsGroundModifierHeld()
    for _, condition in ipairs(Conditionals.GetGroundModifiers()) do
        if (condition.key == "shift" and IsShiftKeyDown())
            or (condition.key == "ctrl" and IsControlKeyDown())
            or (condition.key == "alt" and IsAltKeyDown()) then
            return true
        end
    end
    return false
end

local function GetFallingEntry()
    for _, entry in ipairs(GetEffectiveList()) do
        if entry.condition == "falling" then return entry end
    end
    return nil
end

-- The key binding's macrotext while falling, and the modifiers left out of it;
-- nil when no falling entry is in effect.
function Conditionals.BuildFallingBody()
    local entry = GetFallingEntry()
    if not entry then return nil end
    local cast = "/cast " .. ActionText(entry)
    local lines, leftOut = Conditionals.GetMacroLines(ns.Macro.MAX_BODY_LENGTH - #cast)
    return lines .. cast, leftOut
end

-- Reports only when falling leaves out more modifiers than the mount key
-- usually does. The message then lists everything the falling key leaves out.
function Conditionals.WarnFallingFull(leftOut)
    if #leftOut <= ns.state.mountLeftOutCount
        or not GetBindingKey(ns.Macro.MOUNT_BINDING) then return end
    ns.Macro.WarnIfFull(L["Summon Mount"], {modifiers = leftOut}, nil, true)
end

local active = false
local fallingSince = nil

local watcher = CreateFrame("Frame")
watcher:Hide()

local function SetFallingActive(value)
    if InCombatLockdown() or not ns.MountButton then return end
    local body, leftOut
    if value then
        body, leftOut = Conditionals.BuildFallingBody()
        if not body then return end
        Conditionals.WarnFallingFull(leftOut)
    else
        body = ns.state.mountButtonBody or "/run FitM()"
    end
    if ns.MountButton:GetAttribute("macrotext") ~= body then
        ns.MountButton:SetAttribute("macrotext", body)
    end
    active = value
end

watcher:SetScript("OnUpdate", function()
    local wantActive = false
    if IsFalling() then
        local now = GetTime()
        fallingSince = fallingSince or now
        -- A fall while mounted keeps the key binding's dismount behaviour.
        wantActive = now - fallingSince >= FALL_DELAY and not IsMounted()
    else
        fallingSince = nil
    end
    if wantActive ~= active then SetFallingActive(wantActive) end
end)

function Conditionals.IsFallingActive()
    return active
end

-- Re-applies the conditionals to the macro, key binding and falling watcher.
function Conditionals.Refresh()
    if GetFallingEntry() then
        watcher:Show()
    else
        watcher:Hide()
        fallingSince = nil
        if active then SetFallingActive(false) end
    end
    if InCombatLockdown() then
        ns.MarkMacroRefreshPending()
    elseif ns.Macro and ns.state.loaded then
        ns.Macro.UpdateForCurrentState()
    end
end

-- Returns true on success, or false and an error message.
function Conditionals.Add(scope, conditionKey, entry)
    local condition = CONDITION_BY_KEY[conditionKey]
    if not condition or not entry then
        return false, "Choose a modifier and an ability or item."
    end
    if entry.kind == "ground" and not condition.check then
        return false, "Ground Mount can only be used with Shift, Ctrl or Alt."
    end
    local list = Conditionals.GetList(scope)
    for _, existing in ipairs(list) do
        if existing.condition == conditionKey then
            return false, "That modifier already has an ability or item."
        end
    end

    list[#list + 1] = {
        condition = conditionKey,
        kind = entry.kind,
        id = entry.id,
        name = entry.name,
        icon = entry.icon,
    }
    if #Conditionals.GetMacroLines() > MAX_MACRO_LINES_LENGTH then
        list[#list] = nil
        return false, "Too many mount modifiers to fit in the mount macro."
    end

    Conditionals.Refresh()
    return true
end

function Conditionals.Remove(scope, entry)
    local list = Conditionals.GetList(scope)
    for index, existing in ipairs(list) do
        if existing == entry then
            table.remove(list, index)
            break
        end
    end
    Conditionals.Refresh()
end

-- Converts the former account-wide Shift/Ctrl/Alt mount dropdowns into
-- account-wide conditionals. A setting whose mount cannot be found yet is left
-- in place and retried on the next login.
local function MigrateLegacyModifierConditions()
    if not FitterSaved then return end
    local legacyGround = FitterSaved.GroundMountModifier
    if legacyGround and legacyGround ~= "None" then
        FitterSaved[legacyGround .. "MountCondition"] = "Ground Mount"
    end
    FitterSaved.GroundMountModifier = nil

    local renamed = ns.Constants.RENAMED_MOUNT_CONDITIONS or {}
    local list = Conditionals.GetList("account")
    for _, data in ipairs({{"Shift", "shift"}, {"Ctrl", "ctrl"}, {"Alt", "alt"}}) do
        local key = data[1] .. "MountCondition"
        local value = renamed[FitterSaved[key]] or FitterSaved[key]
        local entry
        if value == "Ground Mount" then
            entry = GroundEntry()
        elseif value == "G-99 Breakneck" then
            entry = SpellEntry(G99_BREAKNECK_SPELL_ID)
        elseif value and value ~= "None" then
            entry = FindMountByName(value)
        end
        if entry then
            local claimed = false
            for _, existing in ipairs(list) do
                if existing.condition == data[2] then claimed = true end
            end
            if not claimed then
                entry.condition = data[2]
                list[#list + 1] = entry
            end
        end
        if entry or not value or value == "None" then FitterSaved[key] = nil end
    end
end

watcher:RegisterEvent("PLAYER_LOGIN")
watcher:SetScript("OnEvent", function()
    MigrateLegacyModifierConditions()
    Conditionals.Refresh()
end)
