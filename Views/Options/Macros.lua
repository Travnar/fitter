local addonName, ns = ...
local L = ns.L
local UI_Options = ns.UI_Options

-- Fitter's macros, each with the key binding that does the same thing.
local function GetMacroRows()
    local Macro = ns.Macro
    return {
        {
            name = Macro.MOUNT_MACRO_NAME,
            label = L["Outfit Mount Macro"],
            tooltip = L["Creates a macro that summons a mount based on your current outfit or zone you are in."],
            create = Macro.EnsureMount,
            binding = Macro.MOUNT_BINDING,
        },
        {
            name = Macro.HEARTHSTONE_MACRO_NAME,
            label = L["Outfit Hearthstone Macro"],
            tooltip = L["Creates a macro that uses a hearthstone based on your current outfit or zone you are in."],
            create = Macro.EnsureHearthstone,
            binding = "CLICK FitterHearthstoneButton:LeftButton",
        },
        {
            name = Macro.OUTFIT_UPDATE_MACRO_NAME,
            scope = "account",
            label = L["Outfit Update Macro"],
            tooltip = L["Creates a macro that updates your outfit by applying toys and titles,"
                .. " and summoning pets, based on your current outfit or zone you are in."],
            create = Macro.EnsureOutfitUpdateMacro,
            reportsOwnErrors = true,
            binding = "CLICK FitterOutfitUpdateButton:LeftButton",
        },
        {
            name = Macro.OUTFIT_SETTINGS_MACRO_NAME,
            label = L["Outfit Window Macro"],
            tooltip = L["Creates a macro that opens the transmog window anywhere to change"
                .. " Fitter settings for your outfits. Appearances and situations can"
                .. " only be changed at a transmogrifier."],
            create = Macro.EnsureOutfitSettings,
            binding = "FITTER_OUTFIT_WINDOW",
        },
        {
            name = Macro.FISHING_MACRO_NAME,
            label = L["Outfit Fishing Macro"],
            tooltip = L["Creates a macro that switches to your Fishing outfit, if you have one, and casts Fishing."],
            create = Macro.EnsureFishing,
            binding = "CLICK FitterFishingButton:LeftButton",
        },
        {
            name = Macro.SIT_MACRO_NAME,
            label = L["Outfit Sit Macro"],
            tooltip = L["Creates a macro that switches to your Sit outfit, if you have one, and sits down."],
            create = Macro.EnsureSit,
            binding = "CLICK FitterSitButton:LeftButton",
        },
        {
            name = Macro.OUTFIT_UPDATE_MACRO_NAME,
            scope = "character",
            label = L["Character Outfit Update Macro"],
            tooltip = L["Creates a character-specific version of the outfit update macro in your"
                .. " character macro list, allowing it to be used alongside an ability on"
                .. " your action bar."]
                .. "\n\n" .. L["It is suggested to disable |cffffd100Remove Macro Changes On Update|r before"
                .. " adding abilities to this macro, to prevent them from being removed on updates."],
            create = Macro.EnsureCharacterOutfitUpdateMacro,
            reportsOwnErrors = true,
            binding = "CLICK FitterOutfitUpdateButton:LeftButton",
        },
    }
end

local function Exists(row)
    return ns.Macro.Exists(row.name, row.scope)
end

local function FindIndex(row)
    local accountIndex, characterIndex = ns.Macro.FindIndexes(row.name)
    if row.scope == "character" then return characterIndex end
    if row.scope == "account" then return accountIndex end
    return accountIndex or characterIndex
end

local function RowName(row)
    local key = GetBindingKey(row.binding)
    if not key then return row.label end
    return string.format("%s (%s)", row.label, GetBindingText(key))
end

local function ButtonText(row)
    return function()
        ns.Macro.MigrateLegacyNames()
        return Exists(row) and L["Pick Up"] or L["Create"]
    end
end

local function Tooltip(row)
    return function()
        local index = Exists(row) and FindIndex(row)
        if not index then return row.tooltip end
        local length = #(GetMacroBody(index) or "")
        return row.tooltip .. "\n\n" .. string.format(L["Uses %d of %d characters."],
            length, ns.Macro.MAX_BODY_LENGTH)
    end
end

local function OnClick(row)
    return function(button)
        if InCombatLockdown() then
            UIErrorsFrame:AddMessage(ERR_NOT_IN_COMBAT, 1, 0.1, 0.1, 1)
            return
        end
        if Exists(row) then
            local index = FindIndex(row)
            if index then PickupMacro(index) end
            return
        end
        row.create()
        if Exists(row) then
            button:SetText(L["Pick Up"])
        elseif not row.reportsOwnErrors then
            ns.Print(L["Cannot create macro: maximum number of account macros reached."])
        end
    end
end

local macroRows = {}

-- The bound key is part of the row's name, read when the list shows the row.
local function RefreshRowNames()
    for _, entry in ipairs(macroRows) do
        entry.initializer:GetData().name = RowName(entry.row)
    end
end

function UI_Options:BuildMainPage(category, layout)
    UI_Options.AddHeader(layout, L["Getting Started"])
    if HelpTip then
        UI_Options.AddButton(layout, L["Tutorial"], L["Start"], function()
            ns.UI_Transmog:StartTutorial()
        end, L["Opens the outfit window and walks through the fundamentals of Fitter."])
    end
    UI_Options.AddButton(layout, L["Outfit Window"], L["Open"], function()
        ns.UI_Transmog:OpenOffVendor()
    end, L["Opens the outfit window anywhere to change Fitter settings for your outfits."
        .. " Appearances and situations can only be changed at a transmogrifier."])

    UI_Options.AddHeader(layout, L["Macros"])
    UI_Options.AddCheckbox(category, "RemoveMacroChangesOnUpdate",
        L["Remove Macro Changes On Update"],
        L["When enabled, changes to this addon's macros will be cleared whenever"
            .. " the macro is updated for different outfits, zones, etc."])
    for _, row in ipairs(GetMacroRows()) do
        local initializer = UI_Options.AddButton(layout, RowName(row), ButtonText(row),
            OnClick(row), Tooltip(row))
        macroRows[#macroRows + 1] = {row = row, initializer = initializer}
    end
end

local bindingsFrame = CreateFrame("Frame")
bindingsFrame:RegisterEvent("UPDATE_BINDINGS")
bindingsFrame:SetScript("OnEvent", RefreshRowNames)
