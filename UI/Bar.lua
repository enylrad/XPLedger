--[[----------------------------------------------------------------------------
    Levelkin - Bar
    The small box that is loose on the screen: the level at the left and, at its
    right, the time to level up and how far the level is, over the experience
    bar. The pet stands on it, when there is one, and the two move together.

      Left-click   toggle the main window
      Right-click  lock / unlock the position
      Drag         move (when unlocked)

    What is placed, dragged and kept on the screen is an anchor that draws
    nothing. The box is on it, and so is the pet, which stays in its place when
    the box is hidden.
------------------------------------------------------------------------------]]

local _, ns = ...

local Bar = ns:NewModule("Bar")
Bar.boxes = {} -- one for each style that has been on the screen
local Theme = ns.Theme

local DEFAULT_POSITION = { "CENTER", "CENTER", 0, -200 }

local WIDTH = 150
local PADDING = 3 -- between the lines of the box and what is inside
local LEVEL_SIZE, BAR_HEIGHT = 22, 8
local TEXT_Y = BAR_HEIGHT / 2 -- the middle of the texts, from the one of the level
local BAR_Y = (BAR_HEIGHT - LEVEL_SIZE) / 2 -- and the one of the experience bar, which ends where the level does
local LEVEL_GAP = 6 -- between the level and what is at its right
local TEXT_GAP = 8 -- between the two figures
local TOOLTIP_GAP = 4
-- How far the pet comes down over the edge of the box: as much as it can without reaching the figures.
local RIDER_DEPTH = 5

--------------------------------------------------------------------------------
-- Settings helpers
--------------------------------------------------------------------------------

local function GetSettings()
    return ns.settings.bar
end

function Bar:IsLocked()
    return GetSettings().locked
end

local function GetSavedPosition()
    if GetSettings().perCharacter then
        return ns.char.barPosition
    end
    return GetSettings().position
end

local function SavePosition(position)
    if GetSettings().perCharacter then
        ns.char.barPosition = position
    else
        GetSettings().position = position
    end
end

--------------------------------------------------------------------------------
-- Frame construction
--------------------------------------------------------------------------------

--- Creates the box with its texts and its experience bar, all of them empty.
function Bar.CreateBox(parent, frameType, name)
    local frame, lineWidth = Theme:CreateBox(parent, frameType, name)
    local inset = lineWidth + PADDING
    frame:SetSize(WIDTH, LEVEL_SIZE + inset * 2)

    local box = CreateFrame("Frame", nil, frame)
    box:SetPoint("LEFT", inset, 0)
    box:SetSize(LEVEL_SIZE, LEVEL_SIZE)
    Theme:AddLevelBoxArt(box)
    frame.levelText = Theme:CreateText(box, "accent", "CENTER")
    frame.levelText:SetPoint("CENTER")

    frame.xpBar = Theme:CreateXPBar(frame)
    frame.xpBar:SetHeight(BAR_HEIGHT)
    frame.xpBar:SetPoint("LEFT", box, "RIGHT", LEVEL_GAP, BAR_Y)
    frame.xpBar:SetPoint("RIGHT", -inset, BAR_Y)

    frame.percentText = Theme:CreateText(frame, "label", "RIGHT")
    frame.percentText:SetPoint("RIGHT", -inset, TEXT_Y)
    frame.timeText = Theme:CreateText(frame, "label")
    frame.timeText:SetPoint("LEFT", box, "RIGHT", LEVEL_GAP, TEXT_Y)
    frame.timeText:SetPoint("RIGHT", frame.percentText, "LEFT", -TEXT_GAP, 0)
    return frame
end

function Bar:Build()
    local anchor = CreateFrame("Frame", "LevelkinAnchor", UIParent)
    anchor:SetFrameStrata("MEDIUM")
    anchor:SetClampedToScreen(true)
    anchor:SetMovable(true)
    -- The position is stored in our saved variables, not in the layout cache.
    if anchor.SetDontSavePosition then
        anchor:SetDontSavePosition(true)
    end
    self.anchor = anchor
    self:UseBox()
end

--- Creates the box that stands on the anchor. The one of a style that is tried later has no name, which is taken.
function Bar:CreateOwnBox()
    local frame = Bar.CreateBox(self.anchor, "Button", not self.frame and "LevelkinBar" or nil)
    frame:SetPoint("CENTER")
    frame:EnableMouse(true)
    frame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    frame.xpMotion = ns.ProgressMotion.New(frame.xpBar, function()
        self:ShowLevel()
    end)
    frame.flash = Theme.CreateFlash(frame)
    self:AddHandle(frame)
    self:SetupScripts(frame)
    return frame
end

--- Puts on the anchor the box of the style of now.
function Bar:UseBox()
    local last = self.frame
    local frame = self.boxes[Theme.style] or self:CreateOwnBox()
    self.boxes[Theme.style] = frame
    if last then
        last:Hide()
    end
    self.frame = frame
