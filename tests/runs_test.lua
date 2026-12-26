local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local SETTLE_SECONDS = 2 -- longer than the wait for the source of a gain
local GRACE_SECONDS = 11 * 60 -- longer than the time outside that continues a run
local DEADMINES = 36

_G.GetInstanceInfo = function()
    if game.inInstance then
        return "The Deadmines", game.instanceType, 1, "Normal", 5, 0, false, DEADMINES
    end
    return "Eastern Kingdoms", "none", 0, "", 0, 0, false, 0
end

--- A loading screen that leaves the character inside the dungeon, or outside.
local function Travel(isInside)
    game.inInstance, game.instanceType = isInside, isInside and "party" or "none"
    game.fire("PLAYER_ENTERING_WORLD", false, false)
end

local function Reload()
    game.logout()
    local ns = suite.login(_G.XPLedgerDB)
    game.fire("PLAYER_ENTERING_WORLD", false, true)
    return ns
end

--- Gains experience and lets some minutes go by.
local function Fight(amount)
    game.player.xp = game.player.xp + amount
    game.fire("PLAYER_XP_UPDATE", "player")
    game.advance(SETTLE_SECONDS)
    game.advance(300)
end

--- Experience of every finished run, once the character has been outside long enough.
local function FinishedRuns(ns)
    Travel(false)
    game.advance(GRACE_SECONDS)
    equal(ns.char.activeRun, nil, "active run")
    local amounts = {}
    for i, run in ipairs(ns.char.runs) do
        amounts[i] = run.xp
    end
    return amounts
end

--- Logs in, enters the dungeon, gains 100 and completes it.
local function CompleteDungeon()
    local ns = suite.login()
    Travel(true)
    Fight(100)
    game.fire("LFG_COMPLETION_REWARD")
    return ns
end

test("a completed dungeon is one run, although its zones change afterwards", function()
    local ns = CompleteDungeon()
    game.fire("ZONE_CHANGED_NEW_AREA")
    Fight(20)
    equal(FinishedRuns(ns), { 120 })
end)

test("a completed dungeon is one run, although the interface is reloaded inside", function()
    CompleteDungeon()
    local ns = Reload()
    Fight(20)
    game.fire("ZONE_CHANGED_NEW_AREA")
    equal(FinishedRuns(ns), { 120 })
end)

test("the same dungeon again is another run once the first was completed", function()
    local ns = CompleteDungeon()
    Travel(false)
    game.advance(60)
    Travel(true)
    Fight(50)
    equal(FinishedRuns(ns), { 100, 50 })
end)

test("the group finder can go from a completed dungeon straight to the same one", function()
    local ns = CompleteDungeon()
    Travel(true)
    Fight(50)
    equal(FinishedRuns(ns), { 100, 50 })
end)

test("going back after a death continues a dungeon that was not completed", function()
    local ns = suite.login()
    Travel(true)
    Fight(100)
    Travel(false)
    game.advance(60)
    Travel(true)
    Fight(50)
    equal(FinishedRuns(ns), { 150 })
end)

test("a dungeon left for longer than the grace period is another run", function()
    local ns = suite.login()
    Travel(true)
    Fight(100)
    Travel(false)
    game.advance(GRACE_SECONDS)
    Travel(true)
    Fight(50)
    equal(FinishedRuns(ns), { 100, 50 })
end)

test("a new run takes the place of the oldest one when there are two hundred", function()
    local ns = suite.login()
    for i = 1, 200 do
        ns.char.runs[i] = { startedAt = i, endedAt = i, xp = i }
    end
    Travel(true)
    Fight(1000)
    local amounts = FinishedRuns(ns)
    equal({ #amounts, amounts[1], amounts[199], amounts[200] }, { 200, 2, 200, 1000 })
end)
