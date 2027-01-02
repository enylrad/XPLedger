--[[----------------------------------------------------------------------------
    Levelkin - Pet, in the air
    Moves the drawing while the player jumps or falls, which Core/PetState.lua
    follows: it goes up, stays there as long as the player does, and lands on
    its feet in a little dust. Heights are in sprite pixels.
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
local DUST = 7 -- particles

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

--- Called every frame of a jump. Returns its height, and how much it is squashed and widened.
function Pet:UpdateJump(reaction, now)
    if not reaction.landedAt then
        return GetHeight(now - reaction.startedAt), 0, 0
    end
    local since = now - reaction.landedAt
    if since < DROP then
        return GetHeight(reaction.landedAt - reaction.startedAt) * (1 - since / DROP), 0, 0
    end
    if not reaction.hasDust then
        reaction.hasDust = true
        self.effects:Burst("dust", DUST)
        if PetSprite.HasAnimation(self:GetSpecies(), "land") then
            self.sprite:SetAnimation("land")
        end
    end
    local left = math.max(0, 1 - (since - DROP) / SETTLE)
    return 0, SQUASH * left, WIDENING * left
end
