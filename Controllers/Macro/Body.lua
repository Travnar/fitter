local addonName, ns = ...

local Macro = ns.Macro

Macro.MAX_BODY_LENGTH = 255

-- Lines in the order they appear in a macro. When the body is too long, the
-- lines with the highest priority number are left out first, so the action
-- (the mount summon or outfit update) is never the line that is lost.
-- split lets a group lose single lines.
local SECTIONS = {
    {key = "tooltip", priority = 7},
    {key = "cancel", priority = 5, split = true},
    {key = "toys", priority = 6, split = true},
    {key = "hunterPet", priority = 4},
    {key = "conditionals", priority = 2},
    {key = "outfit", priority = 3},
    {key = "action", priority = 1},
}

local function AddPart(parts, text, section, offset)
    parts[#parts + 1] = {
        text = text,
        key = section.key,
        priority = section.priority + offset,
    }
end

-- spec holds the text for each section (see SECTIONS); every one but action
-- is optional. conditionals can also be a function that takes the length it may
-- use and returns its text and the modifiers left out (dropped.modifiers).
-- reserved is the length kept free for the player's own lines, which only the
-- action may use.
function Macro.ComposeBody(spec, reserved)
    local available = Macro.MAX_BODY_LENGTH - (reserved or 0)
    local leftOutModifiers
    local parts = {}
    for _, section in ipairs(SECTIONS) do
        local text = spec[section.key]
        if type(text) == "function" then
            text, leftOutModifiers = text(available - #spec.action)
        end
        text = text and text:gsub("\n+$", "") or ""
        if text ~= "" then
            if section.split then
                local count = 0
                for line in text:gmatch("[^\n]+") do
                    count = count + 1
                    AddPart(parts, line, section, count / 1000)
                end
            else
                AddPart(parts, text, section, 0)
            end
        end
    end

    local byPriority = {}
    for index, part in ipairs(parts) do byPriority[index] = part end
    table.sort(byPriority, function(a, b) return a.priority < b.priority end)

    local length = 0
    for _, part in ipairs(byPriority) do
        local newLength = length + #part.text + (length > 0 and 1 or 0)
        if newLength <= available or part.priority == 1 then
            part.kept = true
            length = newLength
        end
    end

    local lines, dropped = {}, {modifiers = leftOutModifiers}
    for _, part in ipairs(parts) do
        if part.kept then
            lines[#lines + 1] = part.text
        else
            dropped[#dropped + 1] = part.key
        end
    end
    return table.concat(lines, "\n"), dropped
end

-- What the player is told is missing when a macro runs out of room; a
-- dropped tooltip goes unmentioned.
local LEFT_OUT = {
    {key = "outfit", label = "switching outfits"},
    {key = "toys", label = "cosmetic toys"},
    {key = "cancel", label = "removing other cosmetic toys"},
    {key = "hunterPet", label = "calling your hunter pet"},
    {key = "player", label = "your own lines"},
}
local warnedFull = {}

-- dropped is what ComposeBody left out, and name the macro's name, or the key
-- binding's label when isBinding is set. Each different message is printed once
-- per session, so a macro that stays full does not repeat it on every update.
function Macro.WarnIfFull(name, dropped, playerLinesDropped, isBinding)
    local missing = {player = playerLinesDropped or nil}
    for _, key in ipairs(dropped or {}) do missing[key] = true end
    local labels = {}
    for _, label in ipairs(dropped and dropped.modifiers or {}) do labels[#labels + 1] = label end
    for _, entry in ipairs(LEFT_OUT) do
        if missing[entry.key] then labels[#labels + 1] = ns.L[entry.label] end
    end
    if #labels == 0 then return end
    local message = isBinding and "The %s key binding is full, so Fitter left out %s."
        or "The %s macro is full, so Fitter left out %s."
    local text = string.format(ns.L[message],
        "|cffffd200" .. name .. "|r", table.concat(labels, ", "))
    if warnedFull[text] then return end
    warnedFull[text] = true
    ns.Print(text)
end

-- Reports what a key binding lost, except what its macros lost too and have
-- already reported. macrosDropped lists what ComposeBody left out of each.
function Macro.WarnIfKeyFull(name, dropped, macrosDropped)
    local reported, reportedModifiers = {}, {}
    for _, macroDropped in ipairs(macrosDropped) do
        for _, key in ipairs(macroDropped) do reported[key] = true end
        for _, label in ipairs(macroDropped.modifiers or {}) do reportedModifiers[label] = true end
    end
    local keyOnly = {modifiers = {}}
    for _, key in ipairs(dropped) do
        if not reported[key] then keyOnly[#keyOnly + 1] = key end
    end
    for _, label in ipairs(dropped.modifiers or {}) do
        if not reportedModifiers[label] then
            keyOnly.modifiers[#keyOnly.modifiers + 1] = label
        end
    end
    Macro.WarnIfFull(name, keyOnly, nil, true)
end

-- Key bindings have no tooltip, so they take the body without that line.
function Macro.StripTooltip(body)
    return (body:gsub("^#showtooltip[^\n]*\n", ""))
end

-- Writes body, followed by the player's own lines, to the macro at index
-- unless it already holds that text. icon is nil to keep the macro's icon;
-- syncIcon also rewrites a macro whose icon alone differs.
function Macro.Write(index, name, body, storageKey, icon, syncIcon, dropped)
    local playerLinesDropped
    body, playerLinesDropped = Macro.ApplyPreservation(name, body, storageKey, index)
    Macro.WarnIfFull(name, dropped, playerLinesDropped)
    local _, currentIcon = GetMacroInfo(index)
    if GetMacroBody(index) ~= body or (syncIcon and icon and currentIcon ~= icon) then
        EditMacro(index, name, icon, body)
    end
end

-- As Macro.Write, for a body built from sections (see Macro.ComposeBody).
-- Returns what was left out.
function Macro.WriteSpec(index, name, spec, storageKey, icon, syncIcon)
    local reserved = Macro.GetUserAdditionsLength(name, storageKey, index)
    local body, dropped = Macro.ComposeBody(spec, reserved)
    Macro.Write(index, name, body, storageKey, icon, syncIcon, dropped)
    return dropped
end

-- The body is stored so the first update does not take it for a player edit.
function Macro.Create(name, icon, body, storageKey, perCharacter)
    CreateMacro(name, icon, body, perCharacter)
    Macro.SetLastGenerated(storageKey, body)
end

function Macro.SetButtonBody(button, body)
    if button and button:GetAttribute("macrotext") ~= body then
        button:SetAttribute("macrotext", body)
    end
end

-- Blizzard's Macro window keeps its own copy of the selected macro's text and
-- saves it when the window closes, which would overwrite an edit made while
-- it is open. Macro edits wait until it closes; key bindings are not affected.
local editorRefreshPending = false

function Macro.IsEditorOpen()
    return MacroFrame ~= nil and MacroFrame:IsShown() == true
end

-- False while the Macro window is open; the macros are then rebuilt when it
-- closes.
function Macro.CanEditMacros()
    if not Macro.IsEditorOpen() then return true end
    editorRefreshPending = true
    return false
end

function Macro.OnEditorHidden()
    if not editorRefreshPending then return end
    -- Next frame, after the window has saved its own text.
    C_Timer.After(0, function()
        if not editorRefreshPending or Macro.IsEditorOpen() then return end
        editorRefreshPending = false
        Macro.UpdateHearthstone()
        Macro.UpdateActivities()
        Macro.UpdateForCurrentState()
    end)
end

if EventUtil and EventUtil.ContinueOnAddOnLoaded then
    EventUtil.ContinueOnAddOnLoaded("Blizzard_MacroUI", function()
        if MacroFrame then MacroFrame:HookScript("OnHide", Macro.OnEditorHidden) end
    end)
end
