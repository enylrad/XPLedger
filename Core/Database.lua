--[[----------------------------------------------------------------------------
    Levelkin - Database
    Owns the account-wide saved variable LevelkinDB: defaults, schema
    migrations and character record management.

    Layout:
      LevelkinDB = {
          schema     = <number>,          -- of the last migration it went through, see MIGRATIONS
          settings   = { ... see Preferences, and DEFAULT_STATE ... },
          records    = { ... see Records ... },
          trainerCache = { ... see Spells ... },
          ranking    = { ... see Ranking ... },
          realms     = { [serverID] = "Realm" },  -- realm of each server ID seen
                                                  -- (for clients that hide it)
          hasOldHistory = true,                   -- what XPLedger saved is here, see OldHistory
          log        = { "<line>" },      -- the debug log, see Trace
          dev        = { probe = {} },    -- only where the probe was used, see Dev\Probe.lua
          characters = {
              -- "Name (2)-Realm" is a deleted character whose name another one took.
              ["Name-Realm"] = {
                  guid, name, surname, realm, class, race, faction, flavor, level,
                  firstSeen, lastSeen,
                  played, playedAt,             -- last /played total and when it was read
                  barPosition,                  -- used when positions are per character
                  levels  = { [level] = <level record, see History> },
                  totals  = { xp, kills, quests, sources = {}, contexts = {} },
                  samples = { t = {}, v = {} }, -- progress over time (level + fraction)
                  session = { ... see Tracker },
                  runs, activeRun               -- instance runs, see Runs
                  goal                          -- level goal, see Goals
                  sessions                      -- finished session summaries, see Sessions
                  pendingSessions               -- sessions of a merged record, until Sessions archives them
                  stats                         -- when/where/what statistics, see Stats
                  deathCount                    -- every death, see Deaths
                  restedXP, restedAt, ...       -- offline rested estimate, see Rested
              },
          },
      }
------------------------------------------------------------------------------]]

local _, ns = ...

local Database = ns:NewModule("Database")
Database.isEssential = true -- without the saved data there is nothing to show, and nothing must be written

-- The most a character keeps of each list, when its module adds to it and when two records become one.
Database.MAX_RUNS = 200
Database.MAX_SESSIONS = 30
Database.MAX_QUESTS = 15

local FIRST_ARCHIVE_NUMBER = 2 -- "Name (2)": the first one is the character that has the name now

-- What the addon remembers by itself in the table of the settings. What the player chooses is in Preferences.
local DEFAULT_STATE = {
    goals = {
        sessionXP = 0, -- experience goal per session, 0 = off
    },
    -- bar.position = { point, relativePoint, x, y }, once it is moved
    pet = {
        asked = false, -- the first run question was answered
    },
    panel = {
        tab = "overview",
        pages = {}, -- the last view opened in each tab that has several, see SECTIONS in UI/MainPanel.lua
        range = "session",
        sourcesScope = "level",
        statsScope = "character", -- or "account"
        rankingSort = "deaths", -- Friends view: see Ranking:GetEntries
    },
}

local CHARACTER_DEFAULTS = {
    levels = {},
    totals = { xp = 0, kills = 0, quests = 0, sources = {}, contexts = {} },
    samples = { t = {}, v = {} },
    session = {},
    runs = {},
    sessions = {},
    stats = {},
}

--------------------------------------------------------------------------------
-- Migrations
--------------------------------------------------------------------------------

local FIRST_SCHEMA = 1 -- what 0.5.2 and older saved, whatever the shape of the data
local TRAINER_CACHE_BY_ID = 2 -- the version in a trainer cache that is keyed by spell ID

-- Changes of the shape of the saved data, in order. Each one runs once, before any module reads the data, which may be
-- as any older version left it, or damaged. One that was published is never edited: another change is another entry.
-- What depends on who logs in is not here, because only the game tells it: the realm and the surname are put right in
-- Database:OnLogin, and the level cap in History:OnLogin.
-- The tab of the window where each view of 0.5.2 went that is not a tab any more.
local TAB_OF_VIEW = {
    sources = "origin",
    zones = "origin",
    prey = "origin",
    runs = "origin",
    figures = "stats",
    when = "stats",
    records = "stats",
    friends = "characters",
}
local VIEW_OF_STATS_PAGE = { summary = "figures", when = "when", where = "zones", prey = "prey" }

