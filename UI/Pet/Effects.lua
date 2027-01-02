--[[----------------------------------------------------------------------------
    Levelkin - Pet effects
    Small particle system around the pet: confetti, sparkles, bubbles and
    the pixel art icons stored in the last row of the sprite sheets (hearts,
    music notes, stars, "!" and "Z"). The rage form has its own, in
    UI\Pet\Specks.lua.

    Positions and speeds are in sprite pixels from the bottom left corner of
    the pet, so the effects scale with it.
------------------------------------------------------------------------------]]

local _, ns = ...

local PetEffects = {}
ns.PetEffects = PetEffects

local Theme = ns.Theme
local PetSprite = ns.PetSprite

local MAX_PARTICLES = 80
local SPARKLE_TEXTURE = "Interface\\Cooldown\\star4"
local ICON_SIZE = 8
local WOBBLE_SPEED = 6

-- Icon index in the sheet (see ICONS in tools/pet/murloc-art.js).
local ICONS = { heart = 0, note = 1, star = 2, exclaim = 3, zee = 4 }

local CONFETTI_COLORS = {
    { 0.31, 0.76, 0.97 },
    { 0.96, 0.78, 0.30 },
    { 1, 0.44, 0.71 },
    { 0.57, 0.83, 0.42 },
    { 0.89, 0.41, 0.24 },
}

-- Particles spawned while an effect is active: `burst` when it starts, then
-- `rate` per second, and up to `rushRate` more the faster the player runs.
-- `also` is another one that goes on at the same time.
local EMITTERS = {
    party = { kind = "confetti", rate = 14, burst = 24 },
    happy = { kind = "sparkle", rate = 5, burst = 6 },
    victory = { kind = "sparkle", rate = 3, burst = 8 },
    boss = { kind = "confetti", rate = 14, burst = 30 },
    dive = { kind = "bubble", rate = 1.8, burst = 2 },
    gasp = { kind = "bubble", rate = 7, burst = 6 },
    run = { kind = "step", rate = 7 },
    sleep = { kind = "zee", rate = 1, burst = 1 },
    dance = { kind = "note", rate = 2, burst = 1 },
    level = { kind = "sparkle", rate = 3, burst = 6 },
    shadow = { kind = "zee", rate = 1, burst = 1 },
    love = { kind = "heart", rate = 3, burst = 2 },
    quest = { kind = "exclaim", rate = 0, burst = 1 },
    revive = { kind = "star", rate = 1.5, burst = 2 },
}

-- The ones of a single species, instead of those.
local OWN_EMITTERS = {
    murloc = { dash = { kind = "leaf", rate = 5, rushRate = 13, also = { kind = "step", rate = 7 } } },
    void = {
        run = { kind = "trail", rate = 26, rushRate = 40 },
        dash = { kind = "wake", rate = 24, rushRate = 42 },
    },
    kitten = {
        run = { kind = "kick", rate = 8, also = { kind = "wind", rate = 8 } },
        dash = { kind = "kick", rate = 8, rushRate = 8, also = { kind = "wind", rate = 9 } },
    },
}

-- The trail of Nihil: bits of the Void that it leaves behind, longer the faster it goes. Sunk into its rift it leaves
-- them along the ground, as a wake.
local TRAIL_COLORS = { { 0.36, 0.2, 0.66 }, { 0.48, 0.31, 0.82 }, { 0.65, 0.48, 0.94 } }
local TRAIL_SPARK, SPARK_CHANCE = { 0.5, 0.91, 1 }, 1 / 7
local TRAIL_LIFE, RUSH_LIFE = 0.5, 0.35
local TRAIL_SPEED, RUSH_SPEED = 34, 26

-- What jumps out of the rift with it.
local SPLASH_LIFE, SPLASH_GRAVITY = 0.5, -220

-- What falls from the bush of the murloc: its colors in tools/pet/hide-art.js.
local LEAF_COLORS = { { 0.16, 0.41, 0.35 }, { 0.34, 0.62, 0.44 }, { 0.1, 0.28, 0.26 } }
local LEAF_SIZE, LEAF_LIFE, FLAT_CHANCE = 2, 0.8, 2 / 3 -- most of them are seen from the side
local LEAF_SPEED, LEAF_LIFT, LEAF_GRAVITY = 16, 12, -68

