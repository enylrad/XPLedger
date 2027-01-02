local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local MARCH_2026 = 1773079500
local ALT, OTHER = "Brumel-Testrealm", "Nerwen-Testrealm"

--- A character as the addon saves it, with something in every part.
local function Character(changes)
    local record = {
        guid = "Player-1234-0000000A",
        name = "Brumel",
        realm = "Testrealm",
        class = "MAGE",
        level = 12,
        levels = {
            [11] = {
                startedAt = MARCH_2026,
                endedAt = MARCH_2026 + 3600,
                xp = 9000,
                kills = 40,
                quests = 6,
                rested = 500,
                sources = { mob = 5000, quest = 4000 },
                contexts = { world = 9000 },
            },
        },
        totals = { xp = 9000, kills = 40, quests = 6, sources = { mob = 9000 }, contexts = { world = 9000 } },
        samples = { t = { MARCH_2026, MARCH_2026 + 60 }, v = { 11, 11.5 } },
        runs = {
            { name = "Deadmines", kind = "dungeon", startedAt = MARCH_2026, endedAt = MARCH_2026 + 900, xp = 700 },
        },
        sessions = {},
        stats = { days = { ["2026-03-09"] = 9000 }, zones = { Westfall = { xp = 9000, kills = 40 } }, deaths = 2 },
    }
    for field, value in pairs(changes or {}) do
        record[field] = value
    end
    return record
end

local function Login(characters, more)
    local saved = more or {}
    saved.characters = characters
    return suite.login(saved)
end

--- What is inside a text, and the flavor that it says.
local function Open(text)
    local flavor, length, data = text:match("^XPL1:(%a+):(%d+):(.*)$")
    equal(#data, tonumber(length), "length of the data")
    local encoding = _G.C_EncodingUtil
    return encoding.DeserializeCBOR(encoding.DecompressString(encoding.DecodeBase64(data))), flavor
end

--------------------------------------------------------------------------------
-- What goes
--------------------------------------------------------------------------------

test("a character goes with its whole history and its records", function()
    local ns = Login(
        { [ALT] = Character() },
        { records = { biggestGain = { value = 900, key = ALT, at = MARCH_2026 } } }
    )
    local data, flavor = Open(ns.Transfer:Export({ [ALT] = true }))
    equal({ flavor, data.schema, data.at }, { game.isForever and "forever" or "retail", ns.db.schema, game.now })

    local record = data.characters[ALT]
    equal(record.levels[11].sources, { mob = 5000, quest = 4000 })
    equal({ record.level, record.totals.xp, record.stats.zones.Westfall.kills }, { 12, 9000, 40 })
    equal(record.samples, { t = { MARCH_2026, MARCH_2026 + 60 }, v = { 11, 11.5 } })
    equal({ record.runs[1].name, record.runs[1].xp }, { "Deadmines", 700 })
    equal(data.records.biggestGain, { value = 900, key = ALT, at = MARCH_2026 })
    equal(data.settings, nil, "the preferences were not asked for")
end)

test("the friends, the log and who is not asked for do not go", function()
    local ns = Login({ [ALT] = Character({ note = "private" }), [OTHER] = Character({ name = "Nerwen" }) }, {
        ranking = { peers = { Secretfriend = { level = 9 } } },
        log = { "1 LOGIN" },
        records = { bestHour = { value = 50, key = OTHER, at = 1 } },
    })
    local data = Open(ns.Transfer:Export({ [ALT] = true }, true))
    local fields = {}
    for field in pairs(data) do
        fields[field] = true
    end
    equal(fields, { schema = true, at = true, characters = true, records = true, settings = true })
    equal({ data.characters[OTHER], data.characters[ALT].note, data.records.bestHour }, {})
end)

test("the preferences go as they are saved, except the one of sharing with friends", function()
    local ns = Login({})
    ns.Preferences:Set("bar.alpha", 0.5)
    ns.Preferences:Set("ranking.enabled", true)
    local settings = Open(ns.Transfer:Export({}, true)).settings
    equal({ settings.style, settings.bar.alpha, settings.ranking.notifyDeaths }, { "blizzard", 0.5, true })
    equal(settings.ranking.enabled, nil)
end)

test("a game that cannot pack gives no text", function()
    _G.C_EncodingUtil = nil
    local ns = Login({ [ALT] = Character() })
    equal(ns.Transfer:Export({ [ALT] = true }), nil)
end)

--------------------------------------------------------------------------------
-- The shape of a character
--------------------------------------------------------------------------------

test("only what a character can hold is taken of it", function()
    local ns = suite.load()
    local hostile = Character({
        surname = "|TInterface\\Icons\\x:999|t",
        lastSeen = 1e300,
        goal = "60",
        levels = { [11] = { xp = -5, kills = "many", sources = { mob = 1, hack = 2 } }, [1e9] = {}, x = {} },
        samples = { t = { 200, 100, 300, "x" }, v = { 11, 11.1, 11.2, 11.3 } },
        runs = { { name = "No dates" }, { startedAt = 1, endedAt = 2, name = ("x"):rep(5000) } },
        stats = { hour = { [99] = {} }, days = { tomorrow = 5 }, zones = { ["|cffff0000Red"] = {} }, quests = 7 },
    })
    local record = ns.Transfer.CleanCharacter(hostile)
    equal({ record.surname, record.lastSeen, record.goal }, {})
    equal(record.levels, {
        [11] = { xp = 0, kills = 0, quests = 0, rested = 0, sources = { mob = 1 }, contexts = {} },
    })
    equal(record.samples, { t = { 200, 300 }, v = { 11, 11.2 } })
    equal(record.runs, { { startedAt = 1, endedAt = 2, xp = 0, kills = 0, quests = 0 } })
    equal({ record.stats.hour, record.stats.days, record.stats.zones, record.stats.quests }, { {}, {}, {}, {} })
end)

test("what is not a character has no shape", function()
    local ns = suite.load()
    equal({ ns.Transfer.CleanCharacter(5), ns.Transfer.CleanCharacter(Character({ level = "12" })) }, {})
    equal(ns.Transfer.CleanCharacter(Character({ realm = false })), nil)
end)
