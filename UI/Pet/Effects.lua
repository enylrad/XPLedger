--[[----------------------------------------------------------------------------
    XPLedger - Pet effects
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

local MAX_PARTICLES = 60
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
-- `rate` per second.
local EMITTERS = {
    party = { kind = "confetti", rate = 14, burst = 24 },
    happy = { kind = "sparkle", rate = 5, burst = 6 },
    victory = { kind = "sparkle", rate = 3, burst = 8 },
    boss = { kind = "confetti", rate = 14, burst = 30 },
    dive = { kind = "bubble", rate = 1.8, burst = 2 },
    gasp = { kind = "bubble", rate = 7, burst = 6 },
    sleep = { kind = "zee", rate = 1, burst = 1 },
    dance = { kind = "note", rate = 2, burst = 1 },
    level = { kind = "sparkle", rate = 3, burst = 6 },
    shadow = { kind = "zee", rate = 1, burst = 1 },
    love = { kind = "heart", rate = 3, burst = 2 },
    quest = { kind = "exclaim", rate = 0, burst = 1 },
    revive = { kind = "star", rate = 1.5, burst = 2 },
}

local function Random(low, high)
    return low + math.random() * (high - low)
end

local Effects = {}
Effects.__index = Effects

--- Creates the particle system of a pet frame. `getPixel` returns the size
--- of a sprite pixel in screen pixels.
function PetEffects.Create(frame, getPixel)
    return setmetatable({ frame = frame, getPixel = getPixel, particles = {}, pool = {}, credit = 0 }, Effects)
end

--- Starts the effect of a state or reaction (nil stops spawning).
function Effects:SetEmitter(name)
    self.emitter = name and EMITTERS[name]
    self.credit = 0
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
    region:SetSize(size, size)
    local remaining = 1 - particle.age / particle.life
    region:SetAlpha(math.min(1, remaining * (particle.kind == "confetti" and 3 or 2)))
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

function Effects:Update(elapsed)
    local emitter = self.emitter
    if emitter and emitter.rate > 0 then
        self.credit = self.credit + elapsed * emitter.rate
        while self.credit >= 1 do
            self.credit = self.credit - 1
            self:Spawn(emitter.kind)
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