end

--- Makes a frame move everything when it is dragged.
--- @param isFree function|nil returns true while it can be moved although the position is locked
function Bar:AddHandle(handle, isFree)
    local anchor = self.anchor
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function()
        if not self:IsLocked() or isFree and isFree() then
            anchor:StartMoving()
        end
    end)
    handle:SetScript("OnDragStop", function()
        anchor:StopMovingOrSizing()
        handle.dragStoppedAt = GetTime()
        local point, _, relativePoint, x, y = anchor:GetPoint(1)
        SavePosition({ point, relativePoint, ns.Round(x, 1), ns.Round(y, 1) })
    end)
end

function Bar:SetupScripts(frame)
    frame:SetScript("OnClick", function(_, button)
        if Theme.IsDragClick(frame) then
            return
        end
        if button == "RightButton" then
            self:SetLocked(not self:IsLocked())
        else
            ns.MainPanel:Toggle()
        end
    end)
    frame:SetScript("OnEnter", function()
        Theme:SetHighlight(frame, true)
        GameTooltip:SetOwner(frame, "ANCHOR_NONE")
        self:ShowSummary()
    end)
    frame:SetScript("OnLeave", function()
        Theme:SetHighlight(frame, false)
        GameTooltip:Hide()
    end)
end

--------------------------------------------------------------------------------
-- Tooltips
--------------------------------------------------------------------------------

function Bar:ShowSummary()
    ns.SummaryTooltip:Fill(GameTooltip, true)
    GameTooltip:Show()
    self:PlaceTooltip(GameTooltip)
end

function Bar:RefreshSummary()
    if GameTooltip:IsOwned(self.frame) then
        GameTooltip:ClearLines()
        self:ShowSummary()
    end
end

--- Places a tooltip that is already filled and shown, as its height is needed: under everything if there is room, or
--- over the bar. Over the pet is its bubble, so with a pet it goes beside them, where there is more room.
function Bar:PlaceTooltip(tooltip)
    local rider = self.rider
    local lowest = self.frame:IsShown() and self.frame or rider or self.anchor
    tooltip:ClearAllPoints()
    -- The room under it and the height of the tooltip, both in screen pixels.
    local bottom = lowest:GetBottom()
    local room = bottom and bottom * lowest:GetEffectiveScale() or 0
    local needed = (tooltip:GetHeight() + TOOLTIP_GAP) * tooltip:GetEffectiveScale()
    if room >= needed then
        tooltip:SetPoint("TOP", lowest, "BOTTOM", 0, -TOOLTIP_GAP)
    elseif not rider then
        tooltip:SetPoint("BOTTOM", lowest, "TOP", 0, TOOLTIP_GAP)
    else
        local centerX = self.anchor:GetCenter()
        if centerX and centerX > UIParent:GetWidth() / 2 then
            tooltip:SetPoint("BOTTOMRIGHT", lowest, "BOTTOMLEFT", -TOOLTIP_GAP, 0)
        else
            tooltip:SetPoint("BOTTOMLEFT", lowest, "BOTTOMRIGHT", TOOLTIP_GAP, 0)
        end
    end
end

--------------------------------------------------------------------------------
-- Place and size
--------------------------------------------------------------------------------

function Bar:ApplyPosition()
    local position = GetSavedPosition() or DEFAULT_POSITION
    self.anchor:ClearAllPoints()
    self.anchor:SetPoint(position[1], UIParent, position[2], position[3], position[4])
end

--- The anchor is as large as the bar is seen, so its place does not depend on the scale. Neither the bar nor the pet
--- leaves the screen.
function Bar:ApplySize()
    local scale = GetSettings().scale
    self.frame:SetScale(scale)
    self.anchor:SetSize(WIDTH * scale, self.frame:GetHeight() * scale)
    self:PlaceRider()
end

--- Stands the pet on the bar, and keeps the two of them on the screen.
function Bar:PlaceRider()
    local rider, anchor = self.rider, self.anchor
    if not rider then
        anchor:SetClampRectInsets(0, 0, 0, 0)
        return
    end
    local depth = ns.Round(RIDER_DEPTH * GetSettings().scale)
    rider:SetPoint("BOTTOM", anchor, "TOP", 0, -depth)
    local side = math.max(0, (rider:GetWidth() - anchor:GetWidth()) / 2)
    anchor:SetClampRectInsets(-side, side, rider:GetHeight() - depth, 0)
end

--- Puts on the bar a frame that is on the screen, or nothing.
function Bar:SetRider(rider)
    self.rider = rider
    if rider then
        rider:ClearAllPoints()
    end
    self:PlaceRider()
end

function Bar:ApplySettings()
    if not self.frame then
        return
    end
    self.frame:SetAlpha(GetSettings().alpha)
    self:ApplySize()
    self:ApplyPosition()
    self:Update()
