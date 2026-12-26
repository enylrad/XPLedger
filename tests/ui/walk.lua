--[[----------------------------------------------------------------------------
    Loads the whole addon in the made-up interface, as a flavor of the game, and
    goes in: the login, the options and the window. It uses as little of the
    inside of the addon as it can.

    Returns every call to the interface and the errors of the addon.
------------------------------------------------------------------------------]]

local readAddon, readTests, addonFiles, flavor, visit = ...

local ADDON_NAME = "XPLedger"

local VISITS = {
    ["Blizzard style"] = { style = "blizzard", hasTemplates = true },
    ["Blizzard style of Classic"] = { style = "blizzard", hasTemplates = false },
    ["Minimal style"] = { style = "minimal", hasTemplates = true },
    ["first login"] = { isFirst = true, hasTemplates = true },
}
visit = assert(VISITS[visit], "unknown visit")

local function LoadFile(read, path, ...)
    return assert(loadstring(read(path), "@" .. path))(...)
end

local game = LoadFile(readTests, "tests/game.lua", flavor)
local interface = LoadFile(readTests, "tests/ui/widgets.lua", game, visit.hasTemplates)

local ns = {}
for path in addonFiles:gmatch("[^\n]+") do
    LoadFile(readAddon, path, ADDON_NAME, ns)
end

if not visit.isFirst then
    _G.XPLedgerDB = {
        settings = { style = visit.style, pet = { asked = true, enabled = true }, ranking = { enabled = true } },
    }
end

local function Type(command)
    interface.step("/xpl " .. command)
    SlashCmdList.XPLEDGER(command)
    interface.wait(1)
end

interface.step("login")
game.fire("ADDON_LOADED", ADDON_NAME)
game.fire("PLAYER_LOGIN")
interface.wait(10)
Type("options")
Type("")
interface.step("logout")
game.fire("PLAYER_LOGOUT")

return table.concat(interface.calls, "\n"), table.concat(game.takeErrors(), "\n")
