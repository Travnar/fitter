-- Views/Options: Fitter's pages in the game's Settings panel.
local T = require("harness")

-- Stands in for Blizzard's Settings API and records what is registered.
local function FakeSettings(w)
    local fake = {categories = {}, settings = {}, initializers = {}}

    local function NewInitializer(kind, data)
        local init = {kind = kind, data = data, modifyPredicates = {}}
        function init:GetData() return self.data end
        function init:SetParentInitializer(parent, predicate)
            self.parent, self.parentPredicate = parent, predicate
        end
        function init:AddModifyPredicate(fn) table.insert(self.modifyPredicates, fn) end
        function init:AddShownPredicate(fn) self.shownPredicate = fn end
        table.insert(fake.initializers, init)
        return init
    end

    local function NewCategory(name, parent)
        local category = {name = name, parent = parent, id = #fake.categories + 1}
        function category:GetID() return self.id end
        local layout = {AddInitializer = function(_, init) init.category = category end}
        table.insert(fake.categories, category)
        return category, layout
    end

    local function NewSetting(variable, variableType, default, get, set)
        assert(not fake.settings[variable], "duplicate setting " .. variable)
        assert(type(default) == variableType, variable .. " default type")
        local setting = {variable = variable, default = default, callbacks = {}}
        function setting:GetValue() return get() end
        function setting:SetValue(value)
            set(value)
            for _, callback in ipairs(self.callbacks) do callback(self, value) end
        end
        function setting:SetValueToDefault() self:SetValue(self.default) end
        function setting:SetValueChangedCallback(callback)
            table.insert(self.callbacks, callback)
        end
        fake.settings[variable] = setting
        return setting
    end

    local function Control(kind)
        return function(category, setting, extra, tooltip)
            local init = NewInitializer(kind, {setting = setting, extra = extra, tooltip = tooltip})
            init.category = category
            return init
        end
    end

    local Settings = {VarType = {Boolean = "boolean", Number = "number", String = "string"}}
    function Settings.RegisterVerticalLayoutCategory(name) return NewCategory(name) end
    function Settings.RegisterVerticalLayoutSubcategory(parent, name) return NewCategory(name, parent) end
    function Settings.RegisterCanvasLayoutSubcategory(parent, frame, name)
        local category, layout = NewCategory(name, parent)
        category.frame = frame
        return category, layout
    end
    function Settings.RegisterAddOnCategory(category) fake.addOnCategory = category end
    function Settings.RegisterAddOnSetting(_, variable, key, tbl, variableType, _, default)
        if tbl[key] == nil then tbl[key] = default end
        return NewSetting(variable, variableType, default,
            function() return tbl[key] end, function(value) tbl[key] = value end)
    end
    function Settings.RegisterProxySetting(_, variable, variableType, _, default, get, set)
        return NewSetting(variable, variableType, default, get, set)
    end
    Settings.CreateCheckbox = Control("checkbox")
    Settings.CreateSlider = Control("slider")
    Settings.CreateDropdown = Control("dropdown")
    function Settings.CreateSliderOptions(min, max, step)
        return {min = min, max = max, step = step,
            SetLabelFormatter = function(self, _, formatter) self.formatter = formatter end}
    end
    function Settings.CreateControlTextContainer()
        local data = {}
        return {
            Add = function(_, value, label) table.insert(data, {value = value, label = label}) end,
            GetData = function() return data end,
        }
    end
    function Settings.OpenToCategory(id) fake.opened = id end

    local env = w.env
    env.Settings = Settings
    env.CreateSettingsButtonInitializer = function(name, buttonText, buttonClick, tooltip, searchTags)
        assert(searchTags ~= nil, "search tags must not be nil")
        return NewInitializer("button", {name = name, buttonText = buttonText,
            buttonClick = buttonClick, tooltip = tooltip})
    end
    env.CreateSettingsListSectionHeaderInitializer = function(name)
        return NewInitializer("header", {name = name})
    end
    env.MinimalSliderWithSteppersMixin = {Label = {Right = 1}}
    env.GetBindingText = function(key) return key end
    env.StaticPopupDialogs = {}
    return fake
end

local function Setup(prepare)
    local w = T.NewWorld()
    w.env.FitterSaved = {}
    w.env.FitterCharacterSaved = {}
    w.inCombat = false
    w.env.InCombatLockdown = function() return w.inCombat end
    local fake = FakeSettings(w)
    w:Load({"Data/Defaults.lua", "Data/Hearthstones.lua"})
    w:LoadMacros()

    local ns, calls = w.ns, {}
    local function Record(name) return function() table.insert(calls, name) end end
    ns.Macro.UpdateForCurrentState = Record("mount")
    ns.Macro.UpdateHearthstone = Record("hearthstone")
    ns.Macro.EnsureMount = function() w:AddMacro(ns.Macro.MOUNT_MACRO_NAME, "/run FitM()") end
    ns.Pet = {Apply = Record("pet")}
    ns.GuildCloak = {GetConditions = function() return {} end}
    ns.Housing = {GetConditions = function() return {} end}
    ns.UI_Transmog = {}

    w:Load({
        "Views/Options/Options.lua", "Views/Options/AccountWide.lua",
        "Views/Options/Macros.lua", "Views/Options/Pages.lua",
    })
    if prepare then prepare(w) end
    ns.UI_Options:Register()
    return w, fake, calls
end

local function RunTimers(w)
    local timers = w.timers
    w.timers = {}
    for _, timer in ipairs(timers) do timer.fn() end
end

local function FindInitializer(fake, kind, name)
    for _, init in ipairs(fake.initializers) do
        if init.kind == kind and (not name or init.data.name == name) then return init end
    end
end

T.test("every account option registers once with its default", function()
    local w, fake = Setup()
    local expected = {
        "RemoveMacroChangesOnUpdate", "ShowTooltipMount", "UseDruidMacro", "UseShamanMacro",
        "CopyTargetMount", "ShowTooltipHearthstone", "AstralRecallFallback",
        "ShiftHearthstoneCondition", "CtrlHearthstoneCondition", "AltHearthstoneCondition",
        "DismissPetOnStealth", "DismissPetInInstancesWhileGrouped", "EmoteGlobalCooldown",
        "CancelNonOutfitToys", "ApplyToyOnSelect", "SearchableTitles",
        "AutoEnableZoneSituations", "AutoDisableZoneSituations",
    }
    local features = w.ns.Features
    if features.MonkMacro then table.insert(expected, "UseMonkMacro") end
    if features.ZoneSpecificMounts then table.insert(expected, "UseZoneSpecificMounts") end
    if features.HunterPets then table.insert(expected, "ReviveHunterPet") end

    local registered = 0
    for _ in pairs(fake.settings) do registered = registered + 1 end
    T.eq(registered, #expected, "settings registered")
    local defaults = w.ns.Constants.ACCOUNT_DEFAULTS
    for _, key in ipairs(expected) do
        local setting = fake.settings["Fitter_" .. key]
        T.truthy(setting, key .. " is registered")
        T.eq(setting.default, defaults[key], key .. " default")
    end
    T.eq(fake.addOnCategory and fake.addOnCategory.name, "Fitter")
end)

T.test("Defaults restores every option", function()
    local w, fake = Setup()
    local saved = w.env.FitterSaved
    saved.ShowTooltipMount = false
    saved.EmoteGlobalCooldown = 40
    saved.ShiftHearthstoneCondition = 140192
    saved.AutoEnableZoneSituations = true
    for _, setting in pairs(fake.settings) do setting:SetValueToDefault() end
    local defaults = w.ns.Constants.ACCOUNT_DEFAULTS
    for variable in pairs(fake.settings) do
        local key = variable:gsub("^Fitter_", "")
        T.eq(saved[key], defaults[key], key)
    end
end)

T.test("turning off Show Tooltip in Mount Macro rebuilds the mount macro", function()
    local w, fake, calls = Setup()
    fake.settings.Fitter_ShowTooltipMount:SetValue(false)
    RunTimers(w)
    T.eq(w.env.FitterSaved.ShowTooltipMount, false)
    T.eq(table.concat(calls, ","), "mount")
end)

T.test("a macro option changed in combat waits for combat to end", function()
    local w, fake, calls = Setup()
    w.inCombat = true
    fake.settings.Fitter_ShowTooltipHearthstone:SetValue(false)
    RunTimers(w)
    T.eq(#calls, 0)
    T.truthy(w.ns.state.macroRefreshPending, "macro refresh pending")
    T.eq(#w.printed, 1)
end)

T.test("Emote Cooldown is limited to 5 to 60 seconds", function()
    local _, fake = Setup()
    local slider = FindInitializer(fake, "slider")
    T.eq(slider.data.extra.min, 5)
    T.eq(slider.data.extra.max, 60)
    T.eq(slider.data.setting.variable, "Fitter_EmoteGlobalCooldown")
end)

T.test("hearthstone modifiers keep item IDs as numbers", function()
    local w, fake, calls = Setup()
    local setting = fake.settings.Fitter_ShiftHearthstoneCondition
    setting:SetValue("140192")
    RunTimers(w)
    T.eq(w.env.FitterSaved.ShiftHearthstoneCondition, 140192)
    T.eq(setting:GetValue(), "140192")
    T.eq(table.concat(calls, ","), "hearthstone")
end)

T.test("turning off Auto Enable turns off Auto Disable", function()
    local w, fake = Setup()
    fake.settings.Fitter_AutoEnableZoneSituations:SetValue(true)
    fake.settings.Fitter_AutoDisableZoneSituations:SetValue(true)
    w.env.FitterCharacterSaved.Outfit3 = {SituationBaseline = {world = true}}
    fake.settings.Fitter_AutoEnableZoneSituations:SetValue(false)
    T.eq(w.env.FitterSaved.AutoDisableZoneSituations, false)
    T.eq(w.env.FitterCharacterSaved.Outfit3.SituationBaseline, nil)
end)

T.test("a macro row offers Create, then Pick Up", function()
    local w, fake = Setup()
    local row = FindInitializer(fake, "button", "Outfit Mount Macro")
    T.truthy(row, "mount macro row")
    T.eq(row.data.buttonText(), "Create")
    local button = {SetText = function(self, text) self.text = text end}
    row.data.buttonClick(button)
    T.truthy(w:MacroBody(w.ns.Macro.MOUNT_MACRO_NAME), "macro created")
    T.eq(button.text, "Pick Up")
    T.eq(row.data.buttonText(), "Pick Up")
end)

-- A frame stand-in: every field, and every method's result, is another one.
local function Deep()
    return setmetatable({}, {
        __index = function() return Deep() end,
        __call = function() return Deep() end,
    })
end

T.test("the Account Wide page lists mounts the first time it is shown", function()
    local lists = {}
    local w, fake = Setup(function(w)
        local env = w.env
        env.CreateFrame = function() return Deep() end
        env.ScrollUtil = Deep()
        env.CreateScrollBoxLinearView = Deep()
        env.CreateScrollBoxListLinearView = Deep()
        env.ScrollBoxConstants = {}
        env.CreateDataProvider = function(data) table.insert(lists, data); return Deep() end
        env.C_MountJournal.GetMountInfoExtraByID = function() return nil, nil, nil, nil, 230 end
        env.C_MountJournal.GetMountUsabilityByID = function() return true end
        w.mounts[101] = {name = "Swift Gray Wolf", icon = 1}
        w.ns.MountConditionalsUI = Deep()
        env.FitterSaved.AccountWideGroundEnabled = true
    end)
    local page
    for _, category in ipairs(fake.categories) do
        if category.name == "Account Wide" then page = category.frame end
    end
    T.truthy(page, "Account Wide page")
    T.eq(#lists, 0, "nothing built before the page is shown")
    page.OnRefresh()
    T.eq(#lists, 1)
    T.eq(lists[1][1].name, "Random Mount")
    T.eq(lists[1][2].name, "Swift Gray Wolf")
end)

T.test("a macro row names the key bound to the same action", function()
    local _, fake = Setup(function(w)
        w.bindings["CLICK FitterMountButton:LeftButton"] = "CTRL-M"
    end)
    T.truthy(FindInitializer(fake, "button", "Outfit Mount Macro (CTRL-M)"), "row name")
    T.truthy(FindInitializer(fake, "button", "Outfit Hearthstone Macro"), "unbound row name")
end)

T.test("a macro row's tooltip shows the space used", function()
    local w, fake = Setup()
    local row = FindInitializer(fake, "button", "Outfit Mount Macro")
    T.notContains(row.data.tooltip(), "of 255")
    w:AddMacro(w.ns.Macro.MOUNT_MACRO_NAME, string.rep("a", 212))
    T.contains(row.data.tooltip(), "\n\nUses 212 of 255 characters.")
    w.MacroAt(w.ns.Macro.MOUNT_MACRO_NAME).body = "/run FitM()"
    T.contains(row.data.tooltip(), "Uses 11 of 255 characters.")
end)
