local addonName, ns = ...
local L = ns.L
local UI_Options = ns.UI_Options

local function UpdateMountMacro() ns.Macro.UpdateForCurrentState() end
local function UpdateHearthstoneMacro() ns.Macro.UpdateHearthstone() end

local function NewPage(parent, key, name)
    local category, layout = Settings.RegisterVerticalLayoutSubcategory(parent, name)
    UI_Options.categories[key] = category
    return category, layout
end

local function BuildMountsPage(parent)
    local category = NewPage(parent, "mounts", L["Mounts"])
    local onChange = UI_Options.RebuildMacros(UpdateMountMacro)
    UI_Options.AddCheckbox(category, "ShowTooltipMount", L["Show Tooltip in Mount Macro"],
        L["Include #showtooltip in the mount macro. Disabling this frees up space"
            .. " for custom macro text and/or toys in the mount macro."], onChange)
    UI_Options.AddCheckbox(category, "UseDruidMacro", L["Use Druid Macro"],
        ns.Features.DruidMountForm
            and L["Replace the standard Outfit Mount macro on druid characters that intelligently"
                .. " transforms into flight form, cat form, aquatic form, or summons a mount"
                .. " while not moving."]
            or L["Replace the standard Outfit Mount macro on druid characters that changes"
                .. " into Cat Form indoors, Aquatic Form while swimming or Travel Form outdoors,"
                .. " or summons a mount while not moving."],
        onChange)
    UI_Options.AddCheckbox(category, "UseShamanMacro", L["Use Shaman Macro"],
        L["Replace the standard Outfit Mount macro on shaman characters that casts Ghost Wolf"
            .. " when not already in Ghost Wolf form, or summons a mount otherwise."], onChange)
    if ns.Features.MonkMacro then
        UI_Options.AddCheckbox(category, "UseMonkMacro", L["Use Monk Macro"],
            L["Replace the standard Outfit Mount macro on monk characters that casts Zen Flight"
                .. " when not already in Zen Flight, or summons a mount otherwise."], onChange)
    end
    if ns.Features.ZoneSpecificMounts then
        UI_Options.AddCheckbox(category, "UseZoneSpecificMounts", L["Use Zone Specific Mounts"],
            L["Summon a special mount intended for the current zone when it is available"
                .. " to this character. Currently uses the G-99 Breakneck in Undermine."], onChange)
    end
    UI_Options.AddCheckbox(category, "CopyTargetMount", L["Copy Target Player's Mount"],
        L["When targeting a mounted player whose mount you own, summon that mount"
            .. " instead. Otherwise, the regular mount selection is used."])
end

local function ConditionOptionLabel(option)
    return option.id and C_Item.GetItemNameByID(option.id) or option.label
end

-- The teleports a modifier can choose, as dropdown values. Item IDs are stored
-- as numbers and offered as strings.
local function ConditionOptions(key)
    return function()
        local container = Settings.CreateControlTextContainer()
        local current, listed = tostring(FitterSaved[key] or "None"), false
        local function Add(value, label)
            container:Add(value, label)
            if value == current then listed = true end
        end
        for _, option in ipairs(ns.Constants.HEARTHSTONE_CONDITIONS) do
            if option.alwaysAvailable or PlayerHasToy(option.id) then
                Add(option.id and tostring(option.id) or "None", ConditionOptionLabel(option))
            end
        end
        for _, provider in ipairs({ns.GuildCloak, ns.Housing}) do
            for _, option in ipairs(provider.GetConditions()) do Add(option.key, option.label) end
        end
        if not listed then
            for _, option in ipairs(ns.Constants.HEARTHSTONE_CONDITIONS) do
                if option.id and tostring(option.id) == current then
                    Add(current, ConditionOptionLabel(option))
                end
            end
        end
        return container:GetData()
    end
end

local function AddConditionDropdown(category, modifier, onChange)
    local key = modifier .. "HearthstoneCondition"
    local name = string.format(L["%s Modifier"], L[modifier])
    local setting = Settings.RegisterProxySetting(category, "Fitter_" .. key,
        Settings.VarType.String, name, ns.Constants.ACCOUNT_DEFAULTS[key],
        function() return tostring(FitterSaved[key] or "None") end,
        function(value) FitterSaved[key] = tonumber(value) or value end)
    setting:SetValueChangedCallback(onChange)
    Settings.CreateDropdown(category, setting, ConditionOptions(key), string.format(
        L["Choose the teleport Fitter uses when you hold %s while using the hearthstone macro or key binding."],
        L[modifier]))
end

local function BuildHearthstonesPage(parent)
    local category, layout = NewPage(parent, "hearthstones", L["Hearthstones"])
    local onChange = UI_Options.RebuildMacros(UpdateHearthstoneMacro)
    UI_Options.AddCheckbox(category, "ShowTooltipHearthstone", L["Show Tooltip in Hearthstone Macro"],
        L["Include #showtooltip in the hearthstone macro. Disabling this frees up"
            .. " additional space for custom macro text."], onChange)
    UI_Options.AddCheckbox(category, "AstralRecallFallback", L["Astral Recall Fallback"],
        L["On Shaman characters, use Astral Recall when the selected Hearthstone"
            .. " cannot be used because it is on cooldown."], onChange)
    for _, modifier in ipairs({"Shift", "Ctrl", "Alt"}) do
        AddConditionDropdown(category, modifier, onChange)
    end

    StaticPopupDialogs.FITTER_RESET_DEFAULT_HEARTHSTONES = {
        text = L["Reset outfits that have only the default Hearthstone selected?\n\nThis applies now to this character and when each other character on the account next logs in."],
        button1 = L["Reset"],
        button2 = L["Cancel"],
        OnAccept = function() ns.Settings.ResetDefaultHearthstones() end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
    }
    UI_Options.AddButton(layout, L["Reset Default Hearthstones"], L["Reset"], function()
        StaticPopup_Show("FITTER_RESET_DEFAULT_HEARTHSTONES")
    end, L["Clears the hearthstone selection of outfits that have only the default Hearthstone selected."])
