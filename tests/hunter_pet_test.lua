-- HunterPet.lua: the hunter pet lines in the mount and Outfit Update macros.
local T = require("harness")

local function Setup()
    local w = T.NewWorld()
    w.env.FitterSaved = {}
    w.env.FitterCharacterSaved = {}
    w.env.UnitClass = function() return "Hunter", "HUNTER" end
    w.ns.Settings = {GetOutfitData = function() return {} end}
    w:LoadMacros()
    w:Load({"Controllers/HunterPet.lua"})
    return w, w.ns.HunterPet
end

T.test("Call Pet uses the client's spell name", function()
    local w, HunterPet = Setup()
    w.spells[83242] = {name = "Llamar a mascota 2"}
    T.eq(HunterPet.GetMacroLine(1, {activeSlot = 2}), "/cast [nopet] Llamar a mascota 2")
end)

T.test("Call Pet falls back to the English name", function()
    local _, HunterPet = Setup()
    T.eq(HunterPet.GetMacroLine(1, {activeSlot = 5}), "/cast [nopet] Call Pet 5")
end)
