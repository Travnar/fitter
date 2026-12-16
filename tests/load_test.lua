-- Fitter.toc: every file the game loads exists and compiles.
local T = require("harness")

local function ReadFile(path)
    local file = io.open(T.root .. path, "rb")
    if not file then return nil end
    local text = file:read("*a")
    file:close()
    return text
end

local function Directory(path)
    return path:match("^(.*/)") or ""
end

-- Paths the game loads, in order: TOC entries, with each XML file followed by
-- the files its Script and Include tags name.
local function LoadedFiles()
    local toc = assert(ReadFile("Fitter.toc"), "Fitter.toc not found")
    toc = toc:gsub("^\239\187\191", "")
    local files = {}
    local function Add(path)
        files[#files + 1] = path
        if path:lower():match("%.xml$") then
            local xml = ReadFile(path)
            if not xml then return end
            for included in xml:gmatch("<%a+%s+file%s*=%s*\"([^\"]+)\"") do
                Add(Directory(path) .. included:gsub("\\", "/"))
            end
        end
    end
    for line in toc:gmatch("[^\r\n]+") do
        line = line:match("^%s*(.-)%s*$")
        if line ~= "" and not line:match("^#") then
            Add((line:gsub("\\", "/")))
        end
    end
    return files
end

T.test("every file the TOC lists exists and its Lua compiles", function()
    local files = LoadedFiles()
    T.truthy(#files > 0, "the TOC lists files")
    for _, path in ipairs(files) do
        T.truthy(ReadFile(path), path .. " exists")
        if path:lower():match("%.lua$") then
            local chunk, err = loadfile(T.root .. path)
            T.truthy(chunk, err)
        end
    end
end)

T.test("no Lua file is left out of the TOC", function()
    local listing = io.popen('git -C "' .. T.root .. '" ls-files -co --exclude-standard -- "*.lua"')
    local output = listing and listing:read("*a") or ""
    if listing then listing:close() end
    T.truthy(output ~= "", "git lists the addon's Lua files")

    local loaded = {}
    for _, path in ipairs(LoadedFiles()) do loaded[path:lower()] = true end
    for path in output:gmatch("[^\r\n]+") do
        local top = path:match("^([^/]+)/")
        if top == "Controllers" or top == "Views" or top == "Data" or top == "Locales" then
            T.truthy(loaded[path:lower()], path .. " is loaded by the TOC")
        end
    end
end)

T.test("only ns.Print writes to chat", function()
    for _, path in ipairs(LoadedFiles()) do
        if path:lower():match("%.lua$") and path ~= "Controllers/State.lua" then
            local text = "\n" .. ReadFile(path)
            T.falsy(text:find("[^%.%w_]print%("), path .. " calls print")
            T.falsy(text:find("DEFAULT_CHAT_FRAME:AddMessage", 1, true),
                path .. " writes to the chat frame")
        end
    end
end)