-- Up to 0.5.2 there were two boxes on the screen: the shortcut, and the one under the pet. Now there is one, which is
-- this large, or almost: the lines around it depend on the style.
local BAR_WIDTH, BAR_HEIGHT = 150, 34
local SHORTCUT_WIDTH, SHORTCUT_HEIGHT = 204, 54
local PET_SIZE, PET_SCALE = 32, 2 -- its drawing, and how many times as large it was unless the player said another one
local PET_POSITION = { "CENTER", "CENTER", 0, -150 }

local function IsPosition(position)
    return type(position) == "table"
        and type(position[1]) == "string"
        and type(position[2]) == "string"
        and type(position[3]) == "number"
        and type(position[4]) == "number"
end

--- How far the point of a frame with this name is from its center, in halves of its size: to the right, and up.
local function GetSides(point)
    local right = point:find("RIGHT") and 1 or point:find("LEFT") and -1 or 0
    local up = point:find("TOP") and 1 or point:find("BOTTOM") and -1 or 0
    return right, up
end

--- The position that leaves the center of a box `drop` under where the one of another box was.
local function MovePosition(position, oldWidth, oldHeight, newWidth, newHeight, drop)
    local right, up = GetSides(position[1])
    return {
        position[1],
        position[2],
        ns.Round(position[3] + right * (newWidth - oldWidth) / 2, 1),
        ns.Round(position[4] + up * (newHeight - oldHeight) / 2 - drop, 1),
    }
end

--- Where the bar goes for who had a pet: right under it.
local function GetPositionUnderPet(pet)
    local position = IsPosition(pet.position) and pet.position or PET_POSITION
    local size = PET_SIZE * (type(pet.scale) == "number" and pet.scale or PET_SCALE)
    return MovePosition(position, size, size, BAR_WIDTH, BAR_HEIGHT, (size + BAR_HEIGHT) / 2)
end

--- Where it goes for who had the shortcut. Its offsets were measured in its own scale.
local function GetPositionOfShortcut(position, scale)
    if not IsPosition(position) then
        return nil
    end
    local onScreen = { position[1], position[2], position[3] * scale, position[4] * scale }
    local oldWidth, oldHeight = SHORTCUT_WIDTH * scale, SHORTCUT_HEIGHT * scale
    return MovePosition(onScreen, oldWidth, oldHeight, BAR_WIDTH * scale, BAR_HEIGHT * scale, 0)
end

local function JoinBars(db)
    local settings = type(db.settings) == "table" and db.settings or {}
    local launcher = type(settings.launcher) == "table" and settings.launcher or {}
    local pet = type(settings.pet) == "table" and settings.pet or {}
    local characters = type(db.characters) == "table" and db.characters or {}
    local scale = type(launcher.scale) == "number" and launcher.scale or 1
    local hasPet = pet.enabled == true

    if hasPet then
        local hadNothing = pet.bar == false and pet.badge == false and pet.textMode == "none"
        settings.bar = { shown = not hadNothing, locked = pet.locked, position = GetPositionUnderPet(pet) }
    else
        settings.bar = {
            shown = launcher.shown,
            locked = launcher.locked,
            perCharacter = launcher.perCharacter,
            scale = launcher.scale,
            alpha = launcher.alpha,
            position = GetPositionOfShortcut(launcher.position, scale),
        }
    end
    for _, character in pairs(characters) do
        if type(character) == "table" then
            character.barPosition = not hasPet and GetPositionOfShortcut(character.launcherPosition, scale) or nil
            character.launcherPosition = nil
        end
    end

    settings.launcher = nil
    pet.bar, pet.badge, pet.textMode, pet.locked, pet.position = nil, nil, nil, nil, nil
    pet.clickAction, pet.summaryTooltip = nil, nil
end

