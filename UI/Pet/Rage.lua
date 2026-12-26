--[[----------------------------------------------------------------------------
    XPLedger - Pet: clicks and rage
    What a click does to the pet. The first ones get a cheer; clicked over and
    over it gets annoyed, line after line, and a species with a rage form ends
    up turning into it.
------------------------------------------------------------------------------]]

local _, ns = ...

local Pet = ns.Pet
local PetSprite = ns.PetSprite

-- Clicking the pet over and over annoys it (see Pet:Poke).
local ANNOY_GAP = 1.5 -- a click this soon after the previous one adds to the streak
local ANNOY_AFTER = 3 -- clicks in a row it takes calmly
local ANNOY_RESET = 4 -- seconds without clicks before it calms down
local ANNOY_DURATION = 2.5 -- seconds an annoyed line stays up
-- Past its last annoyed line, a species with a rage form (PetSprite.RAGE_FORMS)
-- turns into it for a few seconds (see Pet:Transform).
-- It is crushed into a ball of Void, bursts open like a big bang, stays a
-- horror for a while and implodes back into itself at the end.
Pet.RAGE_DURATION = 5.5 -- seconds of the whole transformation
local RAGE_CRUSH = 0.7 -- seconds being crushed into the ball
local RAGE_BANG = 0.15 -- seconds bursting into the rage form
local RAGE_SETTLE = 0.25 -- seconds settling down after the burst
local RAGE_IMPLODE = 0.4 -- seconds imploding back at the end
local RAGE_SCALE = 2 -- size of the rage form (its frames are 2x2 cells)
local RAGE_OVERSHOOT = 2.25 -- size right after the burst
local BALL_SCALE = 0.55 -- size of the ball of Void
local CALM_DURATION = 3.5 -- seconds the line after the rage stays up

--- Left-click. The first clicks get a cheer or the pet's usual sound; keep
--- clicking without a pause and it gets more and more annoyed, line after
--- line (events.annoyed), until it is left alone for ANNOY_RESET seconds.
function Pet:Poke()
    -- Nothing gets through to it while it is a horror.
    if self:IsRaging() then
        return
    end
    local now = GetTime()
    local since = self.lastPokeAt and now - self.lastPokeAt or math.huge
    self.lastPokeAt = now
    self.pokeStreak = since <= ANNOY_GAP and (self.pokeStreak or 0) + 1 or 1
    if since >= ANNOY_RESET then
        self.annoyStep = 0
    end

    -- Annoyed after ANNOY_AFTER quick clicks, and it stays annoyed (moving on
    -- to the next line) while the clicks keep coming before it calms down.
    local annoyed = (self.annoyStep or 0) > 0 or self.pokeStreak > ANNOY_AFTER
    if annoyed then
        self.annoyStep = (self.annoyStep or 0) + 1
        -- A fight ends the rage form (see Poll), so it does not start in one.
        local canRage = PetSprite.RAGE_FORMS[self:GetSpecies()] and not self.inCombat
        if canRage and self.annoyStep > ns.PetTalk:GetAnnoyedCount() then
            self:Transform()
            return
        end
        self:React("annoyed")
        self:Say(ns.PetTalk:GetAnnoyedLine(self.annoyStep), ANNOY_DURATION)
        return
    end
    self:React("poke")
    self:Say(ns.PetTalk:GetPokeLine())
end

--- Turns into the rage form for RAGE_DURATION seconds (the animation
--- happens in UpdateRage, the way back in EndRage).
function Pet:Transform()
    if self:React("rage") then
        self:Say(ns.PetTalk:Event("transform"), Pet.RAGE_DURATION)
    end
end

function Pet:IsRaging()
    local reaction = self.reaction
    return reaction ~= nil and reaction.name == "rage" and GetTime() < reaction.untilTime
end

--- Leaves the rage form at once, without a word.
function Pet:StopRage()
    if self.reaction and self.reaction.name == "rage" then
        self.reaction = nil
    end
    self.raging = false
    self.annoyStep, self.pokeStreak = 0, 0
    self.sprite:SetScale(1)
    self:PlaceSpeech(1)
end

--- Back to its usual size after the rage form, a little ashamed. Combat or
--- death cut it short without a word.
function Pet:EndRage()
    self:StopRage()
    if self.dead or self.ghost or self.inCombat then
        self.frame.speech:Hide()
    else
        self.effects:Burst("pop")
        self:Say(ns.PetTalk:Event("calm"), CALM_DURATION)
    end
end

--- Animation and size of the transformation `elapsed` seconds after it started:
--- crushed into a ball, a burst into the horror, the horror, and the
--- implosion. Returns the scale, the animation to show, "bang" during the
--- burst, and true while the pet shakes.
local function RageFrame(elapsed, left)
    if elapsed < RAGE_CRUSH then
        local progress = elapsed / RAGE_CRUSH
        return 1 - (1 - BALL_SCALE) * progress * progress, "collapse"
    elseif elapsed < RAGE_CRUSH + RAGE_BANG then
        local progress = (elapsed - RAGE_CRUSH) / RAGE_BANG
        return BALL_SCALE + (RAGE_OVERSHOOT - BALL_SCALE) * progress, "rage", "bang"
    elseif left < RAGE_IMPLODE then
        local progress = math.max(0, left) / RAGE_IMPLODE
        return BALL_SCALE + (RAGE_SCALE - BALL_SCALE) * progress, "rage"
    elseif elapsed < RAGE_CRUSH + RAGE_BANG + RAGE_SETTLE then
        local progress = (elapsed - RAGE_CRUSH - RAGE_BANG) / RAGE_SETTLE
        return RAGE_OVERSHOOT + (RAGE_SCALE - RAGE_OVERSHOOT) * progress, "rage", nil, true
    end
    return RAGE_SCALE, "rage", nil, true
end

--- Plays the transformation; called every frame while it lasts.
function Pet:UpdateRage(reaction, now)
    local scale, animation, phase, shaking = RageFrame(now - reaction.startedAt, reaction.untilTime - now)
    self.sprite:SetAnimation(animation)
    if phase == "bang" and not reaction.banged then
        reaction.banged = true
        self.effects:Burst("bang")
    elseif animation == "collapse" and not reaction.crushed then
        reaction.crushed = true
        self.effects:Burst("implode")
    elseif reaction.untilTime - now < RAGE_IMPLODE and not reaction.imploded then
        reaction.imploded = true
        self.effects:Burst("implode")
    end
    return scale, shaking and math.random(-1, 1) or 0
end
