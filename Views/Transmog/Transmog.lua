

local addonName, ns = ...

local UI_Transmog = {}
ns.UI_Transmog = UI_Transmog

-- Shared mutable UI state. Cross-file consumers read/write via
-- ns.UI_Transmog._s once this file has been loaded.
local s = {}
UI_Transmog._s = s

local Fitter = ns.Fitter

-- For non-interactive frames (models, scenes) created on demand while
-- TransmogFrame is open.  Gamepad SmartNavigation hooks CreateFrame and
-- rebuilds the open panel's navigation data inside our execution, tainting
-- it; creating unparented and attaching with SetParent skips that rebuild.
-- Buttons must NOT use this: navigation would never learn about them.
function UI_Transmog._CreateDetachedFrame(frameType, name, parent, template)
    local frame = CreateFrame(frameType, name, nil, template)
    frame:SetParent(parent)
    return frame
end

function UI_Transmog:GetViewedOutfitID()
    local api = C_TransmogOutfitInfo
    return api and api.GetCurrentlyViewedOutfitID
        and api.GetCurrentlyViewedOutfitID() or nil
end

function UI_Transmog:GetViewedOutfitData(create)
    local id = self:GetViewedOutfitID()
    if not id or id == 0 then return nil end
    return ns.Settings.GetOutfitData(id, create), id
end

function UI_Transmog:GetActiveOutfitID()
    local api = C_TransmogOutfitInfo
    return api and api.GetActiveOutfitID and api.GetActiveOutfitID() or nil
end

function UI_Transmog:SetToyFrameShown(shown)
    if not s.toyFrame then return false end
    if InCombatLockdown() then
        s.toyFrameShownAfterCombat = shown == true
        return false
    end
    s.toyFrameShownAfterCombat = nil
    s.toyFrame:SetShown(shown == true)
    return true
end

function UI_Transmog:HideEmoteCreatePopup()
    if s.emoteCreatePopup then
        s.emoteCreatePopup:Hide()
    end
end

function UI_Transmog:HideTransientPopups()
    self:HideEmoteCreatePopup()
    if s.loadoutPopup then s.loadoutPopup:Hide() end
    if s.characterExportPopup then s.characterExportPopup:Hide() end
    if StaticPopup_Hide then
        StaticPopup_Hide("FITTER_IMPORT_CHARACTER_CONFIGURATION")
        StaticPopup_Hide("FITTER_APPLY_LOADOUT")
        StaticPopup_Hide("FITTER_DELETE_LOADOUT")
        StaticPopup_Hide("FITTER_RESET_CHARACTER_CONFIGURATION")
        StaticPopup_Hide("FITTER_RESET_OUTFIT_CONFIGURATION")
    end
end

s.uiTimers = {}

function UI_Transmog:ScheduleTimer(delay, callback, group)
    if not C_Timer or not C_Timer.NewTimer then return nil end
    local timer
    timer = C_Timer.NewTimer(delay, function()
        s.uiTimers[timer] = nil
        callback()
    end)
    s.uiTimers[timer] = group or true
    return timer
end

function UI_Transmog:CancelUITimers(group)
    for timer, timerGroup in pairs(s.uiTimers) do
        if not group or timerGroup == group then
            if timer and timer.Cancel then timer:Cancel() end
            s.uiTimers[timer] = nil
        end
    end
    if not group or group == "toy-retry" then s.toyRetryPending = false end
    if not group or group == "hearthstone-retry" then
        s.hearthstoneRetryPending = false
    end
end

