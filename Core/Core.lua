--[[----------------------------------------------------------------------------
    XPLedger - Core
    Addon namespace, event dispatching, internal message bus and shared helpers.

    Every other file receives the same private namespace table (`ns`) through
    the vararg passed by the client when the file is loaded.
------------------------------------------------------------------------------]]

local ADDON_NAME, ns = ...

ns.name = ADDON_NAME
ns.title = "XPLedger"

-- Expose the namespace globally for debugging (/dump XPLedger).
_G.XPLedger = ns

-- Commands of /xpl that a file adds by itself, as functions by their name. The rest are in XPLedger.lua.
ns.commands = {}

--------------------------------------------------------------------------------
-- Errors
--------------------------------------------------------------------------------

--- Calls a function so that its error is told to the game, as any other one, but does not stop the caller: a fault
--- in one part of the addon must not take the rest with it. Returns false when it failed.
local function CallIsolated(run, ...)
    return (xpcall(run, geterrorhandler(), ...))
end

--------------------------------------------------------------------------------
-- Module registry
--------------------------------------------------------------------------------

-- Modules are plain tables stored on the namespace. The bootstrap calls their
-- optional lifecycle hooks in registration order (which follows the TOC order):
--   module:OnInitialize()  saved variables are available (ADDON_LOADED)
--   module:OnLogin()       character data is available (PLAYER_LOGIN)
-- A module with `isEssential` is one the rest cannot work without: if one of
-- its hooks fails, no other hook is called.
ns.modules = {}
local hasEssentialFailed = false

