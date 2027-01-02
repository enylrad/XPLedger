local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local SETTLE_SECONDS = 5 -- longer than the waits before the summary of a level

--- Fills the bar and starts the next level. The rest is what the client says the level gave.
local function LevelUp(...)
    game.player.level = game.player.level + 1
    game.player.xp = 0
    game.fire("PLAYER_LEVEL_UP", game.player.level, ...)
    game.fire("PLAYER_XP_UPDATE", "player")
end

local function Summary(ns)
    game.advance(SETTLE_SECONDS)
    local result = ns.LevelUpStats:GetLast()
    return { result.level, result.health, result.power, result.talents, result.stats }
end

test("a level up shows what the client says it gave", function()
    local ns = suite.login()
    LevelUp(20, 15, 1, 0, 1, 2, 3, 4, 5)
    equal(Summary(ns), { 11, 20, 15, 1, { 1, 2, 3, 4, 5 } })
end)

test("a client without spirit gives the other stats in their place", function()
    local ns = suite.login()
    LevelUp(20, 15, 1, 0, 1, 2, 3, 4)
    equal(Summary(ns), { 11, 20, 15, 1, { 1, 2, 3, 4 } })
end)

test("a slot for a PvP talent is not a stat", function()
    local ns = suite.login()
    LevelUp(20, 0, 0, 1, 0, 0, 3, 0)
    equal(Summary(ns), { 11, 20, nil, nil, { [3] = 3 } })
end)

test("two levels at once show the sum of both", function()
    local ns = suite.login()
    LevelUp(20, 15, 1, 0, 1, 2, 3, 4, 5)
    LevelUp(10, 5, 0, 0, 1, 0, 1, 0, 1)
    equal(Summary(ns), { 12, 30, 20, 1, { 2, 2, 4, 4, 6 } })
end)

test("without the values of the client, the stats are compared with the ones before", function()
    local ns = suite.login()
    local stamina = 3
    _G.UnitStat = function(_, stat)
        return stat == stamina and 14 or 10
    end
    LevelUp()
    equal(Summary(ns), { 11, nil, nil, nil, { [stamina] = 4 } })
end)

test("a finished level is compared with the one before, when both are known", function()
    local ns = suite.login()
    ns.char.levels[7] = { playedStart = 1000, playedEnd = 4600 }
    ns.char.levels[8] = { playedStart = 4600, playedEnd = 7600 }
    ns.char.levels[9] = { playedStart = 7600, playedEnd = 12600 }
    equal({ ns.History:CompareLevel(7) }, { 3600 }, "the first one that is known")
    equal({ ns.History:CompareLevel(8) }, { 3000, 600 }, "faster")
    equal({ ns.History:CompareLevel(9) }, { 5000, -2000 }, "slower")
    equal({ ns.History:CompareLevel(5) }, {}, "unknown")
end)

test("a level is compared with the five completed ones before it, whatever is not known", function()
    local ns = suite.login()
    local record = { levels = {} }
    local times = { [3] = 9000, [4] = 1000, [5] = 2000, [6] = 3000, [7] = 4000, [9] = 5000, [10] = 3600 }
    for level, played in pairs(times) do
        record.levels[level] = { playedStart = 0, playedEnd = played }
    end
    record.levels[8] = { playedStart = 0, endedAt = 1 } -- nobody knows what it took
    record.levels[11] = { playedStart = 0 } -- in progress
    equal(ns.History:CompareWithAverage(record, 10), 600, "slower than 3000, without the level 3")
    equal(ns.History:CompareWithAverage(record, 4), -8000, "faster than the only one before")
    equal(ns.History:CompareWithAverage(record, 3), nil, "the first one")
    equal(ns.History:CompareWithAverage(record, 8), nil, "unknown")
    equal(ns.History:CompareWithAverage(record, 11), nil, "in progress")
end)

test("how far a level is comes from the last time it was seen, if it is of that level", function()
    local ns = suite.login()
    local function FractionOf(record)
        return ns.History:GetLevelFraction(record)
    end
    equal(FractionOf({ level = 12, samples = { t = { 1, 2 }, v = { 12, 12.5 } } }), 0.5)
    equal(FractionOf({ level = 13, samples = { t = { 1, 2 }, v = { 12, 12.5 } } }), nil, "of another level")
    equal(FractionOf({ level = 13, samples = "damaged" }), nil, "damaged")
    equal(FractionOf({ level = 13 }), nil, "never seen")
end)
