--[[----------------------------------------------------------------------------
    Levelkin - Pet: specks
    The small squares that fly around a pet in its rage. What there is of each
    one is in the cast of its species (UI\Pet\VoidSpecks.lua and SandSpecks.lua):
      kinds       how each kind begins: a function that gets a new speck, and
                  where the mouth is (see SetMouth)
      bursts      how many of each kind come at once, by name
      waves       the waves that come with some bursts, by the same name
      waveColors  the ones of their dots, one after another
      streams     how many of a kind come each second while it lasts
      flames      the colors of the fire as it goes out, each one until a part
                  of its life
    A kind says at least the `life` of its speck, in seconds, and its `color`.
    It can also say:
      x, y, vx, vy, drag, gravity  where it is and how it moves
      size, shrinks                in pixels, and the part of it that it loses
      rests                        stays on the ground instead of bouncing
      turn, distance, centerY      to fall in a spiral to a point of the axis
      spin                         or to go round the axis, in radians per second:
                                   from `distance` and `low` to `farthest` and
                                   `high`, in a ring that is `depth` deep. It goes
                                   behind the pet and in front of it
      homeY                        the point where it comes back late in its life
      hasTrail, isStar, isRound, isFlame  how it is drawn

    Positions and speeds are in pixels of the pet, from its axis and the ground.
    There can be hundreds of specks for a moment, so they and the dots they are
    drawn with are used again, and none is created once there are enough.
------------------------------------------------------------------------------]]

local _, ns = ...

local PetSpecks = {}
ns.PetSpecks = PetSpecks

local Theme = ns.Theme

local NONE = {}
local TURN = 2 * math.pi

local MAX_SPECKS = 560
local FADE = 2 -- it starts to fade when it has lived one part of this many
local BOUNCE = 0.3 -- speed it keeps when it touches the ground
local GROUND_DRAG = 9 -- how soon it stops when it stays there

-- The ones that come back to the middle do it late in their life.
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
local SMALLEST_ROUND = 3 -- what is smaller is a square

-- A flame grows and then goes out. It is born already of some size.
local FLAME_BORN = 0.16
local FLAME_SPEED = 1.1

local BEHIND, IN_FRONT = "BORDER", "OVERLAY" -- the pet is between them

-- A wave is a ring of dots that opens from a point of the axis, `y` high, until it is `reach` wide. `flat` is how tall
-- it is compared with that, and `starts` the seconds that it waits. One that `falls` goes the other way, and closes.
local WAVE_DOTS = 72
local WAVE_LASTS = 0.45
local WAVE_ALPHA = 0.8
local WAVE_LOWEST = -2 -- what is lower is under the ground
local WAVE_FALL = 1.6 -- it closes faster and faster

--------------------------------------------------------------------------------
-- How a speck can begin, for the casts
--------------------------------------------------------------------------------

function PetSpecks.Random(low, high)
    return low + math.random() * (high - low)
end
local Random = PetSpecks.Random

function PetSpecks.Chance(probability)
    return math.random() < probability
end

--- Straight from a ring to its middle, (x, y), in the life of the speck.
function PetSpecks.FallStraight(speck, near, far, x, y, flatness)
    local turn, distance = Random(0, TURN), Random(near, far)
    local aside, up = math.cos(turn) * distance, math.sin(turn) * distance * flatness
    speck.x, speck.y = x + aside, y + up
    speck.vx, speck.vy = -aside / speck.life, -up / speck.life
end

--- In any direction. Returns which one.
function PetSpecks.FlyOut(speck, slowest, fastest)
    local turn, speed = Random(0, TURN), Random(slowest, fastest)
    speck.vx, speck.vy = math.cos(turn) * speed, math.sin(turn) * speed
    return turn
end

--------------------------------------------------------------------------------
-- The specks of a pet
--------------------------------------------------------------------------------

local Specks = {}
Specks.__index = Specks

--- Creates the specks of a pet frame. `getPixel` returns the size of a pixel of the pet, in the ones of the screen.
--- `cast` is what its species has of them.
function PetSpecks.Create(frame, getPixel, cast)
    local specks = { frame = frame, getPixel = getPixel, cast = cast, alive = {}, pool = {}, dotPool = {}, credit = 0 }
    specks.mouth = { x = 0, y = 0, angle = 0 }
    return setmetatable(specks, Specks)
end

--- Spawns one of the bursts at once, with its waves.
function Specks:Burst(name)
    if not self.frame:IsShown() then
        return
    end
    for kind, count in pairs(self.cast.bursts[name] or NONE) do
        for _ = 1, count do
            self:Spawn(kind)
        end
    end
    for _, wave in ipairs(self.cast.waves[name] or NONE) do
        for i = 1, WAVE_DOTS do
            self:SpawnWaveDot(wave, i)
        end
    end
end

--- Starts one of the streams, or stops it with nil. `rate` is how many come each second, if it is not as usual.
function Specks:SetStream(kind, rate)
    if kind ~= self.stream then
        self.stream, self.credit = kind, 0
    end
    self.rate = rate or kind and self.cast.streams[kind]
end

