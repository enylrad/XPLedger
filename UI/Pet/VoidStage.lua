--[[----------------------------------------------------------------------------
    Levelkin - Pet: what the rage form has around it
    The crystals of Void that turn around it, in front of it and behind, and the
    cracks that open in the ground where it strikes. UI\Pet\VoidRage.lua says when.

    Positions are in pixels of the pet, from its axis and the ground.
------------------------------------------------------------------------------]]

local _, ns = ...

local PetVoidStage = {}
ns.PetVoidStage = PetVoidStage

local PetSprite = ns.PetSprite
local Theme = ns.Theme

-- The crystal is in the upper left corner of this row of the sheet of the species (CRYSTAL in tools/pet/rage-art.js).
local CRYSTAL_ROW = 23
local CRYSTAL_WIDTH, CRYSTAL_HEIGHT = 5, 7

local CRYSTALS = 5
local ORBIT_X, ORBIT_Y = 42, 8 -- how far they are from the middle
local ORBIT_MIDDLE = 30 -- how high it is
local SWAY = 2 -- how much each one goes up and down apart from the orbit
local FOLLOW = 9 -- how fast they get to the distance they are asked for, per second
local NEAREST = 0.06 -- part of the orbit in which they are not seen
local BEHIND, IN_FRONT = "BORDER", "OVERLAY" -- the pet is between them

-- Two cracks to each side, the second one longer and lower.
local CRACKS = {
    { side = -1, length = 18, low = 0 },
    { side = -1, length = 26, low = 1 },
    { side = 1, length = 18, low = 0 },
    { side = 1, length = 26, low = 1 },
}
local CRACK_START = 18 -- pixels from the axis
local CRACK_THICK = 5 -- its first pixels are two wide
local CRACK_BENDS = 0.4 -- chance of each pixel to go up or down
local CRACK_HIGHEST, CRACK_LOWEST = 2, -1
local CRACK_LASTS = 0.9 -- seconds
local CRACK_OPENS = 0.1
local CRACK_LIT = 0.7 -- part of it that shines at the beginning
local LIT = { 0.72, 0.96, 1 }
local DARK = { 0.29, 0.18, 0.63 }

local Stage = {}
Stage.__index = Stage

--- Creates what goes around the rage form of a pet frame, hidden. `getPixel` returns the size of a pixel of the pet, in
--- the ones of the screen.
function PetVoidStage.Create(frame, getPixel)
    local stage = setmetatable({ frame = frame, getPixel = getPixel, crystals = {}, cracks = {} }, Stage)
    for i = 1, CRYSTALS do
        stage.crystals[i] = PetSprite.CreateTexture(frame, BEHIND)
    end
    stage:Reset()
    return stage
end

--- Takes the crystal from the sheet of a species.
function Stage:Load(species)
    local width, height = PetSprite.SIZE * PetSprite.COLUMNS, PetSprite.SIZE * PetSprite.ROWS
    local top = CRYSTAL_ROW * PetSprite.SIZE
    for _, crystal in ipairs(self.crystals) do
        crystal:SetTexture(PetSprite.GetTexture(species), nil, nil, "NEAREST")
        crystal:SetTexCoord(0, CRYSTAL_WIDTH / width, top / height, (top + CRYSTAL_HEIGHT) / height)
    end
end

--- Hides everything, for the next time.
function Stage:Reset()
    self.reach, self.turn, self.crackAge = 0, 0, nil
    for _, crystal in ipairs(self.crystals) do
        crystal:Hide()
    end
    for _, dot in ipairs(self.cracks) do
        dot:Hide()
    end
end

--- Opens the ground at both sides.
function Stage:Crack()
    self.crackAge = 0
    local pixel = self.getPixel()
    local count = 0
    for _, crack in ipairs(CRACKS) do
        local high = 0
        for i = 0, crack.length - 1 do
            if math.random() < CRACK_BENDS then
                high = ns.Clamp(high + (math.random() < 0.5 and 1 or -1), CRACK_LOWEST, CRACK_HIGHEST)
            end
            count = count + 1
            local dot = self.cracks[count]
            if not dot then
                dot = self.frame:CreateTexture(nil, BEHIND)
                dot:SetTexture(Theme.WHITE)
                self.cracks[count] = dot
            end
            dot.part = i / crack.length
            dot:SetSize((i < CRACK_THICK and 2 or 1) * pixel, pixel)
            dot:SetPoint(
                "TOP",
                self.frame,
                "BOTTOM",
                crack.side * (CRACK_START + i) * pixel,
                (high - crack.low) * pixel
            )
            dot:Hide()
        end
    end
end

function Stage:UpdateCracks(elapsed)
    if not self.crackAge then
        return
    end
    self.crackAge = self.crackAge + elapsed
    local left = 1 - self.crackAge / CRACK_LASTS
    if left <= 0 then
        self.crackAge = nil
    end
    for _, dot in ipairs(self.cracks) do
        dot:SetShown(left > 0 and dot.part < self.crackAge / CRACK_OPENS)
        local color = dot.part < left * CRACK_LIT and LIT or DARK
        dot:SetVertexColor(color[1], color[2], color[3], math.max(0, left))
    end
end

function Stage:UpdateCrystals(elapsed, reach, speed)
    self.reach = self.reach + (reach - self.reach) * math.min(1, elapsed * FOLLOW)
    self.turn = self.turn + elapsed * speed
    local isShown = self.reach > NEAREST
    local pixel = self.getPixel()
    for i, crystal in ipairs(self.crystals) do
        crystal:SetShown(isShown)
        if isShown then
            local before = i - 1 -- the crystals that go before it
            local turn = self.turn + before * 2 * math.pi / CRYSTALS
            local x = math.cos(turn) * ORBIT_X * self.reach
            local y = ORBIT_MIDDLE - math.sin(turn) * ORBIT_Y * self.reach + math.sin(turn * 2 + before) * SWAY
            crystal:SetDrawLayer(math.sin(turn) > 0 and IN_FRONT or BEHIND)
            crystal:SetPoint("CENTER", self.frame, "BOTTOM", x * pixel, y * pixel)
            crystal:SetSize(CRYSTAL_WIDTH * pixel, CRYSTAL_HEIGHT * pixel)
        end
    end
end

--- Moves everything. `reach` is the part of their orbit where the crystals go, and `speed` how fast they turn.
function Stage:Update(elapsed, reach, speed)
    self:UpdateCracks(elapsed)
    self:UpdateCrystals(elapsed, reach, speed)
end
