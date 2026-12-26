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

test("a gain that crosses a level is split between both", function()
    game.player.xp = 900
    local ns = suite.login()
    local levels = {}
    ns:RegisterMessage("XPL_LEVEL_UP", function(_, _, level)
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

test("rested experience survives a logout that reads the bar as 0", function()
    game.player.rested = 400
    local ns = suite.login()
    game.player.maxXP, game.player.rested = 0, 0
    game.logout()
    equal(ns.char.restedXP, 400)
    equal(ns.char.restedMax, 1000)
end)

test("the rested pool of an offline character grows up to one bar and a half", function()
    local ns = suite.login()
    local now = _G.time()
    local offline = { restedXP = 0, restedMax = 1000, restedAt = now - 8 * 3600, isResting = true }
    equal(ns.Rested:Estimate(offline), 50, "eight hours in an inn")
    offline.isResting = false
    equal(ns.Rested:Estimate(offline), 12.5, "eight hours elsewhere")
    offline.isResting, offline.restedAt = true, now - 60 * 86400
    equal(ns.Rested:Estimate(offline), 1500, "sixty days in an inn")
end)
