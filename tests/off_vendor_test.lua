-- Views/Transmog/OffVendor.lua: the outfit window away from a transmogrifier.
local T = require("harness")

local function FakeText()
    local text = {shown = true}
    function text:SetPoint() end
    function text:SetText(value) self.text = value end
    function text:SetShown(shown) self.shown = shown end
    function text:Hide() self.shown = false end
    return text
end

local function Setup()
    local w = T.NewWorld()
    local env = w.env
    local scripts = {OnShow = {}, OnHide = {}}
    local collection = {}
    function collection:CreateFontString(_, _, template)
        w.note = FakeText()
        w.note.template = template
        return w.note
    end
    local emptyPool = {EnumerateActive = function() return function() end end}
    env.TransmogFrame = {
        HookScript = function(_, script, fn) table.insert(scripts[script], fn) end,
        WardrobeCollection = {},
        CharacterPreview = {
            CharacterAppearanceSlotFramePool = emptyPool,
            CharacterIllusionSlotFramePool = emptyPool,
        },
        OutfitCollection = collection,
    }
    env.C_PlayerInteractionManager = {IsInteractingWithNpcOfType = function() return w.atVendor end}
    env.Enum = {PlayerInteractionType = {Transmogrifier = 32}}
    w.ns.UI_Transmog = {_s = {}}
    w:Load({"Views/Transmog/OffVendor.lua"})
    w.ns.UI_Transmog:InitializeOffVendorMode()
    function w:Fire(script)
        for _, fn in ipairs(scripts[script]) do fn() end
    end
    return w
end

T.test("away from a transmogrifier, a note says gear slots need one", function()
    local w = Setup()
    T.eq(w.note.template, "GameFontHighlightSmall")
    T.eq(w.note.text, "Gear slots can only be changed at a transmogrifier.")
    w.ns.UI_Transmog._s.offVendorRequested = true
    w:Fire("OnShow")
    T.eq(w.note.shown, true)
    w:Fire("OnHide")
    T.eq(w.note.shown, false)
end)

T.test("at a transmogrifier there is no note", function()
    local w = Setup()
    w.atVendor = true
    w.ns.UI_Transmog._s.offVendorRequested = true
    w:Fire("OnShow")
    T.eq(w.note.shown, false)
end)
