--[[----------------------------------------------------------------------------
    XPLedger - Pet plinth
    The box the pet stands on, which shows the experience: the level at the left,
    and a text over the bar at its right. Each part can be turned off, and the
    others take its place. At the level cap there is nothing to show, not even
    the level, and the pet is alone.

    Only its width follows the size of the pet. Its texts always measure the same.
------------------------------------------------------------------------------]]

local _, ns = ...

local PetPlinth = {}
ns.PetPlinth = PetPlinth

local Theme = ns.Theme

local PADDING = 3 -- between the lines of the box and what is inside
local LEVEL_SIZE = 22
local BAR_HEIGHT = 8
local TEXT_HEIGHT = LEVEL_SIZE - BAR_HEIGHT
local LEVEL_GAP = 6 -- between the level and what is at its right
local TEXT_GAP = 8 -- between the two figures
local LEAST_WIDTH = 52 -- of the bar and the text, under a small pet
local WIDE_PET = 112 -- a pet of this size has room under it for a second figure

local Plinth = {}
Plinth.__index = Plinth

--- Creates the plinth under the frame of a pet.
function PetPlinth.Create(pet)
    local frame, lineWidth = Theme:CreateBox(pet)
    frame:SetPoint("TOP", pet, "BOTTOM")
    frame:Hide()
    local inset = lineWidth + PADDING
    local self = setmetatable({ pet = pet, frame = frame, inset = inset }, Plinth)

    self.levelBox = CreateFrame("Frame", nil, frame)
    self.levelBox:SetSize(LEVEL_SIZE, LEVEL_SIZE)
    self.levelBox:SetPoint("LEFT", inset, 0)
    Theme:AddLevelBoxArt(self.levelBox)
    self.level = Theme:CreateText(self.levelBox, "accent", "CENTER")
    self.level:SetPoint("CENTER")

    self.text = Theme:CreateText(frame, "label")
    self.secondText = Theme:CreateText(frame, "label", "RIGHT")

    self.bar = Theme:CreateXPBar(frame)
    self.bar:SetHeight(BAR_HEIGHT)
    self.motion = ns.ProgressMotion.New(self.bar, function()
        self:ShowLevel()
    end)
    return self
end

--- Shows what the player chose of an estimate of the tracker.
function Plinth:Update(estimate)
    local settings = ns.settings.pet
    local hasText = settings.textMode ~= "none"
    local isStopped = estimate.disabled and not estimate.atMaxLevel
    local hasExperience = isStopped or not estimate.blocked
    local isShown = hasExperience and (settings.badge or settings.bar or hasText)
    self.frame:SetShown(isShown)
    if not isShown then
        self.pet:SetClampRectInsets(0, 0, 0, 0)
        return
    end

    self.levelBox:SetShown(settings.badge)
    self.bar:SetShown(settings.bar)
    self:SetStopped(isStopped)
    self:SetTexts(estimate, hasText and settings.textMode, isStopped)
    self:Place(settings.badge, settings.bar, hasText)

    local progress, restedEnd, questEnd = ns.Launcher.GetBarValues(estimate)
    if isStopped then
        restedEnd, questEnd = progress, progress
    end
    self.motion:Set(progress, restedEnd, questEnd)
    self.levelNumber = estimate.level
    if not self.motion:IsFilling() then
        self:ShowLevel()
    end
end

--- The number of a new level waits until the bar gets to the end of the last one.
function Plinth:ShowLevel()
    self.level:SetText(self.levelNumber)
end

--- Everything is gray while the experience is turned off.
function Plinth:SetStopped(isStopped)
    local colors = Theme.colors
    local levelColor = isStopped and colors.muted or colors.accent
    local textColor = isStopped and colors.muted or colors.text
    self.level:SetTextColor(levelColor[1], levelColor[2], levelColor[3])
    self.text:SetTextColor(textColor[1], textColor[2], textColor[3])
    self.secondText:SetTextColor(levelColor[1], levelColor[2], levelColor[3])
    self.bar:SetStopped(isStopped)
end

--- Writes the chosen figure and, under a large pet, how far the level is too (or the time left, if that is the one).
function Plinth:SetTexts(estimate, mode, isStopped)
    local text, secondText = "", ""
    if mode and isStopped then
        text = ns.L["PET_XP_DISABLED"]
    elseif mode then
        text = ns.Launcher.BuildTexts(estimate, mode)
        if self.pet:GetWidth() >= WIDE_PET then
            secondText = ns.Launcher.BuildTexts(estimate, mode == "percent" and "eta" or "percent")
        end
    end
    self.text:SetText(text)
    self.secondText:SetText(secondText)
end

--- Places the parts that are shown, and makes the plinth as large as they need.
function Plinth:Place(hasLevel, hasBar, hasText)
    local inset, petWidth = self.inset, self.pet:GetWidth()
    local left, width, height = inset, LEVEL_SIZE + inset * 2, LEVEL_SIZE
    if hasBar or hasText then
        left = inset + (hasLevel and LEVEL_SIZE + LEVEL_GAP or 0)
        local second = self.secondText:GetStringWidth()
        local textWidth = self.text:GetStringWidth() + (second > 0 and second + TEXT_GAP or 0)
        width = math.max(petWidth, left + math.max(LEAST_WIDTH, textWidth) + inset)
        if not hasLevel and not (hasBar and hasText) then
            height = hasBar and BAR_HEIGHT or TEXT_HEIGHT
        end
    end
    self.frame:SetSize(width, height + inset * 2)

    local textY = hasBar and BAR_HEIGHT / 2 or 0
    self.text:ClearAllPoints()
    self.text:SetPoint("LEFT", left, textY)
    self.secondText:ClearAllPoints()
    self.secondText:SetPoint("RIGHT", -inset, textY)
    local barY = hasText and -TEXT_HEIGHT / 2 or 0
    self.bar:ClearAllPoints()
    self.bar:SetPoint("LEFT", left, barY)
    self.bar:SetPoint("RIGHT", -inset, barY)

    -- The plinth does not leave the screen either.
    local side = math.max(0, (width - petWidth) / 2)
    self.pet:SetClampRectInsets(-side, side, 0, -self.frame:GetHeight())
end
