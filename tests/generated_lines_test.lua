-- Macro/GeneratedLines.lua: a shared macro can hold a body Fitter wrote on
-- another computer, whose lines must not be kept as the player's own.
local T = require("harness")

local BLINKS = "/cast [mod:shift]Blink;[mod:ctrl]item:54452\n/stopmacro [mod:shift][mod:ctrl]"

local function Setup()
    local w = T.NewWorld()
    w.env.FitterSaved = {}
    w.env.FitterCharacterSaved = {}
    w.env.UnitClass = function() return "Hunter", "HUNTER" end
    w:Load({"Data/Hearthstones.lua", "Controllers/HunterPet.lua"})
    w:LoadMacros()
    return w, w.ns.Macro
end

-- Returns the player lines kept when the macro holds held, Fitter last
-- recorded record, and nothing but the marker is written now.
local function Kept(name, record, held, setup)
    local w, Macro = Setup()
    if setup then setup(w) end
    w.env.FitterSaved.LastMacroBodies = {Stored = record}
    w:AddMacro(Macro[name], held)
    local body = Macro.ApplyPreservation(Macro[name], "NEW", "Stored")
    return (body:gsub("^NEW\n?", ""))
end

local MOUNT_RECORD = "#showtooltip Swift Horse\n/run FitM()"
local function KeptMount(held, setup) return Kept("MOUNT_MACRO_NAME", MOUNT_RECORD, held, setup) end
local function KeptHearth(held, setup)
    return Kept("HEARTHSTONE_MACRO_NAME", "/use item:6948", held, setup)
end

T.test("another setup's hearthstone is replaced", function()
    local w, Macro = Setup()
    w.ns.state.playerClass = "WARRIOR"
    w.env.FitterSaved.LastMacroBodies = {LastHearthstoneMacroBody = "/use item:6948"}
    w:AddMacro(Macro.HEARTHSTONE_MACRO_NAME, "/use item:140192")
    Macro.UpdateHearthstone()
    T.eq(w:MacroBody(Macro.HEARTHSTONE_MACRO_NAME), "/use item:6948")
end)

T.test("every form of Fitter's hearthstone line is recognised", function()
    for _, line in ipairs({
        "/use item:54452",
        "/use item:284163", -- created by a toy
        "/use [mod:shift] item:140192; item:54452",
        "/use [mod:shift] item:140192; [mod:ctrl] item:110560; [mod:alt] item:253629; item:54452",
        "/use [mod:shift] item:140192; Astral Recall",
        "/use [mod:shift] Astral Recall; item:54452",
    }) do
        T.eq(KeptHearth(line), "", line)
    end
end)

T.test("the player's own /use lines stay in the hearthstone macro", function()
    for _, line in ipairs({
        "/use item:5512",
        "/use [mod:shift] item:5512; item:54452",
        "/use [mod:shift] Healthstone; item:54452",
        "/use [combat] item:140192; item:54452",
        "/use [mod:shift] item:140192",
        "/use 13",
        "/use Astral Recall",
        "/cast [mod:shift]Blink\n/stopmacro [mod:shift]",
    }) do
        T.eq(KeptHearth("/use item:140192\n" .. line), line, line)
    end
end)

T.test("another setup's modifiers and druid lines leave the mount macro", function()
    local _, Macro = Setup()
    local held = BLINKS .. "\n" .. Macro.GetDruidMacroBody()
        .. "\n/cast [mod:shift]Charge\n/say hi"
    T.eq(KeptMount(held), "/cast [mod:shift]Charge\n/say hi")
end)

T.test("class lines are recognised in any language and with any forms", function()
    local forms = function(w) w.ns.Features.DruidMountForm = false end
    local cases = {
        {"GetDruidMacroBody"},
        {"GetDruidMacroBody", function(w) w.knownSpells[210053] = true end},
        {"GetDruidMacroBody", function(w)
            forms(w)
            w.shapeshiftForms = {5487, 1066, 768, 783}
        end},
        {"GetDruidMacroBody", function(w) forms(w) w.shapeshiftForms = {5487, 1066} end},
        {"GetDruidMacroBody", forms},
        {"GetShamanMacroBody"},
        {"GetMonkMacroBody"},
    }
    for index, case in ipairs(cases) do
        local w, Macro = Setup()
        for _, spellID in ipairs({768, 783, 210053, 1066, 2645, 125883}) do
            w.spells[spellID] = {name = "Облик " .. spellID}
        end
        if case[2] then case[2](w) end
        T.eq(KeptMount(Macro[case[1]]() .. "\n/say hi"), "/say hi", "case " .. index)
    end
end)

T.test("casts that only look like class or modifier lines stay", function()
    for _, line in ipairs({
        "/cast [mod:shift]Charge",
        "/stopmacro [mod:shift]",
        "/cast [mod:shift]Charge\n/say hi\n/stopmacro [mod:shift]",
        "/cast [mod:shift]Charge\n/stopmacro [mod:ctrl]",
        "/cast [mod:shift]Charge;Slam\n/stopmacro [mod:shift]",
        "/cast [help]Charge\n/stopmacro [help]",
        "/stopmacro",
        "/cast [nochanneling]Mind Flay",
        "/cast [noform:1]Battle Stance",
    }) do
        T.eq(KeptMount("#showtooltip Gryphon\n" .. line .. "\n/run FitM()"), line, line)
    end
end)

