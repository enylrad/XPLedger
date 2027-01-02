--[[----------------------------------------------------------------------------
    XPLedger - Pet, moves
    Moves the whole drawing in the states that are more than their drawings:
    the one of a boss hops and the one of a dance goes from side to side. A
    species whose drawings already do it has only the moves that they lack.
    Distances are in sprite pixels.
------------------------------------------------------------------------------]]

local _, ns = ...

local HOP_SPEED, HOP_HEIGHT = 5.2, 6
-- Near the ground its feet take the blow: the part of its height that it loses and the one of its width that it gains.
local HOP_LOW, HOP_SQUASH, HOP_WIDENING = 0.22, 0.06, 0.05

-- One turn from side to side is twice the four drawings of the dance, with a step on each pair of them.
local SWAY_SPEED, SWAY = math.pi * 1.5, 2.4
local STEP_SPEED, STEP_HEIGHT = math.pi * 3, 1.6

-- Out of air, the kitten never touches the ground.
local FLOAT_LOW, FLOAT, FLOAT_SPEED = 2, 1.5, 2.5

-- By state. Each one gets the seconds since the state began, and returns how far it goes to the right and up, and how
-- much it is squashed and widened.
local SHARED_MOVES = {
    boss = function(since)
        local up = math.abs(math.sin(since * HOP_SPEED))
        if up < HOP_LOW then
            return 0, up * HOP_HEIGHT, HOP_SQUASH, HOP_WIDENING
        end
        return 0, up * HOP_HEIGHT, 0, 0
    end,
    dance = function(since)
        return math.sin(since * SWAY_SPEED) * SWAY, math.abs(math.sin(since * STEP_SPEED)) * STEP_HEIGHT, 0, 0
    end,
}

-- Out of its box, in the part of the jump in which its drawings are in the air.
local HOP_TIME, HOP_START, HOP_END, HOP_UP = 0.67, 0.12, 0.8, 6

local KITTEN_MOVES = {
    hop = function(since)
        local progress = (since / HOP_TIME - HOP_START) / (HOP_END - HOP_START)
        local isInAir = progress > 0 and progress < 1
        return 0, isInAir and math.sin(progress * math.pi) * HOP_UP or 0, 0, 0
    end,
    gasp = function(since)
        return 0, FLOAT_LOW + math.abs(math.sin(since * FLOAT_SPEED)) * FLOAT, 0, 0
    end,
}

-- By species.
ns.Pet.MOVES = {
    murloc = SHARED_MOVES,
    void = SHARED_MOVES,
    kitten = KITTEN_MOVES,
}
