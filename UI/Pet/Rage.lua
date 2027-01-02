--[[----------------------------------------------------------------------------
    XPLedger - Pet: clicks and rage
    What a click does to the pet. The first ones get a cheer; clicked over and
    over it gets annoyed, line after line, and a species with a rage form ends
    up turning into it.
------------------------------------------------------------------------------]]

local _, ns = ...

local Pet = ns.Pet
local PetGiant = ns.PetGiant
local PetSprite = ns.PetSprite
local PetState = ns.PetState

-- Clicking the pet over and over annoys it (see Pet:Poke).
local ANNOY_GAP = 1.5 -- a click this soon after the previous one adds to the streak
local ANNOY_AFTER = 3 -- clicks in a row it takes calmly
local ANNOY_RESET = 4 -- seconds without clicks before it calms down
local ANNOY_DURATION = 2.5 -- seconds an annoyed line stays up
-- Past its last annoyed line, a species with a rage form (PetSprite.RAGE_FORMS)
-- turns into it for a few seconds (see Pet:Transform).
-- It is crushed into a ball of Void, bursts open like a big bang, stays huge
-- for a while (UI\Pet\Giant.lua) and implodes back into itself at the end.
-- PetState.RAGE_DURATION is how long all of it lasts.
local RAGE_CRUSH = 0.7 -- seconds being crushed into the ball
local RAGE_BANG = 0.15 -- seconds bursting into the rage form
local RAGE_SETTLE = 0.25 -- seconds settling down after the burst
local RAGE_IMPLODE = 0.4 -- seconds imploding back at the end
local BALL_SCALE = 0.55 -- size of the ball of Void, compared with the pet
local SEED_SIZE = 0.2 -- size of the rage form when it bursts out of the ball, compared with its usual one
local OVERSHOOT_SIZE = 1.14 -- and right after the burst

-- What happens until each moment, in seconds from the burst. It follows its drawings: see SCORE in
-- tools/pet/rage-art.js. `shake` is how much it shakes, in pixels. `stream` and `burst` are the specks that come all
-- the time and at the beginning (UI\Pet\VoidSpecks.lua). `cracks` is true if the ground opens, and `reach` and `spin`
-- are where the crystals go and how fast they turn (UI\Pet\VoidStage.lua), if it is not as usual.
local CRUSH_SHAKE = 1.5
local USUAL_REACH, USUAL_SPIN = 1, 1.6
local SCENE = {
    { untilTime = RAGE_BANG, shake = 3, burst = "bang", reach = 0.3 },
    { untilTime = 0.5, shake = 0.8, stream = "mote", burst = "show", reach = 1.15 }, -- shows itself
    { untilTime = 1.15, shake = 0, stream = "mote" },
    { untilTime = 1.66, shake = 0, burst = "gather" }, -- raises its arms
    { untilTime = 1.76, shake = 0 },
    { untilTime = 2.05, shake = 2.2, stream = "mote", burst = "strike", cracks = true }, -- strikes the ground
    { untilTime = 3.2, shake = 0.6, stream = "pull", reach = 0.5, spin = 8 }, -- pulls the Void in
    { untilTime = 3.34, shake = 0.8, stream = "mote", burst = "show", reach = 1.15 },
    { untilTime = 3.5, shake = 0, stream = "mote" },
    { untilTime = 3.82, shake = 0, burst = "gather" }, -- raises them again
    { untilTime = 3.91, shake = 0 },
    { untilTime = 4.2, shake = 2.2, stream = "mote", burst = "strike", cracks = true }, -- strikes again
    { untilTime = math.huge, shake = 0, stream = "mote" },
}
local CRUSHING = { stream = "crush", burst = "gulp", reach = 0 }
local IMPLODING = { shake = 0, burst = "gulp", reach = 0 }

-- Once it is back it says sorry, with a hand on its head.
local LANDING = 0.22 -- seconds
local LANDING_SQUASH = 0.16 -- part of its height
local CALM_AFTER = 0.5 -- seconds until it finds the words
local CALM_DURATION = 3.5 -- seconds the line after the rage stays up

--- Left-click. The first clicks get a cheer or the pet's usual sound; keep
--- clicking without a pause and it gets more and more annoyed, line after
--- line (events.annoyed), until it is left alone for ANNOY_RESET seconds.
function Pet:Poke()
    -- Nothing gets through to it while it is a horror, nor while it says sorry for it.
    if self:IsRaging() or PetState:IsReacting("sorry") then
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
        local canRage = PetSprite.RAGE_FORMS[self:GetSpecies()] and not PetState.inCombat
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
        self.giant:Load(self:GetSpecies())
        self.burst:Load(self:GetSpecies())
        self.stage:Load(self:GetSpecies())
        self:Say(ns.PetTalk:Event("transform"), PetState.RAGE_DURATION)
    end
