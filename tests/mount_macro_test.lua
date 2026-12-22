-- Macro/Mount.lua: the "Outfit Mount" macro and the mount key binding.
local T = require("harness")

local MOUNT_ID = 100

local function Setup()
    local w = T.NewWorld()
    w.env.FitterSaved = {}
    w.env.FitterCharacterSaved = {}
    w.ns.state.playerClass = "WARRIOR"
    w.mounts[MOUNT_ID] = {name = "Swift Horse", spellID = 23229, icon = 555}
    w:LoadMacros()
    return w, w.ns.Macro
end

local function SetGroundModifier(w, key)
    w.env.FitterCharacterSaved.MountConditionals = {{condition = key, kind = "ground"}}
end

T.test("regular mount shows its tooltip and icon", function()
    local _, Macro = Setup()
    local body, icon = Macro.BuildMountMacroBody(MOUNT_ID)
    T.eq(body, "#showtooltip Swift Horse\n/run FitM()")
    T.eq(icon, 555)
end)

T.test("regular mount without the tooltip option", function()
    local w, Macro = Setup()
    w.env.FitterSaved.ShowTooltipMount = false
    local body, icon = Macro.BuildMountMacroBody(MOUNT_ID)
    T.eq(body, "/run FitM()")
    T.eq(icon, Macro.MOUNT_MACRO_ICON)
end)

T.test("key binding body never has a tooltip", function()
    local _, Macro = Setup()
    T.eq(Macro.BuildMountMacroBody(MOUNT_ID, false), "/run FitM()")
end)

T.test("conditional lines and /outfit come before the summon", function()
    local w, Macro = Setup()
    w.env.FitterCharacterSaved.MountConditionals = {
        {condition = "shift", kind = "spell", id = 1953, name = "Blink"},
    }
    w.knownSpells[1953] = true
    w.outfits = {{outfitID = 5}, {outfitID = 7}}
    w.ns.state.currentZoneOutfitID = 7
    T.eq(Macro.BuildMountMacroBody(MOUNT_ID),
        "#showtooltip Swift Horse\n"
        .. "/cast [mod:shift]Blink\n"
        .. "/stopmacro [mod:shift]\n"
        .. "/outfit 2\n"
        .. "/run FitM()")
end)

T.test("druid macro replaces the summon, except for G-99 Breakneck", function()
    local w, Macro = Setup()
    w.ns.state.playerClass = "DRUID"
    w.env.FitterSaved.UseDruidMacro = true
    T.eq(Macro.BuildMountMacroBody(MOUNT_ID), Macro.GetDruidMacroBody())
    T.eq(Macro.BuildMountMacroBody("g99breakneck"),
        "#showtooltip G-99 Breakneck\n/cast G-99 Breakneck")
end)

T.test("class macro options only apply to their class", function()
    local w, Macro = Setup()
    w.env.FitterSaved.UseShamanMacro = true
    w.env.FitterSaved.UseMonkMacro = true
    T.eq(Macro.BuildMountMacroBody(MOUNT_ID), "#showtooltip Swift Horse\n/run FitM()")
    w.ns.state.playerClass = "MONK"
    T.eq(Macro.BuildMountMacroBody(MOUNT_ID), Macro.GetMonkMacroBody())
end)

T.test("Soar casts the localized spell with its icon", function()
    local w, Macro = Setup()
    w.spells[369536] = {name = "Elevarse", iconID = 4622}
    local body, icon = Macro.BuildMountMacroBody("soar")
    T.eq(body, "#showtooltip Elevarse\n/cast Elevarse")
    T.eq(icon, 4622)
end)

T.test("Soar with a ground mount modifier", function()
    local w, Macro = Setup()
    SetGroundModifier(w, "shift")
    T.eq(Macro.BuildMountMacroBody("soar"),
        "#showtooltip Soar\n"
        .. "/run if IsShiftKeyDown()then FitG()end\n"
        .. "/cast [nomod:shift]Soar")
end)