--- Creates and registers a new module, also reachable as ns[name].
function ns:NewModule(name)
    local module = { moduleName = name }
    ns[name] = module
    ns.modules[#ns.modules + 1] = module
    return module
end

--- Invokes a lifecycle hook on every module that implements it.
function ns:CallModules(hook, ...)
    for i = 1, #ns.modules do
        local module = ns.modules[i]
        if hasEssentialFailed then
            return
        end
        if module[hook] and not CallIsolated(module[hook], module, ...) then
            hasEssentialFailed = module.isEssential == true
        end
    end
end

--------------------------------------------------------------------------------
-- Secret value guards
--------------------------------------------------------------------------------

-- Since Midnight (12.0) some values handed to addons can be "secret": they can
-- be passed around but any arithmetic, comparison or string operation on them
-- raises an error. These helpers make the rest of the code defensive by design.
local issecretvalue = _G.issecretvalue

--- Returns true when the given value is a secret value that must not be inspected.
function ns.IsSecret(value)
    return issecretvalue ~= nil and issecretvalue(value) == true
end

--- Returns the value when it is a plain number, nil otherwise (secret or wrong type).
function ns.SafeNumber(value)
    if ns.IsSecret(value) or type(value) ~= "number" then
        return nil
    end
    return value
end

--- Returns the value when it is a plain number above zero, nil otherwise. The game says 0 for what it does not know.
function ns.PositiveNumber(value)
    value = ns.SafeNumber(value)
    return value and value > 0 and value or nil
end

--- Returns the value when it is a plain string, nil otherwise (secret or wrong type).
function ns.SafeString(value)
    if ns.IsSecret(value) or type(value) ~= "string" then
        return nil
    end
    return value
end

--------------------------------------------------------------------------------
-- Game event dispatching
--------------------------------------------------------------------------------

local eventFrame = CreateFrame("Frame")
local eventHandlers = {}

--- Checks whether the running client knows an event, so registering it is safe.
local function IsEventValid(event)
    if C_EventUtils and C_EventUtils.IsEventValid then
        return C_EventUtils.IsEventValid(event)
    end
    -- Older clients: probe by registering on a throwaway frame.
    local probe = CreateFrame("Frame")
    local ok = pcall(probe.RegisterEvent, probe, event)
    probe:UnregisterAllEvents()
    return ok
end

--- Registers a handler for a game event. Several handlers per event are allowed.
--- Events unknown to the running client are ignored and false is returned.
--- @param event string
--- @param handler fun(event: string, ...)
--- @return boolean registered
function ns:RegisterEvent(event, handler)
    local handlers = eventHandlers[event]
    if not handlers then
        if not IsEventValid(event) then
            return false
        end
        handlers = {}
        eventHandlers[event] = handlers
        eventFrame:RegisterEvent(event)
    end
    handlers[#handlers + 1] = handler
    return true
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    local handlers = eventHandlers[event]
    if not handlers then
        return
    end
    for i = 1, #handlers do
        CallIsolated(handlers[i], event, ...)
    end
end)

--------------------------------------------------------------------------------
-- Internal message bus (decouples tracking logic from the UI)
--------------------------------------------------------------------------------

--- Every message, with what goes along with it. Asking for one that is not here is an error: nobody would hear it.
ns.MESSAGES = setmetatable({
    -- What the character did.
    XP_GAINED = "XPL_XP_GAINED", -- gain, see Tracker
    LEVEL_UP = "XPL_LEVEL_UP", -- oldLevel, newLevel: one message for each level
    LEVEL_CHANGED = "XPL_LEVEL_CHANGED", -- oldLevel, newLevel: any other jump, such as a boost
    LEVEL_STATS = "XPL_LEVEL_STATS", -- result, see LevelUpStats
    DEATH = "XPL_DEATH", -- count
    DEATH_SYNC = "XPL_DEATH_SYNC", -- count: the statistic of the game raised it, without a death
    RUN_FINISHED = "XPL_RUN_FINISHED", -- run, see Runs

    -- What the interface shows, or refreshes.
    ALERT = "XPL_ALERT", -- notice: a goal, the rested pool, see Goals:Alert
    FRIEND_NOTICE = "XPL_FRIEND_NOTICE", -- "frienddeath", name, deaths; or "friendlevel", name, level
    RANKING_CHANGED = "XPL_RANKING_CHANGED",
    STATE_CHANGED = "XPL_STATE_CHANGED", -- anything else of the character
    TICK = "XPL_TICK", -- every second

    -- What the player changed.
    SETTINGS_CHANGED = "XPL_SETTINGS_CHANGED",
    LOCALE_CHANGED = "XPL_LOCALE_CHANGED", -- code of the language
    STYLE_CHANGED = "XPL_STYLE_CHANGED", -- what is on the screen has to be drawn again
    DATA_RESET = "XPL_DATA_RESET", -- key of the character that was erased, or replaced by another copy of it
}, {
    __index = function(_, name)
        error("unknown message: " .. tostring(name), 2)
    end,
})

local messageHandlers = {}

--- Subscribes to a message of ns.MESSAGES.
function ns:RegisterMessage(message, handler)
    local handlers = messageHandlers[message]
    if not handlers then
        handlers = {}
        messageHandlers[message] = handlers
    end
    handlers[#handlers + 1] = handler
end

--- Broadcasts a message of ns.MESSAGES to every subscriber.
function ns:SendMessage(message, ...)
    local handlers = messageHandlers[message]
    if not handlers then
        return
    end
    for i = 1, #handlers do
        CallIsolated(handlers[i], message, ...)
    end
end

--------------------------------------------------------------------------------
-- Output
--------------------------------------------------------------------------------

local CHAT_PREFIX = "|cff4fc3f7XPLedger|r: "

--- Prints a message to the default chat frame with the addon prefix.
function ns:Print(message, ...)
    if select("#", ...) > 0 then
        message = message:format(...)
    end
    DEFAULT_CHAT_FRAME:AddMessage(CHAT_PREFIX .. tostring(message))
end

--------------------------------------------------------------------------------
-- Generic helpers
--------------------------------------------------------------------------------

-- Seconds in each unit of time.
ns.MINUTE = 60
ns.HOUR = 60 * ns.MINUTE
ns.DAY = 24 * ns.HOUR
ns.WEEK = 7 * ns.DAY

ns.COLOR_MAX = 255 -- each part of a color, in the codes of a text

local PRECISE_MINUTES = 10 -- a precise duration tells the seconds below these minutes

--- Clamps a number into the [low, high] range.
function ns.Clamp(value, low, high)
    if value < low then
        return low
    elseif value > high then
        return high
    end
    return value
end

--- Rounds a number to the given amount of decimals.
function ns.Round(value, decimals)
    local factor = 10 ^ (decimals or 0)
    return math.floor(value * factor + 0.5) / factor
end

--- A share (0 to 1) as a whole percentage.
function ns.Percent(share)
    return ns.Round(share * 100)
end

--- The same as a text: 0.45 -> "45%".
function ns.FormatPercent(share)
    return ("%d%%"):format(ns.Percent(share))
end

--- Recursively fills missing keys of `target` with copies of `defaults`.
function ns.ApplyDefaults(target, defaults)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            if type(target[key]) ~= "table" then
                target[key] = {}
            end
            ns.ApplyDefaults(target[key], value)
        elseif target[key] == nil then
            target[key] = value
        end
    end
    return target
end

--- Returns a deep copy of a plain data table.
function ns.DeepCopy(source)
    if type(source) ~= "table" then
        return source
    end
    local copy = {}
    for key, value in pairs(source) do
        copy[key] = ns.DeepCopy(value)
    end
    return copy
end

--- Formats a large number in a compact way (1234 -> 1.2k, 2500000 -> 2.5M).
function ns.FormatNumber(value)
    value = value or 0
    local absolute = math.abs(value)
    if absolute >= 1e6 then
        return ("%.1fM"):format(value / 1e6)
    elseif absolute >= 1e4 then
        return ("%.0fk"):format(value / 1e3)
    elseif absolute >= 1e3 then
        return ("%.1fk"):format(value / 1e3)
    end
    return tostring(ns.Round(value))
end

--- Formats a number with thousands separators (1234567 -> 1,234,567).
function ns.FormatInteger(value)
    value = ns.Round(value or 0)
    if BreakUpLargeNumbers then
        return BreakUpLargeNumbers(value)
    end
    local formatted = tostring(value)
    local count
    repeat
        formatted, count = formatted:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
    until count == 0
    return formatted
end

--- Formats a duration in seconds. Uses the localized unit abbreviations.
--- @param seconds number|nil
--- @param precise boolean|nil include seconds for short durations
function ns.FormatDuration(seconds, precise)
    local L = ns.L
    if not seconds or seconds ~= seconds or seconds == math.huge or seconds < 0 then
        return L["DURATION_UNKNOWN"]
    end
    seconds = ns.Round(seconds)
    local days = math.floor(seconds / ns.DAY)
    local hours = math.floor((seconds % ns.DAY) / ns.HOUR)
    local minutes = math.floor((seconds % ns.HOUR) / ns.MINUTE)
    local secs = seconds % ns.MINUTE

    if days > 0 then
        return L["DURATION_DAYS_HOURS"]:format(days, hours)
    elseif hours > 0 then
        return L["DURATION_HOURS_MINUTES"]:format(hours, minutes)
    elseif minutes > 0 then
        if precise and minutes < PRECISE_MINUTES then
            return L["DURATION_MINUTES_SECONDS"]:format(minutes, secs)
        end
        return L["DURATION_MINUTES"]:format(minutes)
    end
    return L["DURATION_SECONDS"]:format(secs)
end

--- Formats how long ago something was, in its largest unit: "3d", "5h" or "20m".
function ns.FormatAge(seconds)
    if seconds >= ns.DAY then
        return ns.L["DURATION_DAYS"]:format(math.floor(seconds / ns.DAY))
    elseif seconds >= ns.HOUR then
        return ns.L["DURATION_HOURS"]:format(math.floor(seconds / ns.HOUR))
    end
    return ns.FormatDuration(seconds)
end

local CLOCK_FORMAT = " %H:%M"

local function FormatMoment(dateFormat, moment, withClock)
    return date(withClock and dateFormat .. CLOCK_FORMAT or dateFormat, moment)
end

--- Formats a moment as a date with its year, in the order of the active language.
--- @param moment number
--- @param withClock boolean|nil include the time of the day
function ns.FormatDate(moment, withClock)
    return FormatMoment(ns.L["DATE_FULL"], moment, withClock)
end

--- Formats a moment as a day and a month, for what is recent or has little room.
--- @param moment number
--- @param withClock boolean|nil include the time of the day
function ns.FormatShortDate(moment, withClock)
    return FormatMoment(ns.L["DATE_SHORT"], moment, withClock)
end

--- The code that starts a color inside a text. The game gives each part of a color from 0 to 1.
function ns.ColorCode(red, green, blue)
    return ("|cff%02x%02x%02x"):format(red * ns.COLOR_MAX, green * ns.COLOR_MAX, blue * ns.COLOR_MAX)
end

--- Returns the color of a class in the client, with its parts in r, g and b, or nil.
function ns.GetClassColor(classFile)
    local colors = CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS
    return classFile and colors and colors[classFile]
end

--- Returns the colored name of a class using the client's class colors.
function ns.ColorizeByClass(text, classFile)
    local color = ns.GetClassColor(classFile)
    if color then
        return ns.ColorCode(color.r, color.g, color.b) .. text .. "|r"
    end
    return text
end

--- Converts a printf style global string into an anchored Lua pattern.
--- Handles plain (%s, %d) and positional (%1$s) tokens.
function ns.FormatToPattern(format)
    local pattern = format:gsub("%%%d?%$?[sd]", "\001")
    pattern = pattern:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
    pattern = pattern:gsub("\001", "(.-)")
    return "^" .. pattern .. "$"
end

--- Realm name as shown to the player. Forever names its realms like
--- "CAMWOWEU4Realm1PvE": only the ruleset at the end ("PvE") is kept. Other
--- realm names are returned as they are.
function ns.ShortRealm(realm)
    if type(realm) ~= "string" then
        return realm
    end
    local compact = realm:gsub("[%s%-_]", "")
    return compact:match("[Rr][Ee][Aa][Ll][Mm]%d+(%a+)$") or realm
end
