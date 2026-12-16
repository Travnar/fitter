local addonName, ns = ...
local L = ns.L

local function ToggleOutfitWindow()
    if TransmogFrame and TransmogFrame:IsShown() then
        HideUIPanel(TransmogFrame)
    else
        ns.UI_Transmog:OpenOffVendor()
    end
end

local function PrintHelp()
    ns.Print(L["Commands:"])
    for _, command in ipairs({
        {"/fitter", L["open or close the outfit window"]},
        {"/fitter options", L["open Fitter's settings"]},
        {"/fitter tutorial", L["take a tour of the outfit window"]},
        {"/fitter help", L["list these commands"]},
    }) do
        ns.Print(string.format("|cffffd200%s|r - %s", command[1], command[2]))
    end
end

local COMMANDS = {
    [""] = ToggleOutfitWindow,
    options = function() ns.UI_Options:Open() end,
    tutorial = function() ns.UI_Transmog:StartTutorial() end,
}

SLASH_FITTER1 = "/fitter"
SlashCmdList.FITTER = function(message)
    local command = COMMANDS[(message or ""):match("^%s*(%S*)"):lower()]
    if command then command() else PrintHelp() end
end

-- The key binding, the Outfit Window macro and the addon compartment call
-- this. The compartment passes the mouse button by name, or inside a table on
-- clients with the newer menus.
function FitterOutfitSettings(_, mouseButton)
    if type(mouseButton) == "table" then mouseButton = mouseButton.buttonName end
    if mouseButton == "RightButton" then
        ns.UI_Options:Open()
    else
        ToggleOutfitWindow()
    end
end
FitO = ToggleOutfitWindow

function FitterCompartment_OnEnter(_, menuButtonFrame)
    GameTooltip:SetOwner(menuButtonFrame, "ANCHOR_LEFT")
    GameTooltip:SetText(addonName, 1, 1, 1)
    GameTooltip:AddLine(L["Click to open the outfit window."], 1, 0.82, 0, true)
    GameTooltip:AddLine(L["Right-click to open the settings."], 1, 0.82, 0, true)
    GameTooltip:Show()
end

function FitterCompartment_OnLeave()
    GameTooltip:Hide()
end
