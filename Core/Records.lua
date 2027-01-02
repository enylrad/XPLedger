--[[----------------------------------------------------------------------------
    Levelkin - Records
    Account-wide personal bests, which the records page shows, plus a
    milestone message every 10 levels and another one at the level cap. Nothing tells that one was beaten: most
    of them grow with the level, so they would do it all the time.

    LevelkinDB.records = {
        levels      = { [level] = { value = played, key, at } },  fastest level
        sessionRate = { value, key, at }    best XP/hour of a session
        bestHour    = { value, key, at }    most XP gained in 60 minutes
        biggestGain = { value, key, at }    largest single gain
        bestRun     = { value, key, at, name }  best run by XP/hour
    }
    `key` is the character that holds the record.
------------------------------------------------------------------------------]]

local _, ns = ...

local Records = ns:NewModule("Records")

-- Order and locale keys of the global records, also used by the UI.
Records.KINDS = { "sessionRate", "bestHour", "biggestGain", "bestRun" }

local MIN_SESSION_ACTIVE = 1800 -- seconds of play before a session rate counts
local MIN_RUN_DURATION = 300
local CHECK_THROTTLE = 30
local LEVEL_CHECK_DELAY = 6 -- waits for the refined /played after a ding
local MILESTONE_STEP = 10

--------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------

local function Store()
    local records = ns.db.records
    records.levels = records.levels or {}
    return records
end

local function IsBetter(current, value, lowerIsBetter)
    return not current or (lowerIsBetter and value < current.value) or (not lowerIsBetter and value > current.value)
end

--- Saves `value` as the record of `kind` when it beats the current one.
--- Lower is better when `lowerIsBetter` is set.
local function Submit(container, kind, value, lowerIsBetter, extra)
    if not IsBetter(container[kind], value, lowerIsBetter) then
        return
    end
    local entry = { value = value, key = ns.charKey, at = time() }
    for field, data in pairs(extra or {}) do
        entry[field] = data
    end
    container[kind] = entry
end

--------------------------------------------------------------------------------
-- Checks
--------------------------------------------------------------------------------

function Records:CheckLevel(level)
    local entry = ns.char.levels[level]
    if not entry or entry.partial or not entry.playedEnd then
        return
    end
    local played = ns.History:GetLevelPlayed(ns.char, level)
    if played and played > 0 then
        Submit(Store().levels, level, played, true)
    end
end

function Records:CheckSession()
    local tracker = ns.Tracker
    local rate, active = tracker:GetSessionRate()
    if rate and active >= MIN_SESSION_ACTIVE then
        Submit(Store(), "sessionRate", rate)
    end

    if time() - tracker:GetSession().startedAt >= ns.HOUR then
        local _, _, xp = tracker:GetWindowRate(ns.HOUR)
        if xp and xp > 0 then
            Submit(Store(), "bestHour", xp)
        end
    end
end

function Records:CheckGain(gain)
    if gain.action then
        Submit(Store(), "biggestGain", gain.action)
    end
    local now = GetTime()
    if not self.lastCheck or now - self.lastCheck >= CHECK_THROTTLE then
        self.lastCheck = now
        self:CheckSession()
    end
end

function Records:CheckRun(run)
    if ns.Runs:GetDuration(run) < MIN_RUN_DURATION then
        return
    end
    local rate = ns.Runs:GetRate(run)
    if rate then
        Submit(Store(), "bestRun", rate, false, { name = run.name })
    end
end

function Records:CheckMilestone(level)
    if level % MILESTONE_STEP ~= 0 or ns.settings.alerts.milestones == false then
        return
    end
    local played = ns.History:GetPlayedNow() or ns.char.played
    ns:Print(ns.L["MILESTONE"]:format(level, ns.FormatDuration(played)))
end

--- The bar goes away at the level cap, so the player is told how to reach the history from then on.
function Records:CheckLevelCap(level)
    if level == ns.Compat.GetMaxLevel() then
        ns:Print(ns.L["LEVEL_CAP_REACHED"])
    end
end

--------------------------------------------------------------------------------
-- Queries
--------------------------------------------------------------------------------

--- Returns the record table (read only use).
function Records:Get()
    return Store()
end

--- Fastest level records as an array of { level, value, key, at }, the highest level first.
function Records:GetLevelRecords()
    local list = {}
    for level, entry in pairs(Store().levels) do
        list[#list + 1] = { level = level, value = entry.value, key = entry.key, at = entry.at }
    end
    table.sort(list, function(first, second)
        return first.level > second.level
    end)
    return list
end

--- Drops the records held by a character that was deleted or reset.
function Records:ForgetCharacter(key)
    local records = Store()
    for _, kind in ipairs(self.KINDS) do
        if records[kind] and records[kind].key == key then
            records[kind] = nil
        end
    end
    for level, entry in pairs(records.levels) do
        if entry.key == key then
            records.levels[level] = nil
        end
    end
end

--- Moves the records of a character to its new key: it was renamed or archived, or its surname or realm is known now.
function Records:RenameCharacter(oldKey, newKey)
    local records = Store()
    for _, kind in ipairs(self.KINDS) do
        if records[kind] and records[kind].key == oldKey then
            records[kind].key = newKey
        end
    end
    for _, entry in pairs(records.levels) do
        if entry.key == oldKey then
            entry.key = newKey
        end
    end
end

--- The records that some characters hold, in the shape of LevelkinDB.records.
--- @param characters table { [key] = anything }
function Records:GetHeldBy(characters)
    local records = Store()
    local held = { levels = {} }
    for _, kind in ipairs(self.KINDS) do
        if records[kind] and characters[records[kind].key] then
            held[kind] = records[kind]
        end
    end
    for level, entry in pairs(records.levels) do
        if characters[entry.key] then
            held.levels[level] = entry
        end
    end
    return held
end

--- Takes the records of a character that came from elsewhere, where they are better than the ones here.
--- @param others table|nil in the shape of LevelkinDB.records
--- @param otherKey string what the character is called in it
--- @param key string what it is called here
function Records:Add(others, otherKey, key)
    local records = Store()
    local function Take(from, into, kind, lowerIsBetter)
        local entry = from[kind]
        if entry and entry.key == otherKey and IsBetter(into[kind], entry.value, lowerIsBetter) then
            into[kind] = { value = entry.value, key = key, at = entry.at, name = entry.name }
        end
    end
    for _, kind in ipairs(others and self.KINDS or {}) do
        Take(others, records, kind)
    end
    for level in pairs(others and others.levels or {}) do
        Take(others.levels, records.levels, level, true)
    end
end

--------------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------------

function Records:OnInitialize()
    ns.db.records = type(ns.db.records) == "table" and ns.db.records or {}
end

function Records:OnLogin()
    ns:RegisterMessage(ns.MESSAGES.XP_GAINED, function(_, gain)
        self:CheckGain(gain)
    end)
    ns:RegisterMessage(ns.MESSAGES.RUN_FINISHED, function(_, run)
        self:CheckRun(run)
    end)
    ns:RegisterMessage(ns.MESSAGES.LEVEL_UP, function(_, oldLevel, newLevel)
        C_Timer.After(LEVEL_CHECK_DELAY, function()
            self:CheckLevel(oldLevel)
        end)
        self:CheckMilestone(newLevel)
        self:CheckLevelCap(newLevel)
    end)
    ns:RegisterMessage(ns.MESSAGES.DATA_RESET, function(_, key)
        self:ForgetCharacter(key)
    end)
end
