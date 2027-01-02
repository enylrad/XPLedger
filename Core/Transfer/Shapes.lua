--[[----------------------------------------------------------------------------
    XPLedger - Shapes of what is exported
    What a character and its records may hold in the text of Core\Transfer.lua,
    field by field. Anything else is left out, both when it goes out and when it
    comes in: the text may be damaged, or written by somebody else to do harm.

    A shape is a function that returns what it takes of a value, or nil. The
    meaning of each field is in the module that saves it.
------------------------------------------------------------------------------]]

local _, ns = ...

local Transfer = ns:NewModule("Transfer")

local MAX_TEXT_LENGTH = 200 -- bytes: no name of the game is that long
local MAX_TIME = 4102444800 -- the year 2100. The game fails to write a date that is much later
local MAX_LEVEL = 200
local MAX_AMOUNT = 1e12
local MAX_ENTRIES = 1000 -- of a map. Stats keeps fewer of each
local MAX_SAMPLES = 3000 -- as History
local LAST_WEEKDAY, LAST_HOUR = 7, 23

--------------------------------------------------------------------------------
-- Kinds of shapes
--------------------------------------------------------------------------------

local function Number(lowest, highest)
    return function(value)
        -- What is not a number, such as 0/0, is in no range.
        return type(value) == "number" and value >= lowest and value <= highest and value or nil
    end
end

local function Integer(lowest, highest)
    local isInRange = Number(lowest, highest)
    return function(value)
        return isInRange(value) and value % 1 == 0 and value or nil
    end
end

--- A text of the game. One with a | could draw an image or a link where it is shown.
local function Text(value)
    local isText = type(value) == "string" and #value <= MAX_TEXT_LENGTH and not value:find("[|%c]")
    return isText and value or nil
end

local function Flag(value)
    return value == true or nil
end

local function OneOf(words)
    local known = {}
    for _, word in pairs(words) do
        known[word] = word
    end
    return function(value)
        return value ~= nil and known[value] or nil
    end
end

--- What is counted: nothing until it is there.
local function Count(value)
    return Number(0, MAX_AMOUNT)(value) or 0
end

--- A table with these fields, or nil if one of `needed` is missing.
local function Fields(shapes, needed)
    return function(value)
        if type(value) ~= "table" then
            return nil
        end
        local result = {}
        for field, shape in pairs(shapes) do
            result[field] = shape(value[field])
        end
        for _, field in ipairs(needed or {}) do
            if result[field] == nil then
                return nil
            end
        end
        return result
    end
end

local function Map(keyShape, valueShape)
    return function(value)
        local result, count = {}, 0
        for key, entry in pairs(type(value) == "table" and value or {}) do
            local cleanKey, cleanEntry = keyShape(key), valueShape(entry)
            if cleanKey ~= nil and cleanEntry ~= nil and count < MAX_ENTRIES then
                result[cleanKey] = cleanEntry
                count = count + 1
            end
        end
        return result
    end
end

local function List(shape, max)
    return function(value)
        local result = {}
        for _, entry in ipairs(type(value) == "table" and value or {}) do
            if #result < max then
                result[#result + 1] = shape(entry)
            end
        end
        return result
    end
end

--------------------------------------------------------------------------------
-- What a character holds
--------------------------------------------------------------------------------

local Time = Number(0, MAX_TIME)
local Amount = Number(0, MAX_AMOUNT)
local Level = Integer(1, MAX_LEVEL)
local Source = OneOf(ns.Sources.SOURCES)
local BySource = Map(Source, Amount)
local ByContext = Map(OneOf(ns.Sources.CONTEXTS), Amount)

local function DayKey(value)
    return type(value) == "string" and value:match("^%d%d%d%d%-%d%d%-%d%d$")
end

--- The two lists of the progress go together, and in order.
local function Samples(value)
    local times, values = {}, {}
    local savedTimes = type(value) == "table" and type(value.t) == "table" and value.t or {}
    local savedValues = type(value) == "table" and type(value.v) == "table" and value.v or {}
    local isProgress = Number(1, MAX_LEVEL + 1)
    for i, moment in ipairs(savedTimes) do
        local isNext = Time(moment) and moment >= (times[#times] or 0)
        if isNext and isProgress(savedValues[i]) and #times < MAX_SAMPLES then
            times[#times + 1], values[#values + 1] = moment, savedValues[i]
        end
    end
    return { t = times, v = values }
end

local LevelEntry = Fields({
    startedAt = Time,
    endedAt = Time,
    playedStart = Time,
    playedEnd = Time,
    partial = Flag,
    xp = Count,
    kills = Count,
    quests = Count,
    rested = Count,
    sources = BySource,
    contexts = ByContext,
})

local Run = Fields({
    instanceID = Integer(0, MAX_AMOUNT),
    name = Text,
    kind = OneOf(ns.Runs.KINDS),
    difficulty = Text,
    level = Level,
    startedAt = Time,
    endedAt = Time,
    xp = Count,
    kills = Count,
    quests = Count,
    completed = Flag,
}, { "startedAt", "endedAt" })

local Session = Fields({
    startedAt = Time,
    endedAt = Time,
    active = Count,
    xp = Count,
    levels = Count,
    rate = Amount,
    source = Source,
    runs = Count,
}, { "startedAt", "endedAt" })

local Totals = Fields({ xp = Count, kills = Count, quests = Count, sources = BySource, contexts = ByContext })
local Period = Fields({ xp = Count, active = Count })
local Quest = Fields({ id = Amount, title = Text, xp = Amount, level = Level, at = Time }, { "id", "xp" })

local Stats = Fields({
    weekday = Map(Integer(1, LAST_WEEKDAY), Period),
    hour = Map(Integer(0, LAST_HOUR), Period),
    days = Map(DayKey, Amount),
    zones = Map(Text, Fields({ xp = Count, kills = Count, quests = Count, active = Count })),
    mobs = Map(Text, Fields({ kills = Count, xp = Count })),
    quests = List(Quest, ns.Database.MAX_QUESTS),
    biggestGain = Fields({ amount = Amount, source = Source, level = Level, at = Time }, { "amount" }),
    deaths = Count,
    deathLevels = Map(Level, Amount),
})

--- A character. What only its next login can tell, such as the session that is open, is not in it.
Transfer.CleanCharacter = Fields({
    guid = Text,
    name = Text,
    surname = Text,
    realm = Text,
    class = Text,
    race = Text,
    faction = Text,
    flavor = Text,
    level = Level,
    firstSeen = Time,
    lastSeen = Time,
    played = Time,
    playedAt = Time,
    levels = Map(Level, LevelEntry),
    totals = Totals,
    samples = Samples,
    runs = List(Run, ns.Database.MAX_RUNS),
    sessions = List(Session, ns.Database.MAX_SESSIONS),
    stats = Stats,
    goal = Fields({ level = Level, deadline = Time, setAt = Time, reachedAt = Time }, { "level" }),
    deathCount = Amount,
    restedXP = Amount,
    restedMax = Amount,
    restedAt = Time,
    isResting = Flag,
    atMaxLevel = Flag,
}, { "name", "realm", "level" })

local Best = Fields({ value = Amount, key = Text, at = Time, name = Text }, { "value", "key" })

--- The records of the account, see Records.
Transfer.CleanRecords = Fields({
    levels = Map(Level, Best),
    sessionRate = Best,
    bestHour = Best,
    biggestGain = Best,
    bestRun = Best,
})
