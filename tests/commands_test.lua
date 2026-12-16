-- Views/Commands.lua: /fitter and the addon compartment.
local T = require("harness")

local function Setup()
    local w = T.NewWorld()
    local calls = {}
    local function Record(name)
        return function(_, ...)
            table.insert(calls, name)
            w.lastArgs = {...}
        end
    end
    local env = w.env
    env.SlashCmdList = {}
    env.TransmogFrame = {shown = false, IsShown = function(self) return self.shown end}
    env.HideUIPanel = function(frame) table.insert(calls, "hide"); frame.shown = false end
    env.GameTooltip = setmetatable({}, {__index = function() return function() end end})
    w.ns.UI_Transmog = {OpenOffVendor = Record("open"), StartTutorial = Record("tutorial")}
    w.ns.UI_Options = {Open = Record("options")}
    w:Load({"Views/Commands.lua"})
    return w, calls
end

T.test("/fitter toggles the outfit window", function()
    local w, calls = Setup()
    w.env.SlashCmdList.FITTER("")
    T.eq(table.concat(calls, ","), "open")
    w.env.TransmogFrame.shown = true
    w.env.SlashCmdList.FITTER("  ")
    T.eq(table.concat(calls, ","), "open,hide")
end)

T.test("/fitter options opens settings", function()
    local w, calls = Setup()
    w.env.SlashCmdList.FITTER(" Options ")
    T.eq(table.concat(calls, ","), "options")
    T.eq(#w.lastArgs, 0, "opens the main page")
end)

T.test("/fitter tutorial starts the tour", function()
    local w, calls = Setup()
    w.env.SlashCmdList.FITTER("tutorial")
    T.eq(table.concat(calls, ","), "tutorial")
end)

T.test("/fitter help and unknown words print the commands", function()
    local w, calls = Setup()
    w.env.SlashCmdList.FITTER("help")
    local help = table.concat(w.printed, "\n")
    for _, command in ipairs({"/fitter options", "/fitter tutorial", "/fitter help"}) do
        T.contains(help, command)
    end
    local lines = #w.printed
    w.env.SlashCmdList.FITTER("bogus")
    T.eq(#w.printed, 2 * lines, "unknown word prints the same help")
    T.eq(#calls, 0)
end)

T.test("right-click on the compartment opens settings (both call styles)", function()
    local w, calls = Setup()
    local OnClick = w.env.FitterOutfitSettings
    OnClick("Fitter", "RightButton")
    OnClick("Fitter", {buttonName = "RightButton"})
    T.eq(table.concat(calls, ","), "options,options")
    OnClick("Fitter", "LeftButton")
    OnClick("Fitter", {buttonName = "LeftButton"})
    OnClick()
    T.eq(table.concat(calls, ","), "options,options,open,open,open")
end)