T.test("Soar when Running Wild is the only ground mount", function()
    local w, Macro = Setup()
    SetGroundModifier(w, "alt")
    w.mountOutfitID = 7
    w:SetOutfit(7, {Ground = {"runningwild"}})
    T.eq(Macro.BuildMountMacroBody("soar"),
        "#showtooltip Soar\n"
        .. "/cast [mod:alt]Running Wild\n"
        .. "/cast [nomod:alt]Soar")
end)

T.test("regular mount when Running Wild is the only ground mount", function()
    local w, Macro = Setup()
    SetGroundModifier(w, "shift")
    w.mountOutfitID = 7
    w:SetOutfit(7, {Ground = {"runningwild", "soar"}})
    T.eq(Macro.BuildMountMacroBody(MOUNT_ID),
        "#showtooltip Swift Horse\n"
        .. "/run if not(IsShiftKeyDown())then FitM()end\n"
        .. "/cast [mod:shift]Running Wild")
end)

T.test("mixed ground list rolls Running Wild for the modifier", function()
    local w, Macro = Setup()
    SetGroundModifier(w, "shift")
    w.mountOutfitID = 7
    w:SetOutfit(7, {Ground = {101, "runningwild"}})
    w.randomResults = {2}
    T.eq(Macro.BuildMountMacroBody(MOUNT_ID),
        "#showtooltip Swift Horse\n"
        .. "/run if not(IsShiftKeyDown())then FitM()end\n"
        .. "/cast [mod:shift]Running Wild")
end)

T.test("mixed ground list rolls a regular mount for the modifier", function()
    local w, Macro = Setup()
    SetGroundModifier(w, "shift")
    w.mountOutfitID = 7
    w:SetOutfit(7, {Ground = {101, "runningwild"}})
    w.randomResults = {1}
    T.eq(Macro.BuildMountMacroBody(MOUNT_ID), "#showtooltip Swift Horse\n/run FitM()")
    w.randomResults = {1}
    T.eq(Macro.BuildMountMacroBody("runningwild"),
        "#showtooltip Running Wild\n"
        .. "/run if IsShiftKeyDown()then FitG()end\n"
        .. "/cast Running Wild")
end)

T.test("G-99 Breakneck with a ground mount modifier", function()
    local w, Macro = Setup()
    SetGroundModifier(w, "ctrl")
    T.eq(Macro.BuildMountMacroBody("g99breakneck"),
        "#showtooltip G-99 Breakneck\n"
        .. "/run if IsControlKeyDown()then FitM()end\n"
        .. "/cast [nomod:ctrl]G-99 Breakneck")
end)

-- UpdateMacroForMount assembles the full body.

local function SetupUpdate()
    local w = T.NewWorld()
    w.env.FitterSaved = {CancelNonOutfitToys = true}
    w.env.FitterCharacterSaved = {}
    w.ns.state.playerClass = "HUNTER"
    w.mounts[MOUNT_ID] = {name = "Swift Horse", spellID = 23229, icon = 555}
    w.ns.Constants.KNOWN_TOYS = {{id = 1001}, {id = 1002}}
    w:AddToy(1001, {spell = "Bubbles"})
    w:AddToy(1002, {spell = "Sparkles"})
    w.auras["Bubbles"] = true
    w.mountOutfitID = 7
    w:SetOutfit(7, {Toys = {1002}})
    local ns = w:LoadMacros()
    ns.HunterPet = {GetMountMacroLines = function() return "/cast Call Pet 1" end}
    ns.MountButton = T.NewButton()
    w:AddMacro(ns.Macro.MOUNT_MACRO_NAME, "/run FitM()")
    return w, ns.Macro
end

T.test("full mount macro: tooltip, then cancel, toy and pet lines", function()
    local w, Macro = SetupUpdate()
    Macro.UpdateMacroForMount(MOUNT_ID)
    T.eq(w:MacroBody(Macro.MOUNT_MACRO_NAME),
        "#showtooltip Swift Horse\n"
        .. "/cancelaura Bubbles\n"
        .. "/use item:1002\n"
        .. "/cast Call Pet 1\n"
        .. "/run FitM()")
    T.eq(w:MacroIcon(Macro.MOUNT_MACRO_NAME), 555)
    T.eq(w.ns.MountButton:GetAttribute("macrotext"),
        "/cancelaura Bubbles\n/use item:1002\n/cast Call Pet 1\n/run FitM()")
    T.eq(w.ns.state.mountButtonBody, w.ns.MountButton:GetAttribute("macrotext"))
end)

