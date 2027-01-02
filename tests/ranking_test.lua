local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local FRIEND_ACCOUNT = 77
local LOGIN_WAIT = 10 -- longer than the wait before the first hello
local FRIEND = "Friend-Testrealm"

--- A valid message of the current protocol, with the values given in place of its own.
local function Message(changes)
    local fields =
        { "4", "U", FRIEND, "MAGE", 20, 500, 3, 9000, 1200, 36000, 150, 40, 2, 85, 60, 30, 5, 0, 5, _G.time() }
    for position, value in pairs(changes or {}) do
        fields[position] = value
    end
    return table.concat(fields, ";")
end

local QUESTION = "5;Q;" .. FRIEND .. ";MAGE"
local KIND, NAME, CLASS, LEVEL, PROGRESS, DEATHS, ETA, SENT_AT = 2, 3, 4, 5, 6, 7, 9, 20

--- Logs in with sharing on and one friend online, and forgets the hello of the login.
local function LoginSharing()
    game.friends = { { id = FRIEND_ACCOUNT, name = "Friend", realm = "Testrealm" } }
    local ns = suite.login({ settings = { ranking = { enabled = true } } })
    game.advance(LOGIN_WAIT)
    game.sent = {}
    return ns
end

local function Receive(text, account)
    game.fire("BN_CHAT_MSG_ADDON", "XPLedger", text, "WHISPER", account or FRIEND_ACCOUNT)
    game.advance(1)
end

test("nothing is sent until the player turns sharing on", function()
    game.friends = { { id = FRIEND_ACCOUNT, name = "Friend", realm = "Testrealm" } }
    local ns = suite.login()
    game.advance(LOGIN_WAIT)
    Receive(Message({ [KIND] = "H" }))
    equal(game.sent, {})
    equal(ns.db.ranking.members, {})
end)

test("the login only asks the friends online who shares, without the progress of the character", function()
    game.friends = { { id = FRIEND_ACCOUNT, name = "Friend", realm = "Testrealm" } }
    game.player.xp = 250
    suite.login({ settings = { ranking = { enabled = true } } })
    game.advance(LOGIN_WAIT)
    local expected = "5;Q;" .. game.key .. ";MAGE"
    equal(game.sent, { { target = FRIEND_ACCOUNT, prefix = "XPLedger", text = expected } })
end)

