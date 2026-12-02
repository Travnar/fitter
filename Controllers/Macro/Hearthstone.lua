local addonName, ns = ...

local Macro = ns.Macro
local ASTRAL_RECALL_SPELL_ID = 556

local function GetAstralRecallIcon()
    return C_Spell.GetSpellTexture(ASTRAL_RECALL_SPELL_ID)
        or Macro.HEARTHSTONE_MACRO_ICON
end

local function IsAstralRecallFallbackEnabled()
    local playerClass = ns.state and ns.state.playerClass
    if not playerClass then
        local _, detectedClass = UnitClass("player")
        playerClass = detectedClass
    end
    return playerClass == "SHAMAN"
        and FitterSaved
        and FitterSaved.AstralRecallFallback
end

local function IsHearthstoneOnCooldown(itemID)
    local startTime, duration = C_Item.GetItemCooldown(itemID)
    return startTime and duration and startTime > 0 and duration > 0
        and (startTime + duration) > GetTime()
end

-- Some toys only create a bag item that does the teleport. Use that item
-- once it exists, so the toy is pressed only to create it.
local function ResolveCreatedHearthstone(itemID)
    for _, entry in ipairs(ns.Constants.KNOWN_HEARTHSTONES) do
        if entry.id == itemID then
            local createdID = entry.createsItemID
            if createdID
                and C_Item.GetItemCount(createdID, false, false, false) > 0 then
                return createdID
            end
            break
        end
    end
    return itemID
end

local function GetHearthstoneAction(itemID)
    itemID = ResolveCreatedHearthstone(itemID)
    if IsAstralRecallFallbackEnabled()
        and IsHearthstoneOnCooldown(itemID) then
        return "Astral Recall"
    end
    return "item:" .. itemID
end

local function GetDefaultBody(showTooltip)
    local action = "Hearthstone"
    if IsAstralRecallFallbackEnabled()
        and IsHearthstoneOnCooldown(Macro.DEFAULT_HEARTHSTONE_ITEM_ID) then
        action = "Astral Recall"
    end
    return (showTooltip and "#showtooltip\n" or "") .. "/use " .. action
end

function Macro.IsHearthstoneRaceEligible(entry)
    if not entry or not entry.races then return true end
    for _, raceID in ipairs(entry.races) do
        local info = C_CreatureInfo.GetRaceInfo(raceID)
        if info and info.clientFileString == ns.state.playerRace then return true end
    end
    return false
end

local function HasDefaultHearthstone()
    return C_Item.GetItemCount(Macro.DEFAULT_HEARTHSTONE_ITEM_ID, false, false, false) > 0
end

