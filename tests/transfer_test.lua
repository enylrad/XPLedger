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

--- The text of a table that did not come from Export, as somebody could write it.
local function Forge(ns, data)
    data.schema = data.schema or ns.db.schema
    local packed = ns.Compat.PackData(data)
    return ("XPL1:%s:%d:%s"):format(ns.Compat.flavor, #packed, packed)
end

local function Keys(content)
    local keys = {}
    for i, character in ipairs(content.characters) do
        keys[i] = character.key
    end
    return keys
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

--------------------------------------------------------------------------------
-- What comes back
--------------------------------------------------------------------------------

test("a character that is exported comes back as it was", function()
    local ns = Login(
        { [ALT] = Character() },
        { records = { biggestGain = { value = 900, key = ALT, at = MARCH_2026 } } }
    )
    local text = ns.Transfer:Export({ [ALT] = true })
    ns.Database:DeleteCharacter(ALT)
    equal(ns.db.records.biggestGain, nil)

    local content = ns.Transfer:Read(text)
    equal({ Keys(content), content.isSameGame, content.at }, { { ALT }, true, game.now })
    equal(ns.db.characters[ALT], nil, "nothing is saved by reading")
    ns.Transfer:Import(content, { [ALT] = true })

    local record = ns.db.characters[ALT]
    equal(record.levels[11].sources, { mob = 5000, quest = 4000 })
    equal({ record.level, record.totals.xp, record.stats.zones.Westfall.kills }, { 12, 9000, 40 })
    equal(record.samples, { t = { MARCH_2026, MARCH_2026 + 60 }, v = { 11, 11.5 } })
    equal({ record.runs[1].name, record.runs[1].xp }, { "Deadmines", 700 })
    equal(ns.db.records.biggestGain, { value = 900, key = ALT, at = MARCH_2026 })
end)

test("the text can be pasted with the lines cut", function()
    local ns = Login({ [ALT] = Character() })
    local text = ns.Transfer:Export({ [ALT] = true }):gsub(("."):rep(60), "%0\r\n")
    equal(Keys(ns.Transfer:Read("  " .. text .. "\n")), { ALT })
end)

--------------------------------------------------------------------------------
-- Who was there already
--------------------------------------------------------------------------------

test("a character that is here is replaced only when it is asked for, and never added", function()
    local ns = Login({ [ALT] = Character() })
    local content = ns.Transfer:Read(ns.Transfer:Export({ [ALT] = true }))
    ns.db.characters[ALT].totals.xp = 20000
    equal(content.characters[1].mine, ALT)
    ns.Transfer:Import(content, {})
    equal(ns.db.characters[ALT].totals.xp, 20000)
    ns.Transfer:Import(content, { [ALT] = true })
    ns.Transfer:Import(content, { [ALT] = true })
    equal(ns.db.characters[ALT].totals.xp, 9000)
end)

test("a character with another name by now is the same one", function()
    local ns = Login({ [OTHER] = Character({ name = "Nerwen" }) })
    local content = ns.Transfer:Read(Forge(ns, { characters = { [ALT] = Character() } }))
    equal(content.characters[1].mine, OTHER)
    ns.Transfer:Import(content, { [ALT] = true })
    equal({ ns.db.characters[ALT], ns.db.characters[OTHER].totals.xp }, { nil, 9000 })
end)

test("who is playing takes the history, and keeps what the game tells", function()
    local ns = Login({})
    local key, level = ns.charKey, game.player.level
    local other = Character({ guid = game.player.guid, name = ns.char.name, realm = ns.char.realm, level = 8 })
    ns.char.deathCount = 5
    local content = ns.Transfer:Read(Forge(ns, { characters = { [key] = other } }))
    ns.Transfer:Import(content, { [key] = true })
    equal({ ns.char == ns.db.characters[key], ns.char.level, ns.char.deathCount }, { true, level, 5 })
    equal({ ns.char.totals.xp, ns.char.session.xp }, { 9000, 0 })

    game.player.xp = 100
    game.fire("PLAYER_XP_UPDATE", "player")
    game.advance(5)
    equal({ ns.char.totals.xp, ns.char.session.xp }, { 9100, 100 }, "it goes on counting")
end)

test("a better record stays, whoever holds it", function()
    local ns = Login({ [ALT] = Character() }, {
        records = {
            biggestGain = { value = 900, key = ALT, at = 1 },
            bestHour = { value = 50, key = ALT, at = 1 },
            levels = { [11] = { value = 3000, key = ALT, at = 1 } },
        },
    })
    local content = ns.Transfer:Read(ns.Transfer:Export({ [ALT] = true }))
    ns.Database:DeleteCharacter(ALT)
    ns.db.records.biggestGain = { value = 1000, key = OTHER, at = 2 }
    ns.db.records.levels[11] = { value = 4000, key = OTHER, at = 2 }
    ns.Transfer:Import(content, { [ALT] = true })
    local records = ns.db.records
    equal({ records.biggestGain.key, records.bestHour.key, records.levels[11].key }, { OTHER, ALT, ALT })
end)

--------------------------------------------------------------------------------
-- Another game, another version
--------------------------------------------------------------------------------

test("the characters of another game are not saved, and the preferences are", function()
    local ns = Login({ [ALT] = Character() })
    ns.Preferences:Set("bar.alpha", 0.5)
    local text = ns.Transfer:Export({ [ALT] = true }, true):gsub("^XPL1:%a+", "XPL1:classic")
    ns.Database:DeleteCharacter(ALT)
    ns.Preferences:Set("bar.alpha", 1)
    local content = ns.Transfer:Read(text)
    equal({ content.flavor, content.isSameGame, Keys(content) }, { "classic", false, { ALT } })
    ns.Transfer:Import(content, { [ALT] = true }, true)
    equal({ ns.db.characters[ALT], ns.settings.bar.alpha }, { nil, 0.5 })
end)

test("what an earlier version wrote gets the shape of this one", function()
    local ns = Login({})
    local settings = { launcher = { scale = 1.5 }, pet = { enabled = false } }
    local content =
        ns.Transfer:Read(Forge(ns, { schema = 5, characters = { [ALT] = Character() }, settings = settings }))
    ns.Transfer:Import(content, {}, true)
    equal({ Keys(content), ns.settings.bar.scale }, { { ALT }, 1.5 })
end)

test("a text that cannot be read says why", function()
    local ns = Login({ [ALT] = Character() })
    local text = ns.Transfer:Export({ [ALT] = true })
    local function GetProblem(pasted)
        local content, problem = ns.Transfer:Read(pasted)
        equal(content, nil)
        return problem
    end
    equal(GetProblem(""), "foreign")
    equal(GetProblem("level,played_seconds\n1,300"), "foreign")
    equal(GetProblem(text:sub(1, -2)), "cut")
    equal(GetProblem(text .. "A"), "damaged")
    equal(GetProblem(text:sub(1, -3) .. "!!"), "damaged")
    equal(GetProblem((text:gsub("^XPL1", "XPL2"))), "newer")
    equal(GetProblem(Forge(ns, { schema = 9999 })), "newer")
    equal(GetProblem(Forge(ns, { schema = "6" })), "damaged")
end)

--------------------------------------------------------------------------------
-- What is not trusted
--------------------------------------------------------------------------------

test("sharing with friends is never turned on by a text", function()
    local ns = Login({})
    ns.Preferences:Set("ranking.enabled", true)
    local text = ns.Transfer:Export({}, true)
    ns.Preferences:Set("ranking.enabled", false)
    ns.Transfer:Import(ns.Transfer:Read(text), {}, true)
    ns.Transfer:Import(ns.Transfer:Read(Forge(ns, { settings = { ranking = { enabled = true } } })), {}, true)
    equal(ns.settings.ranking.enabled, false)
end)

test("a preference with a value that is not one of its own stays as it was", function()
    local ns = Login({})
    local settings = { style = "pink", bar = { scale = 99, alpha = 0.5 }, pet = "none" }
    ns.Transfer:Import(ns.Transfer:Read(Forge(ns, { settings = settings })), {}, true)
    equal({ ns.settings.style, ns.settings.bar.scale, ns.settings.bar.alpha }, { "blizzard", 1, 0.5 })
    equal(ns.settings.pet.species, "murloc")
end)

test("what is not a character is left out", function()
    local ns = Login({})
    local characters = {
        [ALT] = Character({ level = "12" }),
        [OTHER] = 5,
        ["Nobody"] = Character(),
        ["Nerwen-"] = Character({ realm = "" }),
        ["|Hx|h-Testrealm"] = Character(),
    }
    equal(Keys(ns.Transfer:Read(Forge(ns, { characters = characters }))), {})
    equal(Keys(ns.Transfer:Read(Forge(ns, { characters = "all" }))), {})
end)