end

function Pet:IsRaging()
    return PetState:IsReacting("rage")
end

--- Leaves the rage form at once, without a word.
function Pet:StopRage()
    if PetState.reaction and PetState.reaction.name == "rage" then
        PetState:StopReaction()
    end
    self.raging = false
    self.specks:SetStream(nil)
    self.stage:Reset()
    self.annoyStep, self.pokeStreak = 0, 0
    self.giant:Hide()
    self.burst:Hide()
    self.sprite:SetShown(true)
    self.sprite:SetScale(1)
    self.tall = 1
    self:PlaceSpeech(1)
end

--- Back to its usual size after the rage form, a little ashamed. Combat or
--- death cut it short without a word.
function Pet:EndRage()
    self:StopRage()
    if PetState:IsDown() or PetState.inCombat then
        self.frame.speech:Hide()
    else
        self.specks:Burst("pop")
        self:React("sorry")
    end
end

--- Called every frame while it says sorry. Returns how much it is squashed: it has just fallen on its feet.
function Pet:UpdateApology(reaction, now)
    local since = now - reaction.startedAt
    if since >= CALM_AFTER and not reaction.hasSpoken then
        reaction.hasSpoken = true
        self:Say(ns.PetTalk:Event("calm"), CALM_DURATION)
    end
    return since < LANDING and math.sin(since / LANDING * math.pi) * LANDING_SQUASH or 0
end

local function Blend(from, to, progress)
    return from + (to - from) * progress
end

--- Size of the rage form `since` seconds after the burst, with `left` seconds to go: it bursts, settles and implodes.
local function GetGiantSize(since, left)
    if since < RAGE_BANG then
        return Blend(SEED_SIZE, OVERSHOOT_SIZE, since / RAGE_BANG)
    elseif since < RAGE_BANG + RAGE_SETTLE then
        return Blend(OVERSHOOT_SIZE, 1, (since - RAGE_BANG) / RAGE_SETTLE)
    elseif left < RAGE_IMPLODE then
        local progress = math.max(0, left) / RAGE_IMPLODE
        return Blend(SEED_SIZE, 1, progress * progress)
    end
    return 1
end

--- What happens `since` seconds after the burst, with `left` seconds to go.
local function GetMoment(since, left)
    if since < 0 then
        return CRUSHING
    elseif left < RAGE_IMPLODE then
        return IMPLODING
    end
    for _, moment in ipairs(SCENE) do
        if since < moment.untilTime then
            return moment
        end
    end
end

--- Somewhere from -strength to strength, in whole pixels.
local function Shake(strength)
    return ns.Round((math.random() * 2 - 1) * strength)
end

--- Plays the transformation; called every frame while it lasts. Returns the scale of the pet, how much it moves to a
--- side and how tall it is, compared with its frame.
function Pet:UpdateRage(reaction, now, elapsed)
    local left = reaction.untilTime - now
    local since = now - reaction.startedAt - RAGE_CRUSH -- from the burst
    local moment = GetMoment(since, left)
    if since >= 0 and reaction.moment == CRUSHING then
        moment = SCENE[1] -- the burst is never skipped, however long the game stops to load its image
    end
    if moment ~= reaction.moment then
        reaction.moment = moment
        self.specks:SetStream(moment.stream)
        if moment.burst then
            self.specks:Burst(moment.burst)
        end
        if moment.cracks then
            self.stage:Crack()
        end
    end
    self.stage:Update(elapsed, moment.reach or USUAL_REACH, moment.spin or USUAL_SPIN)
    if since < 0 then
        local progress = 1 + since / RAGE_CRUSH
        local scale = Blend(1, BALL_SCALE, progress * progress)
        return scale, Shake(CRUSH_SHAKE * progress), scale
    end
    local size, shake = GetGiantSize(since, left), Shake(moment.shake)
    self.sprite:SetShown(false)
    self.giant:Show(since, size, shake * self:GetPixel())
    if since < PetGiant.BURST_LASTS then
        self.burst:Show(since, 1, 0)
    else
        self.burst:Hide()
    end
    return 1, shake, PetGiant.HEIGHT / PetSprite.SIZE * size
end
