--[[----------------------------------------------------------------------------
    XPLedger - Pet: the rage of Nihil
    It turns into a horror of the Void. UI\Pet\Rage.lua says when, and what a
    rage has to have.
------------------------------------------------------------------------------]]

local _, ns = ...

local PetVoidRage = {}
ns.PetVoidRage = PetVoidRage

local PetGiant = ns.PetGiant
local PetSprite = ns.PetSprite

-- Nihil is crushed into a ball of Void, bursts open like a big bang, stays huge
-- for a while (UI\Pet\Giant.lua) and implodes back into itself at the end.
local LASTS = 5.5 -- seconds of the whole transformation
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

local Rage = {}
Rage.__index = Rage

--- Creates it for a pet frame. `getPixel` returns the size of a pixel of the pet, in the ones of the screen.
function PetVoidRage.Create(species, frame, sprite, getPixel)
    return setmetatable({
        lasts = LASTS,
        species = species,
        sprite = sprite,
        getPixel = getPixel,
        burst = PetGiant.Create(frame, PetGiant.BURST),
        giant = PetGiant.Create(frame, PetGiant.FORM),
        specks = ns.PetSpecks.Create(frame, getPixel, ns.PetVoidSpecks),
        stage = ns.PetVoidStage.Create(frame, getPixel),
    }, Rage)
end

function Rage:Load()
    self.giant:Load(self.species)
    self.burst:Load(self.species)
    self.stage:Load(self.species)
end

function Rage:Stop()
    self.specks:SetStream(nil)
    self.stage:Reset()
    self.giant:Hide()
    self.burst:Hide()
end

function Rage:Land()
    self.specks:Burst("pop")
end

function Rage:Update(elapsed)
    self.specks:Update(elapsed)
end

function Rage:Clear()
    self.specks:Clear()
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

--- Plays the transformation. See UI\Pet\Rage.lua for what it returns.
function Rage:Play(reaction, now, elapsed)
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
    self.giant:Show(since, size, shake * self.getPixel())
    if since < PetGiant.BURST_LASTS then
        self.burst:Show(since, 1, 0)
    else
        self.burst:Hide()
    end
    return 1, shake, PetGiant.HEIGHT / PetSprite.SIZE * size
end
