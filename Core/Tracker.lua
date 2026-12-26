--[[----------------------------------------------------------------------------
    XPLedger - Tracker
    Turns PLAYER_XP_UPDATE snapshots into individual experience gains and
    computes the experience rate and the time left to level up.

    Flow of a gain:
      1. PLAYER_XP_UPDATE  -> the delta against the previous snapshot is
         computed (level rollovers are split per level) and queued. Of a
         split gain, only the first part carries `action`, the experience of
         the whole kill or quest, so whoever counts them counts it once.
      2. After a short delay the Sources module classifies the queued gain
         using the hints collected around it (kill message, quest turn-in...).
      3. The gain is committed to the session and broadcast as XPL_XP_GAINED
         so History and the UI can consume it.

    Session record (persisted in the character record so it survives /reload):
      startedAt, lastUpdate, lastGainAt   epoch seconds
      startLevel                          level when the session started
      xp, kills, quests                   totals of the session
      activeTime                          seconds counted as playing (idle gaps clipped)
      gains = { t = {}, a = {} }          timeline of gains (epoch seconds, amount)
      sources, contexts                   xp per source / activity bucket
      recentKills, recentQuests           last amounts, for "kills to level"
------------------------------------------------------------------------------]]

local _, ns = ...

local Tracker = ns:NewModule("Tracker")
local Compat = ns.Compat

-- A session survives a /reload or a quick relog if it was updated this recently.
local SESSION_RESUME_SECONDS = 180
-- Minimum active time before a rate is considered meaningful.
local MIN_ACTIVE_SECONDS = 45
-- Hard caps that keep the saved variables small.
local MAX_SESSION_GAINS = 4000
local MAX_RECENT_AMOUNTS = 25
-- Gains dropped together, the oldest ones, when the list is full.
local DROPPED_GAINS = MAX_SESSION_GAINS / 4
-- Level jumps larger than this are treated as a boost, not as earned experience.
local MAX_NATURAL_LEVEL_JUMP = 3
-- Delay that lets source hints (chat messages, quest events) arrive.
local CLASSIFY_DELAY = 0.5
-- A timer may fire this much early.
local TIMER_MARGIN = 0.05
-- UnitLevel reports the new level this long after PLAYER_LEVEL_UP, and after the bar rolls over.
local LEVEL_UP_DELAY = 0.2
local ROLLOVER_DELAY = 0.3
-- Seconds between two notes that the session is alive.
local KEEP_ALIVE_INTERVAL = 10

local snapshot = {} -- last known xp, maxXP, level and rested pool
local pendingGains = {} -- gains waiting for classification
local pendingLevel -- level announced by PLAYER_LEVEL_UP, before UnitLevel updates

--------------------------------------------------------------------------------
-- Time played
--------------------------------------------------------------------------------

local function GetIdleThreshold()
    return ns.settings.afkThreshold * ns.MINUTE
end

local function GetTimeSinceGain(session)
    return time() - (session.lastGainAt or session.startedAt)
end

--- The part of the seconds between two gains that counts as played: up to the idle threshold.
function Tracker.CountActive(seconds)
    return ns.Clamp(seconds, 0, GetIdleThreshold())
end

--- Seconds played in the session that is going on, with the ones since its last gain.
function Tracker.GetActiveTime(session)
    return (session.activeTime or 0) + Tracker.CountActive(GetTimeSinceGain(session))
end

--------------------------------------------------------------------------------
-- Session management
--------------------------------------------------------------------------------

local function NewSession(now)
    return {
        startedAt = now,
        startLevel = ns.SafeNumber(UnitLevel("player")),
        lastUpdate = now,
        lastGainAt = now,
        xp = 0,
        kills = 0,
        quests = 0,
        activeTime = 0,
        gains = { t = {}, a = {} },
        sources = {},
        contexts = {},
        recentKills = {},
        recentQuests = {},
    }
end

--- Binds the session stored in the character record, starting a new one when
--- the stored session is stale (a real logout rather than a /reload).
function Tracker:BindSession()
    local now = time()
    local session = ns.char.session
    if
        type(session) ~= "table"
        or not session.startedAt
        or now - (session.lastUpdate or 0) > SESSION_RESUME_SECONDS
    then
        -- Kept for the session summary of the previous login.
        if type(session) == "table" and session.startedAt then
            self.previousSession = session
        end
        session = NewSession(now)
        ns.char.session = session
    end
    self.session = session
