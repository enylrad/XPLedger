--[[----------------------------------------------------------------------------
    XPLedger - Friends ranking: the figures
    What is compared of a character: its progress, pace, efficiency, runs and
    where its experience comes from. They are read from the game and from what
    the addon has recorded, for the messages and for the rows of the ranking.
------------------------------------------------------------------------------]]

local _, ns = ...

local Ranking = ns.Ranking

local MIN_EFFICIENCY_ACTIVE = 1800 -- active seconds before the efficiency means something
local MIN_EFFICIENCY_LEVELS = 0.25

-- The messages only carry whole numbers: a level is sent in thousandths, and the efficiency in hundredths.
Ranking.PROGRESS_SCALE = 1000
Ranking.EFFICIENCY_SCALE = 100

-- Experience sources, in the order shown, and the value carrying each share.
Ranking.SOURCES = {
    { source = "mob", key = "shareMob" },
    { source = "quest", key = "shareQuest" },
    { source = "exploration", key = "shareExploration" },
    { source = "petbattle", key = "sharePetbattle" },
    { source = "other", key = "shareOther" },
}

--- Part of the current level done, in thousandths (0-999), or nil at the
--- level cap or when unknown.
function Ranking.GetProgress()
    if ns.Compat.IsAtMaxLevel() then
        return nil
    end
    local xp, maxXP = ns.Tracker:GetSnapshot()
    if not xp or not maxXP or maxXP <= 0 then
        return nil
    end
    return ns.Clamp(math.floor(xp / maxXP * Ranking.PROGRESS_SCALE), 0, Ranking.PROGRESS_SCALE - 1)
end

--- Finished runs of a character record that gave experience.
function Ranking.CountRuns(record)
    local count = 0
    for _, run in ipairs(type(record.runs) == "table" and record.runs or {}) do
        if (run.xp or 0) > 0 then
            count = count + 1
        end
    end
    return count
end

--- A value of the game or of a record as a whole number, or nil.
function Ranking.Whole(value)
    value = ns.SafeNumber(value)
    return value and value >= 0 and math.floor(value) or nil
end

--- Percent of the experience earned from each source (keys of
--- Ranking.SOURCES, rounded), or nil when nothing was earned yet.
function Ranking.GetShares(record)
    local totals = type(record.totals) == "table" and record.totals
    local sources = totals and type(totals.sources) == "table" and totals.sources
    if not sources then
        return nil
    end
    local sum = 0
    for _, amount in pairs(sources) do
        sum = sum + (ns.SafeNumber(amount) or 0)
    end
    if sum <= 0 then
        return nil
    end
    local shares = {}
    for _, item in ipairs(Ranking.SOURCES) do
        local amount = ns.SafeNumber(sources[item.source]) or 0
        shares[item.key] = ns.Percent(amount / sum)
    end
    -- Unknown sources count as "other".
    local known = 0
    for _, item in ipairs(Ranking.SOURCES) do
        known = known + (ns.SafeNumber(sources[item.source]) or 0)
    end
    shares.shareOther = ns.Percent(((ns.SafeNumber(sources.other) or 0) + sum - known) / sum)
    return shares
end

--- XP/hour and time to level of the logged character, or nil.
function Ranking.GetPace()
    if ns.Compat.IsAtMaxLevel() then
        return nil, nil
    end
    local estimate = ns.Tracker:GetEstimate()
    return Ranking.Whole(estimate.rate or estimate.sessionRate), Ranking.Whole(estimate.eta)
end

--- Levels gained per active hour of a character record since tracking
--- started (the "optimization"), or nil with too little data. Both the
--- levels and the time come from the progress samples (History), which
--- keep their first point; each gap between two samples counts at most the
--- AFK threshold, as the Tracker does.
function Ranking.GetEfficiency(record)
    local samples = type(record) == "table" and type(record.samples) == "table" and record.samples
    local times, values = samples and samples.t, samples and samples.v
    if type(times) ~= "table" or type(values) ~= "table" or #times < 2 or #values ~= #times then
        return nil
    end
    local afkSeconds = (ns.SafeNumber(ns.settings.afkThreshold) or 5) * ns.MINUTE
    local active = 0
    for i = 2, #times do
        active = active + ns.Clamp((ns.SafeNumber(times[i]) or 0) - (ns.SafeNumber(times[i - 1]) or 0), 0, afkSeconds)
    end
    local levels = (ns.SafeNumber(values[#values]) or 0) - (ns.SafeNumber(values[1]) or 0)
    if active < MIN_EFFICIENCY_ACTIVE or levels < MIN_EFFICIENCY_LEVELS then
        return nil
    end
    return levels / (active / ns.HOUR)
end

--- Values of the logged character, as LAYOUTS name them.
function Ranking.GetCurrentValues(level)
    local totals = type(ns.char.totals) == "table" and ns.char.totals or {}
    local rate, eta = Ranking.GetPace()
    local values = Ranking.GetShares(ns.char) or {}
    local base = {
        level = level or ns.SafeNumber(UnitLevel("player")) or ns.char.level or 1,
        progress = Ranking.GetProgress(),
        deaths = ns.Deaths:GetCount(),
        rate = rate,
        eta = eta,
        played = Ranking.Whole(ns.History and ns.History:GetPlayedNow()),
        kills = Ranking.Whole(totals.kills) or 0,
        quests = Ranking.Whole(totals.quests) or 0,
        runs = Ranking.CountRuns(ns.char),
        efficiency = Ranking.Whole((Ranking.GetEfficiency(ns.char) or -1) * Ranking.EFFICIENCY_SCALE),
        at = GetServerTime(),
    }
    for key, value in pairs(base) do
        values[key] = value
    end
    return values
end
