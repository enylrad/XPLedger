--[[----------------------------------------------------------------------------
    Levelkin - Choice motion
    Moves the buttons of a group where one is chosen: the light of the one that
    is pointed at comes and goes, that button grows a little, and the mark of the
    chosen one goes from button to button.

    A button grows around its middle, and without moving the ones beside it,
    because it stands in the middle of a slot. The slot is what is placed.
------------------------------------------------------------------------------]]

local _, ns = ...

local Easing, Motion = ns.Easing, ns.Motion

local GROWN = 0.035 -- parts of its size that a button grows while it is pointed at
local PRESSED = 0.03 -- and that it loses while it is pressed
local NEAR_SIZE = 0.0005 -- closer than this, a button has its size
local NEAR_PIXELS = 0.5 -- closer than this, the mark is there

local ChoiceMotion = {}
ChoiceMotion.__index = ChoiceMotion
ns.ChoiceMotion = ChoiceMotion

--- Creates the motion of the buttons that will be inside `parent`. Without a `mark`, none of them can be chosen.
function ChoiceMotion.New(parent, mark)
    local self = setmetatable({ parent = parent, mark = mark, markGlow = 0, buttons = {} }, ChoiceMotion)
    self.driver = CreateFrame("Frame", nil, parent)
    self.driver:Hide()
    self.driver:SetScript("OnUpdate", function(_, elapsed)
        self:Update(elapsed)
    end)
    if mark then
        mark:Hide()
    end
    return self
end

--- Adds a button, which gets its `slot`. Its `choice` is what it stands for. Its `light`, if it has one, is seen while
--- it is pointed at.
function ChoiceMotion:Add(button)
    self.buttons[#self.buttons + 1] = button
    button.slot = CreateFrame("Frame", nil, self.parent)
    button.glow, button.grown = 0, 1
    button:ClearAllPoints()
    button:SetPoint("CENTER", button.slot)
    if button.light then
        button.light:Hide()
    end
    for script, state in pairs({
        OnEnter = { "isPointedAt", true },
        OnLeave = { "isPointedAt", false },
        OnMouseDown = { "isPressed", true },
        OnMouseUp = { "isPressed", false },
    }) do
        local key, value = unpack(state)
        button:HookScript(script, function()
            button[key] = value
            self.driver:Show()
        end)
    end
end

--- Says if a button is pointed at, when it is something inside it that is.
function ChoiceMotion:Point(button, isPointedAt)
    button.isPointedAt = isPointedAt
    self.driver:Show()
end

function ChoiceMotion.SetButtonSize(button, width, height)
    button.slot:SetSize(width, height)
    button:SetSize(width, height)
end

--- Takes the mark to the button with that `choice`, or away if none has it.
function ChoiceMotion:Choose(choice)
    local button
    for _, candidate in ipairs(self.buttons) do
        if candidate.choice == choice then
            button = candidate
        end
    end
    if button == self.chosen then
        return
    end
    local last = self.chosen
    self.chosen = button
    if button then
        if last and not self.x then
            self.x, self.y, self.width, self.height = Motion.Measure(self.parent, last.slot)
        end
        if not (last and self.x) then
            self:RestMark()
        end
    end
    self.driver:Show()
end

--- Leaves the mark on its button, whatever the size of it is from now on.
function ChoiceMotion:RestMark()
    self.x = nil
    self.mark:ClearAllPoints()
    self.mark:SetAllPoints(self.chosen)
end

--- Leaves everything as it has to be at the end, with nothing pointed at.
function ChoiceMotion:Finish()
    for _, button in ipairs(self.buttons) do
        button.isPointedAt, button.isPressed = false, false
        button.glow, button.grown = 0, 1
        self.ShowButton(button)
    end
    if self.mark then
        self.markGlow = self.chosen and 1 or 0
        if self.chosen then
            self:RestMark()
        end
        self:ShowMark()
    end
    self.driver:Hide()
end

function ChoiceMotion.ShowButton(button)
    button:SetScale(button.grown)
    if button.light then
        button.light:SetAlpha(button.glow)
        button.light:SetShown(button.glow > 0)
    end
end

function ChoiceMotion:ShowMark()
    self.mark:SetAlpha(self.markGlow)
    self.mark:SetShown(self.markGlow > 0)
end

--- Returns a light a bit nearer to being on or out, and true once it is there.
local function Light(glow, isOn, part)
    local goal = isOn and 1 or 0
    glow = glow + (goal - glow) * part
    if math.abs(goal - glow) < Motion.DARK then
        return goal, true
    end
    return glow, false
end

--- Returns true once the button is still.
function ChoiceMotion.UpdateButton(button, part)
    local goal = 1 + (button.isPointedAt and GROWN or 0) - (button.isPressed and PRESSED or 0)
    local isLit, isGrown
    button.glow, isLit = Light(button.glow, button.isPointedAt, part)
    button.grown = button.grown + (goal - button.grown) * part
    isGrown = math.abs(goal - button.grown) < NEAR_SIZE
    if isGrown then
        button.grown = goal
    end
    ChoiceMotion.ShowButton(button)
    return isLit and isGrown
end

--- Returns true once the mark is on its button.
function ChoiceMotion:UpdateMark(elapsed)
    local isLit
    self.markGlow, isLit = Light(self.markGlow, self.chosen, Easing.Approach(elapsed, Motion.LIGHT_EASE))
    self:ShowMark()
    if not self.x or not self.chosen then
        return isLit
    end
    local x, y, width, height = Motion.Measure(self.parent, self.chosen.slot)
    Motion.Travel(self, Easing.Approach(elapsed, Motion.TRAVEL_EASE), x, y, width, height)
    if math.abs(x - self.x) + math.abs(y - self.y) < NEAR_PIXELS then
        self:RestMark()
        return isLit
    end
    -- It has the size of its button already, which may have grown.
    self.mark:ClearAllPoints()
    self.mark:SetPoint("CENTER", self.parent, "TOPLEFT", self.x + self.width / 2, self.y - self.height / 2)
    self.mark:SetSize(self.width * self.chosen.grown, self.height * self.chosen.grown)
    return false
end

function ChoiceMotion:Update(elapsed)
    elapsed = math.min(elapsed, Motion.LONGEST_FRAME)
    local part = Easing.Approach(elapsed, Motion.LIGHT_EASE)
    local isStill = true
    for _, button in ipairs(self.buttons) do
        isStill = self.UpdateButton(button, part) and isStill
    end
    if self.mark then
        isStill = self:UpdateMark(elapsed) and isStill
    end
    if isStill then
        self.driver:Hide()
    end
end