end

--- Returns the active session table.
function Tracker:GetSession()
    return self.session
end

--------------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------------

function Tracker:OnLogin()
    self:BindSession()
    self:TakeSnapshot()

    ns:RegisterEvent("PLAYER_XP_UPDATE", function(_, unit)
        if unit == nil or unit == "player" then
            self:OnExperienceChanged()
        end
    end)
    ns:RegisterEvent("PLAYER_LEVEL_UP", function(_, newLevel)
        pendingLevel = ns.SafeNumber(newLevel)
        -- UnitLevel may still report the old level inside this event.
        C_Timer.After(LEVEL_UP_DELAY, function()
            self:OnExperienceChanged()
        end)
    end)
    ns:RegisterEvent("UPDATE_EXHAUSTION", function()
        snapshot.rested = Compat.GetRestedExperience()
        ns:SendMessage("XPL_STATE_CHANGED")
    end)
    ns:RegisterEvent("PLAYER_UPDATE_RESTING", function()
        ns:SendMessage("XPL_STATE_CHANGED")
    end)
    ns:RegisterEvent("ENABLE_XP_GAIN", function()
        ns:SendMessage("XPL_STATE_CHANGED")
    end)
    ns:RegisterEvent("DISABLE_XP_GAIN", function()
        ns:SendMessage("XPL_STATE_CHANGED")
    end)
    -- Combat restrictions may hide values temporarily; resync when they end.
    ns:RegisterEvent("PLAYER_REGEN_ENABLED", function()
        if not snapshot.xp then
            self:TakeSnapshot()
        end
    end)

    ns:RegisterEvent("PLAYER_LOGOUT", function()
        self.session.lastUpdate = time()
    end)

    ns:RegisterMessage("XPL_DATA_RESET", function(_, key)
        if key == ns.charKey then
            self:BindSession()
            self:TakeSnapshot()
        end
    end)

    -- Heartbeat: refreshes time based displays and keeps the session alive.
    local elapsed = 0
    C_Timer.NewTicker(1, function()
        elapsed = elapsed + 1
        if elapsed % KEEP_ALIVE_INTERVAL == 0 then
            self.session.lastUpdate = time()
        end
        ns:SendMessage("XPL_TICK")
    end)
end

--------------------------------------------------------------------------------
-- Gain detection
--------------------------------------------------------------------------------

--- Stores the current experience values as the comparison baseline.
function Tracker:TakeSnapshot()
    local xp, maxXP, level = Compat.GetPlayerExperience()
    snapshot.xp, snapshot.maxXP, snapshot.level = xp, maxXP, level
    snapshot.rested = Compat.GetRestedExperience()
end

--- Returns the last known experience values: xp, maxXP, level.
function Tracker:GetSnapshot()
    return snapshot.xp, snapshot.maxXP, snapshot.level
end

