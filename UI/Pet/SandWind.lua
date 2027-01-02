--[[----------------------------------------------------------------------------
    Levelkin - Pet: the whirlwind of sand
    What takes away the sand of the dragon and leaves the kitten in its middle:
    rings of grains, one over another, wider the higher they are. It stands up
    from the ground, and the ground is the first that it leaves.

    Positions are in pixels of the pet, from its axis and the ground.
------------------------------------------------------------------------------]]

local _, ns = ...

local PetSandWind = {}
ns.PetSandWind = PetSandWind

local Theme = ns.Theme

local TURN = 2 * math.pi

local BANDS = 10
local LOWEST, BAND_HEIGHT = 1, 4
local NARROWEST, WIDENS = 5, 1.8 -- radius of the first band, and how much more each one has
local FLATNESS = 0.24 -- how deep a band is compared with its width
local SPIN = 15 -- radians per second
local TWIST = 0.55 -- how far behind the one under it each band goes, in radians
-- It sways more the higher it is.
local SWAY_SPEED, SWAY_TWIST = 7, 0.5
local SWAY, SWAY_WIDENS = 0.5, 0.22

-- The grains of a band: the first one has FEWEST places, and each one GROWS more. In every GROUP of them, only the
-- first FILLED have a grain, so that it is seen to turn. One of every BIG_EVERY is bigger.
local FEWEST, GROWS = 12, 3
local GROUP, FILLED = 6, 4
local BIG_EVERY = 5

local RISES = 10 -- how much it goes up when it leaves
local FADES = 0.7

local BEHIND, IN_FRONT = "BORDER", "OVERLAY" -- the pet is between them

local Wind = {}
Wind.__index = Wind

--- Creates the whirlwind of a pet frame, hidden. `getPixel` returns the size of a pixel of the pet, in the ones of the
--- screen.
function PetSandWind.Create(frame, getPixel)
    return setmetatable({ frame = frame, getPixel = getPixel, grains = {} }, Wind)
end

--- Its textures are made the first time it blows, because most pets never see it.
function Wind:Load()
    if self.grains[1] then
        return
    end
    local colors = ns.PetSandSpecks.sand
    for band = 0, BANDS - 1 do
        local places = FEWEST + band * GROWS
        for place = 0, places - 1 do
            if place % GROUP < FILLED then
                local color = colors[(place + band) % #colors + 1]
                local grain = self.frame:CreateTexture(nil, BEHIND)
                grain:SetTexture(Theme.WHITE)
                grain:SetVertexColor(color[1], color[2], color[3])
                grain:Hide()
                grain.band, grain.turn = band, place / places * TURN - band * TWIST
                grain.size = (place + band) % BIG_EVERY == 0 and 2 or 1
                self.grains[#self.grains + 1] = grain
            end
        end
    end
end

--- Shows it at a moment, in seconds. `grown` is the part of it that stands, and `gone` the one that has left, from 0
--- to 1.
function Wind:Show(time, grown, gone)
    local pixel = self.getPixel()
    for _, grain in ipairs(self.grains) do
        local band = grain.band
        local isShown = band < grown * BANDS and band >= gone * BANDS
        grain:SetShown(isShown)
        if isShown then
            local turn, radius = time * SPIN + grain.turn, NARROWEST + band * WIDENS
            local toFront = math.sin(turn)
            local sway = math.sin(time * SWAY_SPEED + band * SWAY_TWIST) * (SWAY + band * SWAY_WIDENS)
            local x = math.cos(turn) * radius + sway
            local y = LOWEST + band * BAND_HEIGHT + gone * RISES - toFront * radius * FLATNESS
            grain:SetDrawLayer(toFront > 0 and IN_FRONT or BEHIND)
            grain:SetPoint("CENTER", self.frame, "BOTTOM", x * pixel, y * pixel)
            grain:SetSize(grain.size * pixel, grain.size * pixel)
            grain:SetAlpha(1 - gone * FADES)
        end
    end
end

function Wind:Hide()
    for _, grain in ipairs(self.grains) do
        grain:Hide()
    end
end
