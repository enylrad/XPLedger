--[[----------------------------------------------------------------------------
    XPLedger - Pet: the specks of Void of the rage form
    What flies around Nihil while it turns (UI\Pet\Rage.lua): the night that
    falls into it in a spiral, the sparks, stars and smoke of the burst, the
    light that goes up around it, and the stones and waves of its strikes.

    Positions and speeds are in pixels of the pet, from its axis and the ground.
    There can be hundreds of specks for a moment, so they and the dots they are
    drawn with are used again, and none is created once there are enough.
------------------------------------------------------------------------------]]

local _, ns = ...

local PetVoidSpecks = {}
ns.PetVoidSpecks = PetVoidSpecks

local Theme = ns.Theme

local MAX_SPECKS = 420
local TURN = 2 * math.pi
local MIDDLE_Y = 30 -- the middle of the rage form

local LIGHT = { 0.84, 0.98, 1 }
local CYAN = { 0.49, 0.93, 1 }
local LILAC = { 0.7, 0.6, 1 }
local VIOLET = { 0.72, 0.42, 0.94 }
local PINK = { 0.94, 0.66, 0.98 }
local STONE = { 0.36, 0.31, 0.75 }
local WAVE = { 0.72, 0.96, 1 }
local NIGHT = { { 0.14, 0.07, 0.3 }, { 0.23, 0.13, 0.5 }, { 0.08, 0.04, 0.19 } }

local FADE = 2 -- it starts to fade when it has lived one part of this many
local BOUNCE = 0.3 -- speed it keeps when it touches the ground

-- Sparks and stars that come back to the middle do it late in their life.
local HOME_AFTER = 0.45
local HOME_PULL = 9

-- A spiral: how much it turns, and how flat it is.
local SPIRAL_TURN = 2.4
local FLATNESS = 0.8

-- The trail of a spark, longer the faster it goes.
local TRAIL_MAX = 5
local SPEED_PER_TRAIL = 22 -- pixels per second for each dot
local TRAIL_ALPHA = 0.8

local STAR_BLINK = 17 -- radians per second
local STAR_OFF = -0.2
local STAR_ARM = 3 -- pixels from side to side

local SMOKE_SHRINKS = 0.7 -- part of its size that it loses

-- A wave is a ring of dots that opens from a point of the axis, `y` high, until it is `reach` wide. `flat` is how tall
-- it is compared with that, and `starts` the seconds that it waits.
local WAVE_DOTS = 72
local WAVE_LASTS = 0.45
local WAVE_ALPHA = 0.8
local WAVE_LOWEST = -2 -- what is lower is under the ground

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

