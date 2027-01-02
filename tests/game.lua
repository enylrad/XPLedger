--[[----------------------------------------------------------------------------
    The game, as far as Core/ can see it: made-up answers for its API, a clock
    that only moves when a test says so, and timers and events that follow it.

    A test changes `game.player` or the other fields and then fires the event the
    client would send. An API that is not here is nil, as it is in a flavor that
    lacks it, so the addon takes the way it takes there.

    Every test runs once as each of FLAVORS, which holds what Core/ sees differ
    between them. The order of the events of a real client is not in it.
------------------------------------------------------------------------------]]

local LOGIN_TIME = 1800000000 -- an arbitrary moment, in epoch seconds
local MAINLINE_PROJECT = 1

local FLAVORS = {
    Retail = { interface = 120100, maxLevel = 90, realm = "Testrealm", key = "Tester-Testrealm" },
    -- Its characters have a surname, and its client gives an empty name for the realm.
    Forever = { interface = 16001, maxLevel = 60, surname = "Stone", realm = "", key = "Tester Stone-Server1234" },
}
local flavor = assert(FLAVORS[...], "unknown flavor")

local game = {
    now = LOGIN_TIME,
    uptime = 1000, -- GetTime() counts from another origin than time()
    locale = "enUS",
    interface = flavor.interface,
    isForever = flavor.surname ~= nil,
    maxLevel = flavor.maxLevel,
    key = flavor.key, -- what the addon calls a character that logs in for the first time
    inInstance = false,
    instanceType = "none",
    friends = {}, -- game accounts of the Battle.net friends online: { id, name, realm }
    sent = {}, -- Battle.net messages that went out: { target, prefix, text }
    sendResult = "Success", -- what the game answers to one: a name of Enum.SendAddonMessageResult
    messagesBlocked = false, -- as in an instance or an encounter
    chat = {}, -- lines printed in the chat
    cost = nil, -- what the game measures of the addons: { application, addons, addon, kilobytes }. Nil if it does not
    target = nil, -- an enemy: { dead }
    player = {
        name = "Tester",
        surname = flavor.surname,
        realm = flavor.realm,
        guid = "Player-1234-00000001",
        class = "MAGE",
        race = "Human",
        faction = "Alliance",
        level = 10,
        xp = 0,
        maxXP = 1000,
        rested = 0,
        resting = false,
        swimming = false,
        submerged = false,
        stealthed = false,
        falling = false,
        breath = nil, -- the bar of air: { left, whole }, in seconds
        moving = false,
        speed = 7, -- while it moves, in yards per second. On foot it is 7
        mounted = false,
        flying = false, -- on a mount or with wings of its own
        onTaxi = false, -- on a flight path
        dead = false,
        ghost = false,
        inCombat = false,
        health = 100,
    },
}

--------------------------------------------------------------------------------
-- Clock and timers
--------------------------------------------------------------------------------

local timers = {}