function UI_Transmog:Cleanup()
    self:HideTransientPopups()
    GameTooltip:Hide()
    if self.StopEmotePreview then self:StopEmotePreview() end
    self:CancelUITimers()
    s.mountPreviewRequest = (s.mountPreviewRequest or 0) + 1
    s.hearthstonePreviewRequest = (s.hearthstonePreviewRequest or 0) + 1
    if self.ClearMountPreview then self:ClearMountPreview() end
    if self.RestoreHearthstonePreviewOutfit then self:RestoreHearthstonePreviewOutfit() end
    s.previewHearthstoneActive = nil
    for _, frames in ipairs({
        s.flyingModelFrames, s.groundModelFrames,
        s.aquaticModelFrames, s.petModelFrames,
        s.hearthstoneModelFrames,
    }) do
        for _, frame in ipairs(frames or {}) do
            frame.modelUpdateID = (frame.modelUpdateID or 0) + 1
            frame.mountData = nil
            frame.petGUID = nil
            frame.petIndex = nil
            frame.item = nil
            if frame.hoverHighlight then frame.hoverHighlight:Hide() end
            if frame.container and frame.container.HideCollectionHover then
                frame.container:HideCollectionHover()
            end
            if frame.model and frame.model.ClearModel then
                frame.model:ClearModel()
            elseif frame.model and frame.model.ClearScene then
                frame.model:ClearScene()
            end
        end
    end
    s.flyingPagedMounts = {}
    s.groundPagedMounts = {}
    s.aquaticPagedMounts = {}
    s.petPagedPets = {}
    s.hearthstonePagedItems = {}
    s.toyPagedItems = {}
    for _, card in ipairs(s.hunterPetCards or {}) do
        card.petInfo = nil
        if card.model and card.model.ClearModel then card.model:ClearModel() end
        if card.hoverHighlight then card.hoverHighlight:Hide() end
    end
    wipe(s.savedMountsScratch)
    wipe(s.mountListCache)
    if InCombatLockdown() then
        s.toyRefreshAfterCombat = true
    elseif s.toyButtons and self.UpdateToyPageDisplay then
        self:UpdateToyPageDisplay()
    end
end


s.mountSlotsRegistered = false 


s.flyingModelFrames = {}  
s.flyingPagedMounts = {}  
s.flyingCurrentPage = 1
s.flyingTotalPages = 1

s.groundModelFrames = {}  
s.groundPagedMounts = {}  
s.groundCurrentPage = 1
s.groundTotalPages = 1

s.aquaticModelFrames = {}  
s.aquaticPagedMounts = {}  
s.aquaticCurrentPage = 1
s.aquaticTotalPages = 1

s.petModelFrames = {}  
s.petPagedPets = {}  
s.petCurrentPage = 1
s.petTotalPages = 1
s.hearthstonePagedItems = {}
s.hearthstoneCurrentPage = 1
s.hearthstoneTotalPages = 1
s.toyPagedItems = {}
s.toyCurrentPage = 1
s.toyTotalPages = 1


s.additionalTabInitialized = false
s.zonesViewInitialized = false
s.emotesViewInitialized = false
s.flyingPagedInitialized = false
s.groundPagedInitialized = false
s.aquaticPagedInitialized = false
s.petPagedInitialized = false
s.hunterPetInitialized = false
s.hearthstonePagedInitialized = false
s.toyPagedInitialized = false
s.fitterPagedWasViewed = false
s.mountIconsInitialized = false
s.titleDropdownInitialized = false

s.mountListCache = {}
s.savedMountsScratch = {}

s.flyingSearchString = ""
s.groundSearchString = ""
s.aquaticSearchString = ""
s.petSearchString = ""
s.petHideDuplicateNames = true
s.hunterPetCheckedOnly = false
s.hunterPetShowActive = false
s.hunterPetShowStabled = false
s.flyingShowNotCollected = false
s.groundShowNotCollected = false
s.aquaticShowNotCollected = false
s.petShowNotCollected = false

s.hearthstoneSearchString = ""
s.toySearchString = ""
s.hearthstoneShowNotCollected = false
s.toyShowNotCollected = false
s.hearthstoneCheckedOnly = false
s.toyCheckedOnly = false
s.emoteCheckedOnly = false
s.emoteCustomOnly = false
s.additionalSearchString = ""
s.additionalCheckedOnly = false
s.zonesSelectedBiomes = {}    
s.zonesSelectedExpansions = {} 
s.zonesSelectedContinents = {}
s.zonesMode = "zones"

s.flyingCheckedOnly = false
s.groundCheckedOnly = false
s.groundFilterFlying = false
s.groundFilterGround = false
s.aquaticCheckedOnly = false
s.petCheckedOnly = false
s.petSelectedFamilies = {}

