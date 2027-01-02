--[[----------------------------------------------------------------------------
    XPLedger - Transfer
    Turns the characters and the preferences into a text that can be kept out of
    the game, or taken to another computer.

      XPL<format>:<flavor>:<length of the data>:<data>

    The data is a table that the game packs, see Compat.PackData:
      { schema, version, at, characters = { [key] = record }, records, settings }

    Core\Transfer\Shapes.lua says what goes of each character. The friends, the
    debug log and the choice of sharing are never in it.
------------------------------------------------------------------------------]]

local _, ns = ...

local Transfer = ns.Transfer

local FORMAT = 1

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
