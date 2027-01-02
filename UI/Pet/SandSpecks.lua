--[[----------------------------------------------------------------------------
    XPLedger - Pet: the specks of sand
    What flies around the kitten in its rage: the sand of the ground that rises
    and falls into the ball, what the hourglass throws when it breaks, the fire
    of the dragon, and the sand that the whirlwind takes away.
    UI\Pet\Specks.lua moves them, and says what a speck can have.
------------------------------------------------------------------------------]]

local _, ns = ...

local PetSandSpecks = {}
ns.PetSandSpecks = PetSandSpecks

local Random, Chance = ns.PetSpecks.Random, ns.PetSpecks.Chance
local FallStraight, FlyOut = ns.PetSpecks.FallStraight, ns.PetSpecks.FlyOut

local TURN = 2 * math.pi
local BALL_Y = 14 -- the middle of the ball
local GLASS_Y = 15 -- and of the hourglass

local PALE = { 1, 0.93, 0.61 }
local GOLD = { 0.96, 0.77, 0.35 }
local AMBER = { 0.84, 0.59, 0.2 }
local BROWN = { 0.69, 0.44, 0.15 }
local SAND = { PALE, GOLD, AMBER, BROWN }
local BRIGHT = { 1, 0.85, 0.36 }
local ORANGE = { 1, 0.57, 0.2 }
local EMBERS = { PALE, BRIGHT, ORANGE }
local GLASS = { 0.81, 0.91, 0.89 }

local FIRE_SPREAD = 0.16 -- radians to each side
local GRAINS_IN_FIRE = 0.35 -- part of it that is sand
local ORBIT_SPIN, ORBIT_DEPTH = 9, 3
local ORBIT_NARROWS = 0.75 -- part of its distance that is left at the end
-- The whirlwind (UI\Pet\SandWind.lua) is wider the higher it goes.
local CLIMB_SPIN, CLIMB_DEPTH = 13, 1.6
local CLIMB_NARROWEST, CLIMB_WIDENS = 5, 0.42

