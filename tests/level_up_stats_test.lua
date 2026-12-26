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
