local suite = ...
local test, equal = suite.test, suite.equal

--- Makes the Group Finder list these activities, all in one category.
local function FillGroupFinder(activities)
    _G.C_LFGList = {
        GetAvailableCategories = function()
            return { 1 }
        end,
        GetAvailableActivities = function()
            local positions = {}
            for position in ipairs(activities) do
                positions[position] = position
            end
            return positions
        end,
        GetActivityInfoTable = function(position)
            return activities[position]
        end,
    }
end

test("the Group Finder says the levels of a zone, with 0 for what it does not know", function()
    FillGroupFinder({
        { fullName = "Westfall", minLevelSuggestion = 0, maxLevelSuggestion = 0, minLevel = 11, maxLevel = 13 },
        { fullName = "New Island", minLevelSuggestion = 11, maxLevelSuggestion = 13, minLevel = 1, maxLevel = 60 },
        { fullName = "Anywhere", minLevelSuggestion = 0, maxLevelSuggestion = 0, minLevel = 0, maxLevel = 24 },
    })
    local ns = suite.login()
    local found = {}
    for _, zone in ipairs(ns.Zones:GetRecommended(12)) do
        found[#found + 1] = ("%s %d-%d"):format(zone.name, zone.min, zone.max)
    end
    equal(found, { "Westfall 11-13", "Darkshore 10-20", "Loch Modan 10-20", "New Island 11-13" })
end)
