-- OutfitConfiguration.lua: applying loadouts and shared outfits.
local T = require("harness")

local function Setup()
    local w = T.NewWorld()
    w.env.FitterSaved = {}
    w.env.FitterCharacterSaved = {}
    w.env.wipe = function(t)
        for key in pairs(t) do t[key] = nil end
        return t
    end
    w.summonablePets = {}
    w.env.C_PetJournal = {
        PetIsSummonable = function(petGUID) return w.summonablePets[petGUID] == true end,
    }
    w:Load({"Data/Defaults.lua", "Data/Mounts.lua", "Controllers/OutfitConfiguration.lua"})
    return w, w.ns.OutfitConfiguration
end

T.test("drops what this character cannot use", function()
    local w, Config = Setup()
    w.mounts[10] = {name = "Owned"}
    w.mounts[11] = {name = "Not collected", collected = false}
    w.summonablePets["Pet-1"] = true
    w.ownedToys[500] = true
    w.itemCounts[600] = 1
    Config.Apply({
        Flying = {10, 11, 12},
        Pets = {"Pet-1", "Pet-2"},
        PetSummonTriggers = {["Pet-1"] = {mount = true}, ["Pet-2"] = {mount = true}},
        Toys = {500, 501},
        Title = 7,
    }, 3)
    local data = w.env.FitterCharacterSaved.Outfit3
    T.eq(#data.Flying, 1)
    T.eq(data.Flying[1], 10)
    T.eq(#data.Pets, 1)
    T.truthy(data.PetSummonTriggers["Pet-1"], "trigger kept for available pet")
    T.eq(data.PetSummonTriggers["Pet-2"], nil)
    T.eq(#data.Toys, 1)
    T.eq(data.Title, 7)
end)

T.test("keeps zones only when no other outfit uses them", function()
    local w, Config = Setup()
    w.env.FitterCharacterSaved.Outfit1 = {Zones = {84}}
    w.env.FitterCharacterSaved.Outfit2 = {Zones = {85}, SituationBaseline = {x = 1}}
    local oldZones, newZones = Config.Apply({Zones = {84, 2112}, SituationBaseline = {y = 2}}, 2)
    T.eq(#oldZones, 1)
    T.eq(oldZones[1], 85)
    T.eq(#newZones, 1)
    T.eq(newZones[1], 2112)
    local data = w.env.FitterCharacterSaved.Outfit2
    T.eq(data.SituationBaseline.x, 1, "destination baseline kept")
    T.eq(data.SituationBaseline.y, nil)
end)

T.test("the source is not changed or shared", function()
    local _, Config = Setup()
    local source = {Emotes = {wave = {conditions = {MOUNTED = true}}}}
    Config.Apply(source, 4)
    local copy = Config.Copy(source)
    T.truthy(copy ~= source and copy.Emotes ~= source.Emotes, "deep copy")
    T.truthy(source.Emotes.wave.conditions.MOUNTED, "source intact")
end)

T.test("Apply keeps Soar and Running Wild when the character knows them", function()
    local w, Config = Setup()
    w.knownSpells[369536] = true
    w.knownSpells[87840] = true
    Config.Apply({Flying = {"soar"}, Ground = {"runningwild"}}, 3)
    local data = w.env.FitterCharacterSaved.Outfit3
    T.eq(data.Flying[1], "soar")
    T.eq(data.Ground[1], "runningwild")
end)

T.test("Apply drops Soar for a character without it", function()
    local w, Config = Setup()
    Config.Apply({Flying = {"soar"}}, 3)
    T.eq(#w.env.FitterCharacterSaved.Outfit3.Flying, 0)
end)

T.test("Apply counts what the character does not have", function()
    local w, Config = Setup()
    w.mounts[10] = {name = "Owned"}
    w.ownedToys[500] = true
    local _, _, skipped = Config.Apply({
        Flying = {10, 11}, Ground = {12}, Toys = {500, 501}, Pets = {"Pet-9"},
    }, 3)
    T.eq(skipped.missing, 4)
    T.eq(skipped.taken, 0)
end)

T.test("Apply counts conditions another outfit uses", function()
    local w, Config = Setup()
    w.env.FitterCharacterSaved.Outfit4 = {Zones = {2112}}
    local _, newZones, skipped = Config.Apply({Zones = {2112, 2339}}, 3)
    T.eq(#newZones, 1)
    T.eq(skipped.taken, 1)
end)

T.test("DescribeSkipped names what was left out and why", function()
    local _, Config = Setup()
    T.eq(Config.DescribeSkipped({missing = 0, taken = 0}), nil)
    T.eq(Config.DescribeSkipped({missing = 1, taken = 0}),
        "Left out 1 item this character doesn't have.")
    T.eq(Config.DescribeSkipped({missing = 2, taken = 3}),
        "Left out 2 items this character doesn't have. "
        .. "Left out 3 conditions another outfit already uses.")
end)
