-- Views/Transmog/PagedShared.lua: helpers shared by the outfit window's pages.
local T = require("harness")

local function Setup()
    local w = T.NewWorld()
    w.ns.UI_Transmog = {}
    w:Load({"Views/Transmog/PagedShared.lua"})
    return w, w.ns.UI_Transmog._PagedShared
end

local function FakePage()
    local page = {}
    function page:CreateFontString(_, layer, template)
        local text = {layer = layer, template = template, shown = true}
        function text:SetPoint(...) self.point = {...} end
        function text:SetText(value) self.text = value end
        function text:SetShown(shown) self.shown = shown end
        function text:Hide() self.shown = false end
        return text
    end
    return page
end

T.test("a page says No results only when it has nothing to list", function()
    local _, shared = Setup()
    local text = shared.CreateNoResultsText(FakePage())
    T.eq(text.template, "GameFontDisable")
    T.eq(text.text, "No results")
    T.eq(text.shown, false, "hidden until a list is shown")

    shared.ShowNoResults(text, 0)
    T.eq(text.shown, true, "empty list")
    shared.ShowNoResults(text, 3)
    T.eq(text.shown, false, "items listed")
    shared.ShowNoResults(text, 0, true)
    T.eq(text.shown, false, "a special card is listed")
    shared.ShowNoResults(text, 0, false, true)
    T.eq(text.shown, false, "items still loading")
    shared.ShowNoResults(nil, 0)
end)