T.test("only one cast is taken for each class macro", function()
    local _, Macro = Setup()
    T.eq(KeptMount(Macro.GetMonkMacroBody() .. "\n/cast [nochanneling]Roll"),
        "/cast [nochanneling]Roll")
end)

T.test("lines put inside an unchanged Fitter body are the player's", function()
    local lines = "/cast [mod:shift]Charge\n/stopmacro [mod:shift]\n/stopmacro [flying,combat]"
    T.eq(KeptMount("#showtooltip Swift Horse\n" .. lines .. "\n/run FitM()"), lines)
end)

T.test("a modifier cast is dropped when the record holds its stop line", function()
    T.eq(Kept("MOUNT_MACRO_NAME", "/cast [mod:shift]Blink\n/stopmacro [mod:shift]\n" .. MOUNT_RECORD,
        "/cast [mod:shift]Parpadeo\n/stopmacro [mod:shift]\n/run FitM()\n/say hi"), "/say hi")
end)

T.test("another setup's Fishing cast is dropped", function()
    local function KeptFishing(held)
        return Kept("FISHING_MACRO_NAME", "#showtooltip Pesca\n/cast Pesca", held,
            function(w) w.spells[131474] = {name = "Pesca"} w.spells[7620] = {name = "Pesca antigua"} end)
    end
    T.eq(KeptFishing("#showtooltip Fishing\n/cast Fishing\n/say hi"), "/say hi")
    T.eq(KeptFishing("#showtooltip Pesca antigua\n/cast Pesca antigua"), "")
    T.eq(KeptFishing("/cast Fishing Skill\n/cast [mod:shift]Fishing"),
        "/cast Fishing Skill\n/cast [mod:shift]Fishing")
end)

T.test("another setup's hunter pet lines are dropped", function()
    local spells = function(w) w.spells[883] = {name = "Llamar a mascota 1"} end
    local revive = "/cast [@pet,dead] Revive Pet"
    local call = "/cast [nopet] Llamar a mascota 1\n/run FitHR()"
    T.eq(KeptMount(revive .. "\n" .. call .. "\n/say hi", spells), "/say hi")
    T.eq(KeptMount(revive .. "\n/cast Dismiss Pet\n/stopmacro [pet]\n/say hi"), "/say hi")
    local function KeptUpdate(held)
        return Kept("OUTFIT_UPDATE_MACRO_NAME", "/outfit 2\n/run FitU()", held, spells)
    end
    T.eq(KeptUpdate(revive .. "\n/stopmacro [@pet,dead]\n" .. call .. "\n/run FitU()\n/say hi"),
        "/say hi")
    T.eq(KeptUpdate("/cast Dismiss Pet\n/run FitU()"), "")
end)

T.test("the player's own pet lines stay", function()
    for _, line in ipairs({
        "/cast [nopet] Summon Voidwalker",
        "/cast Dismiss Pet",
        "/stopmacro [pet]",
        "/stopmacro [@pet,dead]",
        "/cast [@pet,dead] Mend Pet\n/stopmacro [@pet,dead]",
    }) do
        T.eq(KeptMount("#showtooltip Gryphon\n" .. line .. "\n/run FitM()"), line, line)
    end
end)

-- Fitter writes modifiers and pet lines before the summon or update line, and
-- the player's kept lines come after it.

T.test("the player's own modifier pair after the summon stays", function()
    local own = "/cast [mod:shift]Charge\n/stopmacro [mod:shift]\n/say hi"
    for _, summon in ipairs({
        "/run FitM()",
        "/run FitterMount()",
        "/run if IsShiftKeyDown()then FitG()end\n/cast [nomod:shift]Soar",
    }) do
        T.contains(KeptMount("#showtooltip Gryphon\n" .. summon .. "\n" .. own), own, summon)
    end
end)

T.test("the player's own pet lines after the summon or update stay", function()
    local own = "/cast [nopet] Call Pet 1\n/cast Dismiss Pet\n/stopmacro [pet]"
    T.eq(KeptMount("#showtooltip Gryphon\n/run FitM()\n" .. own), own)
    for _, update in ipairs({"FitU", "FitterOutfitUpdate"}) do
        T.eq(Kept("OUTFIT_UPDATE_MACRO_NAME", "/outfit 2\n/run FitU()",
            "/cast [nopet] Call Pet 2\n/run FitHR()\n/run " .. update .. "()\n" .. own),
            own, update)
    end
end)

T.test("another setup's pair and pet lines go while the player's stay", function()
    local own = "/cast [nopet] Call Pet 1\n/cast [mod:alt]Charge\n/stopmacro [mod:alt]"
    T.eq(KeptMount("/cast [nopet] Call Pet 2\n/run FitHR()\n" .. BLINKS
        .. "\n/run FitM()\n" .. own), own)
end)

T.test("another setup's lines before a summon without FitM are dropped", function()
    T.eq(KeptMount("#showtooltip Soar\n/cast [nopet] Call Pet 2\n" .. BLINKS .. "\n/cast Soar"),
        "/cast Soar")
end)

T.test("only one hearthstone line is taken", function()
    T.eq(KeptHearth("#showtooltip\n/use item:140192\n/use item:54452"), "/use item:54452")
    T.eq(Kept("HEARTHSTONE_MACRO_NAME", "#showtooltip\n/use item:6948",
        "/use item:6948\n/use item:54452"), "/use item:54452")
    -- Fitter's one line can also be Astral Recall alone.
    T.contains(KeptHearth("/use Astral Recall\n/use item:54452"), "/use item:54452")
end)