s.flyingSelectedExpansions = {}
s.groundSelectedExpansions = {}
s.aquaticSelectedExpansions = {}
s.petSelectedExpansions = {}

function UI_Transmog:InvalidateMountListCache()
    wipe(s.mountListCache)
end

function UI_Transmog:Initialize()
    if s.additionalFrame then
        return  
    end
    
    if not TransmogFrame or not TransmogFrame.WardrobeCollection then
        return
    end
    
    if TransmogFrame.WardrobeCollection.fitterAdditionalTabID then
        return
    end
    
    s.additionalFrame = CreateFrame("Frame", "FitterAdditionalFrame", TransmogFrame.WardrobeCollection.TabContent)
    s.additionalFrame:SetAllPoints(true)
    s.additionalFrame:Hide()

    self:CreatePages()

    -- Toy entries own secure action overlays and therefore cannot be created
    -- or configured once combat lockdown begins.  Prepare the lazy page while
    -- the transmog UI is initialized so its existing catalogue remains
    -- available if combat starts before the user first visits it.
    if not InCombatLockdown() then
        s.toyPagedInitialized = self:InitializeToyPaged() ~= false
        if s.toyPagedInitialized then self:RefreshToyList() end
    end

    s.additionalFrame:SetScript("OnShow", function()
        if not s.additionalTabInitialized then
            self:InitializeAdditionalTab()
            s.additionalTabInitialized = true
        end
        UI_Transmog:HidePages()
        if TransmogFrame and TransmogFrame.WardrobeCollection then
            local wc = TransmogFrame.WardrobeCollection
            if wc.TabContent and wc.TabContent.ItemsFrame then
                wc.TabContent.ItemsFrame:Hide()
            end
        end
    end)
    s.additionalFrame:SetScript("OnHide", function()
        if s.loadoutPopup then s.loadoutPopup:Hide() end
        if ns.MountConditionalsUI then ns.MountConditionalsUI.HidePopup("character") end
    end)
    
    TransmogFrame.WardrobeCollection.fitterAdditionalTabID =
        TransmogFrame.WardrobeCollection:AddNamedTab("Fitter", s.additionalFrame)
    

    local function HideAllPaged(keep)
        UI_Transmog:HideTransientPopups()
        UI_Transmog:CancelUITimers()
        UI_Transmog:HidePages(keep)
    end

    -- Hook this tab owner, not TabSystemOwnerMixin itself.  The mixin is shared
    -- by unrelated Blizzard UI (including the damage meter); a global hook
    -- causes those callers to resume after addon code and taints comparisons
    -- against secret combat values.
    local wardrobeCollection = TransmogFrame.WardrobeCollection
    hooksecurefunc(wardrobeCollection, "SetTab", function(owner, tabID)
        local wc = owner
        local selectedSlotData = TransmogFrame.CharacterPreview
            and TransmogFrame.CharacterPreview.GetSelectedSlotData
            and TransmogFrame.CharacterPreview:GetSelectedSlotData()
        local pagedFrame = selectedSlotData and selectedSlotData.fitterPagedFrame or nil

        if tabID == wc.itemsTabID and pagedFrame then

            if wc.TabContent and wc.TabContent.ItemsFrame then
                wc.TabContent.ItemsFrame:Hide()
            end
            HideAllPaged(pagedFrame)
            pagedFrame:Show()
        else

            HideAllPaged(nil)
        end
    end)

    -- The wardrobe's tab system can show its registered content directly,
    -- without every transition going through TransmogWardrobeMixin:SetTab.
    -- Our paged views are siblings of those frames (they cannot be children of
    -- ItemsFrame because ItemsFrame is hidden while a Fitter page is open), so
    -- explicitly hide them whenever Blizzard shows a non-items tab.
    local tabContent = wardrobeCollection.TabContent
    for _, frame in ipairs({
        tabContent and tabContent.SetsFrame,
        tabContent and tabContent.CustomSetsFrame,
        tabContent and tabContent.SituationsFrame,
    }) do
        if frame then
            frame:HookScript("OnShow", function()
                HideAllPaged(nil)
            end)
        end
    end

    if TransmogFrame.WardrobeCollection.TabContent
        and TransmogFrame.WardrobeCollection.TabContent.ItemsFrame then
        TransmogFrame.WardrobeCollection.TabContent.ItemsFrame:HookScript("OnHide", function()
            local wc = TransmogFrame.WardrobeCollection
            local activeTab = TabSystemOwnerMixin.GetTab(wc)
            if activeTab ~= wc.itemsTabID then
                HideAllPaged(nil)
            end
        end)
    end
    

    hooksecurefunc(TransmogFrame, "SelectSlot", function()
        s.selectedFitterCategory = nil
        UI_Transmog:HideTransientPopups()

        local wc = TransmogFrame.WardrobeCollection
        if TabSystemOwnerMixin.GetTab(wc) == wc.itemsTabID then
            if wc.TabContent and wc.TabContent.ItemsFrame then
                wc.TabContent.ItemsFrame:Show()
            end
        end

        UI_Transmog:HidePages()
        if s.additionalFrame then s.additionalFrame:Hide() end
    end)
    
    UI_Transmog:InitializeTitleDropdown()
    UI_Transmog:InitializeViewWithoutTransmogToggle()
    
    self:InitializeMountIcons()
    self:InitializeOffVendorMode()

    if self.CacheViewedZoneSituations then
        self:CacheViewedZoneSituations()
    end
    
    self:RefreshFeatureVisibility()

    self:PrebuildPages()
    self:PrepareTutorialOffer()

    TransmogFrame:HookScript("OnHide", function()
        UI_Transmog:Cleanup()

        if s.fitterPagedWasViewed then
            s.fitterPagedWasViewed = false
            UI_Transmog:ScheduleTimer(1, function()
                collectgarbage("collect")
            end)
        end
    end)
