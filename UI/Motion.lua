--[[----------------------------------------------------------------------------
    XPLedger - Motion
    Moves what is seen of the main window. What the player does never waits for
    it: a click counts at once, and a number is the new one from the first frame.

      WindowMotion   the window appears and goes away
      PageMotion     a page that opens appears, and its bars grow one after another

    The lists are in UI\ListMotion.lua, the tabs and the experience bar in
    UI\MarkMotion.lua, and the buttons of the welcome in UI\ChoiceMotion.lua.

    Nothing here runs when nothing moves: each one has a frame whose OnUpdate
    stops because the frame is hidden.
------------------------------------------------------------------------------]]

local _, ns = ...

local Easing = ns.Easing

-- What the files that move something share.
local Motion = {
    LONGEST_FRAME = 0.05, -- seconds: after a hitch a motion goes on, instead of jumping to its end
    TRAVEL_EASE = 0.038, -- seconds that a light takes to cover most (63 %) of its way
    LIGHT_EASE = 0.045, -- and that it takes to light up or go out
    DARK = 0.02, -- a light weaker than this is out
}
ns.Motion = Motion

--- Returns where a region is in a window of its same scale: its left, its top, its width and its height. Nothing until
--- both have their place.
function Motion.Measure(window, region)
    local left, top = window:GetLeft(), window:GetTop()
    if left and region:GetLeft() then
        return region:GetLeft() - left, region:GetTop() - top, region:GetWidth(), region:GetHeight()
    end
end

--- Takes the place and the size that a mark keeps (`x`, `y`, `width`, `height`) a part of the way to others.
function Motion.Travel(mark, part, x, y, width, height)
    mark.x, mark.y = mark.x + (x - mark.x) * part, mark.y + (y - mark.y) * part
    mark.width = mark.width + (width - mark.width) * part
    mark.height = mark.height + (height - mark.height) * part
end

-- Seconds.
local OPEN_TIME, CLOSE_TIME = 0.15, 0.17
local PAGE_TIME = 0.11
local BAR_TIME = 0.15 -- what a bar takes to grow
local BARS_SPREAD = 0.11 -- between the first bar that grows and the last one
local BARS_TIME = BAR_TIME + BARS_SPREAD

local OPEN_STEP, CLOSE_STEP = 10, 6 -- pixels that the window goes up when it appears, and down when it goes away
local MIN_BAR = 1 -- pixels

--------------------------------------------------------------------------------
-- The window
--------------------------------------------------------------------------------

local WindowMotion = {}
WindowMotion.__index = WindowMotion
ns.WindowMotion = WindowMotion

--- Creates the motion of a hidden window. `place(drop)` puts it in its place, `drop` pixels lower.
function WindowMotion.New(window, place)
    local self = setmetatable({ window = window, place = place, isOpen = false }, WindowMotion)
    -- It covers the window, because it also stops the clicks while the window goes away.
    self.driver = CreateFrame("Frame", nil, window)
    self.driver:SetFrameStrata("DIALOG")
    self.driver:SetAllPoints()
    self.driver:Hide()
    self.driver:SetScript("OnUpdate", function(_, elapsed)
        self:Update(elapsed)
    end)
    return self
end

--- Creates what closes with Escape a window that takes its time to go away, and is shown and hidden with it. Escape
--- hides at once the frames of its list, so the one in it is this, which is empty. It is still shown for the game when
--- the whole interface is hidden, which closes nothing.
function WindowMotion.CreateEscape(name, close)
    local escape = CreateFrame("Frame", name, UIParent)
    escape:Hide()
    escape:SetScript("OnHide", function()
        if not escape:IsShown() then
            close()
        end
    end)
    tinsert(UISpecialFrames, name)
    return escape
end

function WindowMotion:Open()
    -- A window that was going away comes back from where it is.
    local shown = self.window:IsShown() and self.window:GetAlpha() or 0
    self.age, self.closing, self.isOpen = Easing.OutAt(shown) * OPEN_TIME, nil, true
    self.driver:EnableMouse(false)
    self.driver:Show()
    self:Update(0)
    self.window:Show()
end

function WindowMotion:Close()
    self.closing, self.isOpen = 0, false
    self.driver:EnableMouse(true)
    self.driver:Show()
end

--- Leaves an open window in its place, before the player moves it.
function WindowMotion:Finish()
    self.age = OPEN_TIME
    self:Update(0)
end

function WindowMotion:Update(elapsed)
    elapsed = math.min(elapsed, Motion.LONGEST_FRAME)
    self.age = self.age + elapsed
    local opened, gone = Easing.Out(self.age / OPEN_TIME), 0
    if self.closing then
        self.closing = self.closing + elapsed
        gone = math.min(self.closing / CLOSE_TIME, 1)
    end
    self.window:SetAlpha(opened * (1 - gone))
    self.place(OPEN_STEP * (1 - opened) + CLOSE_STEP * gone)
    if gone == 1 then
        self.window:Hide()
    end
    if gone == 1 or (opened == 1 and not self.closing) then
        self.driver:Hide()
    end
end

--------------------------------------------------------------------------------
-- The page
--------------------------------------------------------------------------------

local PageMotion = { bars = {}, turns = 0, age = BARS_TIME }
ns.PageMotion = PageMotion

--- Starts showing a page. The bars that it draws now grow with PageMotion:Grow.
function PageMotion:Start(page)
    self:Finish()
    if not self.driver then
        self.driver = CreateFrame("Frame")
        self.driver:SetScript("OnUpdate", function(_, elapsed)
            self:Update(elapsed)
        end)
    end
    self.page, self.age = page, 0
    self.driver:SetParent(page) -- it stops with the page
    self.driver:Show()
    page:SetAlpha(0)
end

--- Gives a bar its size with `resize`, the name of its method ("SetWidth" or "SetHeight"). On a page that is opening it
--- grows up to there, at the same time as `sibling` if it stands on another bar.
function PageMotion:Grow(bar, resize, size, sibling)
    bar.fullSize, bar.resize = math.max(size, MIN_BAR), resize
    if self.age >= BARS_TIME then
        bar[resize](bar, bar.fullSize)
        return
    end
    if not bar.turn then
        self.bars[#self.bars + 1] = bar
        if not sibling then
            self.turns = self.turns + 1
        end
        bar.turn = sibling and sibling.turn or self.turns
    end
    self:Resize(bar)
end

--- Leaves alone a texture that was a bar and is now something else.
function PageMotion.Release(texture)
    texture.fullSize = nil
end

function PageMotion:Resize(bar)
    if bar.fullSize then
        local grown = Easing.Out(Easing.Turn(self.age, bar.turn, self.turns, BAR_TIME, BARS_SPREAD))
        bar[bar.resize](bar, math.max(bar.fullSize * grown, MIN_BAR))
    end
end

function PageMotion:Update(elapsed)
    self.age = self.age + math.min(elapsed, Motion.LONGEST_FRAME)
    self.page:SetAlpha(Easing.Out(self.age / PAGE_TIME))
    for i = 1, #self.bars do
        self:Resize(self.bars[i])
    end
    if self.age >= BARS_TIME then
        self:Finish()
    end
end

--- Leaves the page as it has to be at the end.
function PageMotion:Finish()
    if not self.page then
        return
    end
    self.age = BARS_TIME
    self.page:SetAlpha(1)
    for i = #self.bars, 1, -1 do
        self:Resize(self.bars[i])
        self.bars[i].turn, self.bars[i] = nil, nil
    end
    self.turns = 0
    self.driver:Hide()
end
