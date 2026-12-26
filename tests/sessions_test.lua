local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local HOUR = 3600

local function Summary(rate)
    return { startedAt = 0, endedAt = HOUR, active = HOUR, xp = rate, levels = 0, rate = rate, runs = 0 }
end

test("a session says how its rate compares with the last one, in the color of a rise or a fall", function()
    local ns = suite.login()
    ns.Sessions.changeColors = { better = "<up>", worse = "<down>" }
    local rise = "<up>" .. ns.L["SESSION_VS_LAST"]:format(50) .. "|r"
    local fall = "<down>" .. ns.L["SESSION_VS_LAST"]:format(-25) .. "|r"
    equal(ns.Sessions:Format(Summary(1500), Summary(1000)):find(rise, 1, true) ~= nil, true)
    equal(ns.Sessions:Format(Summary(750), Summary(1000)):find(fall, 1, true) ~= nil, true)
end)

test("the first session is not compared with anything", function()
    local ns = suite.login()
    ns.Sessions.changeColors = { better = "<up>", worse = "<down>" }
    local text = ns.Sessions:Format(Summary(1500))
    equal({ text:find("<up>", 1, true), text:find("<down>", 1, true) }, {})
end)

test("a session leaves out the time away, and only the one being played counts since its last gain", function()
    local ns = suite.login()
    game.player.xp = 100
    game.fire("PLAYER_XP_UPDATE", "player")
    game.advance(3600)
    game.player.xp = 200
    game.fire("PLAYER_XP_UPDATE", "player")
    game.advance(60)
    local session = ns.Tracker:GetSession()
    -- Five minutes of the hour away, and the minute after the last gain.
    equal(ns.Sessions:Summarize(session, 10, true).active, 360, "being played")
    equal(ns.Sessions:Summarize(session, 10).active, 300, "finished")
end)

test("a finished session takes the place of the oldest one when there are thirty", function()
    local ns = suite.login()
    for i = 1, 30 do
        ns.char.sessions[i] = Summary(i)
    end
    game.player.xp = 500
    game.fire("PLAYER_XP_UPDATE", "player")
    game.advance(60)
    game.logout()
    game.advance(HOUR)
    ns = suite.login(_G.XPLedgerDB)
    local sessions = ns.char.sessions
    equal({ #sessions, sessions[1].xp, sessions[29].xp, sessions[30].xp }, { 30, 2, 30, 500 })
end)
