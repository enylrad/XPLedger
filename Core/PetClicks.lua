--[[----------------------------------------------------------------------------
    XPLedger - Pet clicks
    Counts the clicks on the pet, and says how it takes each one. It draws
    nothing: UI/Pet/Rage.lua tells it of a click and shows the answer.
------------------------------------------------------------------------------]]

local _, ns = ...

local PetClicks = { streak = 0, step = 0 }
ns.PetClicks = PetClicks

local STREAK_GAP = 1.5 -- seconds: a click this soon after the one before goes on with the streak
local CALM_CLICKS = 3 -- clicks in a row it takes calmly
local CALM_AFTER = 4 -- seconds without clicks before it calms down

-- What a species does when it is annoyed, up to each step. The ones that are not here do the same in all of them, and
-- it is their lines that change.
local ANNOYED = {
    kitten = {
        { lastStep = 4, reaction = "swat" },
        { lastStep = 7, reaction = "turn" },
        { lastStep = math.huge, reaction = "box" },
    },
}

-- The steps that a species without words takes before its rage. The others say all their lines first.
local PATIENCE = { kitten = 12 }

--- Counts a click. Returns how annoyed the pet is: 0 while it takes it well, and then one step more for each click,
--- also for the slower ones, until it is left alone.
function PetClicks:Count()
    local now = GetTime()
    local since = self.lastAt and now - self.lastAt or math.huge
    self.lastAt = now
    self.streak = since <= STREAK_GAP and self.streak + 1 or 1
    if since >= CALM_AFTER then
        self.step = 0
    end
    if self.step > 0 or self.streak > CALM_CLICKS then
        self.step = self.step + 1
    end
    return self.step
end

--- The pet forgets the clicks.
function PetClicks:Reset()
    self.streak, self.step = 0, 0
end

--- Returns true if a species cannot take one click more. `lines` is how many it has for when it is annoyed.
function PetClicks:IsFedUp(species, step, lines)
    return step > (PATIENCE[species] or lines)
end

--- The reaction of PetState with which a species takes a click.
function PetClicks:GetReaction(species, step)
    if step == 0 then
        return "poke"
    end
    for _, stage in ipairs(ANNOYED[species] or {}) do
        if step <= stage.lastStep then
            return stage.reaction
        end
    end
    return "annoyed"
end
