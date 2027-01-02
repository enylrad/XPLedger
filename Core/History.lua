--[[----------------------------------------------------------------------------
    XPLedger - History
    Persists the leveling history of each character:

      levels[n] = {
          startedAt, endedAt       epoch seconds (real time), may be nil
          playedStart, playedEnd   /played totals at the start and end of the level
          partial                  true when tracking started mid-level, so the
                                   xp/source figures do not cover the whole level
          xp, kills, quests, rested
          sources  = { [source]  = xp },
          contexts = { [context] = xp },
      }

    /played reports the time spent on the current level, so the played time of
    a level is exact even when the addon was installed mid-level.

    It also records "samples" (level + fraction over time) used by the graphs.
------------------------------------------------------------------------------]]

local _, ns = ...

local History = ns:NewModule("History")

local SAMPLE_INTERVAL = ns.MINUTE -- at most one sample per minute
local MAX_SAMPLES = 3000
local PLAYED_TIMEOUT = 5 -- seconds to wait for TIME_PLAYED_MSG
local LOGIN_PLAYED_DELAY = 4 -- seconds until the login burst is over (other addons request /played too)
local DING_PLAYED_DELAY = 1 -- seconds after a level up before asking the server for the exact figures
local DING_SUMMARY_DELAY = 1.5 -- lets the last gains of the level be committed
local RECENT_LEVELS = 5 -- levels averaged by the recent pace

local suppressedChatFrames = {}
local playedRequestPending = false

--------------------------------------------------------------------------------
-- Level records
--------------------------------------------------------------------------------

--- Returns the record of a level of the logged character, creating it if needed.
function History:EnsureLevel(level, partial)
    local levels = ns.char.levels
    local record = levels[level]
    if not record then
        record = {
            startedAt = time(),
            partial = partial or false,
            xp = 0,
            kills = 0,
            quests = 0,
            rested = 0,
            sources = {},
            contexts = {},
        }
        levels[level] = record
    end
    return record
end

--- The level cap is never tracked: no experience can be earned on it, so its
--- record would only show an endless level in progress.
local function IsTrackedLevel(level)
    return level < ns.Compat.GetMaxLevel()
end

--- Closes a level that ended without a regular level up (boosts, squishes).
local function CloseLevel(level)
    local record = ns.char.levels[level]
    if record and not record.playedEnd then
        record.endedAt = record.endedAt or time()
        record.playedEnd = History:GetPlayedNow()
        record.partial = true
    end
end

local function AddTo(map, key, amount)
    map[key] = (map[key] or 0) + amount
end

function History:OnExperienceGained(gain)
    local record = self:EnsureLevel(gain.level, true)
    local totals = ns.char.totals

    record.xp = record.xp + gain.amount
    record.rested = record.rested + (gain.rested or 0)
    AddTo(record.sources, gain.source, gain.amount)
    AddTo(record.contexts, gain.context, gain.amount)

    totals.xp = totals.xp + gain.amount
    AddTo(totals.sources, gain.source, gain.amount)
    AddTo(totals.contexts, gain.context, gain.amount)

    if gain.action and gain.source == "mob" then
        record.kills = record.kills + 1
        totals.kills = totals.kills + 1
    elseif gain.action and gain.source == "quest" then
        record.quests = record.quests + 1
        totals.quests = totals.quests + 1
    end

    self:AddSample()
end

function History:OnLevelUp(oldLevel, newLevel)
    local now = time()
    local finished = self:EnsureLevel(oldLevel, true)
    finished.endedAt = now
    finished.playedEnd = self:GetPlayedNow() or finished.playedEnd

    if IsTrackedLevel(newLevel) then
        local started = self:EnsureLevel(newLevel, false)
        started.startedAt = now
        started.partial = false
        started.playedStart = finished.playedEnd
    end

    ns.char.level = newLevel
    self:AddSample()

    -- Refine the played values with the exact figures from the server.
    C_Timer.After(DING_PLAYED_DELAY, function()
        self:RequestPlayed()
    end)

    if ns.settings.dingSummary then
        C_Timer.After(DING_SUMMARY_DELAY, function()
            self:PrintLevelSummary(oldLevel, newLevel)
        end)
    end
