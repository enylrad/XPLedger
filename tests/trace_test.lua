local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local SETTLE_SECONDS = 2 -- longer than the wait for the source of a gain
local MAX_ENTRIES = 3000

_G.COMBATLOG_XPGAIN_FIRSTPERSON = "%s dies, you gain %d experience."
_G.COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED = "You gain %d experience."

--- Logs in with the log on, without the entry of the login.
local function StartOn()
    local ns = suite.login()
    ns.Preferences:Set("debugLog", true)
    ns.db.log = {}
    return ns
end

local function GainTo(xp)
    game.player.xp = xp
    game.fire("PLAYER_XP_UPDATE", "player")
    game.advance(SETTLE_SECONDS)
end

--- The entries without their moment.
local function Entries()
    local entries = {}
    for i, entry in ipairs(_G.LevelkinDB.log) do
        entries[i] = entry:match("^%d+ (.+)$")
    end
    return entries
end

--------------------------------------------------------------------------------
-- The log
--------------------------------------------------------------------------------

test("nothing is written until the player turns the log on", function()
    local ns = suite.login()
    game.fire("CHAT_MSG_COMBAT_XP_GAIN", "You gain 100 experience.")
    GainTo(100)
    game.advance(600)
    equal(_G.LevelkinDB.log, {})
    ns.Trace:Toggle()
    equal(Entries(), { "ON" })
    ns.Trace:Toggle()
    GainTo(200)
    equal(Entries(), { "ON" }, "off again, and what it holds stays")
end)

test("it goes on after a reload, with the moment and the level", function()
    local ns = suite.login({ schema = 5, settings = { debugLog = true }, log = { "1 ON" } })
    equal(ns.db.log, { "1 ON", "1800000000 LOGIN 10" })
end)

test("a log that is damaged starts again", function()
    equal(suite.login({ schema = 5, log = "damaged" }).db.log, {})
end)

test("a text that is not a word of the addon is never kept", function()
    local ns = StartOn()
    ns.Trace:Write("LOGIN", "Hogger", nil, true, 1.5, {})
    equal(Entries(), { "LOGIN <text:6> - true 1.50 <table>" })
end)

