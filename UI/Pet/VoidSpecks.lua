--[[----------------------------------------------------------------------------
    XPLedger - Pet: the specks of Void
    What flies around Nihil in its rage (UI\Pet\VoidRage.lua): the night that
    falls into it in a spiral, the sparks, stars and smoke of the burst, the
    light that goes up around it, and the stones and waves of its strikes.
    UI\Pet\Specks.lua moves them, and says what a speck can have.
------------------------------------------------------------------------------]]

local _, ns = ...

local TURN = 2 * math.pi
local MIDDLE_Y = 30 -- the middle of the rage form

local LIGHT = { 0.84, 0.98, 1 }
local CYAN = { 0.49, 0.93, 1 }
local LILAC = { 0.7, 0.6, 1 }
local VIOLET = { 0.72, 0.42, 0.94 }
local PINK = { 0.94, 0.66, 0.98 }
local STONE = { 0.36, 0.31, 0.75 }
local NIGHT = { { 0.14, 0.07, 0.3 }, { 0.23, 0.13, 0.5 }, { 0.08, 0.04, 0.19 } }

local SMOKE_SHRINKS = 0.7 -- part of its size that it loses
local GATHER_FLATNESS = 0.8 -- how tall the ring that it comes from is, compared with its width

local function Random(low, high)
    return low + math.random() * (high - low)
end

local function Chance(probability)
    return math.random() < probability
end

--- Straight from a ring to its middle, which is `y` high.
local function FallStraight(speck, near, far, y, flatness)
    local turn, distance = Random(0, TURN), Random(near, far)
    local x, up = math.cos(turn) * distance, math.sin(turn) * distance * flatness
    speck.x, speck.y = x, y + up
    speck.vx, speck.vy = -x / speck.life, -up / speck.life
end

--- In a spiral to the point of the axis that is `y` high.
local function FallTurning(speck, near, far, y)
    speck.life = Random(0.35, 0.6)
    speck.turn, speck.distance, speck.centerY = Random(0, TURN), Random(near, far), y
    speck.color = Chance(0.55) and CYAN or Chance(0.5) and PINK or LILAC
end

--- Out of the middle in any direction.
local function FlyOut(speck, slowest, fastest)
    local turn, speed = Random(0, TURN), Random(slowest, fastest)
    speck.vx, speck.vy = math.cos(turn) * speed, math.sin(turn) * speed
    return turn
end

-- How each kind of speck begins.
local KINDS = {
    gulp = function(speck)
        speck.life, speck.color = Random(0.35, 0.65), CYAN
        FallStraight(speck, 18, 34, 16, 1)
    end,
    gather = function(speck)
        speck.life, speck.color = Random(0.18, 0.42), Chance(0.6) and CYAN or LILAC
        FallStraight(speck, 30, 46, 24, GATHER_FLATNESS)
    end,
    crush = function(speck)
        FallTurning(speck, 39, 66, 9)
    end,
    pull = function(speck)
        FallTurning(speck, 26, 44, 32)
    end,
    mote = function(speck)
        speck.life, speck.color = Random(0.8, 1.4), Chance(0.5) and CYAN or LILAC
        speck.x, speck.y = Random(-26, 26), Random(2, 40)
        speck.vx, speck.vy = Random(-2, 2), Random(8, 16)
    end,
    spark = function(speck)
        speck.life = Random(0.7, 1.5)
        speck.color = Chance(0.4) and LIGHT or Chance(0.6) and CYAN or VIOLET
        speck.y, speck.drag = MIDDLE_Y, 3.2
        speck.hasTrail, speck.homeY = true, Chance(0.5) and MIDDLE_Y or nil
        FlyOut(speck, 90, 260)
    end,
    star = function(speck)
        speck.life, speck.color = Random(1, 1.9), Chance(0.7) and LIGHT or PINK
        speck.y, speck.drag = MIDDLE_Y, 2.6
        speck.isStar, speck.homeY = true, MIDDLE_Y
        FlyOut(speck, 50, 190)
    end,
    smoke = function(speck)
        speck.life, speck.color = Random(0.7, 1.4), NIGHT[math.random(#NIGHT)]
        speck.size, speck.shrinks, speck.drag = math.random(2, 5), SMOKE_SHRINKS, 3.6
        local turn = FlyOut(speck, 40, 150)
        speck.x, speck.y = math.cos(turn) * 12, 26 + math.sin(turn) * 12
        speck.vy = speck.vy * 0.7 + 8
    end,
    puff = function(speck)
        speck.life, speck.color, speck.y = 0.5, LILAC, 14
        FlyOut(speck, 16, 16)
    end,
    stone = function(speck)
        speck.life, speck.color = Random(0.5, 0.8), Chance(0.4) and CYAN or STONE
        speck.x, speck.y = Random(-26, 26), 1
        speck.vx, speck.vy, speck.gravity = Random(-22, 22), Random(18, 46), 110
    end,
}

-- How many of each kind come at once.
local BURSTS = {
    gulp = { gulp = 26 },
    gather = { gather = 10 },
    bang = { spark = 110, star = 36, smoke = 46 },
    pop = { puff = 8 },
    strike = { stone = 22 },
}

-- The waves that come with some of them.
local WAVES = {
    show = {
        { starts = 0, y = MIDDLE_Y, flat = 1, reach = 52 },
        { starts = 0.1, y = MIDDLE_Y, flat = 1, reach = 52 },
    },
    strike = {
        { starts = 0, y = 1, flat = 0.22, reach = 40 },
        { starts = 0.07, y = 1, flat = 0.22, reach = 46 },
    },
}

-- And how many each second while they last.
local STREAMS = { crush = 190, pull = 110, mote = 12 }

ns.PetVoidSpecks = {
    kinds = KINDS,
    bursts = BURSTS,
    waves = WAVES,
    waveColor = { 0.72, 0.96, 1 },
    streams = STREAMS,
}
