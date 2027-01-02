--[[----------------------------------------------------------------------------
    XPLedger - Launcher
    Small movable shortcut that shows the level in a box, the figure that the
    player chose (the time to level by default) with what it is under it, two
    others at the right, and the experience bar under everything.

      Left-click   toggle the main window
      Right-click  lock / unlock the position
      Drag         move (when unlocked)
------------------------------------------------------------------------------]]

local _, ns = ...

local Launcher = ns:NewModule("Launcher")
local Theme = ns.Theme

local DEFAULT_POSITION = { "CENTER", "CENTER", 0, -220 }

local WIDTH, HEIGHT = 204, 54
local PADDING = 2 -- between the lines of the box and what is inside
local LEVEL_SIZE, BAR_HEIGHT = 32, 8
local TEXT_GAP = 8 -- at the right of the level, and between the two columns of texts
local TOP_LINE, BOTTOM_LINE = 7, -8 -- the middle of each line of texts, from the one of the level

--------------------------------------------------------------------------------
-- Settings helpers
--------------------------------------------------------------------------------

local function GetSettings()
    return ns.settings.launcher
end

function Launcher:IsLocked()
    return GetSettings().locked
end

local function GetSavedPosition()
    if GetSettings().perCharacter then
        return ns.char.launcherPosition
    end
    return GetSettings().position
end

local function SavePosition(position)
    if GetSettings().perCharacter then
        ns.char.launcherPosition = position
    else
        GetSettings().position = position
    end
end

--------------------------------------------------------------------------------
-- Frame construction
--------------------------------------------------------------------------------

function Launcher:Build()
    local frame, lineWidth = Theme:CreateBox(UIParent, "Button", "XPLedgerLauncher")
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    -- The position is stored in our saved variables, not in the layout cache.
    if frame.SetDontSavePosition then
        frame:SetDontSavePosition(true)
    end
    frame:EnableMouse(true)
    frame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    frame:RegisterForDrag("LeftButton")

    local inset = lineWidth + PADDING
    frame.xpBar = Theme:CreateXPBar(frame)
    frame.xpBar:SetHeight(BAR_HEIGHT)
    frame.xpBar:SetPoint("BOTTOMLEFT", inset, inset)
    frame.xpBar:SetPoint("BOTTOMRIGHT", -inset, inset)
    frame.xpMotion = ns.ProgressMotion.New(frame.xpBar, function()
        self:ShowLevel()
    end)

    local box = CreateFrame("Frame", nil, frame)
    box:SetPoint("TOPLEFT", inset, -inset)
    box:SetSize(LEVEL_SIZE, LEVEL_SIZE)
    Theme:AddLevelBoxArt(box)
    frame.levelText = Theme:CreateText(box, "title", "CENTER")
    frame.levelText:SetPoint("CENTER")

    -- The texts at the left end where the ones at the right start.
    local right = WIDTH - inset * 2 - LEVEL_SIZE
    frame.otherText = Theme:CreateText(frame, "accent", "RIGHT")
    frame.otherText:SetPoint("RIGHT", box, "RIGHT", right, TOP_LINE)
    frame.primaryText = Theme:CreateText(frame, "normal")
    frame.primaryText:SetPoint("LEFT", box, "RIGHT", TEXT_GAP, TOP_LINE)
    frame.primaryText:SetPoint("RIGHT", frame.otherText, "LEFT", -TEXT_GAP, 0)

    frame.lastText = Theme:CreateText(frame, "small", "RIGHT")
    frame.lastText:SetPoint("RIGHT", box, "RIGHT", right, BOTTOM_LINE)
    frame.captionText = Theme:CreateText(frame, "small")
    frame.captionText:SetPoint("LEFT", box, "RIGHT", TEXT_GAP, BOTTOM_LINE)
    frame.captionText:SetPoint("RIGHT", frame.lastText, "LEFT", -TEXT_GAP, 0)

    frame.flash = Theme.CreateFlash(frame)

    self:SetupScripts(frame)
    self.frame = frame