T.test("an unchanged macro is not edited again", function()
    local w, Macro = SetupUpdate()
    Macro.UpdateMacroForMount(MOUNT_ID)
    Macro.UpdateMacroForMount(MOUNT_ID)
    T.eq(#w.edits, 1, "EditMacro calls")
    T.eq(w.ns.MountButton.setCount, 1, "SetAttribute calls")
end)

T.test("player lines survive a mount update", function()
    local w, Macro = SetupUpdate()
    Macro.UpdateMacroForMount(MOUNT_ID)
    local macro = w.MacroAt(Macro.MOUNT_MACRO_NAME)
    macro.body = macro.body .. "\n/say Giddy up"
    w.mounts[200] = {name = "Gryphon", spellID = 1, icon = 666}
    Macro.UpdateMacroForMount(200)
    T.eq(w:MacroBody(Macro.MOUNT_MACRO_NAME),
        "#showtooltip Gryphon\n/cancelaura Bubbles\n/use item:1002\n/cast Call Pet 1\n"
        .. "/run FitM()\n/say Giddy up")
end)

T.test("the key binding is left alone while falling", function()
    local w, Macro = SetupUpdate()
    w.ns.MountConditionals.IsFallingActive = function() return true end
    w.ns.MountButton:SetAttribute("macrotext", "/cast Slow Fall")
    Macro.UpdateMacroForMount(MOUNT_ID)
    T.eq(w.ns.MountButton:GetAttribute("macrotext"), "/cast Slow Fall")
    T.eq(w.ns.state.mountButtonBody,
        "/cancelaura Bubbles\n/use item:1002\n/cast Call Pet 1\n/run FitM()")
end)

T.test("nothing is edited in combat", function()
    local w, Macro = SetupUpdate()
    local pending = false
    w.ns.MarkMacroRefreshPending = function() pending = true end
    w.inCombat = true
    Macro.UpdateMacroForMount(MOUNT_ID)
    T.eq(#w.edits, 0)
    T.truthy(pending, "refresh marked pending")
end)

T.test("toy lines are trimmed to fit 255 characters", function()
    local w, Macro = SetupUpdate()
    local toys = {}
    for i = 1, 30 do
        local id = 50000 + i
        w:AddToy(id)
        toys[#toys + 1] = id
    end
    w:SetOutfit(7, {Toys = toys})
    w.mounts[MOUNT_ID].name = string.rep("Long Name ", 5)
    Macro.UpdateMacroForMount(MOUNT_ID)
    local body = w:MacroBody(Macro.MOUNT_MACRO_NAME)
    T.atMost(#body, 255, "macro length")
    T.truthy(body:find("\n/run FitM%(%)$"), "summon line kept: " .. T.Show(body))
    T.contains(body, "/use item:50001\n")
    T.notContains(body, "item:50030")
    T.atMost(#w.ns.MountButton:GetAttribute("macrotext"), 255, "binding length")
end)

T.test("the summon line survives long conditionals and a class macro", function()
    local w, Macro = SetupUpdate()
    w.ns.state.playerClass = "DRUID"
    w.env.FitterSaved.UseDruidMacro = true
    w.spells[768] = {name = string.rep("Cat", 15)}
    w.spells[783] = {name = string.rep("Travel", 12)}
    w.knownSpells[1953] = true
    w.env.FitterCharacterSaved.MountConditionals = {
        {condition = "shift", kind = "spell", id = 1953, name = string.rep("Blink", 20)},
    }
    w.outfits = {{outfitID = 5}, {outfitID = 7}}
    w.ns.state.currentZoneOutfitID = 7
    Macro.UpdateMacroForMount(MOUNT_ID)
    for _, body in ipairs({w:MacroBody(Macro.MOUNT_MACRO_NAME),
        w.ns.MountButton:GetAttribute("macrotext")}) do
        T.atMost(#body, 255, "length")
        T.contains(body, "/run FitM()\n/cast [indoors,noform:2]")
        T.truthy(body:find("Travel$"), "class line is whole: " .. T.Show(body))
        T.contains(body, "/outfit 2\n")
        T.notContains(body, "Blink")
    end
end)

T.test("the macro and the key binding share one Running Wild roll", function()
    local w, Macro = SetupUpdate()
    w.env.FitterSaved.CancelNonOutfitToys = false
    w.ns.HunterPet = nil
    w.env.FitterCharacterSaved.MountConditionals = {{condition = "shift", kind = "ground"}}
    w:SetOutfit(7, {Ground = {101, "runningwild"}})
    w.randomResults = {2, 1}
    Macro.UpdateMacroForMount(MOUNT_ID)
    local action = "/run if not(IsShiftKeyDown())then FitM()end\n/cast [mod:shift]Running Wild"
    T.eq(w:MacroBody(Macro.MOUNT_MACRO_NAME), "#showtooltip Swift Horse\n" .. action)
    T.eq(w.ns.MountButton:GetAttribute("macrotext"), action)
end)

T.test("EnsureMount creates the macro with the real body and stores it", function()
    local w, Macro = SetupUpdate()
    w.env.DeleteMacro(Macro.MOUNT_MACRO_NAME)
    -- Left over from a macro the player deleted.
    w.env.FitterSaved.LastMacroBodies = {LastMountMacroBody = "#showtooltip Old\n/run FitM()"}
    w.ns.state.nextMountToSummon = MOUNT_ID
    T.truthy(Macro.EnsureMount(), "macro index")
    local body = w:MacroBody(Macro.MOUNT_MACRO_NAME)
    T.eq(body, "#showtooltip Swift Horse\n/cancelaura Bubbles\n/use item:1002\n"
        .. "/cast Call Pet 1\n/run FitM()")
    T.eq(w.env.FitterSaved.LastMacroBodies.LastMountMacroBody, body)
    Macro.UpdateMacroForMount(MOUNT_ID)
    T.eq(w:MacroBody(Macro.MOUNT_MACRO_NAME), body)
end)

local function SetupModifiers()
    local w, Macro = SetupUpdate()
    local list = {}
    for _, key in ipairs({"shift", "ctrl", "alt"}) do
        list[#list + 1] = {condition = key, kind = "spell", id = 1953, name = "Blink"}
    end
    w.env.FitterCharacterSaved.MountConditionals = list
    w.knownSpells[1953] = true
    w.outfits = {{outfitID = 5}, {outfitID = 7}}
    w.ns.state.currentZoneOutfitID = 7
    return w, Macro
end

local function UseClass(w, class, option)
    w.ns.state.playerClass = class
    w.env.FitterSaved[option] = true
end

local CLASS_CASES = {
    {name = "Druid with Mount Form", body = "GetDruidMacroBody", setup = function(w)
        UseClass(w, "DRUID", "UseDruidMacro")
        w.knownSpells[210053] = true
    end, kept = "shift,ctrl"},
    {name = "Druid with Mount Form, Cyrillic", body = "GetDruidMacroBody", setup = function(w)
        UseClass(w, "DRUID", "UseDruidMacro")
        w.knownSpells[210053] = true
        w.spells[768] = {name = "Облик кошки"}
        w.spells[783] = {name = "Походный облик"}
        w.spells[210053] = {name = "Облик скакуна"}
    end, kept = ""},
    {name = "Druid without Mount Form", body = "GetDruidMacroBody", setup = function(w)
        UseClass(w, "DRUID", "UseDruidMacro")
    end, kept = "shift,ctrl,alt"},
    {name = "Forever druid", body = "GetDruidMacroBody", setup = function(w)
        UseClass(w, "DRUID", "UseDruidMacro")
        w.ns.Features.DruidMountForm = false
        w.shapeshiftForms = {5487, 1066, 768, 783}
    end, kept = "shift,ctrl,alt"},
    {name = "Shaman", body = "GetShamanMacroBody", setup = function(w)
        UseClass(w, "SHAMAN", "UseShamanMacro")
        w.spells[2645] = {name = string.rep("w", 60)}
    end, kept = "shift,ctrl,alt"},
    {name = "Monk", body = "GetMonkMacroBody", setup = function(w)
        UseClass(w, "MONK", "UseMonkMacro")
        w.spells[125883] = {name = string.rep("z", 60)}
    end, kept = "shift,ctrl,alt"},
}

T.test("class macros fit with a full set of modifiers", function()
    for _, case in ipairs(CLASS_CASES) do
        local w, Macro = SetupModifiers()
        case.setup(w)
        Macro.UpdateMacroForMount(MOUNT_ID)
        local classBody = Macro[case.body]()
        for _, body in ipairs({w:MacroBody(Macro.MOUNT_MACRO_NAME),
            w.ns.MountButton:GetAttribute("macrotext")}) do
            local shown = case.name .. ": " .. T.Show(body)
            T.atMost(#body, 255, case.name .. " length")
            T.truthy(body:sub(-#classBody) == classBody, "class body is whole, " .. shown)
            local _, casts = (body:match("/cast (%[mod:[^\n]+)") or ""):gsub("%[mod:", "")
            local _, stops = (body:match("/stopmacro (%[mod:[^\n]+)") or ""):gsub("%[mod:", "")
            T.eq(casts, stops, "every cast has its stop, " .. shown)
            local kept = {}
            for key in (body:match("/cast (%[mod:[^\n]+)") or ""):gmatch("%[mod:(%a+)%]Blink") do
                kept[#kept + 1] = key
            end
            T.eq(table.concat(kept, ","), case.kept, "modifiers kept, " .. shown)
        end
    end
end)

T.test("a mount update reports the modifiers it left out", function()
    local w, Macro = SetupModifiers()
    CLASS_CASES[1].setup(w)
    local dropped
    Macro.Write = function(_, _, _, _, _, _, writeDropped) dropped = writeDropped end
    Macro.UpdateMacroForMount(MOUNT_ID)
    T.eq(table.concat(dropped.modifiers, ","), "Alt: Blink")
end)

local function SetupFull()
    local w, Macro = SetupUpdate()
    local toys = {}
    for i = 1, 30 do
        local id = 50000 + i
        w:AddToy(id)
        toys[#toys + 1] = id
    end
    w:SetOutfit(7, {Toys = toys})
    return w, Macro
end

local BINDING = "CLICK FitterMountButton:LeftButton"

T.test("a full key binding is reported when there is no macro", function()
    local w, Macro = SetupFull()
    w.env.DeleteMacro(Macro.MOUNT_MACRO_NAME)
    w.bindings[BINDING] = "F"
    Macro.UpdateMacroForMount(MOUNT_ID)
    T.eq(#w.printed, 1)
    T.contains(w.printed[1], "Summon Mount")
    T.contains(w.printed[1], "key binding is full")
end)

T.test("an unused mount key is not reported", function()
    local w, Macro = SetupFull()
    w.env.DeleteMacro(Macro.MOUNT_MACRO_NAME)
    Macro.UpdateMacroForMount(MOUNT_ID)
    T.eq(#w.printed, 0)
end)

T.test("the macro and the key are not both reported", function()
    local w, Macro = SetupFull()
    w.bindings[BINDING] = "F"
    Macro.UpdateMacroForMount(MOUNT_ID)
    T.eq(#w.printed, 1)
    T.contains(w.printed[1], "macro is full")
end)

T.test("a mount update remembers how many modifiers the key left out", function()
    local w, Macro = SetupModifiers()
    CLASS_CASES[1].setup(w)
    Macro.UpdateMacroForMount(MOUNT_ID)
    T.eq(w.ns.state.mountLeftOutCount, 1)
end)

local function Keybind(w)
    return w.ns.MountButton:GetAttribute("macrotext")
end

-- A warrior and a druid of one account share the mount macro.
local function SetupSharedMacro()
    local w, Macro = SetupUpdate()
    w.env.FitterSaved.CancelNonOutfitToys = false
    w.env.FitterSaved.UseDruidMacro = true
    w.ns.HunterPet = nil
    w:SetOutfit(7, {})
    local list = {}
    for _, key in ipairs({"shift", "ctrl", "alt"}) do
        list[#list + 1] = {condition = key, kind = "spell", id = 1953, name = "Blink"}
    end
    w.env.FitterSaved.MountConditionals = list
    local function PlayAs(class)
        w.ns.state.playerClass = class
        w.knownSpells = class == "DRUID" and {[1953] = true, [210053] = true} or {}
        Macro.UpdateMacroForMount(MOUNT_ID)
        local body = w:MacroBody(Macro.MOUNT_MACRO_NAME)
        T.atMost(#body, 255, class .. " macro length")
        T.atMost(#Keybind(w), 255, class .. " key length")
        return body
    end
    return w, Macro, PlayAs
end

T.test("a druid's modifiers never push out another character's own lines", function()
    local w, Macro, PlayAs = SetupSharedMacro()
    PlayAs("WARRIOR")
    local macro = w.MacroAt(Macro.MOUNT_MACRO_NAME)
    local ownLines = "\n/cast Battle Shout\n/say hello"
    macro.body = macro.body .. ownLines
    for _ = 1, 2 do
        T.eq(PlayAs("DRUID"), "/cast [mod:shift]Blink\n/stopmacro [mod:shift]\n"
            .. Macro.GetDruidMacroBody() .. ownLines)
        T.eq(Keybind(w), "/cast [mod:shift]Blink;[mod:ctrl]Blink\n"
            .. "/stopmacro [mod:shift][mod:ctrl]\n" .. Macro.GetDruidMacroBody())
        T.eq(w.ns.state.mountLeftOutCount, 1)
        T.eq(PlayAs("WARRIOR"), "#showtooltip Swift Horse\n/run FitM()" .. ownLines)
    end
    T.eq(#w.printed, 1)
    T.contains(w.printed[1], "macro is full")
    T.contains(w.printed[1], "left out Ctrl: Blink, Alt: Blink.")
end)

-- A druid whose key has room for both modifiers but not /outfit, and whose
-- macro, which also holds "/say hi", has room for one modifier and /outfit.
local function SetupKeyLoss()
    local w, Macro = SetupUpdate()
    w.env.FitterSaved.CancelNonOutfitToys = false
    w.ns.HunterPet = nil
    w:SetOutfit(7, {})
    UseClass(w, "DRUID", "UseDruidMacro")
    w.knownSpells = {[210053] = true, [8921] = true, [22812] = true}
    w.env.FitterCharacterSaved.MountConditionals = {
        {condition = "shift", kind = "spell", id = 8921, name = "Moonfire"},
        {condition = "ctrl", kind = "spell", id = 22812, name = "Barkskin"},
    }
    w.outfits = {{outfitID = 5}, {outfitID = 7}}
    w.ns.state.currentZoneOutfitID = 7
    w.bindings[BINDING] = "F"
    w.env.FitterSaved.LastMacroBodies = {LastMountMacroBody = "/run FitM()"}
    w.MacroAt(Macro.MOUNT_MACRO_NAME).body = "/run FitM()\n/say hi"
    return w, Macro
end

T.test("what only the key leaves out is reported for the key", function()
    local w, Macro = SetupKeyLoss()
    Macro.UpdateMacroForMount(MOUNT_ID)
    T.contains(w:MacroBody(Macro.MOUNT_MACRO_NAME), "/outfit 2")
    T.notContains(Keybind(w), "/outfit")
    T.contains(Keybind(w), "[mod:ctrl]Barkskin")
    T.eq(#w.printed, 2)
    T.contains(w.printed[1], "macro is full, so Fitter left out Ctrl: Barkskin.")
    T.contains(w.printed[2], "Summon Mount")
    T.contains(w.printed[2], "key binding is full, so Fitter left out switching outfits.")
end)

T.test("what only an unbound key leaves out is not reported", function()
    local w, Macro = SetupKeyLoss()
    w.bindings[BINDING] = nil
    Macro.UpdateMacroForMount(MOUNT_ID)
    T.eq(#w.printed, 1)
end)

T.test("the key is not reported while the Macro window delays the macro", function()
    local w, Macro = SetupKeyLoss()
    w.env.MacroFrame = {IsShown = function() return true end}
    Macro.UpdateMacroForMount(MOUNT_ID)
    T.eq(#w.printed, 0)
end)
