--[[----------------------------------------------------------------------------
    Levelkin - Pet, moves
    Moves the whole drawing in the states that are more than their drawings:
    Nihil floats, a celebration hops, a dance goes from side to side. A species
    whose drawings already do it has only the moves that they lack. The shadow
    stays on the ground (see UI\Pet\Sprite.lua). Distances are in sprite
    pixels, speeds in radians per second.
------------------------------------------------------------------------------]]

local _, ns = ...

-- Near the ground of a hop its feet take the blow: the part of its height that it loses and the one of its width that
-- it gains.
local HOP_LOW, HOP_SQUASH, HOP_WIDENING = 0.22, 0.06, 0.05
local CHEER_SPEED, CHEER_HEIGHT = 6.5, 3
local BOSS_SPEED, BOSS_HEIGHT = 5.2, 6

-- One turn from side to side is twice the four drawings of the dance, with a step on each pair of them.
local SWAY_SPEED, SWAY = math.pi * 1.5, 2.4
local STEP_SPEED, STEP_HEIGHT = math.pi * 3, 1.6

local WALK_SPEED, WALK_HEIGHT = math.pi * 3.5, 1.3 -- a step on each pair of its drawings
local RIDE_SPEED, RIDE_HEIGHT = math.pi * 2.5, 0.6
local LUNGE_SPEED, LUNGE = math.pi * 4, 2.4 -- with each blow
local TREMBLE_SPEED, TREMBLE = 40, 0.8
local SWIM_SPEED, SWIM = 2.4, 0.9

-- Under the water it goes up and down, and slower from side to side.
local DIVE_SPEED, DIVE, KITTEN_DIVE = 1.9, 1.4, 1
local DRIFT_SPEED, DRIFT, KITTEN_DRIFT = 1.1, 1.2, 0.8

-- Out of air it never touches the ground.
local GASP_LOW, GASP_HEIGHT, GASP_SPEED, KITTEN_GASP_SPEED = 2, 1.5, 5, 2.5
local GASP_SHAKE_SPEED, GASP_SHAKE = 23, 0.7

-- How the kitten leaves its box, in the part of the jump in which its drawings are in the air.
local LEAP_TIME, LEAP_START, LEAP_END, LEAP_HEIGHT = 0.67, 0.12, 0.8, 6

-- Nihil does not stand on the ground.
local FLOAT_HEIGHT, FLOAT_SPEED, FLOAT = 1.6, 2.2, 1.3
local RIFT_SPEED, RIFT = 2.4, 1.4 -- on its mount
local GLIDE_SPEED, GLIDE = 1.6, 1.2
local RUSH_SPEED, RUSH, RUSH_HASTE = 4, 1.4, 2 -- it runs: how much faster it floats, too

local function Hop(time, speed, height)
    return math.abs(math.sin(time * speed)) * height
end

--- A move that hops, for as long as the state lasts.
local function CreateHops(speed, height)
    return function(since)
        local up = Hop(since, speed, height)
        if up < HOP_LOW * height then
            return 0, up, HOP_SQUASH, HOP_WIDENING
        end
        return 0, up, 0, 0
    end
end

local function GetFloat(now)
    return FLOAT_HEIGHT + math.sin(now * FLOAT_SPEED) * FLOAT
end

local function Float(_, now)
    return 0, GetFloat(now), 0, 0
end

--- How far it goes forward with each blow. It does not go back further than its place.
local function GetLunge(since)
    return math.max(0, math.sin(since * LUNGE_SPEED)) * LUNGE
end

--- A move that is carried by the water.
local function CreateDrift(aside, high)
    return function(_, now)
        return math.sin(now * DRIFT_SPEED) * aside, math.sin(now * DIVE_SPEED) * high, 0, 0
    end
end

local Cheer = CreateHops(CHEER_SPEED, CHEER_HEIGHT)

-- By state. Each one gets the seconds since the state began and the time, for what goes on from one state to the next.
-- It returns how far the drawing goes to the right and up, and how much it is squashed and widened.
local MURLOC_MOVES = {
    happy = Cheer,
    victory = Cheer,
    party = Cheer,
    boss = CreateHops(BOSS_SPEED, BOSS_HEIGHT),
    dance = function(since)
        return math.sin(since * SWAY_SPEED) * SWAY, Hop(since, STEP_SPEED, STEP_HEIGHT), 0, 0
    end,
    walk = function(since)
        return 0, Hop(since, WALK_SPEED, WALK_HEIGHT), 0, 0
    end,
    ride = function(since)
        return 0, Hop(since, RIDE_SPEED, RIDE_HEIGHT), 0, 0
    end,
    fight = function(since)
        return GetLunge(since), 0, 0, 0
    end,
    panic = function(since)
        return math.sin(since * TREMBLE_SPEED) * TREMBLE, 0, 0, 0
    end,
    swim = function(_, now)
        return 0, math.sin(now * SWIM_SPEED) * SWIM, 0, 0
    end,
    dive = CreateDrift(DRIFT, DIVE),
    gasp = function(since)
        return math.sin(since * GASP_SHAKE_SPEED) * GASP_SHAKE, GASP_LOW + Hop(since, GASP_SPEED, GASP_HEIGHT), 0, 0
    end,
}

local VOID_MOVES = setmetatable({
    idle = Float,
    wave = Float,
    scratch = Float,
    juggle = Float,
    relief = Float,
    yawn = Float,
    excited = Float,
    eat = Float,
    rest = Float,
    walk = function(_, now)
        return math.sin(now * GLIDE_SPEED) * GLIDE, GetFloat(now), 0, 0
    end,
    sneak = function(_, now)
        return math.sin(now * GLIDE_SPEED) * GLIDE, 0, 0, 0
    end,
    dash = function(_, now)
        return math.sin(now * RUSH_SPEED) * RUSH, 0, 0, 0
    end,
    run = function(_, now)
        return math.sin(now * RUSH_SPEED) * RUSH, GetFloat(now * RUSH_HASTE), 0, 0
    end,
    ride = function(_, now)
        return 0, FLOAT_HEIGHT + math.sin(now * RIFT_SPEED) * RIFT, 0, 0
    end,
    fight = function(since, now)
        return GetLunge(since), GetFloat(now), 0, 0
    end,
}, { __index = MURLOC_MOVES })

local KITTEN_MOVES = {
    dive = CreateDrift(KITTEN_DRIFT, KITTEN_DIVE),
    hop = function(since)
        local progress = (since / LEAP_TIME - LEAP_START) / (LEAP_END - LEAP_START)
        local isInAir = progress > 0 and progress < 1
        return 0, isInAir and math.sin(progress * math.pi) * LEAP_HEIGHT or 0, 0, 0
    end,
    gasp = function(since)
        return 0, GASP_LOW + Hop(since, KITTEN_GASP_SPEED, GASP_HEIGHT), 0, 0
    end,
}

-- By species.
ns.Pet.MOVES = {
    murloc = MURLOC_MOVES,
    void = VOID_MOVES,
    kitten = KITTEN_MOVES,
}
