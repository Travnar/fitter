-- A guided tour of the outfit window, shown as Blizzard HelpTips.
local addonName, ns = ...
local L = ns.L
local UI_Transmog = ns.UI_Transmog
local s = UI_Transmog._s

local tour
local hooksInstalled = false

local function Shown(frame)
    return frame and frame:IsShown() and frame or nil
end

-- The Fitter tab's button, from the window's tab bar or the window itself.
local function GetFitterTabButton()
    local wc = TransmogFrame.WardrobeCollection
    local tabID = wc.fitterAdditionalTabID
    if not tabID then return nil end
    for _, tabs in ipairs({wc.TabHeaders or false, wc}) do
        if tabs and tabs.GetTabButton then return tabs:GetTabButton(tabID) end
    end
end

local function ShowFitterTab()
    local wc = TransmogFrame.WardrobeCollection
    if wc.fitterAdditionalTabID
        and not (s.additionalFrame and s.additionalFrame:IsShown()) then
        wc:SetTab(wc.fitterAdditionalTabID)
    end
end

local function BuildSteps()
    local Point, Alignment = HelpTip.Point, HelpTip.Alignment
    local steps = {}
    local function Add(step) steps[#steps + 1] = step end
    -- A step about a control inside a slot's page. slot opens the page; key is
    -- the control's field in s, or a function returning the control.
    local function AddControl(slot, key, title, text, point, alignment)
        Add({
            title = title,
            text = text,
            slot = slot,
            target = function()
                if type(key) == "function" then return Shown(key()) end
                return Shown(s[key])
            end,
            point = point or Point.LeftEdgeCenter,
            alignment = alignment,
        })
    end
    local function AddFitterTabControl(key, title, text)
        Add({
            title = title,
            text = text,
            enter = ShowFitterTab,
            target = function() return Shown(s[key]) end,
            point = Point.LeftEdgeCenter,
        })
    end

    local mountPrefix = ns.Features.FlyingMounts and "flying" or "ground"
    local mountSlot = mountPrefix .. "SlotFrame"

    Add({
        title = L["Key Bindings and Macros"],
        text = L["Mounts, toys, titles and outfit changes need a button press. Bind Fitter's actions under Options > Keybindings > Fitter, or create its macros under Options > AddOns > Fitter and place them on your action bars.\n\nUse Fitter's mount action as your normal mount button.\n\nClose the window at any time to end the tutorial."],
        target = function() return TransmogFrame.CharacterPreview end,
        point = Point.TopEdgeCenter,
        centered = true,
    })
    Add({
        title = L["Outfits"],
        text = L["Fitter adds mounts, pets, hearthstones, toys, titles and more to your outfits. Select an outfit here, and everything you choose in this window is saved to it."],
        target = function() return TransmogFrame.OutfitCollection end,
        point = Point.RightEdgeCenter,
    })

    Add({
        title = L["Mounts"],
        text = ns.Features.FlyingMounts
            and L["These slots hold the outfit's flying, ground and aquatic mounts. Select a slot, then choose one or more mounts. With several chosen, Fitter picks one at random."]
            or L["This slot holds the outfit's mounts. Select it, then choose one or more mounts. With several chosen, Fitter picks one at random."],
        slot = mountSlot,
        point = Point.TopEdgeCenter,
        alignment = Alignment.Left,
    })
    AddControl(mountSlot,
        function()
            local entry = (s[mountPrefix .. "ModelFrames"] or {})[1]
            return entry and entry.container
        end,
        L["Choosing Mounts"],
        L["Click a mount to add it to the outfit, and click it again to remove it. Chosen mounts keep a highlighted border.\n\nRight-click a mount to set it as a favorite, preview it on your character, or summon it. Favorites are listed first."])
    AddControl(mountSlot, mountPrefix .. "IgnoreButton",
        L["Ignore, Random and Disable"],
        L["Ignore leaves this slot to your account-wide selection. Random Mount summons any mount of this type. The Disable card, first in the list, turns this mount type off for the outfit.\n\nChoosing a specific mount turns these off."])
    AddControl(mountSlot, mountPrefix .. "PagedSearchBox",
        L["Search"],
        L["Type part of a name to narrow the list.\n\nSearch, Filter and the right-click menus work the same way on every Fitter page."],
        Point.BottomEdgeCenter)
    AddControl(mountSlot, mountPrefix .. "PagedSourcesDropdown",
        L["Filter"],
        L["Filter narrows the list further.\n\nSelected shows only what the outfit already uses.\nNot Collected also lists what you do not own yet.\nExpansions shows only the expansions you check.\n\nWhile a filter is active, the reset button on its corner clears it. Other pages add their own filter options."],
        Point.BottomEdgeCenter, Alignment.Right)

    Add({
        title = L["Pets"],
        text = L["Choose one or more companion pets. Fitter summons one automatically when your outfit changes."],
        slot = "petSlotFrame",
        point = Point.RightEdgeCenter,
    })
    AddControl("petSlotFrame", "petPagedSourcesDropdown",
        L["Pet Filters"],
        L["Pets add two filter options. Pet Families shows only the families you check. Hide Duplicate Names, on by default, lists a pet once when you own several with the same name."],
        Point.BottomEdgeCenter, Alignment.Right)
    AddControl("petSlotFrame",
        function()
            local frame = (s.petModelFrames or {})[1]
            return frame and frame.container
        end,
        L["Summon Settings"],
        L["Right-click a pet to set it as a favorite, preview it or summon it.\n\nFor a pet the outfit uses, the same menu chooses when Fitter summons it: on outfit change, entering the world, mounting, dismounting, changing zone or leaving stealth."])

    if s.hunterPetFrame then
        Add({
            title = L["Hunter Pets"],
            text = L["Choose the hunter pets that go with this outfit. Fitter calls one when you use its macros or key bindings."],
            slot = "hunterPetSlotFrame",
            point = Point.TopEdgeCenter,
        })
    end

    Add({
        title = L["Hearthstones"],
        text = L["Choose one or more hearthstones. Fitter's hearthstone action uses one at random, or any hearthstone you own when none are chosen."],
        slot = "hearthstoneSlotFrame",
        point = Point.LeftEdgeCenter,
    })

    Add({
        title = L["Cosmetic Toys"],
        text = L["Choose toys to use with this outfit. They are used when you press Fitter's mount action."],
        slot = "toySlotFrame",
        point = Point.TopEdgeCenter,
        alignment = Alignment.Right,
    })
    if s.toyAddButton then
        AddControl("toySlotFrame", "toyAddButton",
            L["Add Toy By ID"],
            L["Fitter lists toys known to be cosmetic. To use another toy, add it here by its item ID.\n\nAdded toys can be removed from their right-click menu, and the Added Toys filter shows only them."])
    end

    Add({
        title = L["Conditions"],
        text = L["Associate this outfit with zones, holidays and activities. Fitter switches to a matching outfit when you press its mount action."],
        slot = "zonesSlotFrame",
        point = Point.LeftEdgeCenter,
    })
    AddControl("zonesSlotFrame", "zonesModeDropdown",
        L["Condition Types"],
        L["This dropdown switches the list between Zones, Holidays and Activities. An outfit can have conditions of every type.\n\nZones and Holidays apply while you are in the zone or the holiday is active. Activities, such as Fishing and Sit, apply when you use that activity's macro or key binding."],
        Point.BottomEdgeCenter, Alignment.Right)
    AddControl("zonesSlotFrame",
        function() return (s.zoneButtons or {})[1] end,
        L["Choosing Conditions"],
        L["Click an entry to add it to the outfit, and click it again to remove it. Hover over an entry to see every outfit that uses it, and right-click it to set a favorite.\n\nAn activity can be dragged to your action bar to place its macro."])
    AddControl("zonesSlotFrame", "zonesFilterDropdown",
        L["Zone Filters"],
        L["For zones, Filter adds Continents, Expansions and Biomes.\n\nSelect All and Clear only affect the entries currently listed, so filter first to assign a whole continent or biome at once."],
        Point.BottomEdgeCenter, Alignment.Right)

    Add({
        title = L["Emotes"],
        text = L["Choose emotes for your character to perform while wearing this outfit, such as when mounting, resting or targeting someone."],
        slot = "emotesSlotFrame",
        point = Point.BottomEdgeCenter,
        alignment = Alignment.Right,
    })
    AddControl("emotesSlotFrame",
        function() return (s.emoteButtons or {})[1] end,
        L["Emote Triggers"],
        L["Click an emote to choose when your character performs it, such as mounting, entering combat, eating, going AFK or equipping this outfit. Social and Biomes open more choices.\n\nRight-click an emote to set a favorite or preview its animation."])
    AddControl("emotesSlotFrame", "emoteAddButton",
        L["Custom Emotes"],
        L["Add New Emote creates an emote with your own text, for this character or your whole account.\n\nFilter separates Default and Custom emotes, and can show only Animation or Voiceline emotes."])

    Add({
        title = L["Title"],
        text = L["Choose a title to wear with this outfit. It is applied when you press Fitter's mount action."],
        target = function()
            if s.titleSearch and s.titleSearch:IsShown() then return s.titleSearch end
            return s.titleDropdown
        end,
        point = Point.BottomEdgeCenter,
    })

    Add({
        title = "Fitter",
        text = L["The Fitter tab saves an outfit's choices as a loadout to reuse on other outfits, shares them in chat, and sets up mount modifiers."],
        enter = ShowFitterTab,
        target = function() return GetFitterTabButton() or s.additionalFrame end,
        point = Point.TopEdgeCenter,
    })
    AddFitterTabControl("characterExportRow",
        L["Character Configuration"],
        L["These rows copy all of this character's Fitter settings to another character, either as a string to copy and paste or as account macros the other character imports.\n\nReset Character Configuration clears the Fitter settings of every outfit on this character."])
    AddFitterTabControl("mountConditionalsDropdown",
        L["Mount Modifiers"],
        L["A mount modifier makes Fitter's mount action use an ability, toy or mount of your choice while a modifier is active: holding Shift, Ctrl or Alt, falling, in combat, indoors or swimming.\n\nAdd one with the plus button. This dropdown lists your mount modifiers; choose one to remove it."])
    AddFitterTabControl("outfitShareButton",
        L["Reset and Share"],
        L["Reset Outfit Configuration clears the selected outfit's Fitter settings.\n\nShare places a link in the chat box. Other Fitter users can click it to apply your configuration to one of their outfits."])
    AddFitterTabControl("loadoutApplyDropdown",
        L["Loadouts"],
        L["A loadout is a saved copy of an outfit's Fitter settings, kept for this character or your whole account.\n\nAdd New Loadout saves the selected outfit. Apply Loadout replaces the selected outfit's settings with a loadout, and Delete Loadout removes one."])
    return steps
end

local function HideTip()
    if tour and tour.tipText then
        HelpTip:Hide(UIParent, tour.tipText)
        tour.tipText = nil
    end
end

local EnterStep

local function AnchorTip()
    HideTip()
    local step = tour.steps[tour.index]
    local target = step.target and step.target() or step.slot and s[step.slot]
        or TransmogFrame.CharacterPreview
    local isLast = tour.index == #tour.steps
    local heading = string.format(L["%s (%d/%d)"], step.title, tour.index, #tour.steps)
    local text = NORMAL_FONT_COLOR:WrapTextInColorCode(heading) .. "\n\n" .. step.text
    local thisTour = tour

    tour.tipText = text
    -- Parented to UIParent rather than TransmogFrame: see
    -- UI_Transmog._CreateDetachedFrame.
    HelpTip:Show(UIParent, {
        text = text,
        textJustifyH = "LEFT",
        buttonStyle = isLast
            and (HelpTip.ButtonStyle.GotIt or HelpTip.ButtonStyle.Okay)
            or HelpTip.ButtonStyle.Next,
        targetPoint = step.point,
        alignment = step.alignment,
        hideArrow = step.centered,
        offsetY = step.centered and -(target:GetHeight() / 2 + 80) or 0,
        autoEdgeFlipping = true,
        onAcknowledgeCallback = function()
            if tour ~= thisTour then return end
            tour.tipText = nil
            -- Wait for HelpTip to release this tip, so the next step reuses
            -- its frame instead of creating one while TransmogFrame is open.
            C_Timer.After(0, function()
                if tour ~= thisTour then return end
                if isLast then
                    tour = nil
                else
                    tour.index = tour.index + 1
                    EnterStep()
                end
            end)
        end,
    }, target)
end

EnterStep = function()
    local step = tour.steps[tour.index]
    local slotFrame = step.slot and s[step.slot]
    if slotFrame and slotFrame.isFitterMountSlot then
        -- Reselecting an open page resets its search, filters and page.
        local page = slotFrame.slotData and slotFrame.slotData.fitterPagedFrame
        if not (page and page:IsShown()) then
            slotFrame:Click("LeftButton")
        end
    end
    if step.enter then step.enter() end
    AnchorTip()
end

local function InstallHooks()
    if hooksInstalled then return end
    hooksInstalled = true

    TransmogFrame:HookScript("OnHide", function()
        UI_Transmog:StopTutorial()
    end)

    -- SetupSlots releases and re-acquires the slot frames the tips point at.
    hooksecurefunc(TransmogFrame.CharacterPreview, "SetupSlots", function()
        local thisTour = tour
        if not thisTour then return end
        C_Timer.After(0, function()
            if tour == thisTour and tour.tipText then AnchorTip() end
        end)
    end)
end

function UI_Transmog:StopTutorial()
    if not tour then return end
    HideTip()
    tour = nil
end

local OFFER_TEXT = L["New to Fitter? Take a quick tour of what it adds to your outfits.\n\nYou can also start it later with /fitter tutorial."]

local function HideOffer()
    HelpTip:Hide(UIParent, OFFER_TEXT)
end

function UI_Transmog:StartTutorial()
    if not HelpTip then return end
    FitterSaved.TutorialOffered = true
    HideOffer()
    self:StopTutorial()

    if not (TransmogFrame and TransmogFrame:IsShown()) then
        -- Create the tip frame before TransmogFrame opens; see
        -- UI_Transmog._CreateDetachedFrame.
        if HelpTip:Show(UIParent, { text = " " }) then
            HelpTip:Hide(UIParent, " ")
        end
        self:OpenOffVendor()
    elseif SettingsPanel and SettingsPanel:IsShown() then
        HideUIPanel(SettingsPanel)
    end
    if not (TransmogFrame and TransmogFrame:IsShown()) or not s.mountIconsInitialized then
        return
    end

    InstallHooks()
    tour = { index = 1, steps = BuildSteps() }
    EnterStep()
end

-- Offers the tour once, on the Fitter tab, the next time the outfit window
-- opens. Call before TransmogFrame is shown.
function UI_Transmog:PrepareTutorialOffer()
    if not HelpTip or FitterSaved.TutorialOffered then return end
    -- Create the tip frame before TransmogFrame opens; see
    -- UI_Transmog._CreateDetachedFrame.
    if HelpTip:Show(UIParent, { text = " " }) then
        HelpTip:Hide(UIParent, " ")
    end
    TransmogFrame:HookScript("OnShow", function()
        C_Timer.After(0, function() UI_Transmog:OfferTutorial() end)
    end)
end

function UI_Transmog:OfferTutorial()
    if FitterSaved.TutorialOffered or tour then return end
    local tab = GetFitterTabButton()
    if not (tab and tab:IsVisible()) then return end
    FitterSaved.TutorialOffered = true
    HelpTip:Show(UIParent, {
        text = OFFER_TEXT,
        buttonStyle = HelpTip.ButtonStyle.Next,
        targetPoint = HelpTip.Point.TopEdgeCenter,
        autoEdgeFlipping = true,
        onAcknowledgeCallback = function()
            -- Wait for HelpTip to release this tip so the tour reuses its frame.
            C_Timer.After(0, function() UI_Transmog:StartTutorial() end)
        end,
    }, tab)
end