local function GetRandomAvailableHearthstone()
    local available = {}
    if HasDefaultHearthstone() then
        available[#available + 1] = Macro.DEFAULT_HEARTHSTONE_ITEM_ID
    end
    for _, entry in ipairs(ns.Constants.KNOWN_HEARTHSTONES) do
        if not entry.baseItem
            and Macro.IsHearthstoneRaceEligible(entry)
            and PlayerHasToy(entry.id) then
            available[#available + 1] = entry.id
        end
    end
    if #available == 0 then return nil end
    return available[math.random(#available)]
end

local function GetRandomSelectedHearthstone(data)
    local selected = ns.Settings.GetSelectedHearthstones(data)
    if not selected or #selected == 0 then return nil end

    local usable = {}
    for _, itemID in ipairs(selected) do
        if itemID == Macro.DEFAULT_HEARTHSTONE_ITEM_ID then
            if HasDefaultHearthstone() then
                usable[#usable + 1] = itemID
            end
        elseif PlayerHasToy(itemID) then
            usable[#usable + 1] = itemID
        end
    end
    if #usable == 0 then return nil end
    return usable[math.random(#usable)]
end

local function ResolveHearthstoneMacro()
    local showTooltip = Macro.ShouldShowHearthstoneTooltip()
    local body = GetDefaultBody(showTooltip)
    local icon = Macro.HEARTHSTONE_MACRO_ICON
    if IsAstralRecallFallbackEnabled()
        and IsHearthstoneOnCooldown(Macro.DEFAULT_HEARTHSTONE_ITEM_ID) then
        icon = GetAstralRecallIcon()
    end
    if not C_TransmogOutfitInfo then return body, icon end

    local activeOutfitID = C_TransmogOutfitInfo.GetActiveOutfitID()
    if (not activeOutfitID or activeOutfitID <= 0) and FitterCharacterSaved then
        activeOutfitID = FitterCharacterSaved.LastActiveOutfitID
    end
    if activeOutfitID and activeOutfitID > 0 and FitterCharacterSaved then
        FitterCharacterSaved.LastActiveOutfitID = activeOutfitID
    end
    local data = activeOutfitID and activeOutfitID > 0 and FitterCharacterSaved
        and ns.Settings.GetOutfitData(activeOutfitID)
    local selected = ns.Settings.GetSelectedHearthstones(data)
    local hasExplicitSelection = selected and #selected > 0
    if not hasExplicitSelection then
        icon = Macro.HEARTHSTONE_MACRO_ICON
        body = body:gsub("^#showtooltip\n", "")
    end
    local itemID = GetRandomSelectedHearthstone(data)

    -- With no usable selection, choose from every eligible Hearthstone.
    if not itemID or itemID == 0 then
        itemID = GetRandomAvailableHearthstone()
    end

    if not itemID then return body, icon end

    local itemIcon
    if itemID == Macro.DEFAULT_HEARTHSTONE_ITEM_ID then
        itemIcon = C_Item.GetItemIconByID(itemID)
    else
        itemIcon = select(3, C_ToyBox.GetToyInfo(itemID))
    end

    local uses = {}
    local modifierTeleports = {}
    for _, condition in ipairs({
        {key = "ShiftHearthstoneCondition", macro = "mod:shift"},
        {key = "CtrlHearthstoneCondition", macro = "mod:ctrl"},
        {key = "AltHearthstoneCondition", macro = "mod:alt"},
    }) do
        local conditionItemID = FitterSaved and FitterSaved[condition.key]
        if type(conditionItemID) == "number" and PlayerHasToy(conditionItemID) then
            uses[#uses + 1] = "[" .. condition.macro .. "] "
                .. GetHearthstoneAction(conditionItemID)
        elseif type(conditionItemID) == "string" then
            local action = ns.GuildCloak
                and ns.GuildCloak.GetMacroAction(conditionItemID)
                or ns.Housing and ns.Housing.GetMacroAction(conditionItemID)
            if action then
                modifierTeleports[#modifierTeleports + 1] = action:gsub(
                    "^/click ", "/click [" .. condition.macro .. "] ")
                modifierTeleports[#modifierTeleports + 1] =
                    "/stopmacro [" .. condition.macro .. "]"
            end
        end
    end
    uses[#uses + 1] = GetHearthstoneAction(itemID)
    local tooltip = showTooltip and hasExplicitSelection
        and "#showtooltip\n" or ""
    local useLine = "/use " .. table.concat(uses, "; ")
    if #modifierTeleports > 0 then
        body = tooltip .. table.concat(modifierTeleports, "\n")
            .. "\n" .. useLine
    else
        body = tooltip .. useLine
    end
    if not hasExplicitSelection then
        -- Empty means random, but its presentation should
        -- remain stable across bag, cooldown, and outfit macro refreshes.
        icon = Macro.HEARTHSTONE_MACRO_ICON
    elseif IsAstralRecallFallbackEnabled()
        and IsHearthstoneOnCooldown(ResolveCreatedHearthstone(itemID)) then
        icon = GetAstralRecallIcon()
    elseif showTooltip then
        icon = itemIcon or 134400
    else
        icon = itemIcon or icon
    end
    return body, icon
end

function Macro.UpdateHearthstone()
    if InCombatLockdown() then return end
    Macro.MigrateLegacyNames()

    local index = GetMacroIndexByName(Macro.HEARTHSTONE_MACRO_NAME)
    local rawBody, icon = ResolveHearthstoneMacro()
    local body = rawBody
    if index ~= 0 then
        body = Macro.ApplyPreservation(Macro.HEARTHSTONE_MACRO_NAME, rawBody, "LastHearthstoneMacroBody")
        local _, currentIcon = GetMacroInfo(index)
        if GetMacroBody(index) ~= body or currentIcon ~= icon then
            EditMacro(index, Macro.HEARTHSTONE_MACRO_NAME, icon, body)
        end
    end
    if ns.HearthstoneButton then
        local keybindBody = rawBody:gsub("^#showtooltip[^\n]*\n", "")
        if ns.HearthstoneButton:GetAttribute("macrotext") ~= keybindBody then
            ns.HearthstoneButton:SetAttribute("macrotext", keybindBody)
        end
    end
end

-- Item cooldowns only alter the hearthstone macro when a Shaman uses the
-- Astral Recall fallback. Ignore this noisy event otherwise, and coalesce
-- bursts when the feature is active.
function Macro.OnBagCooldownUpdate()
    local state = ns.state
    if state.playerClass == "SHAMAN"
        and FitterSaved
        and FitterSaved.AstralRecallFallback
        and not state.hearthstoneCooldownTimer then
        state.hearthstoneCooldownTimer = C_Timer.NewTimer(0.1, function()
            state.hearthstoneCooldownTimer = nil
            Macro.UpdateHearthstone()
        end)
    end
end

function Macro.EnsureHearthstone()
    if InCombatLockdown() then return end
    Macro.MigrateLegacyNames()

    local index = GetMacroIndexByName(Macro.HEARTHSTONE_MACRO_NAME)
    if index ~= 0 then
        Macro.UpdateHearthstone()
        return
    end

    if GetNumMacros() >= Macro.MAX_ACCOUNT_MACROS then return end
    local body = (Macro.ShouldShowHearthstoneTooltip() and "#showtooltip\n" or "") .. "/use Hearthstone"
    CreateMacro(Macro.HEARTHSTONE_MACRO_NAME, Macro.HEARTHSTONE_MACRO_ICON, body, nil)
    if FitterCharacterSaved then
        FitterCharacterSaved.LastHearthstoneMacroBody = body
    end
    if ns.HearthstoneButton then
        ns.HearthstoneButton:SetAttribute("macrotext", body)
    end
    Macro.UpdateHearthstone()
end
