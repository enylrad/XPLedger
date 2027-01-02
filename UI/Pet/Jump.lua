--[[----------------------------------------------------------------------------
    Levelkin - Pet, in the air
    Moves the drawing while the player jumps or falls, which Core/PetState.lua
    follows: it goes up, stays there as long as the player does, and lands on
    its feet in a little dust. In stealth each species jumps with what hides it.
    Heights are in sprite pixels.
------------------------------------------------------------------------------]]

local _, ns = ...

local Pet = ns.Pet
local PetSprite = ns.PetSprite
local PetState = ns.PetState

local RISE = 0.26 -- seconds on the way up
local HEIGHT = 8
-- Once up, it sinks a little and bobs until the player lands.
local SINK, SINK_SPEED = 2, 2
local BOB, BOB_SPEED = 0.5, 9
local DROP = 0.09 -- seconds on the way down
-- Its feet take the blow: seconds, the part of its height that it loses and the one of its width that it gains.
local SETTLE, SQUASH, WIDENING = 0.2, 0.16, 0.12

-- How each jump is: `rise` and `squash` are the parts that it takes of those heights and of that blow, and `bursts`
-- what flies, in order. Each one comes out `at` some seconds after the pet leaves the ground, or after it lands.
local DUST = { kind = "dust", count = 7, at = 0, isLanding = true }
local JUMP = { rise = 1, squash = 1, bursts = { DUST } }
local LEAPS = {
    murloc = {
        rise = 1,
        squash = 1,
        bursts = {
            { kind = "leaf", count = 7, at = 0 },
            DUST,
            { kind = "leaf", count = 12, at = 0, isLanding = true },
        },
    },
    -- Its rift stays on the ground, so it goes up in its drawings.
    void = {
        rise = 0,
        squash = 0,
        bursts = {
            { kind = "splash", count = 16, at = 0.03 },
            { kind = "splash", count = 18, at = 0, isLanding = true },
        },
    },
    -- It lands first, and its box after it.
    kitten = {
        rise = 0.6,
        squash = 0.3,
        bursts = {
            DUST,
            { kind = "dust", count = 7, at = 0.16, isLanding = true },
        },
    },
}
local LANDINGS = { jump = "land", leap = "duck" } -- the animation of the end of each one, for who has it

--- Height `since` seconds after it left the ground.
local function GetHeight(since)
    if since < RISE then
        return HEIGHT * math.sin(since / RISE * math.pi / 2)
    end
    return HEIGHT - math.min(SINK, (since - RISE) * SINK_SPEED) + math.sin(since * BOB_SPEED) * BOB
end

--- Called every frame. Starts and ends the jump with the one of the player.
function Pet:FollowJump()
    if PetState:UpdateJump() then
        self:UpdateState(true)
    end
end

--- Lets out what flies with a jump, when its time comes.
function Pet:PlayBursts(bursts, reaction, now)
    local position = reaction.nextBurst or 1
    local burst = bursts[position]
    while burst do
        local start = reaction.startedAt
        if burst.isLanding then
            start = reaction.landedAt and reaction.landedAt + DROP
        end
        if not start or now - start < burst.at then
            break
        end
        self.effects:Burst(burst.kind, burst.count)
        position = position + 1
        burst = bursts[position]
    end
    reaction.nextBurst = position
end

--- Called every frame of a jump. Returns its height, and how much it is squashed and widened.
function Pet:UpdateJump(reaction, now)
    local species = self:GetSpecies()
    local jump = reaction.name == "leap" and LEAPS[species] or JUMP
    self:PlayBursts(jump.bursts, reaction, now)
    if not reaction.landedAt then
        return GetHeight(now - reaction.startedAt) * jump.rise, 0, 0
    end
    local since = now - reaction.landedAt
    if since < DROP then
        return GetHeight(reaction.landedAt - reaction.startedAt) * (1 - since / DROP) * jump.rise, 0, 0
    end
    if not reaction.isDown then
        reaction.isDown = true
        local landing = LANDINGS[reaction.name]
        if PetSprite.HasAnimation(species, landing) then
            self.sprite:SetAnimation(landing)
        end
    end
    local left = math.max(0, 1 - (since - DROP) / SETTLE) * jump.squash
    return 0, SQUASH * left, WIDENING * left
end