end

local function BuildPetsPage(parent)
    local category, layout = NewPage(parent, "pets", L["Pets"])
    UI_Options.AddCheckbox(category, "DismissPetOnStealth", L["Dismiss Pet On Stealth"],
        L["When enabled, dismiss the currently summoned battle pet when your character"
            .. " becomes stealthed."])
    UI_Options.AddCheckbox(category, "DismissPetInInstancesWhileGrouped",
        L["Dismiss Pet In Instances While Grouped"],
        L["When enabled, dismiss the currently summoned battle pet in any instance while"
            .. " you are in a party or raid, and prevent Fitter from summoning one there."],
        UI_Options.OutOfCombat(function() ns.Pet.Apply() end))
    if not ns.Features.HunterPets then return end
    UI_Options.AddHeader(layout, L["Hunter Pets"])
    UI_Options.AddCheckbox(category, "ReviveHunterPet", L["Revive Pet"],
        L["When enabled, Fitter attempts to revive a dead hunter pet before continuing."
            .. " When disabled, Fitter only attempts to summon the selected hunter pet."
            .. " If the pet's corpse has despawned, it must be resurrected manually"
            .. " regardless of whether this setting is enabled."],
        UI_Options.RebuildMacros(UpdateMountMacro))
end

local function BuildToysPage(parent)
    local category = NewPage(parent, "toys", L["Cosmetic Toys"])
    UI_Options.AddCheckbox(category, "CancelNonOutfitToys", L["Cancel Non-Outfit Cosmetic Toys"],
        L["When switching outfits, automatically cancel any active toys from the"
            .. " previous outfit that are not also selected by the new outfit."])
    UI_Options.AddCheckbox(category, "ApplyToyOnSelect", L["Apply Toy On Select"],
        L["When selecting or deselecting a toy while the outfit is currently active,"
            .. " immediately activate or cancel the toy."])
end

local function BuildTitlesPage(parent)
    local category = NewPage(parent, "titles", L["Titles"])
    UI_Options.AddCheckbox(category, "SearchableTitles", L["Searchable Title Selection"],
        L["Replace the title dropdown in the outfit window with a search box. Click it"
            .. " to list every known title, then type to filter the list."],
        function()
            if ns.UI_Transmog and ns.UI_Transmog.RefreshTitleMode then
                ns.UI_Transmog:RefreshTitleMode()
            end
        end)
end

local function BuildEmotesPage(parent)
    local category = NewPage(parent, "emotes", L["Emotes"])
    local setting = UI_Options.RegisterOption(category, "EmoteGlobalCooldown",
        L["Emote Cooldown"], function(_, value)
            FitterSaved.EmoteGlobalCooldown = math.max(5, math.min(60, math.floor(value + 0.5)))
        end)
    local options = Settings.CreateSliderOptions(5, 60, 1)
    options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
        return math.floor(value + 0.5) .. "s"
    end)
    Settings.CreateSlider(category, setting, options,
        L["The shortest time between two emotes Fitter performs for you, in seconds."])
end

local function ClearSituationBaselines()
    for key, outfitData in pairs(FitterCharacterSaved) do
        if type(key) == "string" and key:match("^Outfit") and type(outfitData) == "table" then
            outfitData.SituationBaseline = nil
        end
    end
end

local function BuildConditionsPage(parent)
    local category = NewPage(parent, "conditions", L["Conditions"])
    local autoDisable
    local autoEnableInitializer, autoEnable = UI_Options.AddCheckbox(category,
        "AutoEnableZoneSituations", L["Auto Enable Zone Situations"],
        L["When enabled, associating zones with an outfit will automatically enable their"
            .. " respective Location situations: Rest for cities and World for others."],
        function(_, value)
            if value then return end
            autoDisable:SetValue(false)
            -- Baselines only matter while Auto Enable is on.
            ClearSituationBaselines()
        end)
    local autoDisableInitializer
    autoDisableInitializer, autoDisable = UI_Options.AddCheckbox(category,
        "AutoDisableZoneSituations", L["Auto Disable Zone Situations"],
        L["When enabled, unselecting the last city or other zone associated with an outfit"
            .. " will disable the respective Location situation: Rest for cities and World for"
            .. " others. Only situations that were enabled by Fitter are disabled, determined"
            .. " by the situation state captured before auto-enabling."])
    autoDisableInitializer:SetParentInitializer(autoEnableInitializer, function()
        return autoEnable:GetValue()
    end)
end

function UI_Options:BuildPages(parent)
    BuildMountsPage(parent)
    BuildHearthstonesPage(parent)
    BuildPetsPage(parent)
    BuildToysPage(parent)
    BuildTitlesPage(parent)
    BuildEmotesPage(parent)
    BuildConditionsPage(parent)
    self:BuildAccountWidePage(parent)
end
