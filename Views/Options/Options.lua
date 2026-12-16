local addonName, ns = ...

-- Fitter's pages in the game's Settings panel, built from Blizzard's own
-- controls. Each option is an add-on setting over its FitterSaved key.
local UI_Options = {categories = {}}
ns.UI_Options = UI_Options

-- Side effects run a moment after the Settings panel changes a value, outside
-- the panel's own code.
local function Later(update)
    return function() C_Timer.After(0, update) end
end

-- For options the macros read: rebuilds now, or once combat ends.
function UI_Options.RebuildMacros(update)
    return Later(function()
        if not ns.RunOutOfCombat(update) then ns.NotifyCombatDeferral() end
    end)
end

-- For options applied right away that cannot be applied in combat.
function UI_Options.OutOfCombat(update)
    return Later(function()
        if not InCombatLockdown() then update() end
    end)
end

-- Registers FitterSaved[key] with its account default. onChange also runs when
-- the Defaults button resets the option.
function UI_Options.RegisterOption(category, key, label, onChange)
    local default = ns.Constants.ACCOUNT_DEFAULTS[key]
    local setting = Settings.RegisterAddOnSetting(category, "Fitter_" .. key, key,
        FitterSaved, type(default), label, default)
    if onChange then setting:SetValueChangedCallback(onChange) end
    return setting
end

function UI_Options.AddCheckbox(category, key, label, tooltip, onChange)
    local setting = UI_Options.RegisterOption(category, key, label, onChange)
    return Settings.CreateCheckbox(category, setting, tooltip), setting
end

function UI_Options.AddHeader(layout, name)
    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(name))
end

function UI_Options.AddButton(layout, name, buttonText, onClick, tooltip)
    local initializer = CreateSettingsButtonInitializer(name, buttonText, onClick, tooltip, true)
    layout:AddInitializer(initializer)
    return initializer
end

function UI_Options:Register()
    ns.Settings.ApplyDefaults()
    local category, layout = Settings.RegisterVerticalLayoutCategory("Fitter")
    self.categories.main = category
    self:BuildMainPage(category, layout)
    self:BuildPages(category)
    Settings.RegisterAddOnCategory(category)
end

-- Opens the Settings panel at one of Fitter's pages; nil for the main page.
function UI_Options:Open(pageKey)
    local category = self.categories[pageKey or "main"]
    if category then Settings.OpenToCategory(category:GetID()) end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:SetScript("OnEvent", function(self, _, loadedAddon)
    if loadedAddon ~= addonName then return end
    self:UnregisterEvent("ADDON_LOADED")
    UI_Options:Register()
end)
