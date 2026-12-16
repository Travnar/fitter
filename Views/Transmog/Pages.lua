local addonName, ns = ...

-- The pages Fitter shows in the transmog window in place of the items list.
local UI_Transmog = ns.UI_Transmog
local s = UI_Transmog._s

-- key: the state field holding the frame. prev/next/initialize/onShow/onHide
-- name UI_Transmog methods; initialize runs on the first show and returns
-- false to run again next time. prebuild says whether PrebuildPages builds it.
local PAGES = {
    {key = "zonesFrame", name = "FitterZonesFrame",
        prev = "ZonePagePrev", next = "ZonePageNext",
        initialize = "InitializeZonesView", initializedField = "zonesViewInitialized",
        onShow = "RefreshZonesList"},
    {key = "emotesFrame", name = "FitterEmotesFrame",
        prev = "EmotePagePrev", next = "EmotePageNext",
        initialize = "InitializeEmotesView", initializedField = "emotesViewInitialized",
        onShow = "RefreshEmoteRows", onHide = "HideEmoteCreatePopup"},
    {key = "flyingFrame", name = "FitterFlyingFrame",
        prev = "FlyingPagePrev", next = "FlyingPageNext",
        initialize = "InitializeFlyingPaged", initializedField = "flyingPagedInitialized",
        prebuild = function() return ns.Features.FlyingMounts end},
    {key = "groundFrame", name = "FitterGroundFrame",
        prev = "GroundPagePrev", next = "GroundPageNext",
        initialize = "InitializeGroundPaged", initializedField = "groundPagedInitialized"},
    {key = "aquaticFrame", name = "FitterAquaticFrame",
        prev = "AquaticPagePrev", next = "AquaticPageNext",
        initialize = "InitializeAquaticPaged", initializedField = "aquaticPagedInitialized",
        prebuild = function() return ns.Features.AquaticMounts end},
    {key = "petFrame", name = "FitterPetFrame",
        prev = "PetPagePrev", next = "PetPageNext",
        initialize = "InitializePetPaged", initializedField = "petPagedInitialized"},
    {key = "hunterPetFrame", name = "FitterHunterPetFrame",
        prev = "HunterPetPagePrev", next = "HunterPetPageNext",
        initialize = "InitializeHunterPets", initializedField = "hunterPetInitialized",
        onShow = "RefreshHunterPets",
        available = function() return ns.HunterPet and ns.HunterPet.IsAvailable() end},
    {key = "hearthstoneFrame", name = "FitterHearthstoneFrame",
        prev = "HearthstonePagePrev", next = "HearthstonePageNext",
        initialize = "InitializeHearthstonePaged",
        initializedField = "hearthstonePagedInitialized"},
    {key = "toyFrame", name = "FitterToyFrame",
        prev = "ToyPagePrev", next = "ToyPageNext",
        initialize = "InitializeToyPaged", initializedField = "toyPagedInitialized",
        hide = function(self) self:SetToyFrameShown(false) end},
}

local function CreatePage(page)
    local frame = CreateFrame("Frame", page.name, TransmogFrame.WardrobeCollection.TabContent)
    frame:SetAllPoints(true)
    frame:Hide()
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(_, delta)
        UI_Transmog[delta > 0 and page.prev or page.next](UI_Transmog)
    end)
    frame:SetScript("OnShow", function()
        s.fitterPagedWasViewed = true
        if not s[page.initializedField] then
            s[page.initializedField] = UI_Transmog[page.initialize](UI_Transmog) ~= false
        end
        if page.onShow then UI_Transmog[page.onShow](UI_Transmog) end
    end)
    if page.onHide then
        frame:SetScript("OnHide", function() UI_Transmog[page.onHide](UI_Transmog) end)
    end
    s[page.key] = frame
end

function UI_Transmog:CreatePages()
    for _, page in ipairs(PAGES) do
        if not page.available or page.available() then CreatePage(page) end
    end
end

-- Hides the Fitter pages shown in place of the items list, except keep. The
-- Fitter tab's own frame belongs to the tab system and is not one of them.
function UI_Transmog:HidePages(keep)
    for _, page in ipairs(PAGES) do
        local frame = s[page.key]
        if frame and frame ~= keep then
            if page.hide then page.hide(self) else frame:Hide() end
        end
    end
end

-- Build every page's frames up front rather than on first view.  Pages that
-- create frames while TransmogFrame is open taint gamepad SmartNavigation
-- (see _CreateDetachedFrame); Initialize runs before the panel is first
-- shown, so frames created here are safe.  OnShow handlers still refresh.
function UI_Transmog:PrebuildPages()
    local function Build(method, flag)
        if s[flag] or type(self[method]) ~= "function" then return end
        s[flag] = self[method](self) ~= false
    end
    Build("InitializeAdditionalTab", "additionalTabInitialized")
    for _, page in ipairs(PAGES) do
        if s[page.key] and (not page.prebuild or page.prebuild()) then
            Build(page.initialize, page.initializedField)
        end
    end
end