local MIGRATIONS = {
    {
        -- The trainer cache was keyed by spell name, which breaks across languages.
        version = 2,
        run = function(db)
            local cache = db.trainerCache
            if type(cache) == "table" and cache.version ~= TRAINER_CACHE_BY_ID then
                db.trainerCache = nil
            end
        end,
    },
    {
        -- The ranking of 0.4.0 was for the friends with the same group code.
        version = 3,
        run = function(db)
            local ranking = type(db.settings) == "table" and db.settings.ranking
            if type(ranking) == "table" then
                ranking.code = nil
            end
        end,
    },
    {
        -- The window had seven tabs up to 0.5.2, and some had pages of their own.
        version = 4,
        run = function(db)
            local panel = type(db.settings) == "table" and db.settings.panel
            if type(panel) ~= "table" then
                return
            end
            local view = panel.tab
            if view == "stats" then
                view = VIEW_OF_STATS_PAGE[panel.statsPage] or "figures"
            elseif view == "runs" and panel.runsMode == "records" then
                view = "records"
            end
            local tab = TAB_OF_VIEW[view]
            if tab then
                panel.tab, panel.pages = tab, { [tab] = view }
            end
            panel.runsMode, panel.statsPage = nil, nil
        end,
    },
    {
        -- The records that were beaten were told up to 0.5.2.
        version = 5,
        run = function(db)
            local alerts = type(db.settings) == "table" and db.settings.alerts
            if type(alerts) == "table" then
                alerts.records = nil
            end
        end,
    },
    {
        -- The bar took the place of the shortcut and of the box under the pet.
        version = 6,
        run = JoinBars,
    },
}

--- Brings saved data of any earlier version to the shape of this one.
function Database.Migrate(db)
    if type(db.schema) ~= "number" then
        db.schema = FIRST_SCHEMA
    end
    for _, migration in ipairs(MIGRATIONS) do
        if db.schema < migration.version then
            migration.run(db)
            db.schema = migration.version
        end
    end
end

--------------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------------

