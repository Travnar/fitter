-- Views/Transmog/ZoneSituations.lua: situations are found by ID, so the fake
-- client names its options in German.
local T = require("harness")

local CITY, OUTDOORS = 2393, 2395
local ALL_LOCATIONS, REST, WORLD = 3, 4, 5

local function Setup()
    local w = T.NewWorld()
    w.locale = "deDE"
    w.active, w.pending = {}, {}
    w.enabledCalls, w.resetCalls, w.commits = 0, 0, 0
    w.locations = {
        {name = "Alle Orte", id = ALL_LOCATIONS},
        {name = "Erholungsgebiet", id = REST},
        {name = "Welt", id = WORLD},
    }
    w.others = {}

    function w:RemoveLocation(id)
        for i, location in ipairs(self.locations) do
            if location.id == id then table.remove(self.locations, i) return end
        end
    end

    local function Category(options)
        local optionData = {}
        for _, option in ipairs(options) do
            optionData[#optionData + 1] = {name = option.name,
                value = w.active[option.id] == true,
                option = {situationID = option.id}}
        end
        return {groupData = {{optionData = optionData}}}
    end

    local env = w.env
    env.C_Map = {GetMapInfo = function() end}
    env.C_TransmogOutfitInfo = {
        GetCurrentlyViewedOutfitID = function() return 7 end,
        GetUISituationCategoriesAndOptions = function()
            return {Category(w.locations), Category(w.others)}
        end,
        GetOutfitSituation = function(option) return w.active[option.situationID] == true end,
        UpdatePendingSituation = function(option, value)
            w.pending[option.situationID] = value
        end,
        CommitPendingSituations = function()
            w.commits = w.commits + 1
            for id, value in pairs(w.pending) do w.active[id] = value end
            w.pending = {}
        end,
        SetOutfitSituationsEnabled = function() w.enabledCalls = w.enabledCalls + 1 end,
        ResetOutfitSituations = function() w.resetCalls = w.resetCalls + 1 end,
    }
    env.PlaySound = function() end
    env.SOUNDKIT = {}
    env.tDeleteItem = function(list, value)
        for i = #list, 1, -1 do
            if list[i] == value then table.remove(list, i) end
        end
    end
    env.FitterSaved = {AutoEnableZoneSituations = true, AutoDisableZoneSituations = true}
    env.FitterCharacterSaved = {}

    w.ns.UI_Transmog = {
        _s = {zonesSelectedBiomes = {}, zonesSelectedExpansions = {},
            zonesSelectedContinents = {}},
        IsOffVendor = function() return false end,
        RefreshZonesList = function() end,
        UpdateMountIcons = function() end,
    }
    w:Load({"Data/Defaults.lua", "Data/Zones.lua", "Controllers/Zones.lua",
        "Views/Transmog/ZoneSituations.lua"})
    w.ns.Zones.RefreshCache = function() end

    w:SetOutfit(7, {Zones = {}})
    w.data = env.FitterCharacterSaved.Outfit7
    return w, w.ns.UI_Transmog
end

