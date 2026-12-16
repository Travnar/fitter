-- Changes the player makes in combat reach the macros once combat ends.
local T = require("harness")

local function Setup()
    local w = T.NewWorld()
    w.env.FitterSaved = {}
    w.env.FitterCharacterSaved = {}
    w.inCombat = true
    w.env.InCombatLockdown = function() return w.inCombat end
    return w, w.ns
end

T.test("the combat notice prints once per combat", function()
    local w, ns = Setup()
    ns.NotifyCombatDeferral()
    ns.NotifyCombatDeferral()
    T.eq(#w.printed, 1)
    ns.ClearCombatDeferral()
    ns.NotifyCombatDeferral()
    T.eq(#w.printed, 2)
end)
