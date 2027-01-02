local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

--- Key of a record in the realm of the saved data, which Forever no longer names.
local function Key(firstName, suffix)
    local surname = game.player.surname and " " .. game.player.surname or ""
    return firstName .. surname .. (suffix or "") .. "-Testrealm"
end

local KEY = Key("Tester")
local KEY_WITHOUT_REALM = KEY:gsub("Testrealm$", "")
local ARCHIVED_KEY = Key("Tester", " (2)")
local OLD_GUID, NEW_GUID = "Player-1234-00000001", "Player-1234-00000002"

--- Saved variables with one character of level 40, the best of the account in one record.
local function SavedCharacter(changes)
    local record = {
        guid = OLD_GUID,
        name = "Tester",
        surname = game.player.surname,
        realm = "Testrealm",
        class = "MAGE",
        level = 40,
        totals = { xp = 5000, kills = 300, quests = 20, sources = {}, contexts = {} },
    }
    for field, value in pairs(changes or {}) do
        record[field] = value
    end
    return {
        characters = { [KEY] = record },
        records = { biggestGain = { value = 900, key = KEY, at = 1 } },
    }
end

test("a new character with the name of a deleted one starts from nothing, and the old history stays", function()
    game.player.guid, game.player.level = NEW_GUID, 1
    local ns = suite.login(SavedCharacter())
    equal({ ns.charKey, ns.char.guid, ns.char.totals.xp }, { KEY, NEW_GUID, 0 })
    local old = ns.db.characters[ARCHIVED_KEY]
    equal({ old.guid, old.level, old.totals.xp }, { OLD_GUID, 40, 5000 })
    equal(ns.db.records.biggestGain.key, ARCHIVED_KEY, "holder of the record")
end)

test("every new character with the same name keeps the ones before", function()
    game.player.guid, game.player.level = NEW_GUID, 1
    suite.login(SavedCharacter())
    game.player.level = 5
    game.logout()
    suite.login(_G.LevelkinDB)
    game.logout()
    game.player.guid, game.player.level = "Player-1234-00000003", 1
    local ns = suite.login(_G.LevelkinDB)
    equal(ns.db.characters[ARCHIVED_KEY].level, 40)
    equal(ns.db.characters[Key("Tester", " (3)")].level, 5)
    equal(ns.char.guid, "Player-1234-00000003")
end)

test("a new character of another class is another one, whatever its level", function()
    game.player.guid, game.player.level, game.player.class = NEW_GUID, 55, "DEATHKNIGHT"
    local ns = suite.login(SavedCharacter())
    equal({ ns.char.totals.xp, ns.db.characters[ARCHIVED_KEY].class }, { 0, "MAGE" })
end)

test("a character whose identifier changed, as after a realm merge, keeps its history", function()
    game.player.guid, game.player.level = NEW_GUID, 41
    local ns = suite.login(SavedCharacter())
    equal({ ns.char.guid, ns.char.totals.xp }, { NEW_GUID, 5000 })
    equal(ns.db.characters[ARCHIVED_KEY], nil)
end)

test("a character saved before its identifier was known keeps its history", function()
    game.player.level = 41
    local saved = SavedCharacter({ guid = false })
    -- Without a GUID in the record, only the realm the addon remembers finds it on Forever.
    saved.realms = { ["1234"] = "Testrealm" }
    local ns = suite.login(saved)
    equal({ ns.char.guid, ns.char.totals.xp }, { OLD_GUID, 5000 })
end)

test("a renamed character keeps its history", function()
    game.player.name, game.player.level = "Renamed", 40
    local ns = suite.login(SavedCharacter())
    equal({ ns.charKey, ns.char.totals.xp }, { Key("Renamed"), 5000 })
    equal(ns.db.characters[KEY], nil)
end)

test("an empty level opened under a higher cap goes once it is the cap, and one with experience stays", function()
    for _, xp in ipairs({ 0, 500 }) do
        local saved = SavedCharacter()
        saved.characters[KEY].levels = { [39] = { xp = 900, playedEnd = 60 }, [40] = { xp = xp } }
        game.player.level, game.maxLevel = 40, 40
        local ns = suite.login(saved)
        equal({ ns.char.levels[39].xp, ns.char.levels[40] ~= nil }, { 900, xp > 0 }, xp .. " of experience")
        game.logout()
    end
end)

