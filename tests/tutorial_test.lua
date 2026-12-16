-- Views/Transmog/Tutorial.lua: the one-time offer of the tour.
local T = require("harness")

local function Setup()
    local w = T.NewWorld()
    local env = w.env
    env.FitterSaved = {}
    w.tips = {}
    w.hidden = {}
    env.HelpTip = {
        ButtonStyle = {Close = 2, Okay = 3, GotIt = 4, Next = 5},
        Point = {TopEdgeCenter = 2, BottomEdgeCenter = 5, LeftEdgeCenter = 11},
        Alignment = {Center = 2},
        Show = function(_, parent, info, region)
            table.insert(w.tips, {parent = parent, info = info, region = region})
            return true
        end,
        Hide = function(_, parent, text) table.insert(w.hidden, text) end,
    }
    w.tab = {visible = true, IsVisible = function(self) return self.visible end}
    local onShow, onHide = {}, {}
    env.TransmogFrame = {
        shown = false,
        IsShown = function(self) return self.shown end,
        HookScript = function(_, script, fn)
            table.insert(script == "OnShow" and onShow or onHide, fn)
        end,
        WardrobeCollection = {
            fitterAdditionalTabID = 4,
            GetTabButton = function(_, id) return id == 4 and w.tab or nil end,
        },
    }
    function w:OpenWindow()
        env.TransmogFrame.shown = true
        for _, fn in ipairs(onShow) do fn() end
        local timers = self.timers
        self.timers = {}
        for _, timer in ipairs(timers) do timer.fn() end
    end
    function w:CloseWindow()
        env.TransmogFrame.shown = false
        for _, fn in ipairs(onHide) do fn() end
    end
    w.ns.UI_Transmog = {_s = {}, OpenOffVendor = function() end}
    w:Load({"Views/Transmog/Tutorial.lua"})
    return w
end

T.test("the tour is offered once, on the Fitter tab", function()
    local w = Setup()
    w.ns.UI_Transmog:PrepareTutorialOffer()
    local warmUp = #w.tips
    w:OpenWindow()
    T.eq(#w.tips, warmUp + 1)
    local offer = w.tips[#w.tips]
    T.eq(offer.region, w.tab)
    T.eq(offer.info.buttonStyle, w.env.HelpTip.ButtonStyle.Close)
    T.contains(offer.info.text, "/fitter tutorial")
    T.eq(w.env.FitterSaved.TutorialOffered, true)
    w:OpenWindow()
    T.eq(#w.tips, warmUp + 1, "offered only once")
end)

T.test("dismissing the offer does not start the tour", function()
    local w = Setup()
    local started = 0
    w.ns.UI_Transmog:PrepareTutorialOffer()
    w:OpenWindow()
    w.ns.UI_Transmog.StartTutorial = function() started = started + 1 end
    local info = w.tips[#w.tips].info
    if info.onAcknowledgeCallback then info.onAcknowledgeCallback() end
    for _, timer in ipairs(w.timers) do timer.fn() end
    T.eq(started, 0)
end)

T.test("closing the window takes the offer with it", function()
    local w = Setup()
    w.ns.UI_Transmog:PrepareTutorialOffer()
    w:OpenWindow()
    local text = w.tips[#w.tips].info.text
    w:CloseWindow()
    T.eq(w.hidden[#w.hidden], text)
end)

T.test("a player who already started the tour is not offered it", function()
    local w = Setup()
    w.ns.UI_Transmog:StartTutorial()
    w.ns.UI_Transmog:PrepareTutorialOffer()
    local tips = #w.tips
    w:OpenWindow()
    T.eq(#w.tips, tips)
end)

T.test("no offer while the Fitter tab is hidden", function()
    local w = Setup()
    w.tab.visible = false
    w.ns.UI_Transmog:PrepareTutorialOffer()
    local tips = #w.tips
    w:OpenWindow()
    T.eq(#w.tips, tips)
    T.falsy(w.env.FitterSaved.TutorialOffered, "still to offer")
end)

T.test("the offer finds the Fitter tab through the window's tab bar", function()
    local w = Setup()
    local wc = w.env.TransmogFrame.WardrobeCollection
    wc.GetTabButton = nil
    wc.TabHeaders = {GetTabButton = function(_, id) return id == 4 and w.tab or nil end}
    w.ns.UI_Transmog:PrepareTutorialOffer()
    w:OpenWindow()
    T.eq(w.tips[#w.tips].region, w.tab)
end)

T.test("no tab button to point at means no offer and no error", function()
    local w = Setup()
    w.env.TransmogFrame.WardrobeCollection.GetTabButton = nil
    w.ns.UI_Transmog:PrepareTutorialOffer()
    local tips = #w.tips
    w:OpenWindow()
    T.eq(#w.tips, tips)
end)
