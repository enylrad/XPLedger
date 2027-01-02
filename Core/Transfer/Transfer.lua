--[[----------------------------------------------------------------------------
    XPLedger - Transfer
    Turns the characters and the preferences into a text that can be kept out of
    the game, or taken to another computer, and back.

      XPL<format>:<flavor>:<length of the data>:<data>

    The data is a table that the game packs, see Compat.PackData:
      { schema, version, at, characters = { [key] = record }, records, settings }

    The text is not trusted: Core\Transfer\Shapes.lua says what is taken of it.
    The friends, the debug log and the choice of sharing are never in it.

    Nothing is saved until Import. A character that is there already is replaced
    and never added to the other one, which would count twice what is in both.
------------------------------------------------------------------------------]]

local _, ns = ...

local Transfer = ns.Transfer

local FORMAT = 1
local PATTERN = "^XPL(%d+):(%a+):(%d+):(.*)$"

--------------------------------------------------------------------------------
-- Export
--------------------------------------------------------------------------------

--- @param characterKeys table keys of the characters that go: { [key] = true }
--- @param hasSettings boolean true to write the preferences too
--- @return string|nil text nil in a game that cannot pack it
function Transfer:Export(characterKeys, hasSettings)
    local characters = {}
    for key in pairs(characterKeys) do
        characters[key] = self.CleanCharacter(ns.db.characters[key])
    end
    local data = ns.Compat.PackData({
        schema = ns.db.schema,
        version = ns.Compat.GetAddOnMetadata("Version"),
        at = time(),
        characters = characters,
        records = self.CleanRecords(ns.Records:GetHeldBy(characters)),
        settings = hasSettings and ns.Preferences:Copy() or nil,
    })
    return data and ("XPL%d:%s:%d:%s"):format(FORMAT, ns.Compat.flavor, #data, data)
end

--------------------------------------------------------------------------------
-- Import
--------------------------------------------------------------------------------

--- The characters of a text, sorted as the ones of the addon. `mine` is the key of the same one here, if it is.
local function ListCharacters(characters)
    local list = {}
    for key, saved in pairs(type(characters) == "table" and characters or {}) do
        local record = Transfer.CleanCharacter(saved)
        local isKey = record and type(key) == "string" and key:sub(-#record.realm - 1) == "-" .. record.realm
        if isKey and record.realm ~= "" and not key:find("[|%c]") then
            list[#list + 1] = { key = key, record = record, mine = ns.Database:FindCharacter(key, record) }
        end
    end
    table.sort(list, ns.Database.IsBefore)
    return list
end

--- Reads a text without saving anything.
--- @return table|nil content { flavor, isSameGame, version, at, characters = { { key, record, mine } }, records,
--- settings }
--- @return string|nil problem "foreign" if it is not one of these texts, "cut" if a part is missing, "newer" if a
--- later version of the addon wrote it, or "damaged"
function Transfer:Read(text)
    local format, flavor, length, data = text:gsub("%s", ""):match(PATTERN)
    if not format then
        return nil, "foreign"
    elseif tonumber(format) > FORMAT then
        return nil, "newer"
    elseif #data ~= tonumber(length) then
        return nil, #data < tonumber(length) and "cut" or "damaged"
    end
    local saved = ns.Compat.UnpackData(data)
    if type(saved) ~= "table" or type(saved.schema) ~= "number" then
        return nil, "damaged"
    elseif saved.schema > ns.db.schema then
        return nil, "newer"
    end
    -- What an earlier version wrote goes through the same changes as what it saved. They expect damaged data too.
    if not pcall(ns.Database.Migrate, saved) then
        return nil, "damaged"
    end
    return {
        flavor = flavor,
        isSameGame = flavor == ns.Compat.flavor,
        version = type(saved.version) == "string" and saved.version:match("^[%w%.%-]+$") or nil,
        at = ns.SafeNumber(saved.at),
        characters = ListCharacters(saved.characters),
        records = self.CleanRecords(saved.records),
        settings = type(saved.settings) == "table" and saved.settings or nil,
    }
end

--- Saves what the player chose of a text. The levels of another game are not the ones of this one, so its characters
--- are never saved.
--- @param content table what Read returned
--- @param characterKeys table keys in the text of the characters to save: { [key] = true }
--- @param hasSettings boolean true to take its preferences too
function Transfer:Import(content, characterKeys, hasSettings)
    if content.isSameGame then
        for _, character in ipairs(content.characters) do
            if characterKeys[character.key] then
                local key = character.mine or character.key
                ns.Database:PutCharacter(key, character.record)
                ns.Records:Add(content.records, character.key, key)
            end
        end
    end
    if hasSettings and content.settings then
        ns.Preferences:Replace(content.settings)
    end
end
