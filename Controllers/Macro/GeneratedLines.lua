local addonName, ns = ...

-- Saved variables stay on one computer while account macros follow the
-- account, so a macro can hold a body that Fitter wrote elsewhere. These
-- checks find the lines of such a body. They match the exact text Fitter
-- writes, because a line they claim by mistake is lost to the player.
local Macro = ns.Macro

local FISHING_SPELL_ID = 131474
local LEGACY_FISHING_SPELL_ID = 7620
local ASTRAL_RECALL_SPELL_ID = 556
local CLASS_STOP_LINE = "/stopmacro [flying,combat]"

-- The conditions of the class macros' /cast lines (see GetDruidMacroBody and
-- the functions after it), without the localized spell names.
local CLASS_CAST_CONDITIONS = {
    ["[indoors,noform:2];[swimming,noform:3][outdoors,noform:3]"] = true,
    ["[indoors,noform:2];[nocombat,outdoors,advflyable,noform:3][swimming,noform:3]"
        .. ";[outdoors,noform:3]"] = true,
    ["[noform:1]"] = true,
    ["[nochanneling]"] = true,
}
-- Forever's druid macro has one clause for each known form, in this order.
local FOREVER_FORM_ORDER = {indoors = 1, swimming = 2, outdoors = 3}

local function IsHearthstoneItem(itemID)
    if itemID == Macro.DEFAULT_HEARTHSTONE_ITEM_ID then return true end
    for _, entry in ipairs(ns.Constants.KNOWN_HEARTHSTONES or {}) do
        if entry.id == itemID or entry.createsItemID == itemID then return true end
    end
    for _, entry in ipairs(ns.Constants.HEARTHSTONE_CONDITIONS or {}) do
        if entry.id == itemID then return true end
    end
    return false
end

-- "/use [mod:shift] item:1; item:2": any number of modifier clauses, then one
-- without a condition. Astral Recall can stand in for an item, but not for all.
local function IsHearthstoneLine(line)
    local uses = line:match("^/use (.+)$")
    if not uses then return false end
    local usesItem, isLast = false, false
    for clause in (uses .. "; "):gmatch("(.-); ") do
        if isLast then return false end
        local action = clause:match("^%[mod:%a+%] (.+)$")
        if not action then
            action, isLast = clause, true
        end
        local itemID = tonumber(action:match("^item:(%d+)$"))
        if itemID and IsHearthstoneItem(itemID) then
            usesItem = true
        elseif action ~= Macro.SpellName(ASTRAL_RECALL_SPELL_ID, "Astral Recall") then
            return false
        end
    end
    return usesItem and isLast
end

-- Fitter writes one /use line, so a second one is the player's. That line can
-- be Astral Recall alone, which is not claimed because it names no item.
local function MarkHearthstoneLine(lines, found)
    local astralLine = "/use " .. Macro.SpellName(ASTRAL_RECALL_SPELL_ID, "Astral Recall")
    for index, line in ipairs(lines) do
        if line == astralLine then return end
        if IsHearthstoneLine(line) then
            found[index] = true
            return
        end
    end
end

local function IsFishingLine(line)
    return line == "/cast Fishing"
        or line == "/cast " .. Macro.SpellName(FISHING_SPELL_ID, "Fishing")
        or line == "/cast " .. Macro.SpellName(LEGACY_FISHING_SPELL_ID, "Fishing")
end