local function Add(w, UI, mapID)
    w.data.Zones[#w.data.Zones + 1] = mapID
    UI:UpdateZoneSituation(mapID, true)
end

local function Remove(w, UI, mapID)
    w.env.tDeleteItem(w.data.Zones, mapID)
    UI:UpdateZoneSituation(mapID, false)
end

T.test("a city turns on Rest Area in another language", function()
    local w, UI = Setup()
    Add(w, UI, CITY)
    T.eq(w.active[REST], true)
    T.eq(w.data.SituationBaseline.rest, false)
end)

T.test("removing the last city turns it off again", function()
    local w, UI = Setup()
    Add(w, UI, CITY)
    Remove(w, UI, CITY)
    T.eq(w.active[REST], false)
    T.eq(w.active[ALL_LOCATIONS], true)
    T.eq(w.resetCalls, 1)
end)

T.test("Rest Area the player turned on stays on", function()
    local w, UI = Setup()
    w.active[REST] = true
    Add(w, UI, CITY)
    Remove(w, UI, CITY)
    T.eq(w.active[REST], true)
    T.eq(w.commits, 0)
    T.eq(w.resetCalls, 0)
end)

T.test("another chosen situation keeps situations on", function()
    local w, UI = Setup()
    w.others = {{name = "Im Kampf", id = 14}}
    w.active[14] = true
    Add(w, UI, CITY)
    Remove(w, UI, CITY)
    T.eq(w.active[REST], false)
    T.eq(w.resetCalls, 0)
end)

T.test("an \"All\" option does not keep situations on", function()
    local w, UI = Setup()
    w.others = {{name = "Alle Bewegungen", id = 13}}
    w.active[13] = true
    Add(w, UI, CITY)
    Remove(w, UI, CITY)
    T.eq(w.resetCalls, 1)
end)

T.test("the viewed outfit's state is cached in another language", function()
    local w, UI = Setup()
    w.active[WORLD] = true
    UI:CacheViewedZoneSituations()
    local state = w.env.FitterCharacterSaved.Outfit7.ZoneSituationState
    T.eq(state.world, true)
    T.eq(state.rest, false)
end)

T.test("Uncheck all and Check all use the same IDs", function()
    local w, UI = Setup()
    UI:ApplyBiomeSelection("all")
    T.eq(w.active[REST], true)
    T.eq(w.active[WORLD], true)
    UI:ApplyBiomeSelection("uncheck")
    T.eq(w.active[REST], false)
    T.eq(w.active[WORLD], false)
    T.eq(w.active[ALL_LOCATIONS], true)
end)

-- Zones assigned without a record of the situation, as before Auto Enable was
-- turned on.
local OTHER_CITY = 2339

T.test("Rest Area Fitter turns on for a later city turns off with the last", function()
    local w, UI = Setup()
    w.data.Zones = {CITY}
    Add(w, UI, OTHER_CITY)
    T.eq(w.active[REST], true)
    T.eq(w.data.SituationBaseline.rest, false)
    for _, mapID in ipairs({CITY, OTHER_CITY}) do
        T.eq(w.active[REST], true)
        w.env.tDeleteItem(w.data.Zones, mapID)
        UI:TryDisableZoneSituation(mapID, 7)
    end
    T.eq(w.active[REST], false)
end)

T.test("a later city leaves Rest Area the player turned on unrecorded", function()
    local w, UI = Setup()
    w.active[REST] = true
    w.data.Zones = {CITY}
    Add(w, UI, OTHER_CITY)
    T.eq(w.data.SituationBaseline, nil)
end)

T.test("an existing record is kept when Fitter turns the situation on", function()
    local w, UI = Setup()
    w.data.Zones = {CITY}
    w.data.SituationBaseline = {rest = true}
    Add(w, UI, OTHER_CITY)
    T.eq(w.active[REST], true)
    T.eq(w.data.SituationBaseline.rest, true)
end)

T.test("Check all records what it turns on beside earlier zones", function()
    local w, UI = Setup()
    w.data.Zones = {CITY, OUTDOORS}
    w.active[WORLD] = true
    UI:ApplyBiomeSelection("all")
    T.eq(w.active[REST], true)
    T.eq(w.data.SituationBaseline.rest, false)
    T.eq(w.data.SituationBaseline.world, nil)
    UI:ApplyBiomeSelection("uncheck")
    T.eq(w.active[REST], false)
    T.eq(w.active[WORLD], true)
end)

T.test("Check all skips only the situation the client lacks", function()
    local w, UI = Setup()
    w:RemoveLocation(REST)
    UI:ApplyBiomeSelection("all")
    T.eq(w.active[REST], nil)
    T.eq(w.active[WORLD], true)
    T.eq(w.data.SituationBaseline.rest, nil)
    T.eq(w.data.SituationBaseline.world, false)
end)

T.test("a situation the client lacks changes nothing", function()
    local w, UI = Setup()
    w:RemoveLocation(REST)
    Add(w, UI, CITY)
    T.eq(w.enabledCalls, 0)
    T.eq(w.commits, 0)
    T.eq((w.data.SituationBaseline or {}).rest, nil)
end)

T.test("removing a zone for a missing situation changes nothing", function()
    local w, UI = Setup()
    w:RemoveLocation(REST)
    w.data.SituationBaseline = {rest = false}
    Remove(w, UI, CITY)
    T.eq(w.data.SituationBaseline.rest, false)
    T.eq(w.enabledCalls, 0)
    T.eq(w.commits, 0)
    T.eq(w.resetCalls, 0)
end)

T.test("removing a zone without a baseline leaves the situation alone", function()
    local w, UI = Setup()
    w.active[WORLD] = true
    Remove(w, UI, OUTDOORS)
    T.eq(w.active[WORLD], true)
    T.eq(w.commits, 0)
end)

T.test("GetSituationName uses the game's name", function()
    local w = Setup()
    T.eq(w.ns.Zones.GetSituationName("rest"), "Erholungsgebiet")
    w:RemoveLocation(REST)
    T.eq(w.ns.Zones.GetSituationName("rest"), "Rest Area")
    T.eq(w.ns.Zones.GetSituationName("world"), "Welt")
end)
