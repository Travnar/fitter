-- Loadouts.lua: applying a loadout or shared outfit to an outfit.
local T = require("harness")

local function Setup()
    local w = T.NewWorld()
    w.env.FitterSaved = {}
    w.env.FitterCharacterSaved = {}
    w.inCombat = false
    w.env.InCombatLockdown = function() return w.inCombat end
    return w, w.ns
end

-- Loads the loadouts view with the parts of the transmog window it calls.
local function LoadLoadouts(w)
    local ns, calls = w.ns, {}
    local function Record(name) return function() calls[#calls + 1] = name end end
    local UI = {_s = {}}
    function UI:GetViewedOutfitID() return 3 end
    function UI:GetActiveOutfitID() return 3 end
    function UI:UpdateMountIcons() end
    function UI:UpdateTitleDropdown() end
    ns.UI_Transmog = UI
    ns.Fitter = {RefreshFeatureEvents = function() end}
    ns.Zones = {RefreshCache = function() end}
    ns.Pet = {Apply = Record("pet")}
    ns.OutfitConfiguration = {
        Apply = function() return {}, {} end,
        DescribeSkipped = function() return nil end,
    }
    ns.Macro = {
        UpdateForCurrentState = Record("mount"),
        UpdateHearthstone = Record("hearthstone"),
        UpdateOutfitUpdateMacro = Record("update"),
    }
    w.env.StaticPopupDialogs = {}
    w.env.PlaySound = function() end
    w.env.SOUNDKIT = {}
    w:Load({"Views/Transmog/Loadouts.lua"})
    return UI, calls
end

T.test("applying a loadout in combat marks the macro refresh pending", function()
    local w, ns = Setup()
    w.inCombat = true
    local UI, calls = LoadLoadouts(w)
    UI:ApplyOutfitConfiguration({}, 3)
    T.eq(#calls, 0)
    T.truthy(ns.state.macroRefreshPending, "macro refresh pending")
    T.eq(#w.printed, 1)
end)

T.test("applying a loadout out of combat updates the macros now", function()
    local w, ns = Setup()
    w.inCombat = false
    local UI, calls = LoadLoadouts(w)
    UI:ApplyOutfitConfiguration({}, 3)
    T.eq(table.concat(calls, ","), "pet,mount,hearthstone,update")
    T.falsy(ns.state.macroRefreshPending, "macro refresh pending")
end)

T.test("applying a loadout says what it left out", function()
    local w = Setup()
    local UI = LoadLoadouts(w)
    w.ns.OutfitConfiguration.Apply = function() return {}, {}, {missing = 1, taken = 0} end
    w.ns.OutfitConfiguration.DescribeSkipped = function() return "Left out 1 item." end
    UI:ApplyOutfitConfiguration({}, 3)
    T.eq(#w.printed, 1)
    T.contains(w.printed[1], "Left out 1 item.")
end)