end

function Launcher:SetupScripts(frame)
    frame:SetScript("OnDragStart", function(selfFrame)
        if not Launcher:IsLocked() then
            selfFrame:StartMoving()
        end
    end)
    frame:SetScript("OnDragStop", function(selfFrame)
        selfFrame:StopMovingOrSizing()
        selfFrame.dragStoppedAt = GetTime()
        local point, _, relativePoint, x, y = selfFrame:GetPoint(1)
        SavePosition({ point, relativePoint, ns.Round(x, 1), ns.Round(y, 1) })
    end)
    frame:SetScript("OnClick", function(selfFrame, button)
        if Theme.IsDragClick(selfFrame) then
            return
        end
        if button == "RightButton" then
            Launcher:SetLocked(not Launcher:IsLocked())
        else
            ns.MainPanel:Toggle()
        end
    end)
    frame:SetScript("OnEnter", function(selfFrame)
        Theme:SetHighlight(selfFrame, true)
        GameTooltip:SetOwner(selfFrame, "ANCHOR_NONE")
        GameTooltip:SetPoint(Launcher:GetTooltipAnchor())
        ns.SummaryTooltip:Fill(GameTooltip, true)
        GameTooltip:Show()
        selfFrame.hovered = true
    end)
    frame:SetScript("OnLeave", function(selfFrame)
        Theme:SetHighlight(selfFrame, false)
        GameTooltip:Hide()
        selfFrame.hovered = false
    end)
end

--- Places the tooltip above or below the launcher depending on screen space.
function Launcher:GetTooltipAnchor()
    local frame = self.frame
    local _, centerY = frame:GetCenter()
    if centerY and centerY > UIParent:GetHeight() / 2 then
        return "TOP", frame, "BOTTOM", 0, -4
    end
    return "BOTTOM", frame, "TOP", 0, 4
end

--------------------------------------------------------------------------------
-- State
--------------------------------------------------------------------------------

function Launcher:ApplyPosition()
    local position = GetSavedPosition() or DEFAULT_POSITION
    self.frame:ClearAllPoints()
    self.frame:SetPoint(position[1], UIParent, position[2], position[3], position[4])
end

--- Changes the scale and leaves the launcher where it is: the offsets of a frame are measured in its own scale.
local function ApplyScale(frame)
    local scale = GetSettings().scale
    -- The first time, the saved position already belongs to the saved scale.
    if frame.appliedScale and frame.appliedScale ~= scale then
        local ratio = frame.appliedScale / scale
        local position = GetSavedPosition() or DEFAULT_POSITION
        SavePosition({ position[1], position[2], position[3] * ratio, position[4] * ratio })
    end
    frame.appliedScale = scale
    frame:SetScale(scale)
end

function Launcher:ApplySettings()
    local frame = self.frame
    if not frame then
        return
    end
    ApplyScale(frame)
    frame:SetAlpha(GetSettings().alpha)
    self:ApplyPosition()
    self:UpdateVisibility()
    self:Update()
end

function Launcher:UpdateVisibility()
    local settings = GetSettings()
    -- Passive at the level cap: the history stays available from /xpl.
    self.frame:SetShown(settings.shown and not ns.Compat.IsAtMaxLevel())
end

--- Locks or unlocks the position, with visual and chat feedback.
function Launcher:SetLocked(locked)
    ns.Preferences:Set("launcher.locked", locked)
    if self.frame then
        self.frame.flash:Play()
        if self.frame.hovered then
            self.frame:GetScript("OnEnter")(self.frame)
        end
    end
    ns:Print(locked and ns.L["LAUNCHER_LOCKED"] or ns.L["LAUNCHER_UNLOCKED"])
end

--- Shows or hides the launcher permanently (saved setting).
function Launcher:SetShown(shown)
    ns.Preferences:Set("launcher.shown", shown)
    self:UpdateVisibility()
    if not shown then
        ns:Print(ns.L["LAUNCHER_HIDDEN"])
    end
end

