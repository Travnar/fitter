-- PetList.lua: building the list of pets shown on the Pets page.
local T = require("harness")

local WATCHER = 3254

-- journal: entries the Pet Journal lists, {petID, speciesID, name}.
-- ownedIDs: every owned petID, including ones the journal leaves out.
-- WATCHER can always be looked up by species, as in the game.
local function Setup(journal, showNotCollected, ownedIDs)
    local w = T.NewWorld()
    w.env.FitterSaved = {}
    w.env.FitterCharacterSaved = {}
    w.env.C_TransmogOutfitInfo.GetCurrentlyViewedOutfitID = function() return 1 end
    w.env.C_PetJournal = {
        GetNumPets = function() return #journal end,
        GetPetInfoByIndex = function(index)
            local pet = journal[index]
            return pet[1], pet[2], pet[1] ~= nil, nil, 1, false, false, pet[3], 1, 8
        end,
        GetOwnedPetIDs = function() return ownedIDs or {} end,
        GetPetInfoByPetID = function()
            return WATCHER, nil, 1, 0, 0, 77, false, "Watcher of the Huntress", 133247, 3
        end,
        GetPetInfoBySpeciesID = function(speciesID)
            if speciesID ~= WATCHER then return nil end
            return "Watcher of the Huntress", 133247, 3, 185621, "Trading Post", "",
                false, true, false, true, true, 105429
        end,
        GetDisplayIDByIndex = function(speciesID)
            if speciesID ~= WATCHER then return 55 end
        end,
        PetIsSummonable = function(petID) return petID ~= "Pet-Restricted" end,
    }
    local s = {
        petFrame = {},
        petSelectedFamilies = {},
        petSelectedExpansions = {},
        petSearchString = "",
        petShowNotCollected = showNotCollected,
        petCurrentPage = 1,
    }
    w.ns.UI_Transmog = {
        _s = s,
        _PagedShared = {
            DoesSpecialCardMatchSearch = function() return true end,
            IsPetFavorite = function() return false end,
            SortFavoritesFirst = function() end,
            GetSpecialCardTotalPages = function() return 1 end,
        },
        UpdatePetPageDisplay = function() end,
    }
    w:Load({"Data/PetExpansions.lua", "Views/Transmog/PetList.lua"})
    local function Refresh()
        w.ns.UI_Transmog:RefreshPetPaged()
        local found = {}
        for _, pet in ipairs(s.petPagedPets) do
            if pet.speciesID == WATCHER then found[#found + 1] = pet end
        end
        return found, #s.petPagedPets
    end
    return Refresh, s
end

T.test("adds uncollected pets the journal leaves out", function()
    local found, total = Setup({{nil, 39, "Mechanical Squirrel"}}, true)()
    T.eq(total, 2)
    T.eq(#found, 1)
    T.eq(found[1].name, "Watcher of the Huntress")
    T.eq(found[1].icon, 133247)
    T.eq(found[1].displayID, 105429)
    T.eq(found[1].isCollected, false)
    T.eq(found[1].petGUID, nil)
end)

T.test("hides unlisted pets unless uncollected pets are shown", function()
    local found = Setup({}, false)()
    T.eq(#found, 0)
end)

T.test("does not repeat a pet the journal lists", function()
    local Refresh, s = Setup({{"Pet-1", WATCHER, "Watcher of the Huntress"}}, true)
    s.petHideDuplicateNames = false
    local found = Refresh()
    T.eq(#found, 1)
    T.eq(found[1].isCollected, true)
end)

T.test("does not show an owned but unsummonable pet as uncollected", function()
    local found = Setup({{"Pet-Restricted", WATCHER, "Watcher of the Huntress"}}, true)()
    T.eq(#found, 0)
end)

T.test("shows owned pets the journal leaves out", function()
    for _, showNotCollected in ipairs({false, true}) do
        local found = Setup({}, showNotCollected, {"Pet-1"})()
        T.eq(#found, 1)
        T.eq(found[1].petGUID, "Pet-1")
        T.eq(found[1].isCollected, true)
        T.eq(found[1].name, "Watcher of the Huntress")
        T.eq(found[1].icon, 133247)
        T.eq(found[1].petType, 3)
        T.eq(found[1].displayID, 77)
    end
end)

T.test("does not repeat an owned pet the journal lists", function()
    local Refresh, s = Setup({{"Pet-1", WATCHER, "Watcher of the Huntress"}}, true, {"Pet-1"})
    s.petHideDuplicateNames = false
    T.eq(#Refresh(), 1)
end)

T.test("hides unlisted owned pets that cannot be summoned", function()
    T.eq(#Setup({}, true, {"Pet-Restricted"})(), 0)
end)

T.test("filters apply to unlisted pets", function()
    local Refresh, s = Setup({}, true)
    s.petSearchString = "huntress"
    T.eq(#Refresh(), 1, "matching search")
    s.petSearchString = "squirrel"
    T.eq(#Refresh(), 0, "other search")
    s.petSearchString = ""
    s.petSelectedFamilies = {[8] = true}
    T.eq(#Refresh(), 0, "other family")
end)