end

--- Locks or unlocks the position, with visual and chat feedback.
function Bar:SetLocked(locked)
    ns.Preferences:Set("bar.locked", locked)
    self.frame.flash:Play()
    self:RefreshSummary()
    ns.Pet:RefreshTooltip()
    if locked and ns.Compat.IsAtMaxLevel() then
        ns:Print(ns.L["BAR_LOCKED_MAX_LEVEL"]) -- a right click on the pet opens the history there
    else
        ns:Print(ns.L[locked and "BAR_LOCKED" or "BAR_UNLOCKED"])
    end
end

--- Shows or hides the bar permanently (saved setting).
function Bar:SetShown(shown)
    ns.Preferences:Set("bar.shown", shown)
    if not shown then
        ns:Print(ns.L["BAR_HIDDEN"])
    end
end

function Bar:ResetPosition()
    SavePosition(nil)
    self:ApplyPosition()
    ns:Print(ns.L["BAR_POSITION_RESET"])
end

--------------------------------------------------------------------------------
-- Display
--------------------------------------------------------------------------------

--- Returns the values of an experience bar: progress, end of the rested
--- overlay and end of the completed quests overlay.
--- A stopped bar, the one of who turned the experience off, only has its progress.
function Bar.GetValues(estimate, isStopped)
    local progress = ns.Clamp(estimate.progress, 0, 1)
    if isStopped then
        return progress, progress, progress
    end
    local hasBar = estimate.maxXP > 0
    local restedEnd = hasBar and ns.Clamp((estimate.xp + estimate.rested) / estimate.maxXP, 0, 1) or 0
    local questEnd = hasBar and ns.Clamp((estimate.xp + (estimate.questReadyXP or 0)) / estimate.maxXP, 0, 1) or 0
    return progress, math.max(progress, restedEnd), math.max(progress, questEnd)
end

--- The number of a new level waits until the bar gets to the end of the last one.
function Bar:ShowLevel()
    self.frame.levelText:SetText(self.levelNumber)
end

--- Everything is gray while the experience is turned off.
function Bar:SetStopped(isStopped)
    local colors, frame = Theme.colors, self.frame
    local levelColor = isStopped and colors.muted or colors.accent
    local timeColor = isStopped and colors.muted or colors.text
    frame.levelText:SetTextColor(levelColor[1], levelColor[2], levelColor[3])
    frame.timeText:SetTextColor(timeColor[1], timeColor[2], timeColor[3])
    frame.percentText:SetTextColor(levelColor[1], levelColor[2], levelColor[3])
    frame.xpBar:SetStopped(isStopped)
end

function Bar:SetTexts(estimate, isStopped)
    local L, frame = ns.L, self.frame
    if isStopped then
        frame.timeText:SetText(L["BAR_XP_DISABLED"])
        frame.percentText:SetText("")
        return
    end
    local isIdle = estimate.idle and estimate.eta ~= nil
    frame.timeText:SetText(isIdle and L["BAR_IDLE"] or ns.FormatDuration(estimate.eta))
    frame.percentText:SetText(("%.1f%%"):format(estimate.progress * 100))
end

--- At the level cap there is nothing to show: the history stays available from the pet, the data broker and /xpl.
function Bar:Update()
    local frame = self.frame
    local estimate = ns.Tracker:GetEstimate()
    local isStopped = estimate.disabled and not estimate.atMaxLevel
    local isShown = GetSettings().shown and (isStopped or not estimate.blocked)
    frame:SetShown(isShown)
    if not isShown then
        return
    end

    self:SetStopped(isStopped)
    self:SetTexts(estimate, isStopped)
    frame.xpMotion:Set(Bar.GetValues(estimate, isStopped))
    self.levelNumber = estimate.level
    if not frame.xpMotion:IsFilling() then
        self:ShowLevel()
    end
    self:RefreshSummary()
end

--------------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------------

function Bar:OnLogin()
    self:Build()
    self:ApplySettings()

    local function Update()
        self:Update()
    end
    ns:RegisterMessage(ns.MESSAGES.TICK, function()
        if GetSettings().shown and not ns.Compat.IsAtMaxLevel() or self.frame:IsShown() then
            self:Update()
        end
    end)
    ns:RegisterMessage(ns.MESSAGES.STATE_CHANGED, Update)
    ns:RegisterMessage(ns.MESSAGES.XP_GAINED, Update)
    ns:RegisterMessage(ns.MESSAGES.LOCALE_CHANGED, Update)
    ns:RegisterMessage(ns.MESSAGES.SETTINGS_CHANGED, function()
        self:ApplySettings()
    end)
    ns:RegisterMessage(ns.MESSAGES.STYLE_CHANGED, function()
        self:UseBox()
        self:ApplySettings()
    end)
end