function Launcher:ResetPosition()
    SavePosition(nil)
    self:ApplyPosition()
    ns:Print(ns.L["LAUNCHER_POSITION_RESET"])
end

--------------------------------------------------------------------------------
-- Display
--------------------------------------------------------------------------------

local function FormatRate(rate)
    local L = ns.L
    return L["RATE_PER_HOUR"]:format(rate and ns.FormatNumber(rate) or L["DURATION_UNKNOWN"])
end

--- Returns the texts of a text mode (eta, percent, rate or remaining): the chosen figure, what it is, and two others.
--- The pet only takes the first one.
function Launcher.BuildTexts(estimate, mode)
    local L = ns.L
    if estimate.disabled then
        return L["LAUNCHER_XP_DISABLED"], "", "", ""
    end
    if estimate.atMaxLevel or estimate.blocked then
        return L["LAUNCHER_MAX_LEVEL"], "", "", ""
    end

    local percent = ("%.1f%%"):format(estimate.progress * 100)
    local rate = FormatRate(estimate.rate or estimate.sessionRate)
    local isIdle = estimate.idle and estimate.eta ~= nil
    local eta = isIdle and L["LAUNCHER_IDLE"] or ns.FormatDuration(estimate.eta)

    if mode == "percent" then
        return percent, L["LAUNCHER_OF_LEVEL"], eta, rate
    elseif mode == "rate" then
        return rate, L["LAUNCHER_RATE"], percent, eta
    elseif mode == "remaining" then
        return L["SESSION_XP"]:format(ns.FormatNumber(estimate.remaining)), L["LAUNCHER_TO_LEVEL"], percent, eta
    end
    return eta, isIdle and L["LAUNCHER_PAUSED"] or L["LAUNCHER_TO_LEVEL"], percent, rate
end

--- Returns the values of an experience bar: progress, end of the rested
--- overlay and end of the completed quests overlay. Also used by the pet.
--- A stopped bar, the one of who turned the experience off, only has its progress.
function Launcher.GetBarValues(estimate, isStopped)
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
function Launcher:ShowLevel()
    self.frame.levelText:SetText(self.levelNumber)
end

function Launcher:Update()
    local frame = self.frame
    if not frame or not frame:IsShown() then
        return
    end
    local estimate = ns.Tracker:GetEstimate()
    local isStopped = estimate.disabled and not estimate.atMaxLevel
    local levelColor = isStopped and Theme.colors.muted or Theme.colors.accent
    frame.levelText:SetTextColor(levelColor[1], levelColor[2], levelColor[3])

    local primary, caption, other, last = Launcher.BuildTexts(estimate, GetSettings().textMode)
    frame.primaryText:SetText(primary)
    frame.captionText:SetText(caption)
    frame.otherText:SetText(other)
    frame.lastText:SetText(last)

    frame.xpBar:SetStopped(isStopped)
    frame.xpMotion:Set(Launcher.GetBarValues(estimate, isStopped))
    self.levelNumber = estimate.level
    if not frame.xpMotion:IsFilling() then
        self:ShowLevel()
    end

    if frame.hovered and GameTooltip:IsOwned(frame) then
        GameTooltip:ClearLines()
        ns.SummaryTooltip:Fill(GameTooltip, true)
        GameTooltip:Show()
    end
end

--------------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------------

function Launcher:OnLogin()
    self:Build()
    self:ApplySettings()

    local function Refresh()
        self:UpdateVisibility()
        self:Update()
    end
    ns:RegisterMessage(ns.MESSAGES.TICK, function()
        self:Update()
    end)
    ns:RegisterMessage(ns.MESSAGES.STATE_CHANGED, Refresh)
    ns:RegisterMessage(ns.MESSAGES.XP_GAINED, Refresh)
    ns:RegisterMessage(ns.MESSAGES.LOCALE_CHANGED, Refresh)
    ns:RegisterMessage(ns.MESSAGES.SETTINGS_CHANGED, function()
        self:ApplySettings()
    end)
end
