local suite = ...
local test, equal = suite.test, suite.equal

--- Makes the client answer these level caps. It lacks the functions of the ones that are not given.
local function SetLevelCaps(caps)
    local function Answer(cap)
        return cap and function()
            return cap
        end
    end
    _G.GetMaxLevelForPlayerExpansion = Answer(caps.expansion)
    _G.GetMaxPlayerLevel = Answer(caps.player)
    _G.MAX_PLAYER_LEVEL = caps.constant
    _G.GameLimitedMode_IsActive = Answer(caps.trial ~= nil)
    _G.GetRestrictedAccountData = Answer(caps.trial)
end

test("the level cap is the first one the client knows, and it says 0 for the others", function()
    local ns = suite.load()
    for expected, caps in pairs({
        [90] = { expansion = 90, player = 80, constant = 60 },
        [80] = { expansion = 0, player = 80, constant = 60 },
        [70] = { player = 70, constant = 60 },
        [50] = { expansion = 0, player = 0, constant = 50 },
        [60] = {},
    }) do
        SetLevelCaps(caps)
        equal(ns.Compat.GetMaxLevel(), expected)
    end
end)

test("a trial account has a lower level cap, when the client says which", function()
    local ns = suite.load()
    SetLevelCaps({ expansion = 90, trial = 20 })
    equal(ns.Compat.GetMaxLevel(), 20)
    SetLevelCaps({ expansion = 90, trial = 0 })
    equal(ns.Compat.GetMaxLevel(), 90)
end)

test("the experience of a quest that the client does not know is none", function()
    local ns = suite.load()
    local rewards = { 250, 0, "?" }
    _G.C_QuestLog = {
        GetNumQuestLogEntries = function()
            return #rewards + 1
        end,
        GetInfo = function(position)
            return { questID = position <= #rewards and position or 0 }
        end,
    }
    _G.GetQuestLogRewardXP = function(questID)
        return rewards[questID]
    end
    equal(ns.Compat.GetQuestLogExperience(), {
        { questID = 1, xp = 250, complete = false },
        { questID = 2, xp = 0, complete = false },
        { questID = 3, xp = 0, complete = false },
    })
end)