--------------------------------------------------------------------------------
-- Records without a realm
--------------------------------------------------------------------------------

--- A list of entries that started one second after another, from `first` to `last`.
local function StartedAt(first, last)
    local list = {}
    for moment = first, last do
        list[#list + 1] = { startedAt = moment, endedAt = moment }
    end
    return list
end

--- Quests by the experience each one gave.
local function QuestsWorth(...)
    local quests = {}
    for i, xp in ipairs({ ... }) do
        quests[i] = { id = xp, title = "Quest " .. xp, xp = xp, level = 40, at = 1 }
    end
    return quests
end

--- Logs in a character with two records: `older`, and `newer` saved later without the realm.
local function LoginWithTwoRecords(older, newer)
    game.player.level = 41
    local saved = SavedCharacter(older)
    local record = SavedCharacter(newer).characters[KEY]
    record.realm, record.level = "", 41
    saved.characters[KEY_WITHOUT_REALM] = record
    saved.records.biggestGain.key = KEY_WITHOUT_REALM
    return suite.login(saved)
end

test("a character saved only without its realm gets it, and keeps its records", function()
    local saved = SavedCharacter({ realm = "" })
    saved.characters = { [KEY_WITHOUT_REALM] = saved.characters[KEY] }
    saved.records.biggestGain.key = KEY_WITHOUT_REALM
    saved.realms = { ["1234"] = "Testrealm" }
    game.player.level = 40
    local ns = suite.login(saved)
    equal({ ns.charKey, ns.char.realm, ns.char.totals.xp }, { KEY, "Testrealm", 5000 })
    equal(ns.db.characters[KEY_WITHOUT_REALM], nil)
    equal(ns.db.records.biggestGain.key, KEY)
end)

local function Ends(list)
    return { count = #list, first = list[1].startedAt, last = list[#list].startedAt }
end

test("a character saved apart, without its realm, is one again with everything it did", function()
    local ns = LoginWithTwoRecords(
        { runs = StartedAt(1, 3), sessions = StartedAt(1, 2), stats = { quests = QuestsWorth(300, 100) } },
        { runs = StartedAt(4, 5), sessions = StartedAt(3, 3), stats = { quests = QuestsWorth(200) } }
    )
    equal({ ns.charKey, ns.char.level, ns.char.totals.xp }, { KEY, 41, 10000 })
    equal(Ends(ns.char.runs), { count = 5, first = 1, last = 5 }, "runs")
    equal(Ends(ns.char.sessions), { count = 3, first = 1, last = 3 }, "sessions")
    equal(ns.char.stats.quests, QuestsWorth(300, 200, 100), "quests")
    local records = 0
    for _ in pairs(ns.db.characters) do
        records = records + 1
    end
    equal(records, 1, "records")
    equal(ns.db.records.biggestGain.key, KEY, "the best of the account")
end)

test("two records that do not fit in one keep the newest runs and sessions, and the best quests", function()
    local ns = LoginWithTwoRecords({
        runs = StartedAt(1, 150),
        sessions = StartedAt(1, 20),
        stats = { quests = QuestsWorth(190, 170, 150, 130, 110, 90, 70, 50, 30, 10) },
    }, {
        runs = StartedAt(151, 250),
        sessions = StartedAt(21, 40),
        stats = { quests = QuestsWorth(200, 180, 160, 140, 120, 100, 80, 60, 40, 20) },
    })
    equal(Ends(ns.char.runs), { count = 200, first = 51, last = 250 }, "runs")
    equal(Ends(ns.char.sessions), { count = 30, first = 11, last = 40 }, "sessions")
    local best = QuestsWorth(200, 190, 180, 170, 160, 150, 140, 130, 120, 110, 100, 90, 80, 70, 60)
    equal(ns.char.stats.quests, best, "quests")
end)

--------------------------------------------------------------------------------
-- Data of earlier versions
--------------------------------------------------------------------------------

local SCHEMA = 6 -- the number of the last migration

test("the group code of 0.4.0 goes, and what the player chose for the ranking stays", function()
    local saved = SavedCharacter()
    saved.schema = 1
    saved.settings = { ranking = { enabled = true, notifyDeaths = false, code = "ABC234" } }
    saved.ranking =
        { members = { ["Friend-Testrealm"] = { class = "ROGUE", level = 12, deaths = 3, seen = 1, at = 1 } } }
    local ns = suite.login(saved)
    equal(ns.settings.ranking, { enabled = true, notifyDeaths = false, notifyLevels = true })
    equal(ns.db.ranking.members["Friend-Testrealm"].deaths, 3, "deaths of a friend")
    equal(ns.db.schema, SCHEMA)
end)

--- Loads what 0.5.2 saved of the two boxes of the screen, and returns what there is of the bar, the addon and its data.
local function JoinBars(launcher, pet, launcherPosition)
    local saved = SavedCharacter()
    saved.schema, saved.settings = 5, { launcher = launcher, pet = pet }
    saved.characters[KEY].launcherPosition = launcherPosition
    local ns = suite.login(saved)
    game.logout()
    equal({ ns.settings.launcher, ns.char.launcherPosition }, {}, "what nothing reads any more")
    return ns.settings.bar, ns
end

test("without a pet, the bar takes the place of the shortcut and what the player chose for it", function()
    local launcher = { shown = false, locked = true, perCharacter = true, scale = 1, alpha = 0.5, textMode = "rate" }
    launcher.position = { "CENTER", "CENTER", 10, -220 }
    equal((JoinBars(launcher, { enabled = false, position = { "TOP", "TOP", 1, 2 } })), {
        shown = false,
        locked = true,
        perCharacter = true,
        scale = 1,
        alpha = 0.5,
        position = { "CENTER", "CENTER", 10, -220 },
    })
end)

test("the bar has its middle where the one of the shortcut was, in any corner and scale", function()
    -- The shortcut measured 204 x 54 and the bar 150 x 34: its edges are 27 and 10 from the ones it had.
    local corner = { "BOTTOMRIGHT", "BOTTOMRIGHT", -100, 50 }
    equal(JoinBars({ position = corner }).position, { "BOTTOMRIGHT", "BOTTOMRIGHT", -127, 60 })
    equal(JoinBars({ position = { "TOPLEFT", "TOPLEFT", 8, -4 } }).position, { "TOPLEFT", "TOPLEFT", 35, -14 })
    -- At twice its size, its offsets counted twice as much.
    equal(JoinBars({ scale = 2, position = corner }).position, { "BOTTOMRIGHT", "BOTTOMRIGHT", -254, 120 })
    local _, ns = JoinBars({ perCharacter = true }, nil, corner)
    equal(ns.char.barPosition, { "BOTTOMRIGHT", "BOTTOMRIGHT", -127, 60 }, "of one character")
end)

test("with a pet, the bar is right under it, as large as the one it had, and the shortcut goes", function()
    local launcher = { shown = false, locked = false, perCharacter = true, scale = 2, alpha = 0.2 }
    local pet = { enabled = true, locked = true, scale = 2, position = { "CENTER", "CENTER", 30, 100 } }
    local bar, ns = JoinBars(launcher, pet, { "TOP", "TOP", 0, 0 })
    -- The middle of a pet of 64 is 32 over its feet, and the one of the bar 17 under them.
    local expected = { shown = true, locked = true, perCharacter = false, scale = 1, alpha = 1 }
    expected.position = { "CENTER", "CENTER", 30, 51 }
    equal(bar, expected)
    equal({ ns.settings.pet.enabled, ns.settings.pet.locked, ns.settings.pet.position }, { true })
    equal(ns.char.barPosition, nil)
    equal(JoinBars(launcher, { enabled = true, scale = 4 }).position, { "CENTER", "CENTER", 0, -231 }, "never moved")
    local corner = { enabled = true, scale = 2, position = { "BOTTOMLEFT", "BOTTOMLEFT", 100, 80 } }
    equal(JoinBars(launcher, corner).position, { "BOTTOMLEFT", "BOTTOMLEFT", 57, 46 })
end)

test("a pet that had nothing under it goes on without the bar", function()
    local function IsBarShown(badge, textMode)
        return JoinBars({}, { enabled = true, bar = false, badge = badge, textMode = textMode }).shown
    end
    equal({ IsBarShown(false, "none"), IsBarShown(true, "none"), IsBarShown(false, "eta") }, { false, true, true })
end)

test("a damaged position is as if nothing was moved", function()
    for _, position in ipairs({ false, {}, { "CENTER", "CENTER", "0", 0 }, { "CENTER" } }) do
        equal(JoinBars({ position = position, scale = "big" }, {}, position).position, nil)
        equal(JoinBars({}, { enabled = true, position = position }).position, { "CENTER", "CENTER", 0, -199 })
    end
end)

test("the window opens where it was left, although that tab is now inside another one", function()
    local function OpensOn(panel)
        local saved = SavedCharacter()
        saved.schema, saved.settings = 3, { panel = panel }
        local opened = suite.login(saved).settings.panel
        game.logout()
        equal({ opened.runsMode, opened.statsPage }, {}, "what nothing reads any more")
        return { opened.tab, opened.pages }
    end
    equal(OpensOn({ tab = "levels", runsMode = "records", statsPage = "when" }), { "levels", {} })
    equal(OpensOn({ tab = "sources" }), { "origin", { origin = "sources" } })
    equal(OpensOn({ tab = "runs", runsMode = "runs" }), { "origin", { origin = "runs" } })
    equal(OpensOn({ tab = "runs", runsMode = "records" }), { "stats", { stats = "records" } })
    equal(OpensOn({ tab = "stats", statsPage = "summary" }), { "stats", { stats = "figures" } })
    equal(OpensOn({ tab = "stats", statsPage = "where" }), { "origin", { origin = "zones" } })
    equal(OpensOn({ tab = "stats", statsPage = "prey" }), { "origin", { origin = "prey" } })
    equal(OpensOn({ tab = "friends" }), { "characters", { characters = "friends" } })
end)

test("the choice of being told about the records goes, and the records and the other alerts stay", function()
    local saved = SavedCharacter()
    saved.schema, saved.settings = 4, { alerts = { records = false, goals = false } }
    saved.records = { bestRun = { value = 800, key = KEY, at = 1, name = "Run" } }
    local ns = suite.login(saved)
    equal(ns.settings.alerts, { rested = true, goals = false, milestones = true, sound = true })
    equal(ns.db.records.bestRun.value, 800)
end)

test("what the trainers taught is kept from any published version", function()
    local saved = SavedCharacter()
    saved.schema = 1
    saved.trainerCache = { version = 2, MAGE = { Human = { [116] = { level = 4, cost = 100 } } } }
    local ns = suite.login(saved)
    equal(ns.db.trainerCache, { version = 2, MAGE = { Human = { [116] = { level = 4, cost = 100 } } } })
end)

test("what the trainers taught goes if it was saved by name, which each language writes its own way", function()
    local saved = SavedCharacter()
    saved.schema = 1
    saved.trainerCache = { MAGE = { Human = { Frostbolt = { level = 4, cost = 100 } } } }
    local ns = suite.login(saved)
    equal(ns.db.trainerCache, { version = 2 })
end)

test("a player who starts now has nothing to bring up to date", function()
    local ns = suite.login()
    equal({ ns.db.schema, ns.db.trainerCache.version }, { SCHEMA, 2 })
end)

test("data without its number is taken as the oldest, and its character is not lost", function()
    for _, schema in ipairs({ false, "damaged" }) do
        local saved = SavedCharacter()
        saved.schema = schema or nil
        saved.settings = { ranking = { enabled = true, code = "ABC234" } }
        local ns = suite.login(saved)
        equal({ ns.db.schema, ns.settings.ranking.code }, { SCHEMA, nil })
        equal(ns.db.characters[KEY].totals.xp, 5000)
        game.logout()
    end
end)

test("damaged data loads all the same", function()
    for _, damaged in ipairs({
        { settings = 1, trainerCache = 1 },
        { settings = { ranking = 1, launcher = 1, pet = 1 } },
    }) do
        local saved = SavedCharacter()
        saved.schema, saved.settings, saved.trainerCache = 1, damaged.settings, damaged.trainerCache
        local ns = suite.login(saved)
        equal({ ns.settings.ranking.enabled, ns.db.trainerCache, ns.char.totals.xp }, { false, { version = 2 }, 5000 })
        game.logout()
    end
end)

test("data of a later version, after going back to this one, loads and keeps its number", function()
    local saved = SavedCharacter()
    saved.schema = SCHEMA + 1
    local ns = suite.login(saved)
    equal({ ns.db.schema, ns.char.totals.xp }, { SCHEMA + 1, 5000 })
end)

--- What a player of the old name had saved, and the addon after the first login with the new one.
local function LoginAfterRename(old)
    _G.XPLedgerDB = old
    return suite.login(nil)
end

test("what was saved with the old name is copied, and the original stays as it was", function()
    game.player.guid, game.player.level = OLD_GUID, 40
    local old = SavedCharacter()
    old.schema = 1
    local ns = LoginAfterRename(old)
    equal({ ns.char.guid, ns.char.totals.xp }, { OLD_GUID, 5000 })
    equal(ns.db.records.biggestGain.value, 900)
    local original = SavedCharacter()
    original.schema = 1
    equal(_G.XPLedgerDB, original, "the original")
end)

test("it is copied once: what came after is not replaced", function()
    game.player.guid, game.player.level = OLD_GUID, 40
    local old = SavedCharacter()
    old.schema = 1
    LoginAfterRename(old)
    _G.LevelkinDB.characters[KEY].totals.xp = 7000
    local ns = suite.login(_G.LevelkinDB)
    equal(ns.char.totals.xp, 7000)
end)

test("the data of another addon with the old name is left alone", function()
    local ns = LoginAfterRename({ characters = { ["Other-Testrealm"] = { level = 12 } } })
    equal(ns.db.characters["Other-Testrealm"], nil)
    equal(_G.XPLedgerDB, { characters = { ["Other-Testrealm"] = { level = 12 } } })
end)

--------------------------------------------------------------------------------
-- The old history, when it comes after the first login
--------------------------------------------------------------------------------

local LATE_GUID = "Player-1234-00000007"

--- Logs in with the new name, without the old data: the folder that brings it was turned off. Then plays a little.
local function PlayWithoutOldName()
    game.player.guid, game.player.level = OLD_GUID, 41
    local ns = suite.login(nil)
    ns.char.totals.xp, ns.char.totals.kills = 700, 4
    ns.char.levels[41] = { xp = 700, startedAt = 5000, partial = true }
    ns.db.records.biggestGain = { value = 50, key = KEY, at = 2 }
    game.logout()
    return ns
end

local function OldData(changes)
    local old = SavedCharacter({
        firstSeen = 1000,
        lastSeen = 2000,
        levels = { [40] = { xp = 4000, startedAt = 1000, endedAt = 1900 }, [41] = { xp = 1000, startedAt = 1900 } },
    })
    old.schema = 1
    for field, value in pairs(changes or {}) do
        old[field] = value
    end
    return old
end

local function LoginAgainWith(old)
    _G.XPLedgerDB = old
    return suite.login(_G.LevelkinDB)
end

local function CountLines(text)
    local count = 0
    for _, line in ipairs(game.chat) do
        count = count + (line:find(text, 1, true) and 1 or 0)
    end
    return count
end

test("an old history that comes later is added to what was played since", function()
    PlayWithoutOldName()
    local ns = LoginAgainWith(OldData())
    equal({ ns.char.totals.xp, ns.char.totals.kills, ns.char.level }, { 5700, 304, 41 })
    equal({ ns.char.levels[40].xp, ns.char.levels[41].xp, ns.char.levels[41].startedAt }, { 4000, 1700, 1900 })
    equal({ ns.char.firstSeen, ns.char.guid, ns.char.realm }, { 1000, OLD_GUID, "Testrealm" })
    equal(ns.db.records.biggestGain.value, 900)
    equal(ns.Database:CountCharacters(), 1)
    equal(CountLines("XPLedger"), 1, "lines that say it")
    equal(_G.XPLedgerDB, OldData(), "the original")
end)

test("an old history is added once, and a character that is deleted after it does not come back", function()
    PlayWithoutOldName()
    local old = OldData()
    old.characters[Key("Second")] = { guid = LATE_GUID, realm = "Testrealm", level = 12, firstSeen = 900 }
    local ns = LoginAgainWith(old)
    equal(ns.db.characters[Key("Second")].level, 12)
    ns.Database:DeleteCharacter(Key("Second"))
    game.logout()
    ns = LoginAgainWith(old)
    equal({ ns.char.totals.xp, ns.db.characters[Key("Second")] }, { 5700, nil })
end)

test("a history that was already copied is not added to itself, although nothing says that it was", function()
    game.player.guid, game.player.level = OLD_GUID, 40
    local ns = LoginAfterRename(OldData())
    ns.char.totals.xp = 6000
    _G.LevelkinDB.hasOldHistory = nil
    game.logout()
    ns = LoginAgainWith(OldData())
    equal({ ns.char.totals.xp, ns.Database:CountCharacters() }, { 6000, 1 })
    equal(CountLines("XPLedger"), 0, "lines that say it")
end)

test("what the player chose since then stays", function()
    PlayWithoutOldName()
    _G.LevelkinDB.settings.pet.species = "kitten"
    local ns = LoginAgainWith(OldData({ settings = { pet = { species = "void" }, ranking = { enabled = true } } }))
    equal({ ns.settings.pet.species, ns.settings.ranking.enabled }, { "kitten", false })
end)

test("an old character whose name another one has now is kept beside it", function()
    PlayWithoutOldName()
    local old = OldData()
    old.characters[KEY].guid = LATE_GUID
    local ns = LoginAgainWith(old)
    equal({ ns.char.totals.xp, ns.db.characters[ARCHIVED_KEY].totals.xp }, { 700, 5000 })
    equal(ns.db.records.biggestGain.key, ARCHIVED_KEY, "holder of the record")
end)

test("an old character that was renamed since then is one again", function()
    game.player.name = "Renamed"
    PlayWithoutOldName()
    local ns = LoginAgainWith(OldData())
    equal({ ns.charKey, ns.char.totals.xp, ns.db.characters[KEY] }, { Key("Renamed"), 5700, nil })
    equal(ns.db.records.biggestGain.key, Key("Renamed"), "holder of the record")
end)

test("the two halves that an old character was saved in are added, and it is as it is now", function()
    PlayWithoutOldName()
    local old = OldData()
    old.characters[KEY_WITHOUT_REALM] =
        { guid = OLD_GUID, realm = "", level = 40, firstSeen = 1500, lastSeen = 2500, totals = { xp = 30 } }
    local ns = LoginAgainWith(old)
    equal({ ns.char.totals.xp, ns.char.level, ns.char.realm }, { 5730, 41, "Testrealm" })
    equal({ ns.char.firstSeen, ns.Database:CountCharacters() }, { 1000, 1 })
end)

test("an old character is added when another one logs in, with the realm that it has now", function()
    PlayWithoutOldName()
    local old = OldData()
    old.characters[KEY].realm = ""
    old.characters[KEY_WITHOUT_REALM], old.characters[KEY] = old.characters[KEY], nil
    old.realms = { ["1234"] = "Testrealm" }
    game.player.guid, game.player.name, game.player.level = LATE_GUID, "Other", 3
    local ns = LoginAgainWith(old)
    local record = ns.db.characters[KEY]
    equal({ record.totals.xp, record.realm, ns.Database:CountCharacters() }, { 5700, "Testrealm", 2 })
end)

test("damaged old data changes nothing of what there is", function()
    PlayWithoutOldName()
    local old = OldData({ records = { levels = 5 } })
    local ns = LoginAgainWith(old)
    equal(#game.takeErrors(), 1, "errors")
    equal({ ns.char.totals.xp, ns.db.hasOldHistory }, { 700, nil })
    equal(_G.LevelkinDB, ns.db, "what is saved")
end)

test("the data of another addon is never added", function()
    PlayWithoutOldName()
    local ns = LoginAgainWith({ characters = { ["Other-Testrealm"] = { level = 12 } } })
    equal({ ns.db.characters["Other-Testrealm"], ns.Database:CountCharacters() }, { nil, 1 })
end)
