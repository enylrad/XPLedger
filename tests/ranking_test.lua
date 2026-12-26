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

local KIND, NAME, CLASS, LEVEL, PROGRESS, DEATHS, ETA, SENT_AT = 2, 3, 4, 5, 6, 7, 9, 20

--- Logs in with sharing on and one friend online, and forgets the hello of the login.
local function LoginSharing()
    game.friends = { { id = FRIEND_ACCOUNT, name = "Friend", realm = "Testrealm" } }
    local ns = suite.login({ settings = { ranking = { enabled = true } } })
    game.advance(LOGIN_WAIT)
    game.sent = {}
    return ns
end

local function Receive(text)
    game.fire("BN_CHAT_MSG_ADDON", "XPLedger", text, "WHISPER", FRIEND_ACCOUNT)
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

test("the login says hello to the friends online, with the progress of the character", function()
    game.friends = { { id = FRIEND_ACCOUNT, name = "Friend", realm = "Testrealm" } }
    game.player.xp = 250
    suite.login({ settings = { ranking = { enabled = true } } })
    game.advance(LOGIN_WAIT)
    -- No rate, time left, /played, efficiency or sources yet: those are empty.
    local expected = "4;H;Tester-Testrealm;MAGE;10;250;0;;;;0;0;0;;;;;;;1800000008"
    equal(game.sent, { { target = FRIEND_ACCOUNT, prefix = "XPLedger", text = expected } })
end)

test("a hello is answered and its sender joins the ranking", function()
    local ns = LoginSharing()
    Receive(Message({ [KIND] = "H" }))
    equal(#game.sent, 1)
    equal(game.sent[1].text:sub(1, 4), "4;U;")
    local member = ns.db.ranking.members[FRIEND]
    equal({ member.level, member.progress, member.deaths, member.efficiency }, { 20, 500, 3, 85 })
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
    Receive(Message({ [NAME] = "Tester-Testrealm" }))
    equal(ns.db.ranking.members, {})
    equal(ns.char.level, 10)
end)

test("the ranking puts the highest first, and those without a value last", function()
    local ns = LoginSharing()
    Receive(Message({ [NAME] = "Second-Realm", [LEVEL] = 30, [DEATHS] = 1 }))
    Receive(Message({ [NAME] = "First-Realm", [LEVEL] = 20, [DEATHS] = 8 }))
    local function Order(sort)
        local keys = {}
        for i, entry in ipairs(ns.Ranking:GetEntries(sort)) do
            keys[i] = entry.key
        end
        return keys
    end
    equal(Order("deaths"), { "First-Realm", "Second-Realm", "Tester-Testrealm" })
    equal(Order("level"), { "Second-Realm", "First-Realm", "Tester-Testrealm" })
    -- The own character has no /played yet, so it has no speed.
    equal(Order("speed"), { "Second-Realm", "First-Realm", "Tester-Testrealm" })
end)