local function Any(list)
    return list[math.random(#list)]
end

--- A grain that lives some time.
local function Grain(speck, shortest, longest)
    speck.life, speck.color = Random(shortest, longest), Any(SAND)
end

--- One that falls and stays on the ground.
local function Fall(speck, gravity)
    speck.gravity, speck.rests = gravity, true
end

--- Bigger than the others, now and then.
local function GrowSome(speck, probability)
    speck.size = Chance(probability) and 2 or 1
end

--- In a spiral into the middle of the ball.
local function FallIn(speck, near, far)
    speck.turn, speck.distance, speck.centerY = Random(0, TURN), Random(near, far), BALL_Y
end

--- Round the axis, and up.
local function Orbit(speck, near, far, lowest, low, high, highest)
    speck.turn, speck.spin, speck.depth = Random(0, TURN), ORBIT_SPIN, ORBIT_DEPTH
    speck.distance = Random(near, far)
    speck.farthest = speck.distance * ORBIT_NARROWS
    speck.low, speck.high = Random(lowest, low), Random(high, highest)
end

--- Out of the edge of something round, whose middle is `y` high.
local function FlyOff(speck, radius, y, slowest, fastest)
    local turn = FlyOut(speck, slowest, fastest)
    speck.x, speck.y = math.cos(turn) * radius, y + math.sin(turn) * radius
end

-- How each kind of speck begins. Positions are from the middle of its feet.
PetSandSpecks.kinds = {
    -- The sand of the ground begins to rise, and then it all falls into the ball.
    rise = function(speck)
        Grain(speck, 0.5, 0.9)
        Orbit(speck, 16, 26, -1, 2, 4, 20)
    end,
    pull = function(speck)
        Grain(speck, 0.22, 0.42)
        GrowSome(speck, 0.2)
        FallIn(speck, 30, 62)
    end,
    feed = function(speck)
        Grain(speck, 0.3, 0.55)
        FallIn(speck, 18, 30)
    end,
    -- What the ball gives back, and what it throws when it opens into the hourglass.
    spit = function(speck)
        Grain(speck, 0.3, 0.7)
        FlyOff(speck, 4, BALL_Y, 40, 90)
        speck.drag = 4
    end,
    spray = function(speck)
        Grain(speck, 0.4, 1)
        FlyOff(speck, 8, BALL_Y, 40, 120)
        speck.drag = 3
        Fall(speck, 120)
    end,
    drift = function(speck)
        Grain(speck, 0.6, 1)
        Orbit(speck, 15, 20, -1, 6, 4, 16)
    end,
    -- The hourglass breaks: its sand, the dust, and pieces of glass and of gold.
    blast = function(speck)
        Grain(speck, 0.8, 2)
        GrowSome(speck, 0.2)
        FlyOff(speck, 0, GLASS_Y, 50, 250)
        speck.vy, speck.drag = speck.vy + 30, 2.6
        Fall(speck, 90)
    end,
    dust = function(speck)
        Grain(speck, 0.5, 1.1)
        FlyOff(speck, 8, GLASS_Y, 30, 130)
        speck.vy, speck.drag = speck.vy * 0.6 + 14, 3.4
        speck.size, speck.shrinks, speck.isRound = math.random(3, 7), 1, true
    end,
    shard = function(speck)
        speck.life, speck.color, speck.size = Random(1, 1.7), Chance(2 / 3) and GLASS or BRIGHT, 2
        FlyOff(speck, 0, GLASS_Y, 70, 170)
        speck.vy, speck.drag = math.abs(speck.vy) + 20, 0.8
        Fall(speck, 260)
    end,
    -- Around the dragon, while it takes its shape and then all the time.
    storm = function(speck)
        Grain(speck, 0.5, 0.9)
        Orbit(speck, 24, 46, 0, 30, 20, 70)
    end,
    haze = function(speck)
        Grain(speck, 0.9, 1.5)
        Orbit(speck, 34, 46, -1, 7, 2, 9)
    end,
    -- It breathes in, and then fire comes out, with sand.
    inhale = function(speck, mouth)
        speck.life, speck.color = Random(0.2, 0.4), Any(EMBERS)
        FallStraight(speck, 18, 34, mouth.x, mouth.y, 1)
    end,
    fire = function(speck, mouth)
        local angle, speed = mouth.angle + Random(-FIRE_SPREAD, FIRE_SPREAD), Random(90, 150)
        Grain(speck, 0.35, 0.75)
        speck.x, speck.y = mouth.x - math.cos(angle) * 5, mouth.y + math.sin(angle) * 5 + 1
        speck.vx, speck.vy, speck.drag = math.cos(angle) * speed, -math.sin(angle) * speed, 1.1
        if Chance(GRAINS_IN_FIRE) then
            Fall(speck, 60)
        else
            speck.size, speck.isFlame, speck.isRound = math.random(2, 6), true, true
            speck.gravity = -26 -- it is hot, and goes up
        end
    end,
    -- The dragon falls apart, and the heap that is left.
    crumble = function(speck)
        Grain(speck, 0.4, 0.9)
        speck.x, speck.y, speck.vx = Random(-34, 34), Random(4, 62), Random(-4, 4)
        Fall(speck, 150)
    end,
    settle = function(speck)
        Grain(speck, 0.5, 1.1)
        speck.x, speck.y = Random(-16, 16), Random(2, 14)
        speck.vx, speck.vy = Random(-26, 26), Random(6, 34)
        Fall(speck, 110)
    end,
    -- The sand climbs round the whirlwind, which lets go of it at the end.
    climb = function(speck)
        Grain(speck, 0.45, 0.8)
        GrowSome(speck, 0.25)
        speck.turn, speck.spin, speck.depth = Random(0, TURN), CLIMB_SPIN, CLIMB_DEPTH
        speck.low, speck.high = Random(0, 3), Random(28, 42)
        speck.distance = CLIMB_NARROWEST + speck.low * CLIMB_WIDENS
        speck.farthest = CLIMB_NARROWEST + speck.high * CLIMB_WIDENS
    end,
    scatter = function(speck)
        local turn = Random(0, TURN)
        Grain(speck, 0.5, 1.1)
        GrowSome(speck, 0.15)
        speck.x, speck.y = math.cos(turn) * Random(8, 20), Random(18, 40)
        speck.vx, speck.vy, speck.drag = math.cos(turn) * Random(30, 90), Random(-4, 34), 1.6
    end,
    -- The kitten gets its colors back, and shakes off the last of it.
    shed = function(speck)
        Grain(speck, 0.25, 0.5)
        speck.x, speck.y, speck.vx = Random(-10, 10), Random(4, 26), Random(-6, 6)
        Fall(speck, 120)
    end,
    shake = function(speck)
        Grain(speck, 0.5, 1)
        speck.x, speck.y = Random(-8, 8), Random(8, 24)
        speck.vx, speck.vy = Random(-60, 60), Random(0, 30)
        Fall(speck, 130)
    end,
}

-- How many of each kind come at once. A name without kinds only has waves.
PetSandSpecks.bursts = {
    ball = { spit = 34 },
    glass = { spray = 40 },
    blast = { blast = 150, dust = 46, shard = 18 },
    settle = { settle = 40 },
    scatter = { scatter = 60 },
    shake = { shake = 26 },
}

-- The waves that come with some of them.
PetSandSpecks.waves = {
    pull = {
        { starts = 0, y = BALL_Y, flat = 1, reach = 64, falls = true },
        { starts = 0.1, y = BALL_Y, flat = 1, reach = 56, falls = true },
        { starts = 0.2, y = BALL_Y, flat = 1, reach = 46, falls = true },
    },
    ball = { { starts = 0, y = BALL_Y, flat = 1, reach = 30 } },
    glass = { { starts = 0, y = BALL_Y, flat = 1, reach = 34 } },
    blast = {
        { starts = 0, y = GLASS_Y, flat = 1, reach = 78 },
        { starts = 0.06, y = 1, flat = 0.16, reach = 86 },
        { starts = 0.16, y = 1, flat = 0.16, reach = 70 },
    },
    roar = {
        { starts = 0, y = 34, flat = 1, reach = 50 },
        { starts = 0.12, y = 1, flat = 0.16, reach = 60 },
    },
    fire = { { starts = 0, y = 1, flat = 0.16, reach = 52 } },
}
PetSandSpecks.waveColors = { PALE, GOLD, AMBER }

-- And how many each second while they last.
PetSandSpecks.streams = {
    rise = 40,
    pull = 420,
    feed = 70,
    drift = 26,
    storm = 150,
    haze = 64,
    inhale = 110,
    fire = 330,
    crumble = 120,
    climb = 300,
    shed = 70,
}

PetSandSpecks.flames = {
    { untilPart = 0.16, color = { 1, 0.98, 0.91 } },
    { untilPart = 0.34, color = BRIGHT },
    { untilPart = 0.58, color = ORANGE },
    { untilPart = 0.8, color = { 0.83, 0.28, 0.17 } },
    { untilPart = math.huge, color = BROWN },
}

PetSandSpecks.sand = SAND -- also for the whirlwind