-- How each kind of speck begins. What it does not say is as in Specks:Spawn.
local KINDS = {
    gulp = function(speck)
        speck.life, speck.color = Random(0.35, 0.65), CYAN
        FallStraight(speck, 18, 34, 16, 1)
    end,
    gather = function(speck)
        speck.life, speck.color = Random(0.18, 0.42), Chance(0.6) and CYAN or LILAC
        FallStraight(speck, 30, 46, 24, FLATNESS)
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
        speck.hasTrail, speck.comesHome = true, Chance(0.5)
        FlyOut(speck, 90, 260)
    end,
    star = function(speck)
        speck.life, speck.color = Random(1, 1.9), Chance(0.7) and LIGHT or PINK
        speck.y, speck.drag = MIDDLE_Y, 2.6
        speck.isStar, speck.comesHome = true, true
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
local NONE = {}

-- And how many each second while they last.
local STREAMS = { crush = 190, pull = 110, mote = 12 }

local Specks = {}
Specks.__index = Specks

--- Creates the specks of a pet frame. `getPixel` returns the size of a pixel of the pet, in the ones of the screen.
function PetVoidSpecks.Create(frame, getPixel)
    local specks = { frame = frame, getPixel = getPixel, alive = {}, pool = {}, dotPool = {}, credit = 0 }
    return setmetatable(specks, Specks)
end

--- Spawns one of BURSTS at once, with its WAVES.
function Specks:Burst(name)
    if not self.frame:IsShown() then
        return
    end
    for kind, count in pairs(BURSTS[name] or NONE) do
        for _ = 1, count do
            self:Spawn(kind)
        end
    end
    for _, wave in ipairs(WAVES[name] or NONE) do
        for i = 1, WAVE_DOTS do
            self:SpawnWaveDot(wave, i / WAVE_DOTS * TURN)
        end
    end
end

--- Starts one of STREAMS, or stops it with nil.
function Specks:SetStream(kind)
    if kind ~= self.stream then
        self.stream, self.credit = kind, 0
    end
end

function Specks:AcquireDot(color)
    local dot = table.remove(self.dotPool)
    if not dot then
        dot = self.frame:CreateTexture(nil, "OVERLAY")
        dot:SetTexture(Theme.WHITE)
    end
    dot:SetVertexColor(color[1], color[2], color[3])
    dot:Show()
    return dot
end

--- A speck that is not moving yet, or nil if there are too many.
function Specks:Add()
    if #self.alive >= MAX_SPECKS then
        return
    end
    local speck = table.remove(self.pool) or { dots = {} }
    speck.age, speck.size, speck.shrinks = 0, 1, 0
    speck.x, speck.y, speck.vx, speck.vy, speck.drag, speck.gravity = 0, 0, 0, 0, 0, 0
    speck.turn, speck.hasTrail, speck.isStar, speck.comesHome, speck.wave = nil, nil, nil, nil, nil
    self.alive[#self.alive + 1] = speck
    return speck
end

function Specks:Spawn(kind)
    local speck = self:Add()
    if speck then
        KINDS[kind](speck)
        self:Draw(speck)
    end
end

--- One dot of a wave. It is drawn when the wave starts.
function Specks:SpawnWaveDot(wave, turn)
    local speck = self:Add()
    if speck then
        speck.age, speck.life, speck.color = -wave.starts, WAVE_LASTS, WAVE
        speck.wave, speck.turn = wave, turn
    end
end

local function Move(speck, elapsed)
    local wave = speck.wave
    if wave then
        local distance = wave.reach * math.sqrt(speck.age / speck.life)
        speck.x = math.cos(speck.turn) * distance
        speck.y = wave.y + math.sin(speck.turn) * distance * wave.flat
        return
    end
    if speck.turn then
        local part = speck.age / speck.life
        local distance = speck.distance * (1 - part * part)
        local turn = speck.turn + part * SPIRAL_TURN
        speck.x = math.cos(turn) * distance
        speck.y = math.max(0, speck.centerY + math.sin(turn) * distance * FLATNESS)
        return
    end
    speck.vy = speck.vy - speck.gravity * elapsed
    speck.x, speck.y = speck.x + speck.vx * elapsed, speck.y + speck.vy * elapsed
    local kept = math.exp(-speck.drag * elapsed)
    speck.vx, speck.vy = speck.vx * kept, speck.vy * kept
    if speck.comesHome and speck.age > speck.life * HOME_AFTER then
        local pull = HOME_PULL * elapsed
        speck.vx, speck.vy = speck.vx - speck.x * pull, speck.vy - (speck.y - MIDDLE_Y) * pull
    end
    if speck.y < 0 and speck.gravity == 0 then
        speck.y, speck.vy = 0, -speck.vy * BOUNCE
    end
end

--- Draws the dot `index` of a speck, with its middle at (x, y).
function Specks:DrawDot(speck, index, x, y, width, height, alpha)
    local dot = speck.dots[index]
    if not dot then
        dot = self:AcquireDot(speck.color)
        speck.dots[index] = dot
    end
    local pixel = self.getPixel()
    dot:SetPoint("CENTER", self.frame, "BOTTOM", x * pixel, y * pixel)
    dot:SetSize(width * pixel, height * pixel)
    dot:SetAlpha(alpha)
end

--- Puts away the dots of a speck after the first `count`.
function Specks:KeepDots(speck, count)
    local dots = speck.dots
    for index = #dots, count + 1, -1 do
        dots[index]:Hide()
        self.dotPool[#self.dotPool + 1] = dots[index]
        dots[index] = nil
    end
end

function Specks:Draw(speck)
    local part = speck.age / speck.life
    local alpha = math.min(1, (1 - part) * FADE)
    local x, y = speck.x, speck.y
    if speck.wave then
        self:DrawDot(speck, 1, x, y, 1, 1, y >= WAVE_LOWEST and (1 - part) * WAVE_ALPHA or 0)
        return
    end
    if speck.isStar and math.sin(speck.age * STAR_BLINK) > STAR_OFF then
        self:DrawDot(speck, 1, x, y, STAR_ARM, 1, alpha)
        self:DrawDot(speck, 2, x, y, 1, STAR_ARM, alpha)
        self:KeepDots(speck, 2)
        return
    end
    local size = math.max(1, ns.Round(speck.size * (1 - part * speck.shrinks)))
    self:DrawDot(speck, 1, x, y, size, size, alpha)
    local trail = 0
    if speck.hasTrail then
        local speed = math.sqrt(speck.vx * speck.vx + speck.vy * speck.vy)
        trail = math.min(TRAIL_MAX, math.floor(speed / SPEED_PER_TRAIL))
        for i = 1, trail do
            local faded = alpha * (1 - i / (trail + 1)) * TRAIL_ALPHA
            self:DrawDot(speck, i + 1, x - speck.vx / speed * i, y - speck.vy / speed * i, 1, 1, faded)
        end
    end
    self:KeepDots(speck, trail + 1)
end

function Specks:Release(speck)
    self:KeepDots(speck, 0)
    self.pool[#self.pool + 1] = speck
end

function Specks:Clear()
    self:SetStream(nil)
    local alive = self.alive
    for i = #alive, 1, -1 do
        self:Release(alive[i])
        alive[i] = nil
    end
end

function Specks:Update(elapsed)
    if self.stream then
        self.credit = self.credit + elapsed * STREAMS[self.stream]
        while self.credit >= 1 do
            self.credit = self.credit - 1
            self:Spawn(self.stream)
        end
    end
    -- The list is compacted in place, so that nothing is created.
    local alive = self.alive
    local kept = 0
    for i = 1, #alive do
        local speck = alive[i]
        alive[i] = nil
        speck.age = speck.age + elapsed
        if speck.age < speck.life then
            if speck.age >= 0 then
                Move(speck, elapsed)
                self:Draw(speck)
            end
            kept = kept + 1
            alive[kept] = speck
        else
            self:Release(speck)
        end
    end
end