--- Where the mouth of the rage form is, and the angle it looks at, in radians and down: fire comes out of it.
function Specks:SetMouth(x, y, angle)
    local mouth = self.mouth
    mouth.x, mouth.y, mouth.angle = x, y, angle
end

function Specks:AcquireDot(color)
    local dot = table.remove(self.dotPool)
    if not dot then
        dot = self.frame:CreateTexture(nil, IN_FRONT)
        dot:SetTexture(Theme.WHITE)
        dot.layer = IN_FRONT
    end
    dot:SetVertexColor(color[1], color[2], color[3])
    dot.color = color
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
    speck.turn, speck.hasTrail, speck.isStar, speck.homeY, speck.wave = nil, nil, nil, nil, nil
    speck.spin, speck.rests, speck.isRound, speck.isFlame, speck.isBehind = nil, nil, nil, nil, nil
    self.alive[#self.alive + 1] = speck
    return speck
end

function Specks:Spawn(kind)
    local speck = self:Add()
    if speck then
        self.cast.kinds[kind](speck, self.mouth)
        self:Draw(speck)
    end
end

--- The dot `index` of a wave. It is drawn when the wave starts.
function Specks:SpawnWaveDot(wave, index)
    local speck = self:Add()
    if speck then
        local colors = self.cast.waveColors
        speck.age, speck.life, speck.color = -wave.starts, WAVE_LASTS, colors[index % #colors + 1]
        speck.wave, speck.turn = wave, index / WAVE_DOTS * TURN
    end
end

--- Goes round the axis, nearer or farther and higher as it lives.
local function GoRound(speck)
    local part = speck.age / speck.life
    local turn = speck.turn + speck.age * speck.spin
    local distance = speck.distance + (speck.farthest - speck.distance) * part
    local toFront = math.sin(turn)
    speck.x = math.cos(turn) * distance
    speck.y = speck.low + (speck.high - speck.low) * part - toFront * speck.depth
    speck.isBehind = toFront <= 0
end

local function Move(speck, elapsed)
    local wave = speck.wave
    if wave then
        local part = speck.age / speck.life
        local distance = wave.reach * (wave.falls and 1 - part ^ WAVE_FALL or math.sqrt(part))
        speck.x = math.cos(speck.turn) * distance
        speck.y = wave.y + math.sin(speck.turn) * distance * wave.flat
        return
    end
    if speck.spin then
        GoRound(speck)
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
    if speck.homeY and speck.age > speck.life * HOME_AFTER then
        local pull = HOME_PULL * elapsed
        speck.vx, speck.vy = speck.vx - speck.x * pull, speck.vy - (speck.y - speck.homeY) * pull
    end
    if speck.y < 0 and speck.rests then
        speck.y, speck.vy, speck.vx = 0, 0, speck.vx * math.exp(-GROUND_DRAG * elapsed)
    elseif speck.y < 0 and speck.gravity <= 0 then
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
    local color, layer = speck.color, speck.isBehind and BEHIND or IN_FRONT
    if dot.color ~= color then
        dot:SetVertexColor(color[1], color[2], color[3])
        dot.color = color
    end
    if dot.layer ~= layer then
        dot:SetDrawLayer(layer)
        dot.layer = layer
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

--- Draws a square without its corners, in three parts that are not over one another: it can be seen through.
function Specks:DrawRound(speck, size, alpha)
    local x, y, edge = speck.x, speck.y, (size - 1) / 2
    self:DrawDot(speck, 1, x, y, size, size - 2, alpha)
    self:DrawDot(speck, 2, x, y + edge, size - 2, 1, alpha)
    self:DrawDot(speck, 3, x, y - edge, size - 2, 1, alpha)
    self:KeepDots(speck, 3)
end

--- The color of a flame at some part of its life.
function Specks:GetFlameColor(part)
    for _, flame in ipairs(self.cast.flames) do
        if part <= flame.untilPart then
            return flame.color
        end
    end
end

function Specks:Draw(speck)
    local part = speck.age / speck.life
    local alpha = math.min(1, (1 - part) * FADE)
    local x, y = speck.x, speck.y
    if speck.wave then
        local strength = speck.wave.falls and part or 1 - part
        self:DrawDot(speck, 1, x, y, 1, 1, y >= WAVE_LOWEST and strength * WAVE_ALPHA or 0)
        return
    end
    if speck.isStar and math.sin(speck.age * STAR_BLINK) > STAR_OFF then
        self:DrawDot(speck, 1, x, y, STAR_ARM, 1, alpha)
        self:DrawDot(speck, 2, x, y, 1, STAR_ARM, alpha)
        self:KeepDots(speck, 2)
        return
    end
    local grown = 1 - part * speck.shrinks
    if speck.isFlame then
        grown = math.sin(math.min(1, part * FLAME_SPEED + FLAME_BORN) * math.pi)
        speck.color = self:GetFlameColor(part)
    end
    local size = math.max(1, ns.Round(speck.size * grown))
    if speck.isRound and size >= SMALLEST_ROUND then
        self:DrawRound(speck, size, alpha)
        return
    end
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
        self.credit = self.credit + elapsed * self.rate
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
