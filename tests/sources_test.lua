local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local SETTLE_SECONDS = 2 -- longer than the wait for the source of a gain
local QUEST = 123

_G.COMBATLOG_XPGAIN_FIRSTPERSON = "%s dies, you gain %d experience."
_G.COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED = "You gain %d experience."
_G.GetRealZoneText = function()
    return "Elwynn Forest"
end

--- Kills a creature: the fight, and then the message of the game.
local function Kill(mobName, amount)
    game.fire("PLAYER_REGEN_DISABLED")
    game.fire("CHAT_MSG_COMBAT_XP_GAIN", ("%s dies, you gain %d experience."):format(mobName, amount))
end

--- Changes the experience of the character, and waits until its source is known.
local function GainTo(xp)
    game.player.xp = xp
    game.fire("PLAYER_XP_UPDATE", "player")
    game.advance(SETTLE_SECONDS)
end

--- Reaches level 11, from the 900 of 1000 every test of a level up starts with, and 50 more.
local function CrossLevel()
    game.player.level, game.player.maxXP = 11, 2000
    game.fire("PLAYER_LEVEL_UP", 11)
    GainTo(50)
end

local function Login()
    game.player.xp = 900
    return suite.login()
end

test("a kill that levels up is one kill, and all of its experience is from it", function()
    local ns = Login()
    Kill("Hogger", 150)
    CrossLevel()
    local session, char = ns.Tracker:GetSession(), ns.char
    equal(session.kills, 1, "kills of the session")
    equal(session.recentKills, { 150 }, "last kills")
    equal(char.totals.kills, 1, "kills of the character")
    equal(char.totals.sources, { mob = 150 })
    equal({ char.levels[10].kills, char.levels[11].kills }, { 1, 0 }, "kills of each level")
    equal(char.stats.mobs, { Hogger = { kills = 1, xp = 150 } })
    equal(char.stats.zones["Elwynn Forest"].kills, 1, "kills of the zone")
    equal(char.stats.biggestGain.amount, 150, "biggest gain")
    equal(ns.db.records.biggestGain.value, 150, "record of the account")
end)

test("a quest that levels up is one quest, and all of its experience is from it", function()
    local ns = Login()
    game.fire("QUEST_TURNED_IN", QUEST, 150, 0)
    CrossLevel()
    local session, char = ns.Tracker:GetSession(), ns.char
    equal({ session.quests, session.kills }, { 1, 0 })
    equal(session.recentQuests, { 150 }, "last quests")
    equal(char.totals.sources, { quest = 150 })
    equal(char.totals.quests, 1, "quests of the character")
    equal({ #char.stats.quests, char.stats.quests[1].xp }, { 1, 150 }, "best quests")
end)

test("a kill that levels up inside a dungeon counts once in the run", function()
    game.inInstance, game.instanceType = true, "party"
    _G.GetInstanceInfo = function()
        return "The Deadmines", "party", 1, "Normal", 5, 0, false, 36
    end
    local ns = Login()
    game.fire("PLAYER_ENTERING_WORLD", true, false)
    game.advance(SETTLE_SECONDS)
    Kill("Hogger", 150)
    CrossLevel()
    equal({ ns.char.activeRun.kills, ns.char.activeRun.xp }, { 1, 150 })
end)

test("two kills in a row are two kills", function()
    local ns = suite.login()
    Kill("Hogger", 100)
    GainTo(100)
    Kill("Gnoll", 50)
    GainTo(150)
    equal(ns.Tracker:GetSession().recentKills, { 100, 50 })
end)

test("a quest without experience does not take the next kill", function()
    local ns = suite.login()
    game.fire("QUEST_TURNED_IN", QUEST, 0, 0)
    game.advance(1)
    Kill("Hogger", 100)
    GainTo(100)
    equal(ns.char.totals.sources, { mob = 100 })
    equal(ns.char.stats.mobs, { Hogger = { kills = 1, xp = 100 } })
end)

test("a kill just before the experience of a quest arrives keeps its source", function()
    local ns = suite.login()
    game.fire("QUEST_TURNED_IN", QUEST, 500, 0)
    Kill("Hogger", 100)
    game.player.xp = 100
    game.fire("PLAYER_XP_UPDATE", "player")
    GainTo(600)
    equal(ns.char.totals.sources, { mob = 100, quest = 500 })
end)

test("a quest whose reward has a bonus is still a quest", function()
    local ns = suite.login()
    game.fire("QUEST_TURNED_IN", QUEST, 100, 0)
    game.fire("CHAT_MSG_COMBAT_XP_GAIN", "You gain 200 experience.")
    GainTo(200)
    equal(ns.char.totals.sources, { quest = 200 })
end)
