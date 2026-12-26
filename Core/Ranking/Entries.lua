--[[----------------------------------------------------------------------------
    XPLedger - Friends ranking: the rows
    What the Friends view shows: the characters of the account, from the local
    records, and the friends who share, from their last message.
------------------------------------------------------------------------------]]

local _, ns = ...

local Ranking = ns.Ranking

Ranking.RATE_FRESH = 900 -- seconds: an older XP/hour is not shown

local MIN_SPEED_PLAYED = 600 -- seconds played before the speed means something

--- Progress of another character of the account, from its last sample
--- (level + fraction), or nil.
local function SavedProgress(record)
    local samples = type(record.samples) == "table" and record.samples
    local values = samples and samples.v
    local value = values and ns.SafeNumber(values[#values])
    if not value or not record.level or math.floor(value) ~= record.level then
        return nil
    end
    return math.floor((value - record.level) * Ranking.PROGRESS_SCALE)
end

--- Levels gained per hour played (level 1 counts as none), or nil.
function Ranking.GetSpeed(entry)
    if not entry.level or not entry.played or entry.played < MIN_SPEED_PLAYED then
        return nil
    end
    return (entry.level - 1 + (entry.progress or 0) / Ranking.PROGRESS_SCALE) / (entry.played / ns.HOUR)
end

local SORTS = {
    deaths = function(entry)
        return entry.deaths
    end,
    level = function(entry)
        return (entry.level or 0) + (entry.progress or 0) / Ranking.PROGRESS_SCALE
    end,
    speed = function(entry)
        return Ranking.GetSpeed(entry)
    end,
    optimization = function(entry)
        return entry.efficiency
    end,
}

local function OwnEntry(key, record)
    local current = key == ns.charKey
    local totals = type(record.totals) == "table" and record.totals or {}
    local entry = {
        key = key,
        class = record.class,
        level = record.level,
        progress = current and Ranking.GetProgress() or SavedProgress(record),
        deaths = ns.Deaths:GetCount(record),
        played = Ranking.Whole(record.played),
        kills = Ranking.Whole(totals.kills) or 0,
        quests = Ranking.Whole(totals.quests) or 0,
        runs = Ranking.CountRuns(record),
        shares = Ranking.GetShares(record),
        efficiency = Ranking.GetEfficiency(record),
        seen = current and time() or record.lastSeen,
        mine = true,
        current = current,
    }
    if current then
        entry.rate, entry.eta = Ranking.GetPace()
        entry.played = Ranking.Whole(ns.History and ns.History:GetPlayedNow()) or entry.played
    end
    return entry
end

local function FriendEntry(key, member)
    local entry = {
        key = key,
        class = member.class,
        level = member.level,
        progress = member.progress,
        deaths = member.deaths or 0,
        played = member.played,
        kills = member.kills,
        quests = member.quests,
        runs = member.runs,
        efficiency = member.efficiency and member.efficiency / Ranking.EFFICIENCY_SCALE,
        seen = member.seen,
    }
    if member.shareMob then
        entry.shares = {}
        for _, item in ipairs(Ranking.SOURCES) do
            entry.shares[item.key] = member[item.key] or 0
        end
    end
    -- The pace only means something while the friend is still playing.
    local age = member.seen and time() - member.seen
    if age and age <= Ranking.RATE_FRESH then
        entry.rate = member.rate
        entry.eta = member.eta and math.max(0, member.eta - age) or nil
    end
    return entry
end

--- Every row of the ranking: the account's characters (`mine` = true) and
--- the friends who share, sorted by `sort` ("deaths", "level", "speed" or
--- "optimization" (levels per active hour),
--- highest first; rows without a value go last).
function Ranking:GetEntries(sort)
    local entries = {}
    for key, record in pairs(ns.db.characters) do
        if type(record) == "table" then
            entries[#entries + 1] = OwnEntry(key, record)
        end
    end
    if self:IsActive() then
        for key, member in pairs(ns.db.ranking.members) do
            if not ns.db.characters[key] then
                entries[#entries + 1] = FriendEntry(key, member)
            end
        end
    end
    local value = SORTS[sort] or SORTS.deaths
    local keys = {}
    for _, entry in ipairs(entries) do
        keys[entry] = value(entry)
    end
    table.sort(entries, function(first, second)
        local firstValue, secondValue = keys[first], keys[second]
        if firstValue ~= secondValue then
            if firstValue == nil or secondValue == nil then
                return secondValue == nil
            end
            return firstValue > secondValue
        end
        return first.key < second.key
    end)
    return entries
end
