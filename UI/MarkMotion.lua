--[[----------------------------------------------------------------------------
    XPLedger - Mark motion
    Moves the marks that say where something is.

      TabMark          the mark that goes from the last tab to the chosen one
      ProgressMotion   the experience bar, which fills up to what was gained
------------------------------------------------------------------------------]]

local _, ns = ...

local Theme, Easing, Motion = ns.Theme, ns.Easing, ns.Motion

-- Seconds.
local MARK_FADE = 0.14 -- what the mark of a tab takes to lose most of its light
local GAIN_EASE = 0.12 -- what the bar takes to cover most (63 %) of what was gained
local GLOW_FADE = 0.3 -- what the light over it takes to go out, once the bar is there

local MARK_LEVEL = 5 -- frame levels over the tab
local GLOW_LEVEL = 4 -- frame levels over the bar, which is made of several
local GLOW = { 1, 1, 1, 0.6 }
local NEAR_PIXELS = 0.5 -- closer than this, the mark is there
local NEAR_END = 0.004 -- parts of a level: closer than this to its end, the bar is full
local NEAR_GOAL = 0.01 -- and closer than this to its goal, its light starts to go out

--------------------------------------------------------------------------------
-- The mark of the tab
--------------------------------------------------------------------------------

local TabMark = {}
TabMark.__index = TabMark
ns.TabMark = TabMark

function TabMark.New(window, tab)
    local self = setmetatable({ window = window, frame = CreateFrame("Frame", nil, window) }, TabMark)
    self.frame:SetFrameLevel(tab:GetFrameLevel() + MARK_LEVEL)
    self.stays = Theme:AddTabMark(self.frame, tab)
    self.driver = CreateFrame("Frame", nil, window)
    self.driver:Hide()
    self.driver:SetScript("OnUpdate", function(_, elapsed)
        self:Update(elapsed)
    end)
    return self
end

--- Where a tab is in the window: its left, its top, its width and its height.
function TabMark:Measure(tab)
    local left, top = self.window:GetLeft(), self.window:GetTop()
    if left and tab:GetLeft() then
        return tab:GetLeft() - left, tab:GetTop() - top, tab:GetWidth(), tab:GetHeight()
    end
end

--- Goes to a tab, from the last one if the player sees it.
function TabMark:Go(tab, isSeen)
    if tab == self.tab then
        return
    end
    if self.tab and isSeen and not self.driver:IsShown() then
        self.x, self.y, self.width, self.height = self:Measure(self.tab)
    end
    self.tab, self.light = tab, 1
    if self.x and isSeen then
        self.frame:SetAlpha(1)
        self.frame:Show()
        self.driver:Show()
    else
        self:Rest()
    end
end

--- Stays on its tab, whatever its size is from now on, or goes out if it is only seen on its way.
function TabMark:Rest()
    self.driver:Hide()
    self.x = nil
    self.frame:ClearAllPoints()
    self.frame:SetAllPoints(self.tab)
    self.frame:SetShown(self.stays)
end

function TabMark:Update(elapsed)
    elapsed = math.min(elapsed, Motion.LONGEST_FRAME)
    local x, y, width, height = self:Measure(self.tab)
    local part = Easing.Approach(elapsed, Motion.TRAVEL_EASE)
    self.x, self.y = self.x + (x - self.x) * part, self.y + (y - self.y) * part
    self.width = self.width + (width - self.width) * part
    self.height = self.height + (height - self.height) * part
    self.frame:ClearAllPoints()
    self.frame:SetPoint("TOPLEFT", self.window, "TOPLEFT", self.x, self.y)
    self.frame:SetSize(self.width, self.height)
    local isThere = math.abs(x - self.x) + math.abs(y - self.y) < NEAR_PIXELS
    if not self.stays then
        self.light = self.light * (1 - Easing.Approach(elapsed, MARK_FADE))
        self.frame:SetAlpha(self.light)
        isThere = self.light < Motion.DARK
    end
    if isThere then
        self:Rest()
    end
end

--------------------------------------------------------------------------------
-- The experience bar
--------------------------------------------------------------------------------

local ProgressMotion = {}
ProgressMotion.__index = ProgressMotion
ns.ProgressMotion = ProgressMotion

--- Creates the motion of a bar made with Theme:CreateXPBar. `onFull` is called when the bar gets to the end of a level,
--- before it starts the next one.
function ProgressMotion.New(bar, onFull)
    local self = setmetatable({ bar = bar, onFull = onFull, light = 0, from = 0 }, ProgressMotion)
    self.frame = CreateFrame("Frame", nil, bar)
    self.frame:SetAllPoints()
    self.frame:SetFrameLevel(bar:GetFrameLevel() + GLOW_LEVEL)
    self.frame:Hide()
    self.glow = Theme:CreateTexture(self.frame, GLOW)
    self.frame:SetScript("OnUpdate", function(_, elapsed)
        self:Update(elapsed)
    end)
    return self
end

--- Takes the bar to its new values (see Launcher.GetBarValues). Nobody sees the way of one that is hidden.
function ProgressMotion:Set(progress, restedEnd, questEnd)
    self.rested, self.quest = restedEnd - progress, questEnd - progress
    if not self.goal or not self.bar:IsVisible() then
        self.goal, self.shown, self.light, self.isFilling = progress, progress, 0, false
        self.frame:Hide()
    elseif progress ~= self.goal then
        if self.light < Motion.DARK then
            self.from = self.shown
        end
        -- Less than before is another level: the bar gets to the end of this one first.
        self.isFilling = self.isFilling or progress < self.goal
        self.goal, self.light = progress, 1
        self.frame:Show()
    end
    self:Draw()
end

--- Returns true while the bar goes to the end of a level that is over.
function ProgressMotion:IsFilling()
    return self.isFilling == true
end

function ProgressMotion:Draw()
    local shown = self.shown
    self.bar:SetProgress(shown, math.min(shown + self.rested, 1), math.min(shown + self.quest, 1))
end

function ProgressMotion:Update(elapsed)
    elapsed = math.min(elapsed, Motion.LONGEST_FRAME)
    local goal = self.isFilling and 1 or self.goal
    self.shown = self.shown + (goal - self.shown) * Easing.Approach(elapsed, GAIN_EASE)
    if self.isFilling and goal - self.shown < NEAR_END then
        self.shown, self.from, self.isFilling = 0, 0, false
        if self.onFull then
            self.onFull()
        end
    elseif not self.isFilling and math.abs(goal - self.shown) < NEAR_GOAL then
        self.light = self.light * (1 - Easing.Approach(elapsed, GLOW_FADE))
    end
    if self.light < Motion.DARK then
        self.shown, self.light = self.goal, 0
        self.frame:Hide()
    end
    local width = self.bar:GetWidth()
    self.glow:SetPoint("TOPLEFT", width * self.from, 0)
    self.glow:SetPoint("BOTTOMLEFT", width * self.from, 0)
    self.glow:SetWidth(math.max(width * (self.shown - self.from), 1))
    self.frame:SetAlpha(self.light)
    self:Draw()
end
