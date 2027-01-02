local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local WATCH_SECONDS = 600
local OWN_ACCOUNT = 99

--- Types /xpl probe and returns what it saved of each question, the newest last.
local function Probe(ns, question)
    _G.SlashCmdList.LEVELKIN("probe " .. question)
    return ns.db.dev and ns.db.dev.probe
end

--- Fails if a text is anywhere in what is saved.
local function AssertAbsent(saved, text)
    if type(saved) == "table" then
        for key, value in pairs(saved) do
            AssertAbsent(key, text)
            AssertAbsent(value, text)
        end
    else
        assert(not tostring(saved):find(text, 1, true), ("the report has %q: %s"):format(text, tostring(saved)))
    end
end

--- True when one of the lines has the text.
local function HasLine(lines, text)
    for _, line in ipairs(lines) do
        if line:find(text, 1, true) then
            return true
        end
    end
    return false
end

--- Gives the client an account of its own, so that the probe has somebody to send its messages to.
local function KnowOwnAccount()
    _G.C_BattleNet.GetAccountInfoByGUID = function()
        return { gameAccountInfo = { gameAccountID = OWN_ACCOUNT } }
    end
end

test("nothing of the probe is saved until it is used", function()
    local ns = suite.login()
    equal(ns.db.dev, nil)
    equal(Probe(ns, "something else"), nil)
end)

test("the client says what it has, and what is missing is an answer", function()
    local reports = Probe(suite.login(), "env")
    equal(#reports, 1)
    equal(reports[1].question, "env")
    equal(reports[1].context, "world")
    equal(reports[1].answers["GetLocale()"], "enUS")
    equal(reports[1].answers["C_ChatInfo.InChatMessagingLockdown()"], false)
    equal(reports[1].answers["C_Secrets.HasSecretRestrictions()"], "<missing>")
end)

test("a secret value is only known to be secret", function()
    _G.issecretvalue = function(value)
        return value == "enUS"
    end
    local ns = suite.load()
    suite.game.fire("ADDON_LOADED", "Levelkin")
    suite.game.fire("PLAYER_LOGIN")
    equal(Probe(ns, "env")[1].answers["GetLocale()"], "<secret>")
end)

test("only the last forty reports are kept", function()
    local ns = suite.login()
    for _ = 1, 45 do
        Probe(ns, "env")
    end
    equal(#ns.db.dev.probe, 40)
end)

test("a gain is noted with what came with it, and without who or what it was", function()
    local reports = Probe(suite.login(), "xp")
    local lines = reports[1].answers.lines
    game.advance(1)
    game.player.xp = 150
    game.fire("CHAT_MSG_COMBAT_XP_GAIN", "Hogger dies, you gain 150 experience.", "Somebody", "", "", "", "", 0, 0)
    game.fire("PLAYER_XP_UPDATE", "player")
    game.fire("QUEST_TURNED_IN", 176, 150, 0)
    equal(HasLine(lines, "CHAT_MSG_COMBAT_XP_GAIN(<text:37>) 150 1000 10 <nil>"), true)
    equal(HasLine(lines, "PLAYER_XP_UPDATE(player) 150 1000 10 <nil>"), true)
    equal(HasLine(lines, "QUEST_TURNED_IN(176,150,0)"), true)
    AssertAbsent(reports, "Hogger")
    AssertAbsent(reports, "Somebody")
    AssertAbsent(reports, game.player.name)
end)

test("a level that the game shows some time after its event is noted when it changes", function()
    local lines = Probe(suite.login(), "xp")[1].answers.lines
    game.fire("PLAYER_LEVEL_UP", 11, 20, 30)
    game.advance(0.35)
    game.player.level = 11
    game.advance(0.3)
    equal(HasLine(lines, "0.000 PLAYER_LEVEL_UP(11,20,30) 0 1000 10 <nil>"), true)
    equal(HasLine(lines, "0.400 0 1000 11 <nil>"), true)
end)

test("a watch writes nothing more once it is over, or asked again", function()
    local ns = suite.login()
    local reports = Probe(ns, "xp")
    Probe(ns, "xp")
    game.player.xp = 10
    game.fire("PLAYER_XP_UPDATE", "player")
    equal(#reports[1].answers.lines, 1)
    game.advance(WATCH_SECONDS)
    local count = #reports[2].answers.lines
    game.fire("PLAYER_XP_UPDATE", "player")
    equal(#reports[2].answers.lines, count)
end)

test("the messages only go to the own account, and the friends are counted without their names", function()
    KnowOwnAccount()
    game.friends = { { id = 77, name = "Buddy", realm = "Secretrealm" } }
    local ns = suite.login()
    local reports = Probe(ns, "friends")
    game.advance(1)
    equal(#game.sent, 1)
    equal(game.sent[1].target, OWN_ACCOUNT)
    equal(reports[1].answers.friends, { ["one name, realm <text:11>"] = 1 })
    for _, text in ipairs({ "Buddy", "Secretrealm", tostring(OWN_ACCOUNT), "77", game.player.guid }) do
        AssertAbsent(reports[1].answers, text)
    end
end)

test("it is noted when the game puts off the messages, and when it lets them go out again", function()
    KnowOwnAccount()
    local answers = Probe(suite.login(), "friends")[1].answers
    game.advance(10)
    game.messagesBlocked, game.sendResult = true, "AddOnMessageLockdown"
    game.advance(10)
    game.messagesBlocked, game.sendResult = false, "Success"
    game.advance(10)
    equal(#answers.lines, 3)
    equal(answers.lines[2], "15.000 true <missing> later 11")
    equal(answers.lines[3], "25.000 false <missing> sent 0")
end)

test("a message that comes back is counted, and one of another addon is not", function()
    local answers = Probe(suite.login(), "friends")[1].answers
    game.fire("BN_CHAT_MSG_ADDON", "XPLProbe", "ping", "WHISPER", OWN_ACCOUNT)
    game.fire("BN_CHAT_MSG_ADDON", "Other", "ping", "WHISPER", OWN_ACCOUNT)
    equal(answers.heard, { ["sender is number"] = 1 })
end)