local function AddTimer(delay, callback, interval, turns)
    local timer = { at = game.uptime + delay, callback = callback, interval = interval, turns = turns or math.huge }
    function timer:Cancel()
        self.turns = 0
    end
    timers[#timers + 1] = timer
    return timer
end

--- Position of the next timer that is due by `limit`, or nil.
local function NextTimer(limit)
    local position
    for i, timer in ipairs(timers) do
        if timer.at <= limit and (not position or timer.at < timers[position].at) then
            position = i
        end
    end
    return position
end

--- Lets `seconds` go by, calling every timer at its moment.
function game.advance(seconds)
    local target = game.uptime + seconds
    local position = NextTimer(target)
    while position do
        local timer = timers[position]
        game.now, game.uptime = game.now + timer.at - game.uptime, timer.at
        timer.turns = timer.turns - 1
        if timer.interval and timer.turns > 0 then
            timer.at = timer.at + timer.interval
        else
            table.remove(timers, position)
        end
        if timer.turns >= 0 then
            timer.callback()
        end
        position = NextTimer(target)
    end
    game.now, game.uptime = game.now + target - game.uptime, target
end

_G.C_Timer = {
    After = function(delay, callback)
        AddTimer(delay, callback)
    end,
    NewTicker = function(interval, callback, turns)
        return AddTimer(interval, callback, interval, turns)
    end,
}

function _G.time()
    return math.floor(game.now)
end

_G.GetServerTime = _G.time

function _G.GetTime()
    return game.uptime
end

--------------------------------------------------------------------------------
-- Packing
--------------------------------------------------------------------------------
-- As the client: each function takes what the other one gives, and refuses anything else with an error or with nothing.

local PACKED = "packed:"

local function Write(value)
    if type(value) ~= "table" then
        return type(value) == "string" and ("%q"):format(value) or tostring(value)
    end
    local parts = {}
    for key, item in pairs(value) do
        parts[#parts + 1] = "[" .. Write(key) .. "]=" .. Write(item)
    end
    return "{" .. table.concat(parts, ",") .. "}"
end

_G.C_EncodingUtil = {
    SerializeCBOR = Write,
    DeserializeCBOR = function(source)
        return assert(loadstring("return " .. source))()
    end,
    CompressString = function(source)
        return PACKED .. source
    end,
    DecompressString = function(source)
        return source:sub(1, #PACKED) == PACKED and source:sub(#PACKED + 1) or nil
    end,
    EncodeBase64 = function(source)
        return (source:gsub(".", function(character)
            return ("%02x"):format(character:byte())
        end))
    end,
    DecodeBase64 = function(source)
        if #source % 2 == 1 or source:find("[^%x]") then
            return nil
        end
        return (source:gsub("..", function(code)
            return string.char(tonumber(code, 16))
        end))
    end,
}

-- In UTC, so that a test gives the same result on every machine.
local formatDate = os.date
function _G.date(format, moment)
    return formatDate("!" .. (format or "%c"), moment or _G.time())
end

--------------------------------------------------------------------------------
-- Events
--------------------------------------------------------------------------------

local errors = {}

--- What the addon hands its errors to. A test fails if one is left here.
function _G.geterrorhandler()
    return function(problem)
        errors[#errors + 1] = tostring(problem)
    end
end

--- Returns the errors the addon reported, and forgets them.
function game.takeErrors()
    local taken = errors
    errors = {}
    return taken
end

--- The one of the game hands its arguments to the function, unlike the one of Lua 5.1.
local callProtected = xpcall
function _G.xpcall(run, onError, ...)
    local count, arguments = select("#", ...), { ... }
    return callProtected(function()
        return run(unpack(arguments, 1, count))
    end, onError)
end

local frames = {}

--- Sends an event to every frame that registered it.
function game.fire(event, ...)
    for _, frame in ipairs(frames) do
        if frame.events[event] and frame.onEvent then
            frame.onEvent(frame, event, ...)
        end
    end
end

--- Logs the character out: the addon hears about it, and nothing of it keeps running. The saved variables stay.
function game.logout()
    game.fire("PLAYER_LOGOUT")
    frames, timers = {}, {}
end

function _G.CreateFrame()
    local frame = { events = {} }
    function frame:RegisterEvent(event)
        self.events[event] = true
    end
    function frame:UnregisterAllEvents()
        self.events = {}
    end
    function frame:SetScript(script, handler)
        if script == "OnEvent" then
            self.onEvent = handler
        end
    end
    frames[#frames + 1] = frame
    return frame
end

--------------------------------------------------------------------------------
-- Client and player
--------------------------------------------------------------------------------

_G.WOW_PROJECT_MAINLINE = MAINLINE_PROJECT
_G.WOW_PROJECT_ID = MAINLINE_PROJECT
_G.SlashCmdList = {}
_G.DEFAULT_CHAT_FRAME = {
    AddMessage = function(_, text)
        game.chat[#game.chat + 1] = text
    end,
}

function _G.GetBuildInfo()
    return "0.0.0", "0", "", game.interface
end

function _G.GetLocale()
    return game.locale
end

function _G.wipe(list)
    for key in pairs(list) do
        list[key] = nil
    end
    return list
end

function _G.strtrim(text)
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

--- Makes a function of the game that answers with the current value of a field of the player.
local function PlayerField(field)
    return function()
        return game.player[field]
    end
end

_G.UnitLevel = PlayerField("level")
_G.UnitXP = PlayerField("xp")
_G.UnitXPMax = PlayerField("maxXP")
_G.UnitGUID = PlayerField("guid")
_G.UnitFactionGroup = PlayerField("faction")
_G.UnitIsGhost = PlayerField("ghost")
_G.InCombatLockdown = PlayerField("inCombat")
_G.UnitAffectingCombat = PlayerField("inCombat")
_G.UnitHealth = PlayerField("health")
_G.GetNormalizedRealmName = PlayerField("realm")
_G.IsResting = PlayerField("resting")
_G.IsSwimming = PlayerField("swimming")
_G.IsSubmerged = PlayerField("submerged")
_G.IsFalling = PlayerField("falling")
_G.IsPlayerMoving = PlayerField("moving")
_G.IsMounted = PlayerField("mounted")
_G.IsStealthed = PlayerField("stealthed")

--- How fast the player goes now, and the most on foot, flying and swimming.
function _G.GetUnitSpeed()
    local player = game.player
    return player.moving and player.speed or 0, player.speed, player.speed, player.speed
end

_G.IsFlying = PlayerField("flying")
_G.UnitOnTaxi = PlayerField("onTaxi")

--- The bars of the client, in milliseconds. A place without one answers UNKNOWN.
function _G.GetMirrorTimerInfo(index)
    local breath = game.player.breath
    if index ~= 2 or not breath then
        return "UNKNOWN", 0, 0, 0, 0, "", 0
    end
    return "BREATH", breath.left * 1000, breath.whole * 1000, -1, 0, "Breath", 0
end

function _G.GetMirrorTimerProgress(timer)
    local breath = game.player.breath
    return timer == "BREATH" and breath and breath.left * 1000 or nil
end

function _G.UnitName()
    return game.player.name, game.player.surname
end

function _G.UnitClass()
    return game.player.class, game.player.class
end

function _G.UnitRace()
    return game.player.race, game.player.race
end

--- The game answers nil, not 0, when the character is not rested.
function _G.GetXPExhaustion()
    return game.player.rested > 0 and game.player.rested or nil
end

function _G.GetMaxLevelForPlayerExpansion()
    return game.maxLevel
end

function _G.IsInInstance()
    return game.inInstance, game.instanceType
end

--- The answer comes later, with the TIME_PLAYED_MSG event, which a test fires itself.
function _G.RequestTimePlayed() end

function _G.UnitHealthMax()
    return 100
end

function _G.UnitIsDead(unit)
    if unit == "target" then
        return game.target ~= nil and game.target.dead
    end
    return game.player.dead
end

--- Whether there is a target.
function _G.UnitExists()
    return game.target ~= nil
end

_G.UnitCanAttack = _G.UnitExists

function _G.UnitPowerType()
    return 0, "MANA"
end

function _G.UnitPowerMax()
    return 100
end

function _G.UnitStat()
    return 10, 10
end

--------------------------------------------------------------------------------
-- What the addons cost
--------------------------------------------------------------------------------

_G.C_AddOnProfiler = {
    IsEnabled = function()
        return game.cost ~= nil
    end,
    GetApplicationMetric = function(metric)
        return game.cost.application[metric] or 0
    end,
    GetOverallMetric = function(metric)
        return game.cost.addons[metric] or 0
    end,
    GetAddOnMetric = function(name, metric)
        return name == "Levelkin" and game.cost.addon[metric] or 0
    end,
}

local countedKilobytes = 0 -- the memory is only known after asking the game to count it

function _G.UpdateAddOnMemoryUsage()
    countedKilobytes = game.cost.kilobytes
end

function _G.GetAddOnMemoryUsage(name)
    return name == "Levelkin" and countedKilobytes or 0
end

--------------------------------------------------------------------------------
-- Battle.net
--------------------------------------------------------------------------------

function _G.BNGetNumFriends()
    return #game.friends
end

_G.Enum = {
    AddOnProfilerMetric = { SessionAverageTime = 0, PeakTime = 4, CountTimeOver5Ms = 6, CountTimeOver50Ms = 8 },
    SendAddonMessageResult = {
        Success = 0,
        AddonMessageThrottle = 3,
        ChannelThrottle = 8,
        GeneralError = 9,
        AddOnMessageLockdown = 11,
        TargetOffline = 12,
    },
}

_G.C_ChatInfo = {
    RegisterAddonMessagePrefix = function() end,
    InChatMessagingLockdown = function()
        return game.messagesBlocked
    end,
}

_G.C_BattleNet = {
    GetFriendNumGameAccounts = function()
        return 1
    end,
    GetFriendGameAccountInfo = function(position)
        local friend = game.friends[position]
        return {
            gameAccountID = friend.id,
            characterName = friend.name,
            realmName = friend.realm,
            isOnline = true,
            clientProgram = "WoW",
        }
    end,
    SendGameData = function(target, prefix, text)
        if game.sendResult == "Success" then
            game.sent[#game.sent + 1] = { target = target, prefix = prefix, text = text }
        end
        return _G.Enum.SendAddonMessageResult[game.sendResult]
    end,
}

-- The game has none of these, so code that uses one must fail here too.
for _, name in ipairs({ "debug", "dofile", "io", "loadfile", "module", "os", "package", "require" }) do
    _G[name] = nil
end

return game
