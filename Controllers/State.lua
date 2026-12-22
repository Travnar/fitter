local _, ns = ...

ns.state = {
    nextMountToSummon = nil,
    wasSubmerged = nil,
    waterExitGraceUntil = 0,
    wasMounted = false,
    soarCooldownTimer = nil,
    currentZoneMapID = nil,
    currentZoneOutfitID = nil,
    loaded = false,
    playerClass = nil,
    playerRace = nil,
    wasStealthed = false,
    zoneUpdateTimer = nil,
    outfitUpdateCooldownTimer = false,
    toyMacroRefreshTimer = nil,
    hearthstoneCooldownTimer = nil,
    macroRefreshPending = false,
    transmogInitTimer = nil,
    worldGeneration = 0,
    viewedOutfitGeneration = 0,
    displayedOutfitGeneration = 0,
    mountGeneration = 0,
    outfitMacroGeneration = 0,
    zoneGeneration = 0,
    hunterPetRefreshTimer = nil,
    mountLeftOutCount = 0,
    featureEvents = {},
}

function ns.Print(message)
    print("|cff00ff00Fitter:|r " .. message)
end

-- Macros cannot be edited in combat; PLAYER_REGEN_ENABLED rebuilds them when
-- this is set.
function ns.MarkMacroRefreshPending()
    ns.state.macroRefreshPending = true
end

-- Tells the player, once per combat, that a change they made reaches the
-- macros when combat ends.
function ns.NotifyCombatDeferral()
    if ns.state.combatDeferralNotified then return end
    ns.state.combatDeferralNotified = true
    ns.Print(ns.L["Fitter will update your macros when combat ends."])
end

function ns.ClearCombatDeferral()
    ns.state.combatDeferralNotified = false
end

-- Runs fn now, or marks the macro refresh pending when in combat.
function ns.RunOutOfCombat(fn, ...)
    if InCombatLockdown() then
        ns.MarkMacroRefreshPending()
        return false
    end
    fn(...)
    return true
end