test("the oldest entry goes when there are too many", function()
    local ns = StartOn()
    for i = 1, MAX_ENTRIES + 1 do
        ns.Trace:Write("LOGIN", i)
    end
    local entries = Entries()
    equal({ #entries, entries[1], entries[MAX_ENTRIES] }, { MAX_ENTRIES, "LOGIN 2", "LOGIN 3001" })
end)

test("the commands tell the last ten entries, and forget them all", function()
    local ns = StartOn()
    for i = 1, 12 do
        ns.Trace:Write("LOGIN", i)
    end
    local before = #game.chat
    _G.SlashCmdList.LEVELKIN("log")
    equal(#game.chat - before, 11, "how many there are, and ten")
    equal(game.chat[before + 2]:match("LOGIN %d+$"), "LOGIN 3")
    _G.SlashCmdList.LEVELKIN("log clear")
    equal(_G.LevelkinDB.log, {})
end)

test("deleting everything empties it too", function()
    local ns = StartOn()
    ns.Trace:Write("LOGIN", 1)
    ns.Database:ResetAll()
    equal(_G.LevelkinDB.log, {})
end)

--------------------------------------------------------------------------------
-- Why a gain has its source
--------------------------------------------------------------------------------

test("a kill says the message that named the creature, and never its name", function()
    StartOn()
    game.fire("PLAYER_REGEN_DISABLED")
    game.fire("CHAT_MSG_COMBAT_XP_GAIN", "Hogger dies, you gain 100 experience.")
    game.advance(0.5)
    GainTo(100)
    equal(Entries(), { "GAIN mob 100 100 10 world NAMED_KILL true kill -0.50 -" })
end)

test("a quest whose experience does not match says both", function()
    StartOn()
    game.fire("QUEST_TURNED_IN", 123, 200, 0)
    GainTo(100)
    equal(Entries(), { "GAIN quest 100 100 10 world OTHER_XP false quest 0 200" })
end)

test("a message that came too early is told, and explains nothing", function()
    StartOn()
    game.fire("CHAT_MSG_COMBAT_XP_GAIN", "You gain 100 experience.")
    game.advance(5)
    GainTo(100)
    equal(Entries(), { "MESSAGE UNNAMED", "GAIN other 100 100 10 world NO_HINT false combat -5 -" })
end)

test("a message that is not understood says so", function()
    StartOn()
    game.fire("CHAT_MSG_COMBAT_XP_GAIN", "Something else.")
    equal(Entries(), { "MESSAGE UNKNOWN" })
end)

test("a message that the game hides says so, and with a fight it is a kill", function()
    local hidden = {}
    function _G.issecretvalue(value)
        return value == hidden
    end
    StartOn()
    game.fire("PLAYER_REGEN_DISABLED")
    game.fire("CHAT_MSG_COMBAT_XP_GAIN", hidden)
    GainTo(100)
    equal(Entries(), { "MESSAGE UNREADABLE", "GAIN mob 100 100 10 world ONLY_MESSAGE true combat 0 -" })
end)

test("a gain that crosses a level is two entries, and the second one is the rest", function()
    local ns = StartOn()
    GainTo(900)
    ns.db.log = {}
    game.fire("QUEST_TURNED_IN", 123, 150, 0)
    game.player.level, game.player.maxXP = 11, 2000
    game.fire("PLAYER_LEVEL_UP", 11)
    GainTo(50)
    equal(Entries(), {
        "LEVEL 10 11",
        "GAIN quest 100 150 10 world SAME_XP false quest 0 150",
        "GAIN quest 50 - 11 world REST false",
    })
end)

test("the log changes no source", function()
    local ns = StartOn()
    game.fire("PLAYER_REGEN_DISABLED")
    game.fire("CHAT_MSG_COMBAT_XP_GAIN", "Hogger dies, you gain 100 experience.")
    GainTo(100)
    game.fire("QUEST_TURNED_IN", 123, 200, 0)
    GainTo(300)
    game.advance(60)
    GainTo(310)
    equal(ns.Tracker:GetSession().sources, { mob = 100, quest = 200, other = 10 })
end)

--------------------------------------------------------------------------------
-- What the addon costs
--------------------------------------------------------------------------------

--- The game takes 10 milliseconds for a frame. Of them 2 are of the addons, and half a one is of this addon.
local function Measure()
    game.cost = {
        application = { [0] = 10 },
        addons = { [0] = 2 },
        addon = { [0] = 0.5, [4] = 6.25, [6] = 3, [8] = 1 },
        kilobytes = 983.4,
    }
end

test("the share is of what the game would take without the other addons, every five minutes", function()
    Measure()
    suite.login({ schema = 5, settings = { debugLog = true } })
    game.advance(299)
    equal(Entries(), { "LOGIN 10" })
    game.advance(1)
    equal(Entries()[2], "COST 5.88 6.25 3 1", "0.5 of 8.5 milliseconds")
end)

test("before the first frame nothing was taken yet", function()
    game.cost = { application = {}, addons = {}, addon = {}, kilobytes = 0 }
    equal({ suite.login().Compat.GetProcessorCost() }, { 0, 0, 0, 0 })
end)

test("the command tells the cost, also with the log off, and only where the game measures it", function()
    Measure()
    local ns = suite.login()
    local before = #game.chat
    ns.Trace:Print()
    local told = game.chat[before + 1]
    for _, figure in ipairs({ "5.88%", "6.25 ms", "983 KB" }) do
        equal(told:find(figure, 1, true) ~= nil, true, figure)
    end
    _G.C_AddOnProfiler = nil
    before = #game.chat
    ns.Trace:Print()
    equal(#game.chat - before, 1, "only how many entries there are")
end)