-- The conditions of each clause of a "/cast [condition]Name;[condition]Name"
-- line; nil for any other line, also one with a space before the name.
local function GetCastConditions(line)
    local clauses = line:match("^/cast (.+)$")
    if not clauses then return nil end
    local conditions = {}
    for clause in (clauses .. ";"):gmatch("(.-);") do
        local condition = clause:match("^(%[.*%])[^%[%]%s][^%[%]]*$")
        if not condition then return nil end
        conditions[#conditions + 1] = condition
    end
    return conditions
end

local function IsClassCast(line)
    local conditions = GetCastConditions(line)
    if not conditions then return false end
    if CLASS_CAST_CONDITIONS[table.concat(conditions, ";")] then return true end
    local previous = 0
    for _, condition in ipairs(conditions) do
        local order = FOREVER_FORM_ORDER[condition:match("^%[(%a+),noform:%d+%]$")]
        if not order or order <= previous then return false end
        previous = order
    end
    return true
end

-- Only a class macro's own stop line shows that the cast after it is Fitter's;
-- players use conditions such as [nochanneling] too.
local function MarkClassLines(lines, found)
    local castExpected = false
    for index, line in ipairs(lines) do
        if line == CLASS_STOP_LINE then
            found[index], castExpected = true, true
        elseif castExpected and IsClassCast(line) then
            found[index], castExpected = true, false
        end
    end
end

local ACTION_FUNCTIONS = {
    FitM = true, FitG = true, FitU = true,
    -- The names that older versions wrote.
    FitterMount = true, FitterGroundMount = true, FitterOutfitUpdate = true,
}

-- Fitter writes modifiers and hunter pet lines before the line that summons or
-- updates; the player's kept lines follow it. Returns the last index before
-- that line, or the last line when the summon is a /cast and there is none.
local function LastIndexBeforeAction(lines)
    for index, line in ipairs(lines) do
        if ACTION_FUNCTIONS[line:match("^%s*/run%s.*(Fit%a*)%(%)")] then return index - 1 end
    end
    return #lines
end

local function IsModifierStop(line, conditions)
    if line ~= "/stopmacro " .. table.concat(conditions) then return false end
    for _, condition in ipairs(conditions) do
        local known = false
        for _, entry in ipairs(ns.MountConditionals.CONDITIONS) do
            if entry.macro and condition == "[" .. entry.macro .. "]" then known = true end
        end
        if not known then return false end
    end
    return true
end

local function MarkModifierPairs(lines, found)
    if not ns.MountConditionals then return end
    for index = 2, LastIndexBeforeAction(lines) do
        local conditions = GetCastConditions(lines[index - 1])
        if conditions and IsModifierStop(lines[index], conditions) then
            found[index - 1], found[index] = true, true
        end
    end
end

-- stopsAfterDismiss is set for the mount macro, where a dismissal always has a
-- stop line; the Outfit Update macro dismisses without one.
local function MarkHunterPetLines(lines, found, stopsAfterDismiss)
    local names = ns.HunterPet and ns.HunterPet.GetMacroSpellNames
        and ns.HunterPet.GetMacroSpellNames()
    if not names then return end
    for index = 1, LastIndexBeforeAction(lines) do
        local line, nextLine = lines[index], lines[index + 1]
        if names.call[line:match("^/cast %[nopet%] (.+)$")] then
            found[index] = true
        elseif names.revive[line:match("^/cast %[@pet,dead%] (.+)$")] then
            found[index] = true
            if nextLine == "/stopmacro [@pet,dead]" then found[index + 1] = true end
        elseif names.dismiss[line:match("^/cast (.+)$")] then
            if not stopsAfterDismiss then
                found[index] = true
            elseif nextLine == "/stopmacro [pet]" then
                found[index], found[index + 1] = true, true
            end
        end
    end
end

local function MarkFishingLines(lines, found)
    for index, line in ipairs(lines) do
        if IsFishingLine(line) then found[index] = true end
    end
end

local MARKERS = {
    [Macro.MOUNT_MACRO_NAME] = function(lines, found)
        MarkModifierPairs(lines, found)
        MarkClassLines(lines, found)
        MarkHunterPetLines(lines, found, true)
    end,
    [Macro.OUTFIT_UPDATE_MACRO_NAME] = MarkHunterPetLines,
    [Macro.HEARTHSTONE_MACRO_NAME] = MarkHearthstoneLine,
    [Macro.FISHING_MACRO_NAME] = MarkFishingLines,
}

-- Returns the indexes, as a set, of the lines Fitter wrote on another setup.
-- lines is the whole macro, since some lines only count beside another one.
function Macro.FindGeneratedLines(macroName, lines)
    local found = {}
    local mark = MARKERS[macroName]
    if mark then mark(lines, found) end
    return found
end
