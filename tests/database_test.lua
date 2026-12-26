local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local KEY = "Tester-Testrealm"
local ARCHIVED_KEY = "Tester (2)-Testrealm"
local OLD_GUID, NEW_GUID = "Player-1234-00000001", "Player-1234-00000002"

--- Saved variables with one character of level 40, the best of the account in one record.
local function SavedCharacter(changes)
    local record = {
        guid = OLD_GUID,
        name = "Tester",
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
    suite.login(_G.XPLedgerDB)
    game.logout()
    game.player.guid, game.player.level = "Player-1234-00000003", 1
    local ns = suite.login(_G.XPLedgerDB)
    equal(ns.db.characters[ARCHIVED_KEY].level, 40)
    equal(ns.db.characters["Tester (3)-Testrealm"].level, 5)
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
    local ns = suite.login(SavedCharacter({ guid = false }))
    equal({ ns.char.guid, ns.char.totals.xp }, { OLD_GUID, 5000 })
end)

test("a renamed character keeps its history", function()
    game.player.name, game.player.level = "Renamed", 40
    local ns = suite.login(SavedCharacter())
    equal({ ns.charKey, ns.char.totals.xp }, { "Renamed-Testrealm", 5000 })
    equal(ns.db.characters[KEY], nil)
end)

test("on Forever, a new character with the same first name and surname starts from nothing", function()
    game.interface = 16001
    game.player.surname, game.player.realm = "Stone", ""
    game.player.guid, game.player.level = NEW_GUID, 1
    local saved = SavedCharacter({ surname = "Stone" })
    saved.characters = { ["Tester Stone-Testrealm"] = saved.characters[KEY] }
    local ns = suite.login(saved)
    equal({ ns.charKey, ns.char.totals.xp }, { "Tester Stone-Testrealm", 0 })
    equal(ns.db.characters["Tester Stone (2)-Testrealm"].totals.xp, 5000)
end)
