--[[----------------------------------------------------------------------------
    Levelkin - Rested experience
    Remembers the rested pool of every character, so the pool of the alts can
    be estimated while they are offline. It is saved each time it changes:
    some clients (Forever 1.60.1) already read every value as 0 at logout.

    Stored in the character record:
      restedXP, restedMax    pool and size of the level bar at the last reading
      restedAt               epoch seconds when that pool was last true
      isResting              true when the character was in an inn or a city
      atMaxLevel             true at the level cap, where there is no pool

    Offline accumulation follows the game rules: 5% of the level bar every
    8 hours while resting (a quarter of that elsewhere), up to 150% of the bar.
------------------------------------------------------------------------------]]

local _, ns = ...

local Rested = ns:NewModule("Rested")
local Compat = ns.Compat

local RESTED_RATE = 0.05 / (8 * ns.HOUR) -- fraction of the bar per second
local OUTSIDE_FACTOR = 0.25
Rested.MAX_FRACTION = 1.5 -- of the bar, when the pool is full

--- Stores the rested state of the logged character.
function Rested:Save()
    local _, maxXP, level = Compat.GetPlayerExperience()
    if not level then
        return
    end
    local char = ns.char
    if level >= Compat.GetMaxLevel() then
        -- Before looking at the bar: at the cap it may have no size.
        char.atMaxLevel = true
        return
    end
    if not maxXP or maxXP <= 0 then
        return
    end
    char.restedXP = Compat.GetRestedExperience()
    char.restedMax = maxXP
    char.restedAt = time()
    char.isResting = Compat.IsResting()
    char.atMaxLevel = nil
end

--- Estimates the rested pool of a character record.
--- @return number|nil pool, number fraction of the level bar (0-1.5),
---         number|nil seconds until the pool is full (0 when full), boolean resting
function Rested:Estimate(record)
    if record == ns.char then
        local _, maxXP = Compat.GetPlayerExperience()
        if not maxXP or maxXP <= 0 or Compat.IsExperienceBlocked() then
            return nil
        end
        local pool = Compat.GetRestedExperience()
        local resting = Compat.IsResting()
        return pool, pool / maxXP, self:TimeToFull(pool / maxXP, resting), resting
    end

    local maxXP = record.restedMax
    if record.atMaxLevel or not maxXP or maxXP <= 0 or not record.restedAt then
        return nil
    end
    local rate = RESTED_RATE * (record.isResting and 1 or OUTSIDE_FACTOR)
    local elapsed = math.max(0, time() - record.restedAt)
    local fraction = math.min(Rested.MAX_FRACTION, (record.restedXP or 0) / maxXP + elapsed * rate)
    return fraction * maxXP, fraction, self:TimeToFull(fraction, record.isResting), record.isResting
end

--- Returns how many characters have a full pool.
function Rested:CountFull()
    local count = 0
    for _, record in pairs(ns.db.characters) do
        local _, fraction = self:Estimate(record)
        if fraction and fraction >= Rested.MAX_FRACTION then
            count = count + 1
        end
    end
    return count
end

--- Seconds until a pool at `fraction` of the bar reaches the cap offline.
function Rested:TimeToFull(fraction, resting)
    local missing = Rested.MAX_FRACTION - fraction
    if missing <= 0 then
        return 0
    end
    return missing / (RESTED_RATE * (resting and 1 or OUTSIDE_FACTOR))
end

function Rested:OnLogin()
    self:Save()
    local function Save()
        self:Save()
    end
    ns:RegisterEvent("PLAYER_UPDATE_RESTING", Save)
    ns:RegisterEvent("UPDATE_EXHAUSTION", Save)
    -- A gain spends the pool, and after a level up the bar has another size.
    ns:RegisterMessage(ns.MESSAGES.XP_GAINED, Save)
    ns:RegisterEvent("PLAYER_LOGOUT", function()
        self:Save()
        -- Even if nothing could be read, the saved pool was true until now: it only grows from here.
        ns.char.restedAt = time()
    end)
end