test("a friend who never answers never gets the progress", function()
    local ns = LoginSharing()
    ns:SendMessage(ns.MESSAGES.LEVEL_UP, 10, 11)
    ns:SendMessage(ns.MESSAGES.DEATH)
    game.advance(3600)
    equal(#game.sent > 0, true, "it is asked again")
    for _, message in ipairs(game.sent) do
        equal(message.text, "5;Q;" .. game.key .. ";MAGE")
    end
end)

test("a friend who asks gets the progress, and is not in the ranking until it sends its own", function()
    game.player.xp = 250
    local ns = LoginSharing()
    Receive(QUESTION)
    -- No rate, time left, /played, efficiency or sources yet: those are empty.
    local expected = "4;U;" .. game.key .. ";MAGE;10;250;0;;;;0;0;0;;;;;;;1800000010"
    equal(game.sent, { { target = FRIEND_ACCOUNT, prefix = "XPLedger", text = expected } })
    equal(ns.db.ranking.members, {})
end)

test("the first answer of a friend is answered with the own progress, and the next ones are not", function()
    local ns = LoginSharing()
    Receive(Message())
    equal(#game.sent, 1)
    equal(game.sent[1].text:sub(1, 4), "4;U;")
    Receive(Message())
    equal(#game.sent, 1)
    local member = ns.db.ranking.members[FRIEND]
    equal({ member.level, member.progress, member.deaths, member.efficiency }, { 20, 500, 3, 85 })
end)

test("the hello of an older version, which carries its progress, is answered and joins the ranking", function()
    local ns = LoginSharing()
    Receive(Message({ [KIND] = "H" }))
    equal(#game.sent, 1)
    equal(game.sent[1].text:sub(1, 4), "4;U;")
    equal(ns.db.ranking.members[FRIEND].level, 20)
end)

test("a question that waits does not replace the progress that waits, nor the other way round", function()
    local ns = LoginSharing()
    Receive(Message())
    game.sent, game.messagesBlocked = {}, true
    ns:SendMessage(ns.MESSAGES.DEATH_SYNC)
    ns.Ranking:SayHello()
    ns:SendMessage(ns.MESSAGES.DEATH_SYNC)
    game.messagesBlocked = false
    game.advance(10)
    equal({ #game.sent, game.sent[1].text:sub(1, 4), game.sent[2].text:sub(1, 4) }, { 2, "5;Q;", "4;U;" })
end)

test("the messages of older versions are still read", function()
    local ns = LoginSharing()
    equal(ns.Ranking.Decode("2;D;Old-Realm;ROGUE;15;4;1800000000"), {
        kind = "D",
        name = "Old-Realm",
        class = "ROGUE",
        level = 15,
        deaths = 4,
        at = 1800000000,
        carried = { level = true, deaths = true, at = true },
    })
end)

test("an odd optional value is unknown, and the rest of the message counts", function()
    local ns = LoginSharing()
    local message = ns.Ranking.Decode(Message({ [ETA] = "99999999999", [PROGRESS] = "" }))
    equal({ message.eta, message.progress, message.level }, { nil, nil, 20 })
end)

test("a malformed or hostile message is dropped", function()
    local ns = LoginSharing()
    local refused = {
        ["empty"] = "",
        ["not separated"] = "hello",
        ["protocol 1"] = "1;H;group;Friend-Testrealm",
        ["question with a value"] = QUESTION .. ";1",
        ["question of protocol 4"] = Message({ [KIND] = "Q" }),
        ["progress without values"] = "5;U;" .. FRIEND .. ";MAGE",
        ["one value less"] = Message():match("^(.*);"),
        ["one value more"] = Message() .. ";1",
        ["too long"] = Message({ [SENT_AT] = ("0"):rep(255) .. _G.time() }),
        ["unknown kind"] = Message({ [KIND] = "X" }),
        ["colored name"] = Message({ [NAME] = "|cffff0000Friend|r-Realm" }),
        ["line break in the name"] = Message({ [NAME] = "Fri\nend-Realm" }),
        ["name without a realm"] = Message({ [NAME] = "Friend" }),
        ["long name"] = Message({ [NAME] = ("a"):rep(64) .. "-R" }),
        ["class in lower case"] = Message({ [CLASS] = "mage" }),
        ["level 0"] = Message({ [LEVEL] = 0 }),
        ["level 201"] = Message({ [LEVEL] = 201 }),
        ["level in hexadecimal"] = Message({ [LEVEL] = "0x10" }),
        ["no level"] = Message({ [LEVEL] = "" }),
        ["negative deaths"] = Message({ [DEATHS] = -1 }),
        ["half a death"] = Message({ [DEATHS] = "1.5" }),
    }
    for what, text in pairs(refused) do
        equal(ns.Ranking.Decode(text), nil, what)
        Receive(text)
    end
    equal(ns.Ranking.Decode(nil), nil, "nothing")
    equal(ns.db.ranking.members, {})
end)

test("a message in the name of a character of the account changes nothing", function()
    local ns = LoginSharing()
    Receive(Message({ [NAME] = game.key }))
    equal(ns.db.ranking.members, {})
    equal(ns.char.level, 10)
end)

test("the ranking puts the highest first, and those without a value last", function()
    local ns = LoginSharing()
    game.friends = { { id = 1, name = "First", realm = "Realm" }, { id = 2, name = "Second", realm = "Realm" } }
    Receive(Message({ [NAME] = "Second-Realm", [LEVEL] = 30, [DEATHS] = 1 }), 2)
    Receive(Message({ [NAME] = "First-Realm", [LEVEL] = 20, [DEATHS] = 8 }), 1)
    local function Order(sort)
        local keys = {}
        for i, entry in ipairs(ns.Ranking:GetEntries(sort)) do
            keys[i] = entry.key
        end
        return keys
    end
    equal(Order("deaths"), { "First-Realm", "Second-Realm", game.key })
    equal(Order("level"), { "Second-Realm", "First-Realm", game.key })
    -- The own character has no /played yet, so it has no speed.
    equal(Order("speed"), { "Second-Realm", "First-Realm", game.key })
end)

test(
    "the better value of two characters is the higher one, or the lower one of the deaths and the time left",
    function()
        local ns = LoginSharing()
        local first = { level = 20, progress = 500, deaths = 3, eta = 600, played = 36000, kills = 10, runs = 0 }
        local second = { level = 20, progress = 400, deaths = 5, eta = 1200, played = 72000, kills = 10 }
        local winners = {}
        for _, figure in ipairs(ns.Ranking.FIGURES) do
            local better = ns.Ranking.GetBetter(figure, first, second)
            equal(ns.Ranking.GetBetter(figure, second, first), better, "the order changes nothing in " .. figure.id)
            winners[figure.id] = better == first and "first" or better and "second"
        end
        -- Nobody wins with the time played, a tie or what is not known of one of them.
        equal(winners, { level = "first", eta = "first", speed = "first", deaths = "first" })
        equal(ns.Ranking.GetBetter(ns.Ranking.FIGURES[1], { level = 20 }, { level = 21 }), { level = 21 })
    end
)

test("the ranking by pace puts first who is earning the most, and last who is not playing", function()
    local ns = LoginSharing()
    Receive(Message())
    local entries = ns.Ranking:GetEntries("rate")
    equal(entries[1].key, FRIEND)
    equal(ns.Ranking.GetSortValue(entries[1], "rate"), 9000)
    equal(ns.Ranking.GetSortValue(entries[2], "rate"), nil)
end)

test("the pace of a friend shows for a quarter of an hour, and the time left goes down meanwhile", function()
    local ns = LoginSharing()
    Receive(Message()) -- 9000 of experience an hour and 1200 seconds left, a second ago
    local function Pace()
        for _, entry in ipairs(ns.Ranking:GetEntries()) do
            if entry.key == FRIEND then
                return { entry.level, entry.rate, entry.eta }
            end
        end
    end
    equal(Pace(), { 20, 9000, 1199 })
    game.advance(899)
    equal(Pace(), { 20, 9000, 300 })
    game.advance(1)
    equal(Pace(), { 20 }, "it may not be playing any more")
end)

--------------------------------------------------------------------------------
-- Sending
--------------------------------------------------------------------------------

--- Logs in with a friend that already answered, so it hears about everything.
local function LoginWithPeer()
    local ns = LoginSharing()
    Receive(Message())
    game.sent = {}
    return ns
end

--- Kind and level of every message that went out, in order.
local function SentKinds()
    local kinds = {}
    for i, message in ipairs(game.sent) do
        local kind, level = message.text:match("^4;(%u);[^;]+;%u+;(%d+);")
        kinds[i] = kind .. level
    end
    return kinds
end

test("a message the game puts off is sent later", function()
    local ns = LoginWithPeer()
    for _, answer in ipairs({ "AddonMessageThrottle", "ChannelThrottle", "AddOnMessageLockdown" }) do
        game.sent, game.sendResult = {}, answer
        ns:SendMessage(ns.MESSAGES.DEATH)
        game.advance(20)
        equal(SentKinds(), {}, answer)
        game.sendResult = "Success"
        game.advance(20)
        equal(SentKinds(), { "D10" }, answer)
    end
end)

test("a message to a friend who left is not tried again, and the next one goes out", function()
    local ns = LoginWithPeer()
    game.sendResult = "TargetOffline"
    ns:SendMessage(ns.MESSAGES.DEATH)
    game.advance(1)
    game.sendResult = "Success"
    game.advance(60)
    equal(SentKinds(), {})
    equal({ ns.Ranking.diag.failed, ns.Ranking.diag.lastError }, { 1, "TargetOffline" })
    ns:SendMessage(ns.MESSAGES.LEVEL_UP, 10, 11)
    game.advance(1)
    equal(SentKinds(), { "L11" })
end)

test("nothing is lost in a long instance that blocks the messages", function()
    local ns = LoginWithPeer()
    game.messagesBlocked, game.sendResult = true, "AddOnMessageLockdown"
    ns:SendMessage(ns.MESSAGES.DEATH)
    game.advance(5 * 60) -- enough to try anyway, twice, and be refused
    equal(SentKinds(), {})
    game.messagesBlocked, game.sendResult = false, "Success"
    game.advance(10)
    equal(SentKinds(), { "D10" })
end)

test("a block that never ends does not stop the messages the game lets through", function()
    local ns = LoginWithPeer()
    game.messagesBlocked = true
    ns:SendMessage(ns.MESSAGES.DEATH)
    game.advance(150)
    equal(SentKinds(), { "D10" })
end)

test("a death or a level that waits is not replaced by the update after it", function()
    local ns = LoginWithPeer()
    game.messagesBlocked = true
    ns:SendMessage(ns.MESSAGES.LEVEL_UP, 10, 11)
    ns:SendMessage(ns.MESSAGES.DEATH_SYNC)
    ns:SendMessage(ns.MESSAGES.DEATH)
    ns:SendMessage(ns.MESSAGES.DEATH_SYNC)
    game.advance(5)
    game.messagesBlocked = false
    game.advance(10)
    equal(SentKinds(), { "L11", "D10", "U10" })
end)

test("of the messages of the same kind that wait, only the newest goes out, and in order", function()
    local ns = LoginWithPeer()
    game.messagesBlocked = true
    ns:SendMessage(ns.MESSAGES.LEVEL_UP, 10, 11)
    ns:SendMessage(ns.MESSAGES.DEATH)
    ns:SendMessage(ns.MESSAGES.LEVEL_UP, 11, 12)
    game.advance(5)
    game.messagesBlocked = false
    game.advance(10)
    equal(SentKinds(), { "D10", "L12" })
end)

--------------------------------------------------------------------------------
-- Receiving
--------------------------------------------------------------------------------

local MAX_MEMBERS = 200

--- Remembers what the interface is asked to tell about the friends.
local function ListenToNotices(ns)
    local notices = {}
    ns:RegisterMessage(ns.MESSAGES.FRIEND_NOTICE, function(_, event, _, value)
        notices[#notices + 1] = event .. " " .. value
    end)
    return notices
end

test("a friend cannot write in the row of another one", function()
    local ns = LoginSharing()
    game.friends[2] = { id = 78, name = "Other", realm = "Testrealm" }
    Receive(Message())
    Receive(Message({ [DEATHS] = 99, [LEVEL] = 1 }), 78)
    local member = ns.db.ranking.members[FRIEND]
    equal({ member.level, member.deaths }, { 20, 3 })
end)

test("a friend whose name the game shows with or without the surname is the same one", function()
    local ns = LoginSharing()
    for _, shown in ipairs({ "Friend", "Friend Stone", "" }) do
        game.friends[1].name = shown
        ns.db.ranking.members = {}
        Receive(Message({ [NAME] = "Friend Stone-Testrealm" }))
        equal(ns.db.ranking.members["Friend Stone-Testrealm"].level, 20, shown)
    end
    game.friends[1].name = "Friend Wood"
    ns.db.ranking.members = {}
    Receive(Message({ [NAME] = "Friend Stone-Testrealm" }))
    equal(ns.db.ranking.members, {})
end)

test("the surname of a friend may come after another separator than a space", function()
    _G.Constants = { CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = "·" } }
    local ns = LoginSharing()
    Receive(Message({ [NAME] = "Friend·Stone-Testrealm" }))
    equal(ns.db.ranking.members["Friend·Stone-Testrealm"].level, 20)
end)

test("a friend the game still shows with the last character is answered, and joins with the next message", function()
    local ns = LoginSharing()
    game.friends[1].name = "Before"
    Receive(Message({ [KIND] = "H" }))
    equal({ #game.sent, ns.db.ranking.members[FRIEND] }, { 1 })
    game.friends[1].name = "Friend"
    Receive(Message())
    equal(ns.db.ranking.members[FRIEND].level, 20)
end)

test("a friend who sends many notices is only shown now and then", function()
    local ns = LoginSharing()
    ns.settings.ranking.notifyDeaths, ns.settings.ranking.notifyLevels = true, true
    local notices = ListenToNotices(ns)
    for deaths = 1, 10 do
        Receive(Message({ [KIND] = "D", [DEATHS] = deaths }))
    end
    Receive(Message({ [KIND] = "L", [LEVEL] = 21, [DEATHS] = 10 }))
    equal(notices, { "frienddeath 1", "friendlevel 21" })
    equal(ns.db.ranking.members[FRIEND].deaths, 10, "the ranking is up to date")
    game.advance(60)
    Receive(Message({ [KIND] = "D", [DEATHS] = 11 }))
    equal(notices, { "frienddeath 1", "friendlevel 21", "frienddeath 11" })
end)

test("a full ranking makes room for a new friend with the one not seen for longest", function()
    local ns = LoginSharing()
    local members = ns.db.ranking.members
    for i = 1, MAX_MEMBERS do
        members["Old" .. i .. "-Realm"] = { class = "MAGE", level = 5, deaths = 0, seen = 1000 + i }
    end
    members["Old7-Realm"].seen = 1
    Receive(Message())
    local count = 0
    for _ in pairs(members) do
        count = count + 1
    end
    equal({ count, members[FRIEND].level, members["Old7-Realm"] }, { MAX_MEMBERS, 20 })
end)

test("the optimization leaves out the time away between two samples", function()
    local ns = suite.login()
    -- A level in an hour, with a sample every ten minutes: each one counts five, so it took half an hour.
    local times = { 0, 600, 1200, 1800, 2400, 3000, 3600 }
    local values = { 10, 10.1, 10.2, 10.4, 10.6, 10.8, 11 }
    equal(ns.Ranking.GetEfficiency({ samples = { t = times, v = values } }), 2)
end)

--- Makes the clock of the server, which every message needs, fail with an error.
local function BreakServerClock(problem)
    _G.GetServerTime = function()
        error(problem, 0)
    end
end

local function RepairServerClock()
    _G.GetServerTime = _G.time
end

--- The errors that `/xpl friends` tells of.
local function ReportedErrors(ns)
    game.chat = {}
    ns.Ranking:PrintReport()
    local errors = {}
    for _, line in ipairs(game.chat) do
        errors[#errors + 1] = line:match("^%s*(Errors .+)")
    end
    return errors
end

test("an error building a message does not stop the ranking, and the report tells of it", function()
    local ns = LoginWithPeer()
    equal(ReportedErrors(ns), {}, "before any")
    BreakServerClock("no clock for a death")
    ns:SendMessage(ns.MESSAGES.DEATH)
    equal(ReportedErrors(ns), { "Errors building a message: 1 · Last: no clock for a death" })
    BreakServerClock("no clock for an answer")
    Receive(QUESTION)
    equal(ReportedErrors(ns), { "Errors building a message: 2 · Last: no clock for an answer" })
    equal(SentKinds(), {}, "sent while it fails")
    RepairServerClock()
    ns:SendMessage(ns.MESSAGES.DEATH)
    game.advance(1)
    equal(SentKinds(), { "D10" }, "sent afterwards")
end)

test("an error reading a message does not stop the ranking, and the report tells of it", function()
    local ns = LoginWithPeer()
    BreakServerClock("no clock")
    Receive(Message({ [KIND] = "D", [DEATHS] = 4 }))
    equal(ReportedErrors(ns), { "Errors reading a message: 1 · Last: no clock" })
    RepairServerClock()
    Receive(Message({ [KIND] = "D", [DEATHS] = 5 }))
    equal(ns.db.ranking.members[FRIEND].deaths, 5)
    equal(#ReportedErrors(ns), 1)
end)

test("the report cuts a long error", function()
    local ns = LoginWithPeer()
    BreakServerClock(("x"):rep(500))
    ns:SendMessage(ns.MESSAGES.DEATH)
    equal(ReportedErrors(ns), { "Errors building a message: 1 · Last: " .. ("x"):rep(160) })
end)