end

--------------------------------------------------------------------------------
-- Played time
--------------------------------------------------------------------------------

local function RestoreChatFrames()
    for i = 1, #suppressedChatFrames do
        pcall(suppressedChatFrames[i].RegisterEvent, suppressedChatFrames[i], "TIME_PLAYED_MSG")
    end
    wipe(suppressedChatFrames)
end

--- Asks the server for /played. When the silent option is on, chat frames stop
--- listening to the reply until it arrives so nothing is printed.
function History:RequestPlayed()
    if playedRequestPending or not RequestTimePlayed then
        return
    end
    playedRequestPending = true

    if ns.settings.silentPlayed then
        for i = 1, (NUM_CHAT_WINDOWS or 10) do
            local frame = _G["ChatFrame" .. i]
            if frame and frame.IsEventRegistered and frame:IsEventRegistered("TIME_PLAYED_MSG") then
                if pcall(frame.UnregisterEvent, frame, "TIME_PLAYED_MSG") then
                    suppressedChatFrames[#suppressedChatFrames + 1] = frame
                end
            end
        end
    end

    RequestTimePlayed()

    C_Timer.After(PLAYED_TIMEOUT, function()
        playedRequestPending = false
        RestoreChatFrames()
    end)
end

function History:OnTimePlayed(totalPlayed, levelPlayed)
    playedRequestPending = false
    -- Restore on the next frame so the chat frames skip this reply.
    C_Timer.After(0, RestoreChatFrames)

    totalPlayed = ns.SafeNumber(totalPlayed)
    levelPlayed = ns.SafeNumber(levelPlayed)
    if not totalPlayed or not levelPlayed then
        return
    end

    local char = ns.char
    char.played = totalPlayed
    char.playedAt = time()
    self.playedReadAt = GetTime()

    local _, _, level = ns.Tracker:GetSnapshot()
    level = level or char.level
    if not level then
        return
    end
    local playedStart = totalPlayed - levelPlayed
    if IsTrackedLevel(level) then
        self:EnsureLevel(level, true).playedStart = playedStart
    end

    -- The previous level ended exactly when this one started.
    local previous = char.levels[level - 1]
    if previous and previous.endedAt then
        previous.playedEnd = playedStart
    end
    ns:SendMessage(ns.MESSAGES.STATE_CHANGED)
end

--- Returns the current /played total, extrapolated since the last reading.
--- Nil until /played has been read during this login.
function History:GetPlayedNow()
    if not self.playedReadAt or not ns.char.played then
        return nil
    end
    return ns.char.played + (GetTime() - self.playedReadAt)
end

--- Returns the /played total of a character record, or nil. The one of the logged character goes on live.
function History:GetPlayed(record)
    return record == ns.char and self:GetPlayedNow() or record.played
end

--- Returns the played seconds of all the characters together, without the ones that never told theirs, or nil if none
--- did.
function History:GetAccountPlayed()
    local total
    for _, record in pairs(ns.db.characters) do
        local played = self:GetPlayed(record)
        total = played and (total or 0) + played or total
    end
    return total
end

--- Returns the played seconds spent on a level of a character record, or nil.
--- The in-progress level of the logged character is extrapolated live.
function History:GetLevelPlayed(record, level)
    local entry = record.levels and record.levels[level]
    if not entry or not entry.playedStart then
        return nil
    end
    if entry.playedEnd then
        return math.max(0, entry.playedEnd - entry.playedStart)
    end
    if record == ns.char and level == record.level then
        local now = self:GetPlayedNow()
        return now and math.max(0, now - entry.playedStart)
    end
    return nil
end

--- Returns aggregated leveling statistics of a character record.
function History:GetCharacterStats(record)
    local stats = { levels = {}, completed = 0, totalPlayed = 0 }
    for level in pairs(record.levels or {}) do
        stats.levels[#stats.levels + 1] = level
    end
    table.sort(stats.levels)

    for i = 1, #stats.levels do
        local level = stats.levels[i]
        local entry = record.levels[level]
        local played = self:GetLevelPlayed(record, level)
        if played and entry.playedEnd then
            stats.completed = stats.completed + 1
            stats.totalPlayed = stats.totalPlayed + played
            if not stats.fastest or played < stats.fastest.played then
                stats.fastest = { level = level, played = played }
            end
            if not stats.slowest or played > stats.slowest.played then
                stats.slowest = { level = level, played = played }
            end
        end
    end
    if stats.completed > 0 then
        stats.average = stats.totalPlayed / stats.completed
    end
    return stats
end

--- The levels that a record completed and whose time is known, in order, as { level, played }.
local function CompletedLevels(record)
    local completed = {}
    for level, entry in pairs(record.levels or {}) do
        local played = entry.playedEnd and History:GetLevelPlayed(record, level)
        if played then
            completed[#completed + 1] = { level = level, played = played }
        end
    end
    table.sort(completed, function(first, second)
        return first.level < second.level
    end)
    return completed
end

--- Average played of the `count` completed levels that end at the one in place `last`, or nil.
local function AveragePlayed(completed, last, count)
    local first = math.max(1, last - count + 1)
    local sum = 0
    for i = first, last do
        sum = sum + completed[i].played
    end
    return last >= first and sum / (last - first + 1) or nil
end

--- Recent pace of a record: the last completed level ({ level, played }),
--- the average played of the levels before it and the average of the last
--- `count` completed levels (5 by default). Any of them may be nil.
function History:GetRecentPace(record, count)
    count = count or RECENT_LEVELS
    local completed = CompletedLevels(record)
    return completed[#completed],
        AveragePlayed(completed, #completed - 1, count),
        AveragePlayed(completed, #completed, count)
end

--- Returns how many seconds more (negative: less) than the average of the five completed levels before it a level took.
--- Nil if it is not completed or is the first one.
function History:CompareWithAverage(record, level)
    local completed = CompletedLevels(record)
    for i, entry in ipairs(completed) do
        if entry.level == level then
            local average = AveragePlayed(completed, i - 1, RECENT_LEVELS)
            return average and entry.played - average
        end
    end
    return nil
end

--------------------------------------------------------------------------------
-- Samples (progress over time)
--------------------------------------------------------------------------------

--- Thins the oldest half of the samples by dropping every other point.
local function CompactSamples(samples)
    local times, values = samples.t, samples.v
    local half = math.floor(#times / 2)
    local newTimes, newValues = {}, {}
    for i = 1, #times do
        if i > half or i % 2 == 1 then
            newTimes[#newTimes + 1] = times[i]
            newValues[#newValues + 1] = values[i]
        end
    end
    samples.t, samples.v = newTimes, newValues
end

--- Records the current progress (level + fraction). Keeps at most one point
--- per SAMPLE_INTERVAL by moving the newest point while inside the interval.
function History:AddSample()
    local xp, maxXP, level = ns.Tracker:GetSnapshot()
    if not xp or not maxXP or not level or maxXP <= 0 then
        return
    end
    local samples = ns.char.samples
    local times, values = samples.t, samples.v
    local now = time()
    local value = level + xp / maxXP
    local count = #times

    if count >= 2 and now - times[count - 1] < SAMPLE_INTERVAL then
        times[count], values[count] = now, value
    else
        times[count + 1], values[count + 1] = now, value
    end
    if #samples.t > MAX_SAMPLES then
        CompactSamples(samples)
    end
end

--- Returns the progress (level + fraction) a record had at a moment, or the first one known after it. Without a
--- moment, the last one. Nil when none was noted.
function History:GetProgressAt(record, moment)
    local samples = record.samples
    local times, values = samples and samples.t or {}, samples and samples.v or {}
    for i = #times, 1, -1 do
        if not moment or times[i] <= moment then
            return values[i]
        end
    end
    return values[1]
end

--- Returns the part (0 to 1) that a record has done of its level, or nil if it is not known.
function History:GetLevelFraction(record)
    if record == ns.char then
        local xp, maxXP = ns.Tracker:GetSnapshot()
        return xp and maxXP and maxXP > 0 and xp / maxXP or nil
    end
    local samples = type(record.samples) == "table" and record.samples
    local values = samples and samples.v
    local progress = values and ns.SafeNumber(values[#values])
    if not progress or not record.level or math.floor(progress) ~= record.level then
        return nil
    end
    return progress - record.level
end

--------------------------------------------------------------------------------
-- Level up summary
--------------------------------------------------------------------------------

local function TopEntry(map)
    local bestKey, bestValue, total = nil, 0, 0
    for key, value in pairs(map or {}) do
        total = total + value
        if value > bestValue then
            bestKey, bestValue = key, value
        end
    end
    return bestKey, bestValue, total
end

--- Returns the source that gave the most experience on a level entry and its
--- share of the level (0-1), or nil when nothing was recorded.
function History:GetTopSource(entry)
    local source, amount, total = TopEntry(entry and entry.sources)
    if source and total > 0 then
        return source, amount / total
    end
    return nil
end

--- Returns the played seconds of a level that the logged character finished, and how many less they are than the ones
--- of the level before (negative: it took longer). Each one is nil when it is not known.
function History:CompareLevel(level)
    local played = self:GetLevelPlayed(ns.char, level)
    local before = self:GetLevelPlayed(ns.char, level - 1)
    return played, played and before and before - played
end

function History:PrintLevelSummary(oldLevel, newLevel)
    local L = ns.L
    local record = ns.char.levels[oldLevel]
    if not record then
        return
    end
    local played = self:GetLevelPlayed(ns.char, oldLevel)
    local realTime = (not record.partial and record.startedAt and record.endedAt)
            and (record.endedAt - record.startedAt)
        or nil
    ns:Print(L["DING_SUMMARY"], newLevel, ns.FormatDuration(played), ns.FormatDuration(realTime))

    local source, share = self:GetTopSource(record)
    local context = TopEntry(record.contexts)
    if source then
        ns:Print(
            L["DING_MAIN_SOURCE"],
            L["SOURCE_" .. source],
            ns.Percent(share),
            L["CONTEXT_" .. (context or "world")]
        )
    end
end

--------------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------------

function History:OnLogin()
    local xp, _, level = ns.Tracker:GetSnapshot()
    if level and IsTrackedLevel(level) then
        self:EnsureLevel(level, (xp or 0) > 0)
        self:AddSample()
    elseif level then
        -- The cap may have been higher at another login (a trial account has a
        -- lower one). Drop the record opened then if it never held real data.
        local record = ns.char.levels[level]
        if record and not record.playedEnd and (record.xp or 0) == 0 then
            ns.char.levels[level] = nil
        end
    end

    ns:RegisterMessage(ns.MESSAGES.XP_GAINED, function(_, gain)
        self:OnExperienceGained(gain)
    end)
    ns:RegisterMessage(ns.MESSAGES.LEVEL_UP, function(_, oldLevel, newLevel)
        self:OnLevelUp(oldLevel, newLevel)
    end)
    ns:RegisterMessage(ns.MESSAGES.LEVEL_CHANGED, function(_, oldLevel, newLevel)
        CloseLevel(oldLevel)
        ns.char.level = newLevel
        if IsTrackedLevel(newLevel) then
            self:EnsureLevel(newLevel, true)
        end
    end)
    ns:RegisterMessage(ns.MESSAGES.DATA_RESET, function(_, key)
        if key == ns.charKey then
            local currentXP, _, current = ns.Tracker:GetSnapshot()
            if current and IsTrackedLevel(current) then
                self:EnsureLevel(current, (currentXP or 0) > 0)
            end
        end
    end)

    ns:RegisterEvent("TIME_PLAYED_MSG", function(_, total, thisLevel)
        self:OnTimePlayed(total, thisLevel)
    end)
    ns:RegisterEvent("PLAYER_LOGOUT", function()
        ns.char.lastSeen = time()
        local played = self:GetPlayedNow()
        if played then
            ns.char.played = played
            ns.char.playedAt = time()
        end
        self:AddSample()
    end)

    C_Timer.After(LOGIN_PLAYED_DELAY, function()
        self:RequestPlayed()
    end)
end