end


function UI_Transmog:RefreshFeatureVisibility()
    if s.zonesViewInitialized then
        if s.zonesSearchBox then s.zonesSearchBox:Show() end
        if s.zonesFilterDropdown then s.zonesFilterDropdown:Show() end
    end
end

function UI_Transmog:RefreshActiveMountMacro(preferredMountID)
    local currentOutfitID = self:GetViewedOutfitID()
    local activeOutfitID = self:GetActiveOutfitID()
    if not currentOutfitID or currentOutfitID ~= activeOutfitID then return end

    if InCombatLockdown() then
        ns.MarkMacroRefreshPending()
        ns.NotifyCombatDeferral()
        return
    end

    if ns.IsClassMountMacroEnabled() then
        ns.state.nextMountToSummon = preferredMountID or ns.Mount.SelectNext(false, ns.GetMountOutfitID())
        ns.Macro.UpdateForCurrentState()
        return
    end

    local mountID = preferredMountID
    if mountID ~= nil then
        ns.state.nextMountToSummon = mountID
    else
        mountID = Fitter:SelectNextMount()
    end
    ns.Macro.UpdateMacroForMount(mountID)
end

function UI_Transmog:InitializeAdditionalTab()
    self:InitializeLoadouts()
end

function UI_Transmog:InitializeZonesView()
    self:InitializeZoneSection()
end

function UI_Transmog:_ShowPagedFrame(target, updateMethod)
    self:HideTransientPopups()

    if TransmogFrame and TransmogFrame.WardrobeCollection then
        TransmogFrame.WardrobeCollection:SetToItemsTab()
        local tabContent = TransmogFrame.WardrobeCollection.TabContent
        if tabContent and tabContent.ItemsFrame then
            tabContent.ItemsFrame:Hide()
        end
    end
    if s.additionalFrame and s.additionalFrame ~= target then s.additionalFrame:Hide() end
    self:HidePages(target)
    if target then
        if target ~= s.toyFrame or self:SetToyFrameShown(true) then
            target:Show()
        end
        if updateMethod then self[updateMethod](self) end
    end
end

function UI_Transmog:ShowZones()
    if not s.zonesViewInitialized then
        self:InitializeZonesView()
        s.zonesViewInitialized = true
    end
    self:_ShowPagedFrame(s.zonesFrame, "RefreshZonesList")
end