function Database:OnInitialize()
    local db = _G.LevelkinDB
    if type(db) ~= "table" then
        db = ns.OldHistory.Copy() or { schema = MIGRATIONS[#MIGRATIONS].version }
        _G.LevelkinDB = db
    end

    Database.Migrate(db)

    db.settings = ns.ApplyDefaults(type(db.settings) == "table" and db.settings or {}, DEFAULT_STATE)
    db.characters = type(db.characters) == "table" and db.characters or {}
    db.realms = type(db.realms) == "table" and db.realms or {}

    ns.db = db
    ns.settings = db.settings
end

--- Moves a character record to a new key (the character was renamed).
local function Rekey(oldKey, key)
    local record = ns.db.characters[oldKey]
    ns.db.characters[oldKey] = nil
    ns.db.characters[key] = record
    ns.Records:RenameCharacter(oldKey, key)
    return record
end

--- Key of the record that belongs to `guid` on `realm`, or nil.
local function FindByGUID(guid, realm)
    for key, record in pairs(ns.db.characters) do
        if type(record) == "table" and record.guid == guid and record.realm == realm then
            return key
        end
    end
end

--- True when `record` belongs to a deleted character whose name the logged one took. Another GUID is not enough:
--- the game may give a character a new one. But no character loses levels or changes its class.
local function BelongsToAnother(record, guid, realm)
    if not guid or not record.guid or record.guid == guid then
        return false
    end
    local level = ns.SafeNumber(UnitLevel("player"))
    local _, classFile = UnitClass("player")
    return FindByGUID(guid, realm) ~= nil
        or (record.class ~= nil and record.class ~= classFile)
        or (level ~= nil and level < (record.level or 0))
end

--- The first key that nobody has for another character with the same name: "Name (2)-Realm" for "Name-Realm".
function Database.GetFreeKey(key, realm)
    local fullName = key:sub(1, -#realm - 2)
    local number = FIRST_ARCHIVE_NUMBER
    local archivedKey
    repeat
        archivedKey = ("%s (%d)-%s"):format(fullName, number, realm)
        number = number + 1
    until ns.db.characters[archivedKey] == nil
    return archivedKey
end

--------------------------------------------------------------------------------
-- Records without a realm
--------------------------------------------------------------------------------
-- Since late November 2026 the Forever client returns an empty realm name, so
-- 0.5.0 and older saved the characters again as "Name-" (no realm), apart from
-- their history. The realm now comes from the saved records (same GUID, or
-- same server ID in the GUID), and those records are folded back.

--- Server ID of a player GUID ("Player-6855-0042D2F7" -> "6855"), or nil.
local function ServerOf(guid)
    return type(guid) == "string" and guid:match("^Player%-(%d+)%-") or nil
end

local function HasRealm(record)
    return type(record) == "table" and type(record.realm) == "string" and record.realm ~= ""
end

--- The name of a realm that the game never gave, nor any saved record.
local function MakeUpRealm(server)
    return "Server" .. server
end

--- Remembers the realm of a character for the others of its server, if none was known.
function Database:LearnRealm(record)
    local realms, server = ns.db.realms, HasRealm(record) and ServerOf(record.guid)
    if server and not realms[server] and record.realm ~= MakeUpRealm(server) then
        realms[server] = record.realm
    end
end

--- Gives the characters with a made-up realm the one of their server, once it is known.
function Database:NameRealms()
    local characters, renamed = ns.db.characters, {}
    for key, record in pairs(characters) do
        local server = HasRealm(record) and ServerOf(record.guid)
        local realm = server and ns.db.realms[server]
        if realm and realm ~= record.realm and record.realm == MakeUpRealm(server) then
            local newKey = key:sub(1, -#record.realm - 1) .. realm
            renamed[key] = characters[newKey] == nil and newKey or nil
        end
    end
    for key, newKey in pairs(renamed) do
        local record = Rekey(key, newKey)
        record.realm = ns.db.realms[ServerOf(record.guid)]
    end
end

--- Realm of the logged character: the one the game gives (remembered for
--- its server), else the realm of a saved record of the same character or
--- server, else "Server<id>". "" only without any GUID.
function Database:ResolveRealm(realm, guid)
    local realms, server = ns.db.realms, ServerOf(guid)
    if realm and realm ~= "" then
        if server then
            realms[server] = realm
        end
        return realm
    end
    local sameServer
    for _, record in pairs(ns.db.characters) do
        if HasRealm(record) then
            if guid and record.guid == guid then
                return record.realm
            end
            if server and ServerOf(record.guid) == server then
                sameServer = sameServer or record.realm
            end
        end
    end
    if server then
        return realms[server] or sameServer or MakeUpRealm(server)
    end
    return ""
end

--- Adds every number of `from` into `into`, through nested tables (bucket
--- maps such as totals.sources or stats.zones).
local function AddNumbers(into, from)
    for key, value in pairs(from) do
        if type(value) == "number" then
            into[key] = (type(into[key]) == "number" and into[key] or 0) + value
        elseif type(value) == "table" then
            if type(into[key]) ~= "table" then
                into[key] = {}
            end
            AddNumbers(into[key], value)
        end
    end
end

--- Appends the list `from` to `into`, ordered by `field`, keeping the newest `max`.
local function MergeList(into, from, field, max)
    for _, item in ipairs(from) do
        into[#into + 1] = item
    end
    table.sort(into, function(first, second)
        return (type(first) == "table" and tonumber(first[field]) or 0)
            < (type(second) == "table" and tonumber(second[field]) or 0)
    end)
    while #into > max do
        table.remove(into, 1)
    end
end

local LEVEL_SUMS = { xp = true, kills = true, quests = true, rested = true }

--- Folds the level record `newer` into `older` (the same level, split).
local function MergeLevel(older, newer)
    for key, value in pairs(newer) do
        if LEVEL_SUMS[key] and type(value) == "number" then
            older[key] = (tonumber(older[key]) or 0) + value
        elseif (key == "sources" or key == "contexts") and type(value) == "table" then
            older[key] = type(older[key]) == "table" and older[key] or {}
            AddNumbers(older[key], value)
        elseif key == "startedAt" or key == "playedStart" then
            older[key] = older[key] or value
        elseif key == "endedAt" or key == "playedEnd" then
            older[key] = value
        elseif key ~= "partial" and older[key] == nil then
            -- `partial` is left out: the older part holds the start of the level, so its flag stays.
            older[key] = value
        end
    end
end

--- Folds the character record `newer` (played later) into `older`.
function Database.MergeRecords(older, newer)
    -- Levels.
    older.levels = type(older.levels) == "table" and older.levels or {}
    for level, entry in pairs(type(newer.levels) == "table" and newer.levels or {}) do
        if type(older.levels[level]) == "table" and type(entry) == "table" then
            MergeLevel(older.levels[level], entry)
        else
            older.levels[level] = entry
        end
    end
    -- Totals and statistics.
    if type(newer.totals) == "table" then
        older.totals = type(older.totals) == "table" and older.totals or {}
        AddNumbers(older.totals, newer.totals)
    end
    local stats = type(newer.stats) == "table" and newer.stats
    if stats then
        local into = type(older.stats) == "table" and older.stats or {}
        older.stats = into
        for _, field in ipairs({ "weekday", "hour", "days", "zones", "mobs", "deathLevels" }) do
            if type(stats[field]) == "table" then
                into[field] = type(into[field]) == "table" and into[field] or {}
                AddNumbers(into[field], stats[field])
            end
        end
        into.deaths = (tonumber(into.deaths) or 0) + (tonumber(stats.deaths) or 0)
        if type(stats.quests) == "table" then
            into.quests = type(into.quests) == "table" and into.quests or {}
            for _, quest in ipairs(stats.quests) do
                into.quests[#into.quests + 1] = quest
            end
            table.sort(into.quests, function(first, second)
                return (tonumber(first.xp) or 0) > (tonumber(second.xp) or 0)
            end)
            while #into.quests > Database.MAX_QUESTS do
                table.remove(into.quests)
            end
        end
        local gain, best = stats.biggestGain, into.biggestGain
        if type(gain) == "table" then
            local isBigger = type(best) ~= "table" or (tonumber(gain.amount) or 0) > (tonumber(best.amount) or 0)
            if isBigger then
                into.biggestGain = gain
            end
        end
    end
    -- Progress over time, runs and sessions.
    local samples = type(newer.samples) == "table" and newer.samples
    if samples and type(samples.t) == "table" and type(samples.v) == "table" then
        local into = type(older.samples) == "table" and older.samples or { t = {}, v = {} }
        older.samples = into
        local points = {}
        for i = 1, #into.t do
            points[#points + 1] = { into.t[i], into.v[i] }
        end
        for i = 1, #samples.t do
            points[#points + 1] = { samples.t[i], samples.v[i] }
        end
        table.sort(points, function(first, second)
            return (tonumber(first[1]) or 0) < (tonumber(second[1]) or 0)
        end)
        into.t, into.v = {}, {}
        for i, point in ipairs(points) do
            into.t[i], into.v[i] = point[1], point[2]
        end
    end
    older.runs = type(older.runs) == "table" and older.runs or {}
    local runs = type(newer.runs) == "table" and newer.runs or {}
    MergeList(older.runs, runs, "startedAt", Database.MAX_RUNS)
    older.sessions = type(older.sessions) == "table" and older.sessions or {}
    local sessions = type(newer.sessions) == "table" and newer.sessions or {}
    MergeList(older.sessions, sessions, "startedAt", Database.MAX_SESSIONS)
    older.deathCount = math.max(tonumber(older.deathCount) or 0, tonumber(newer.deathCount) or 0)
    -- The last session of the older record was never archived (the next
    -- login went to the newer one): Sessions archives it on login.
    if type(older.session) == "table" and older.session.startedAt and older.session ~= newer.session then
        older.pendingSessions = type(older.pendingSessions) == "table" and older.pendingSessions or {}
        older.pendingSessions[#older.pendingSessions + 1] = older.session
    end
    -- Everything else: the newer record is the current state.
    local handled = {
        levels = true,
        totals = true,
        stats = true,
        samples = true,
        runs = true,
        sessions = true,
        deathCount = true,
        realm = true,
        firstSeen = true,
        guid = true,
        pendingSessions = true,
    }
    for key, value in pairs(newer) do
        if not handled[key] then
            older[key] = value
        end
    end
end

--- Folds every record saved without a realm into the record of the same
--- character (GUID), or gives it its realm when there is none.
function Database:RepairRealmless()
    local characters, broken = ns.db.characters, {}
    for key, record in pairs(characters) do
        if type(key) == "string" and key:sub(-1) == "-" and type(record) == "table" then
            broken[#broken + 1] = key
        end
    end
    for _, key in ipairs(broken) do
        local record = characters[key]
        local target
        for otherKey, other in pairs(characters) do
            if otherKey ~= key and HasRealm(other) and record.guid and other.guid == record.guid then
                target = otherKey
                break
            end
        end
        if target then
            Database.MergeRecords(characters[target], record)
            characters[key] = nil
            ns.Records:RenameCharacter(key, target)
        else
            local realm = self:ResolveRealm(nil, record.guid)
            if realm ~= "" and not characters[key .. realm] then
                record.realm = realm
                characters[key .. realm] = record
                characters[key] = nil
                ns.Records:RenameCharacter(key, key .. realm)
            end
        end
    end
end

function Database:OnLogin()
    local guid = ns.SafeString(UnitGUID("player"))
    if guid == "" then
        guid = nil
    end
    local resolved = self:ResolveRealm(ns.Compat.GetPlayerRealm(), guid)
    self:RepairRealmless()
    local key, name, realm, surname = ns.Compat.GetCharacterKey(resolved)
    local record = ns.db.characters[key]
    if type(record) == "table" and BelongsToAnother(record, guid, realm) then
        Rekey(key, Database.GetFreeKey(key, realm))
        record = nil
    end
    if type(record) ~= "table" and guid then
        -- The GUID survives renames (and a surname read late on Forever).
        local oldKey = FindByGUID(guid, realm)
        if oldKey then
            record = Rekey(oldKey, key)
        end
    end
    if type(record) ~= "table" and surname then
        -- Older versions keyed Forever characters without the surname: the
        -- first character that logs in with that first name claims the record,
        -- unless the record already belongs to another character.
        local legacyKey = ("%s-%s"):format(name, realm)
        local legacy = ns.db.characters[legacyKey]
        if type(legacy) == "table" and not legacy.surname and (not legacy.guid or legacy.guid == guid) then
            record = Rekey(legacyKey, key)
        end
    end
    if type(record) ~= "table" then
        record = { firstSeen = time() }
        ns.db.characters[key] = record
    end
    ns.ApplyDefaults(record, CHARACTER_DEFAULTS)

    local _, classFile = UnitClass("player")
    local _, raceFile = UnitRace("player")
    record.guid = guid or record.guid
    record.name = name
    record.surname = surname
    record.realm = realm
    record.class = classFile
    record.race = raceFile
    record.faction = UnitFactionGroup("player")
    record.flavor = ns.Compat.flavor
    record.level = ns.SafeNumber(UnitLevel("player")) or record.level
    record.lastSeen = time()

    ns.char = record
    ns.charKey = key
end

--------------------------------------------------------------------------------
-- Character records
--------------------------------------------------------------------------------

--- The order of the characters in every list: the highest level first, and then by name.
function Database.IsBefore(first, second)
    local firstLevel, secondLevel = first.record.level or 0, second.record.level or 0
    if firstLevel ~= secondLevel then
        return firstLevel > secondLevel
    end
    return first.key < second.key
end

--- Returns all characters as an array of { key, record } sorted by level
--- (highest first) and then by name.
function Database:GetCharacterList()
    local list = {}
    for key, record in pairs(ns.db.characters) do
        list[#list + 1] = { key = key, record = record }
    end
    table.sort(list, Database.IsBefore)
    return list
end

--- The key of a character that comes from elsewhere if it is here too, maybe with another name, or nil.
function Database:FindCharacter(key, record)
    return record.guid and FindByGUID(record.guid, record.realm) or (ns.db.characters[key] and key) or nil
end

--- Saves a character that comes from elsewhere, in place of the one that was there. Of who is playing only the history
--- is taken: the game tells the rest.
function Database:PutCharacter(key, record)
    local mine = ns.db.characters[key]
    if key == ns.charKey then
        for field in pairs(CHARACTER_DEFAULTS) do
            mine[field] = record[field]
        end
        mine.goal = record.goal
        mine.deathCount = math.max(mine.deathCount or 0, record.deathCount or 0)
    else
        record.barPosition = mine and mine.barPosition
        ns.db.characters[key] = record
    end
    ns.ApplyDefaults(ns.db.characters[key], CHARACTER_DEFAULTS)
    ns:SendMessage(ns.MESSAGES.DATA_RESET, key)
end

--- Returns the number of tracked characters.
function Database:CountCharacters()
    local count = 0
    for _ in pairs(ns.db.characters) do
        count = count + 1
    end
    return count
end

--- Wipes the tracked history of a character while keeping its identity.
function Database:ResetCharacter(key)
    local record = ns.db.characters[key]
    if not record then
        return
    end
    record.levels = nil
    record.totals = nil
    record.samples = nil
    record.session = nil
    record.runs = nil
    record.sessions = nil
    record.activeRun = nil
    record.stats = nil
    record.deathCount = nil
    ns.ApplyDefaults(record, CHARACTER_DEFAULTS)
    ns:SendMessage(ns.MESSAGES.DATA_RESET, key)
end

--- Removes a character completely. The logged character is reset instead.
function Database:DeleteCharacter(key)
    if key == ns.charKey then
        self:ResetCharacter(key)
        return
    end
    ns.db.characters[key] = nil
    ns:SendMessage(ns.MESSAGES.DATA_RESET, key)
end

--- Wipes the history of every character.
function Database:ResetAll()
    for key in pairs(ns.db.characters) do
        if key ~= ns.charKey then
            ns.db.characters[key] = nil
        end
    end
    ns.db.records, ns.db.log = {}, {}
    self:ResetCharacter(ns.charKey)
end