local DUST_COLOR = { 0.85, 0.81, 0.68 }
local FEET, STEP_SPEED, STEP_LIFE = 8, 14, 0.45 -- from the middle to the side
local MIDDLE = PetSprite.SIZE / 2
local SMOKE_HEIGHT, SMOKE_START, SMOKE_SPEED, SMOKE_LIFE = 13, 4, 18, 0.7 -- it opens from the middle of the pet

-- How much of its life a particle takes to go out: the rest of it, times this.
local FADE = 2
local FADES = { confetti = 3, trail = 0.9, wake = 0.9, step = 1, kick = 1, wind = 0.9, smoke = 0.9 }

local IS_BEHIND = { trail = true, wake = true, leaf = true } -- they come out from behind the pet

local function Random(low, high)
    return low + math.random() * (high - low)
end

--- A color of the Void, with a spark now and then.
local function PickVoidColor()
    return math.random() < SPARK_CHANCE and TRAIL_SPARK or TRAIL_COLORS[math.random(1, #TRAIL_COLORS)]
end

local Effects = {}
Effects.__index = Effects

--- Creates the particle system of a pet frame. `getPixel` returns the size
--- of a sprite pixel in screen pixels.
function PetEffects.Create(frame, getPixel)
    return setmetatable(
        { frame = frame, getPixel = getPixel, particles = {}, pool = {}, credit = 0, alsoCredit = 0, rush = 0 },
        Effects
    )
end

--- How much the player runs, from 0 to 1.
function Effects:SetRush(rush)
    self.rush = rush
end

--- Starts the effect of a state or reaction (nil stops spawning).
function Effects:SetEmitter(name, species)
    local own = OWN_EMITTERS[species]
    self.emitter = name and (own and own[name] or EMITTERS[name])
    self.credit, self.alsoCredit = 0, 0
    if self.emitter and self.frame:IsShown() then
        for _ = 1, self.emitter.burst or 0 do
            self:Spawn(self.emitter.kind)
        end
    end
end

function Effects:Acquire(kind)
    local texture = table.remove(self.pool) or self.frame:CreateTexture(nil, "OVERLAY")
    texture:SetTexCoord(0, 1, 0, 1)
    if kind == "sparkle" then
        texture:SetTexture(SPARKLE_TEXTURE)
        texture:SetBlendMode("ADD")
    elseif ICONS[kind] then
        local index = ICONS[kind]
        local perRow = PetSprite.SIZE / ICON_SIZE
        local sheetWidth = PetSprite.SIZE * PetSprite.COLUMNS
        local sheetHeight = PetSprite.SIZE * PetSprite.ROWS
        local left = (index % perRow) * ICON_SIZE
        local top = (PetSprite.ROWS - 1) * PetSprite.SIZE + math.floor(index / perRow) * ICON_SIZE
        texture:SetTexture(PetSprite.GetTexture("murloc"), nil, nil, "NEAREST")
        texture:SetTexCoord(
            left / sheetWidth,
            (left + ICON_SIZE) / sheetWidth,
            top / sheetHeight,
            (top + ICON_SIZE) / sheetHeight
        )
        texture:SetBlendMode("BLEND")
    else
        texture:SetTexture(Theme.WHITE)
        texture:SetBlendMode("BLEND")
    end
    texture:SetVertexColor(1, 1, 1, 1)
    texture:SetDrawLayer(IS_BEHIND[kind] and "BACKGROUND" or "OVERLAY")
    return texture
end

--- Spawns one particle of the given kind.
function Effects:Spawn(kind)
    if #self.particles >= MAX_PARTICLES then
        return
    end
    local region = self:Acquire(kind)
    local particle = { region = region, kind = kind, age = 0, phase = Random(0, 6.28), vx = 0, vy = 0 }
    if kind == "confetti" then
        local color = CONFETTI_COLORS[math.random(1, #CONFETTI_COLORS)]
        region:SetVertexColor(color[1], color[2], color[3], 1)
        particle.size = 1
        particle.x, particle.y = Random(4, 28), Random(24, 32)
        particle.vx, particle.vy = Random(-8, 8), Random(8, 22)
        particle.gravity = -40
        particle.life = Random(1.2, 1.8)
    elseif kind == "sparkle" then
        region:SetVertexColor(1, 0.85, 0.35, 1)
        particle.size = Random(4, 7)
        particle.x, particle.y = Random(2, 30), Random(4, 26)
        particle.vy = Random(4, 10)
        particle.life = Random(0.6, 1)
    elseif kind == "bubble" then
        region:SetVertexColor(0.7, 0.9, 1, 0.75)
        particle.size = math.random(1, 2)
        -- At both sides, so that they are seen.
        particle.x, particle.y = math.random() < 0.5 and Random(2, 5) or Random(27, 30), Random(10, 18)
        particle.vy = Random(8, 12)
        particle.wobble = 1.5
        particle.life = Random(1.2, 1.8)
    elseif kind == "dust" then
        region:SetVertexColor(0.85, 0.81, 0.68, 1)
        particle.size = Random(1, 2)
        particle.x, particle.y = Random(9, 23), 1
        particle.vx, particle.vy = Random(-14, 14), Random(3, 8)
        particle.gravity = -18
        particle.life = Random(0.3, 0.5)
    elseif kind == "step" or kind == "kick" then
        -- What its feet raise: at both sides when it runs towards us, and behind when it runs to the right.
        local side = kind == "step" and math.random() < 0.5 and 1 or -1
        region:SetVertexColor(DUST_COLOR[1], DUST_COLOR[2], DUST_COLOR[3], 1)
        particle.size = 2
        particle.growth = -1 / STEP_LIFE
        particle.x, particle.y = MIDDLE + side * (FEET + Random(0, 3)), Random(1, 3)
        particle.vx, particle.vy = side * STEP_SPEED, 7
        particle.life = STEP_LIFE
    elseif kind == "smoke" then
        local angle, speed = particle.phase, Random(0.4, 1) * SMOKE_SPEED
        local aside, up = math.cos(angle), math.sin(angle)
        region:SetVertexColor(DUST_COLOR[1], DUST_COLOR[2], DUST_COLOR[3], 1)
        particle.size = Random(3, 5)
        particle.growth = (1 - particle.size) / SMOKE_LIFE
        particle.x, particle.y = MIDDLE + aside * SMOKE_START, SMOKE_HEIGHT + up * SMOKE_START
        particle.vx, particle.vy = aside * speed, up * speed
        particle.life = SMOKE_LIFE
    elseif kind == "wind" then
        region:SetVertexColor(1, 0.96, 0.88, 1)
        particle.size, particle.thickness = Random(4, 6), 0.5
        particle.x, particle.y = 5, Random(6, 26)
        particle.vx = -40
        particle.life = 0.3
    elseif kind == "leaf" then
        local side = math.random() < 0.5 and 1 or -1
        local color = LEAF_COLORS[math.random(1, #LEAF_COLORS)]
        region:SetVertexColor(color[1], color[2], color[3], 1)
        particle.size, particle.thickness = LEAF_SIZE, math.random() < FLAT_CHANCE and LEAF_SIZE / 2 or LEAF_SIZE
        particle.x, particle.y = MIDDLE + side * Random(9, 13), Random(12, 24)
        particle.vx, particle.vy = side * LEAF_SPEED, LEAF_LIFT
        particle.gravity = LEAF_GRAVITY
        particle.life = LEAF_LIFE
    elseif kind == "splash" then
        local side = math.random() < 0.5 and 1 or -1
        local color = PickVoidColor()
        region:SetVertexColor(color[1], color[2], color[3], 1)
        particle.size = math.random(1, 2)
        particle.x, particle.y = MIDDLE + side * Random(3, 11), 4
        particle.vx, particle.vy = side * Random(8, 20), Random(34, 64)
        particle.gravity = SPLASH_GRAVITY
        particle.life = SPLASH_LIFE
    elseif kind == "trail" or kind == "wake" then
        local color = PickVoidColor()
        region:SetVertexColor(color[1], color[2], color[3], 1)
        particle.life = TRAIL_LIFE + RUSH_LIFE * self.rush
        particle.size = Random(2, 4)
        particle.growth = (1 - particle.size) / particle.life
        if kind == "trail" then
            particle.x, particle.y = MIDDLE + Random(3, 10), Random(5, 21)
        else
            particle.x, particle.y = MIDDLE + Random(6, 12), Random(2.5, 7.5)
        end
        particle.vx = TRAIL_SPEED + RUSH_SPEED * self.rush
        particle.wobble, particle.wobbleSpeed = 0.6, 9
    elseif kind == "zee" then
        -- One after another on the same way: up to three at once, each larger than the one under it.
        particle.size = 4
        particle.life = 2.8
        particle.growth = particle.size / particle.life
        particle.x, particle.y = 21, 24
        particle.vx, particle.vy = 3.6, 6.2
        particle.wobble, particle.wobbleSpeed, particle.phase = 0.6, 3, 0
    elseif kind == "note" then
        particle.size = 7
        particle.x, particle.y = Random(4, 28), Random(20, 26)
        particle.vx, particle.vy = Random(-3, 3), Random(5, 8)
        particle.wobble = 1
        particle.life = 1.6
    elseif kind == "heart" then
        particle.size = 6
        particle.x, particle.y = Random(10, 22), 24
        particle.vx, particle.vy = Random(-2, 2), Random(6, 9)
        particle.life = 1.4
    elseif kind == "exclaim" then
        particle.size = 8
        particle.x, particle.y = 25, 28
        particle.vy = 3
        particle.life = 1.4
    elseif kind == "star" then
        -- Orbits above the head.
        particle.size = 5
        particle.orbit = true
        particle.life = Random(1.4, 2)
    end
    region:Show()
    self.particles[#self.particles + 1] = particle
    self:Place(particle)
end

--- Spawns several particles of a kind at once.
function Effects:Burst(kind, count)
    for _ = 1, count do
        self:Spawn(kind)
    end
end

function Effects:Place(particle)
    local pixel = self.getPixel()
    local region = particle.region
    local x, y = particle.x, particle.y
    if particle.orbit then
        local angle = particle.phase + particle.age * 4
        x, y = 16 + math.cos(angle) * 9, 27 + math.sin(angle) * 2.5
    elseif particle.wobble then
        local speed = particle.wobbleSpeed or WOBBLE_SPEED
        x = x + math.sin(particle.age * speed + particle.phase) * particle.wobble
    end
    region:ClearAllPoints()
    region:SetPoint("CENTER", self.frame, "BOTTOMLEFT", x * pixel, y * pixel)
    local size = (particle.size + (particle.growth or 0) * particle.age) * pixel
    region:SetSize(size, particle.thickness and particle.thickness * pixel or size)
    local remaining = 1 - particle.age / particle.life
    region:SetAlpha(math.min(1, remaining * (FADES[particle.kind] or FADE)))
end

function Effects:Release(particle)
    particle.region:Hide()
    self.pool[#self.pool + 1] = particle.region
end

function Effects:Clear()
    for i = 1, #self.particles do
        self:Release(self.particles[i])
    end
    self.particles = {}
end

--- Spawns what an emitter gives in `elapsed` seconds. `credit` is the part of a particle that was left from before, and
--- it returns the one that is left now.
function Effects:Emit(emitter, credit, elapsed)
    credit = credit + elapsed * (emitter.rate + (emitter.rushRate or 0) * self.rush)
    while credit >= 1 do
        credit = credit - 1
        self:Spawn(emitter.kind)
    end
    return credit
end

function Effects:Update(elapsed)
    local emitter = self.emitter
    if emitter then
        self.credit = self:Emit(emitter, self.credit, elapsed)
        if emitter.also then
            self.alsoCredit = self:Emit(emitter.also, self.alsoCredit, elapsed)
        end
    end
    -- Runs every frame while the pet is shown: the list is compacted in
    -- place, so nothing is allocated (and there is no work at all when no
    -- particle is alive).
    local particles = self.particles
    local count = #particles
    if count == 0 then
        return
    end
    local alive = 0
    for i = 1, count do
        local particle = particles[i]
        particles[i] = nil
        particle.age = particle.age + elapsed
        if particle.age >= particle.life then
            self:Release(particle)
        else
            particle.vy = particle.vy + (particle.gravity or 0) * elapsed
            particle.x = (particle.x or 0) + particle.vx * elapsed
            particle.y = (particle.y or 0) + particle.vy * elapsed
            self:Place(particle)
            alive = alive + 1
            particles[alive] = particle
        end
    end
end