--- Queues a gain and returns it. `action` is the experience of the whole kill or quest when `amount` is only the
--- part of the old level, and `firstPart` is that gain when this one is the rest of it.
local function QueueGain(amount, level, restedUsed, action, firstPart)
    local gain = {
        amount = amount,
        action = not firstPart and (action or amount) or nil,
        firstPart = firstPart,
        level = level,
        time = time(),
        clock = GetTime(),
        rested = restedUsed or 0,
        context = Compat.GetActivityContext(),
        inCombat = Compat.InCombat(),
        inPetBattle = Compat.InPetBattle(),
        zone = ns.SafeString(GetRealZoneText and GetRealZoneText()),
    }
    pendingGains[#pendingGains + 1] = gain
    C_Timer.After(CLASSIFY_DELAY, function()
        Tracker:FlushPendingGains()
    end)
    return gain
end

--- Handles a change of the player's experience or level.
function Tracker:OnExperienceChanged()
    local xp, maxXP, level = Compat.GetPlayerExperience()
    if not xp or not maxXP or not level then
        return -- secret values: keep the old snapshot and retry on the next update
    end
    if pendingLevel and pendingLevel > level and xp < (snapshot.xp or 0) then
        level = pendingLevel -- the xp bar already rolled over but UnitLevel lags
    end

    local oldXP, oldMax, oldLevel = snapshot.xp, snapshot.maxXP, snapshot.level
    local rested = Compat.GetRestedExperience()
    local restedUsed = math.max(0, (snapshot.rested or rested) - rested)

    if not oldXP or not oldLevel then
        self:TakeSnapshot()
        return
    end

    -- The xp bar can roll over a moment before UnitLevel reports the new level.
    -- Keep the old snapshot and look again shortly, otherwise the remainder of
    -- the old level would be computed from the wrong baseline.
    if level == oldLevel and xp < oldXP and not self.rolloverRetry then
        self.rolloverRetry = true
        C_Timer.After(ROLLOVER_DELAY, function()
            self:OnExperienceChanged()
        end)
        return
    end
    self.rolloverRetry = nil

    if level == oldLevel then
        local delta = xp - oldXP
        if delta > 0 then
            QueueGain(delta, level, restedUsed)
        end
    elseif level > oldLevel and level - oldLevel <= MAX_NATURAL_LEVEL_JUMP then
        -- Split the gain: the rest of the old level, then the new level progress.
        local remainder = math.max(0, (oldMax or 0) - oldXP)
        local firstPart
        if remainder > 0 then
            firstPart = QueueGain(remainder, oldLevel, restedUsed, remainder + xp)
        end
        for reached = oldLevel + 1, level do
            ns:SendMessage("XPL_LEVEL_UP", reached - 1, reached)
        end
        if xp > 0 then
            QueueGain(xp, level, 0, nil, firstPart)
        end
    elseif level ~= oldLevel then
        -- Boosts, level squishes or any jump we cannot explain: just resync.
        ns:SendMessage("XPL_LEVEL_CHANGED", oldLevel, level)
    end

    if level >= (pendingLevel or 0) then
        pendingLevel = nil
    end
    snapshot.xp, snapshot.maxXP, snapshot.level, snapshot.rested = xp, maxXP, level, rested
    ns:SendMessage("XPL_STATE_CHANGED")
end

--- Classifies and commits the gains whose hint window has elapsed.
function Tracker:FlushPendingGains()
    local now = GetTime()
    local remaining = {}
    for i = 1, #pendingGains do
        local gain = pendingGains[i]
        if now - gain.clock >= CLASSIFY_DELAY - TIMER_MARGIN then
            if ns.Sources then
                ns.Sources:Classify(gain)
            end
            gain.source = gain.source or "other"
            self:CommitGain(gain)
        else
            remaining[#remaining + 1] = gain
        end
    end
    pendingGains = remaining
end

local function PushCapped(list, value, cap)
    list[#list + 1] = value
    if #list > cap then
        table.remove(list, 1)
    end
end

--- Adds a classified gain to the session and broadcasts it.
function Tracker:CommitGain(gain)
    local session = self.session
    local gap = gain.time - (session.lastGainAt or session.startedAt)

    session.activeTime = session.activeTime + Tracker.CountActive(gap)
    session.lastGainAt = gain.time
    session.xp = session.xp + gain.amount
    session.sources[gain.source] = (session.sources[gain.source] or 0) + gain.amount
    session.contexts[gain.context] = (session.contexts[gain.context] or 0) + gain.amount

    if gain.action and gain.source == "mob" then
        session.kills = session.kills + 1
        PushCapped(session.recentKills, gain.action, MAX_RECENT_AMOUNTS)
    elseif gain.action and gain.source == "quest" then
        session.quests = session.quests + 1
        PushCapped(session.recentQuests, gain.action, MAX_RECENT_AMOUNTS)
    end

    local timeline = session.gains
    timeline.t[#timeline.t + 1] = gain.time
    timeline.a[#timeline.a + 1] = gain.amount
    if #timeline.t > MAX_SESSION_GAINS then
        -- In one pass, instead of shifting the list on every gain.
        local times, amounts = {}, {}
        for i = DROPPED_GAINS + 1, #timeline.t do
            times[#times + 1] = timeline.t[i]
            amounts[#amounts + 1] = timeline.a[i]
        end
        timeline.t, timeline.a = times, amounts
    end

    ns:SendMessage("XPL_XP_GAINED", gain)
end

--------------------------------------------------------------------------------
-- Rate and estimates
--------------------------------------------------------------------------------

--- Computes the XP/hour over the last `windowSeconds` of the session.
--- Idle gaps longer than the AFK threshold only count up to the threshold.
--- @return number|nil rate, number activeSeconds, number xp
function Tracker:GetWindowRate(windowSeconds)
    local session = self.session
    local now = time()
    local windowStart = math.max(now - windowSeconds, session.startedAt)
    local times, amounts = session.gains.t, session.gains.a

    local first = #times + 1
    while first > 1 and times[first - 1] >= windowStart do
        first = first - 1
    end

    local xp, active, previous = 0, 0, windowStart
    for i = first, #times do
        xp = xp + amounts[i]
        active = active + Tracker.CountActive(times[i] - previous)
        previous = times[i]
    end
    active = active + Tracker.CountActive(now - previous)

    if xp <= 0 or active < MIN_ACTIVE_SECONDS then
        return nil, active, xp
    end
    return xp / active * ns.HOUR, active, xp
end

--- Computes the XP/hour over the whole session.
function Tracker:GetSessionRate()
    local session = self.session
    local active = Tracker.GetActiveTime(session)
    if session.xp <= 0 or active < MIN_ACTIVE_SECONDS then
        return nil, active
    end
    return session.xp / active * ns.HOUR, active
end

local function Average(list)
    if #list == 0 then
        return nil
    end
    local sum = 0
    for i = 1, #list do
        sum = sum + list[i]
    end
    return sum / #list
end

--- Returns a snapshot of everything the UI needs to display.
function Tracker:GetEstimate()
    local session = self.session
    local xp, maxXP, level = self:GetSnapshot()
    local estimate = {
        level = level or ns.SafeNumber(UnitLevel("player")) or 0,
        xp = xp or 0,
        maxXP = maxXP or 0,
        rested = Compat.GetRestedExperience(),
        maxLevel = Compat.GetMaxLevel(),
        blocked = Compat.IsExperienceBlocked(),
        disabled = Compat.IsExperienceDisabledByUser(),
        sessionXP = session.xp,
        sessionTime = time() - session.startedAt,
        windowMinutes = ns.settings.rateWindow,
    }
    estimate.remaining = math.max(0, estimate.maxXP - estimate.xp)
    if ns.Quests then
        estimate.questReadyXP = ns.Quests.completeXP
        estimate.questReadyCount = ns.Quests.completeCount
        estimate.questLogXP = ns.Quests.totalXP
        estimate.questLogCount = ns.Quests.totalCount
    end
    estimate.progress = estimate.maxXP > 0 and estimate.xp / estimate.maxXP or 0
    estimate.atMaxLevel = estimate.level >= estimate.maxLevel

    estimate.rate = self:GetWindowRate(ns.settings.rateWindow * ns.MINUTE)
    estimate.sessionRate = self:GetSessionRate()
    estimate.idle = GetTimeSinceGain(session) > GetIdleThreshold()

    -- Prefer the rolling rate; fall back to the session average.
    local rate = estimate.rate or estimate.sessionRate
    if rate and rate > 0 and not estimate.blocked then
        estimate.eta = estimate.remaining / rate * ns.HOUR
    end

    -- Average reward per action: this session first, then the level history.
    local averageKill = Average(session.recentKills) or self:GetHistoryAverage(estimate.level, "mob", "kills")
    local averageQuest = Average(session.recentQuests) or self:GetHistoryAverage(estimate.level, "quest", "quests")
    if averageKill and averageKill > 0 then
        estimate.killsToLevel = math.ceil(estimate.remaining / averageKill)
    end
    if averageQuest and averageQuest > 0 then
        estimate.questsToLevel = math.ceil(estimate.remaining / averageQuest)
    end
    if ns.Runs then
        local runs = ns.Runs:GetStats(ns.char, estimate.level)
        if runs.averageXP and runs.averageXP > 0 then
            estimate.runsToLevel = math.ceil(estimate.remaining / runs.averageXP)
        end
    end
    return estimate
end

--- Average experience per kill or per quest recorded on the current level,
--- or on the previous one when the current level has none yet.
function Tracker:GetHistoryAverage(level, source, counter)
    local levels = ns.char.levels
    for _, candidate in ipairs({ level, level - 1 }) do
        local entry = levels[candidate]
        local count = entry and entry[counter] or 0
        local xp = entry and entry.sources and entry.sources[source] or 0
        if count > 0 and xp > 0 then
            return xp / count
        end
    end
    return nil
end
