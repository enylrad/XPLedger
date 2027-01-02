local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local SETTLE_SECONDS = 2 -- longer than the wait for the source of a gain

--- Logs out as the clients that no longer know the character by then: every value of the bar is 0.
local function LogoutWithoutValues()
    game.player.xp, game.player.maxXP, game.player.rested = 0, 0, 0
    game.logout()
end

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

test("the rested experience spent while playing is not there after the logout", function()
    game.player.rested = 400
    local ns = suite.login()
    game.player.xp, game.player.rested = 200, 300
    game.fire("PLAYER_XP_UPDATE", "player")
    game.advance(SETTLE_SECONDS)
    LogoutWithoutValues()
    equal(ns.char.restedXP, 300)
end)

test("the rested experience won in an inn is there after the logout", function()
    game.player.resting = true
    local ns = suite.login()
    game.player.rested = 50
    game.fire("UPDATE_EXHAUSTION")
    LogoutWithoutValues()
    equal(ns.char.restedXP, 50)
end)

test("the pool is measured against the bar of the level reached", function()
    game.player.xp = 900
    local ns = suite.login()
    game.player.level, game.player.xp, game.player.maxXP = 11, 50, 2000
    game.fire("PLAYER_LEVEL_UP", 11)
    game.fire("PLAYER_XP_UPDATE", "player")
    game.advance(SETTLE_SECONDS)
    LogoutWithoutValues()
    equal(ns.char.restedMax, 2000)
end)

test("the time played does not count as time offline", function()
    local ns = suite.login()
    game.advance(8 * 3600)
    LogoutWithoutValues()
    equal(ns.char.restedAt, _G.time())
end)

test("a character at the level cap has no rested pool, also when its bar reads 0", function()
    game.player.rested = 400
    local ns = suite.login()
    game.logout()
    game.player.level, game.player.xp, game.player.maxXP, game.player.rested = game.maxLevel, 0, 0, 0
    suite.login(_G.XPLedgerDB)
    game.logout()
    -- Another character looks at it later.
    local capped = ns.char
    game.player.name, game.player.guid, game.player.level = "Other", "Player-1234-00000002", 10
    equal(suite.login(_G.XPLedgerDB).Rested:Estimate(capped), nil)
end)

test("the characters with a full pool are counted, without the ones at the cap or never measured", function()
    local ns = suite.login()
    local long = _G.time() - 60 * 86400
    ns.db.characters["Full-Realm"] = { restedXP = 0, restedMax = 1000, restedAt = long, isResting = true }
    ns.db.characters["Filling-Realm"] = { restedXP = 0, restedMax = 1000, restedAt = _G.time(), isResting = true }
    ns.db.characters["Capped-Realm"] = { restedXP = 0, restedMax = 1000, restedAt = long, atMaxLevel = true }
    ns.db.characters["Unknown-Realm"] = {}
    equal(ns.Rested:CountFull(), 1)
end)

test("the time played of the account adds up the characters that told theirs", function()
    local ns = suite.login()
    ns.char.played = nil
    equal(ns.History:GetAccountPlayed(), nil)
    ns.db.characters["First-Realm"] = { played = 3600 }
    ns.db.characters["Second-Realm"] = { played = 60 }
    ns.db.characters["Unknown-Realm"] = {}
    equal(ns.History:GetAccountPlayed(), 3660)
end)
