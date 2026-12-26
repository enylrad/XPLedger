local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local SETTLE_SECONDS = 2 -- longer than the wait for the source of a gain

local function GainTo(xp)
    game.player.xp = xp
    game.fire("PLAYER_XP_UPDATE", "player")
    game.advance(SETTLE_SECONDS)
end

test("a gain counts once, however many times the game tells it", function()
    local ns = suite.login()
    GainTo(250)
    GainTo(250)
    equal(ns.Tracker:GetSession().xp, 250)
    equal(ns.char.totals.xp, 250)
end)

test("the rate needs some time played, and gives the time left", function()
    local ns = suite.login()
    GainTo(100)
    equal(ns.Tracker:GetEstimate().rate, nil, "rate after two seconds")
    game.advance(238)
    -- 100 in four minutes are 1500 an hour, so the other 900 take 36 minutes.
    local estimate = ns.Tracker:GetEstimate()
    equal(estimate.rate, 1500)
    equal(estimate.eta, 36 * 60)
end)

test("time away from the keyboard stops counting after five minutes", function()
    local ns = suite.login()
    GainTo(100)
    game.advance(3600)
    -- 100 in five minutes.
    equal(ns.Tracker:GetSessionRate(), 1200)
end)

test("the rate of the last minutes leaves out the time away, between two gains and since the last one", function()
    local ns = suite.login()
    GainTo(100)
    game.advance(598)
    -- 100 in five minutes, of the ten that went by.
    equal(ns.Tracker:GetEstimate().rate, 1200)
    GainTo(400)
    game.advance(298)
    -- Ten minutes away and five more: each one counts five, so 400 in ten minutes.
    equal(ns.Tracker:GetEstimate().rate, 2400)
end)

test("the character is idle once the five minutes are over", function()
    local ns = suite.login()
    GainTo(100)
    game.advance(298)
    equal(ns.Tracker:GetEstimate().idle, false, "at five minutes")
    game.advance(1)
    equal(ns.Tracker:GetEstimate().idle, true, "a second later")
end)

test("the player chooses how long it takes to be away", function()
    local ns = suite.login()
    ns.settings.afkThreshold = 10
    GainTo(100)
    game.advance(598)
    equal(ns.Tracker:GetEstimate().idle, false)
    game.advance(3600)
    -- 100 in ten minutes.
    equal(ns.Tracker:GetSessionRate(), 600)
end)

test("a gain that crosses a level is split between both", function()
    game.player.xp = 900
    local ns = suite.login()
    local levels = {}
    ns:RegisterMessage(ns.MESSAGES.LEVEL_UP, function(_, _, level)
        levels[#levels + 1] = level
    end)
    game.player.level, game.player.maxXP = 11, 2000
    game.fire("PLAYER_LEVEL_UP", 11)
    GainTo(50)
    equal(levels, { 11 })
    equal(ns.Tracker:GetSession().gains.a, { 100, 50 })
end)

test("a boosted character keeps its session without a made-up gain", function()
    local ns = suite.login()
    game.player.level, game.player.maxXP = 50, 9000
    GainTo(400)
    equal(ns.Tracker:GetSession().xp, 0)
end)

test("a session goes on after a reload, and not after a real logout", function()
    local ns = suite.login()
    GainTo(300)
    equal(ns.Tracker:GetSession().xp, 300)
    game.logout()
    game.advance(60)
    ns = suite.login(_G.XPLedgerDB)
    equal(ns.Tracker:GetSession().xp, 300, "a minute later")
    game.logout()
    game.advance(600)
    ns = suite.login(_G.XPLedgerDB)
    equal(ns.Tracker:GetSession().xp, 0, "ten minutes later")
    equal(ns.char.totals.xp, 300, "the total of the character")
end)
