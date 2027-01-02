--[[----------------------------------------------------------------------------
    Levelkin - Old history
    What was saved when the addon was called XPLedger. The game gives it to the
    addon of the folder Legacy, which loads before this one.

    Who had nothing in LevelkinDB starts from a copy of it. But that folder may
    be turned off at the first login, and then its history comes later: it is
    added to what was played since, and the preferences stay as they are now.

    `LevelkinDB.hasOldHistory` says that it came, so that it is done once and a
    character that is deleted later does not come back. The original is never
    changed. This file goes when the folder Legacy does.
------------------------------------------------------------------------------]]

local _, ns = ...

local OldHistory = ns:NewModule("OldHistory")

--- A copy of the old data, or nil. Only what has a `schema` is ours: another addon uses the same name.
function OldHistory.Copy()
    local old = _G.XPLedgerDB
    if type(old) ~= "table" or type(old.schema) ~= "number" then
        return nil
    end
    local copy = ns.DeepCopy(old)
    copy.hasOldHistory = true
    return copy
end

--- The characters of the old data, the last one played first: each one goes under what there is, as an older part.
local function ListCharacters(characters)
    local list = {}
    for key, record in pairs(type(characters) == "table" and characters or {}) do
        if type(key) == "string" and type(record) == "table" then
            list[#list + 1] = { key = key, record = record, lastSeen = ns.SafeNumber(record.lastSeen) or 0 }
        end
    end
    table.sort(list, function(first, second)
        if first.lastSeen ~= second.lastSeen then
            return first.lastSeen > second.lastSeen
        end
        return first.key < second.key
    end)
    return list
end

local function GetKeysByGUID(characters)
    local keys = {}
    for key, record in pairs(characters) do
        if type(record) == "table" and record.guid then
            keys[record.guid] = key
        end
    end
    return keys
end

--- Adds an old character, unless it is here already. `mine` is the key that the same one has here, or nil.
--- @return string key
--- @return boolean wasAdded
local function AddCharacter(key, old, mine)
    local characters = ns.db.characters
    if not mine then
        if characters[key] then
            key = ns.Database.GetFreeKey(key, type(old.realm) == "string" and old.realm or "")
        end
        characters[key] = old
        return key, true
    end
    local current = characters[mine]
    -- With the same first day it is a copy of the old one, and adding it would count everything twice.
    if current.firstSeen == old.firstSeen then
        return mine, false
    end
    ns.Database.MergeRecords(old, current)
    old.guid, old.realm = current.guid, current.realm
    characters[mine] = old
    return mine, true
end

--- Adds everything, and returns true if anything was not here yet.
local function Add(old)
    ns.Database.Migrate(old)
    local db, hasAdded = ns.db, false
    db.records = type(db.records) == "table" and db.records or {}
    for server, realm in pairs(type(old.realms) == "table" and old.realms or {}) do
        db.realms[server] = db.realms[server] or realm
    end
    -- Where the game does not tell the realm, who started without the old history has a made-up one.
    local characters = ListCharacters(old.characters)
    for _, character in ipairs(characters) do
        ns.Database:LearnRealm(character.record)
    end
    ns.Database:NameRealms()
    local keys = GetKeysByGUID(db.characters)
    for _, character in ipairs(characters) do
        local record = character.record
        local key, wasAdded = AddCharacter(character.key, record, record.guid and keys[record.guid])
        hasAdded = hasAdded or wasAdded
        ns.Records:Add(old.records, character.key, key)
    end
    db.hasOldHistory = true
    return hasAdded
end

function OldHistory:OnInitialize()
    local before = ns.db
    local old = not before.hasOldHistory and OldHistory.Copy()
    if not old then
        return
    end
    -- On a copy, so that a fault in the middle leaves everything as it was.
    ns.db = ns.DeepCopy(before)
    local isDone, hasAdded = xpcall(Add, geterrorhandler(), old)
    if isDone then
        _G.LevelkinDB, ns.settings = ns.db, ns.db.settings
        self.hasAdded = hasAdded
    else
        ns.db = before
    end
end

function OldHistory:OnLogin()
    if self.hasAdded then
        ns:Print(ns.L["OLD_HISTORY_ADDED"])
    end
end
