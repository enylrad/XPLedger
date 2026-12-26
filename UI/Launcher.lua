--[[----------------------------------------------------------------------------
    XPLedger - Launcher
    Small movable shortcut that shows the level, the main figure (time to level
    by default), a secondary line and a thin experience bar with the rested
    overlay.

      Left-click   toggle the main window
      Right-click  lock / unlock the position
      Drag         move (when unlocked)
------------------------------------------------------------------------------]]

local _, ns = ...

local Launcher = ns:NewModule("Launcher")
local Theme = ns.Theme

local DEFAULT_POSITION = { "CENTER", "CENTER", 0, -220 }

--------------------------------------------------------------------------------
-- Settings helpers
--------------------------------------------------------------------------------

local function Settings()
    return ns.settings.launcher
end

function Launcher:IsLocked()
    return Settings().locked
end

local function GetSavedPosition()
    if Settings().perCharacter then
        return ns.char.launcherPosition
    end
    return Settings().position
end

local function SavePosition(position)
    if Settings().perCharacter then
        ns.char.launcherPosition = position
    else
        Settings().position = position
    end
end

--------------------------------------------------------------------------------
-- Frame construction
--------------------------------------------------------------------------------

function Launcher:Build()
    local metrics = Theme.metrics.launcher
    local inset = metrics.inset
    local frame = Theme:CreatePanel(UIParent, "launcher", "Button", "XPLedgerLauncher")
    frame:SetSize(metrics.width, metrics.height)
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

    -- Experience bar along the bottom edge (inside the skin's border).
    frame.xpBar = Theme:CreateXPBar(frame)
    frame.xpBar:SetPoint("BOTTOMLEFT", inset + 1, inset + 1)
    frame.xpBar:SetPoint("BOTTOMRIGHT", -inset - 1, inset + 1)

    -- Level box on the left, above the bar.
    local boxSize = metrics.height - inset * 2 - metrics.barHeight - 3
    local box = CreateFrame("Frame", nil, frame)
    box:SetPoint("TOPLEFT", inset + 1, -inset - 1)
    box:SetSize(boxSize, boxSize)
    local boxBackground = Theme:CreateTexture(box, Theme.colors.levelBox, "BACKGROUND", 7)
    boxBackground:SetAllPoints()
    frame.levelText = Theme:CreateText(box, "title", "CENTER")
    frame.levelText:SetPoint("CENTER")

    -- Texts on the right.
    frame.primaryText = Theme:CreateText(frame, "normal")
    frame.primaryText:SetPoint("TOPLEFT", box, "TOPRIGHT", 8, -4)
    frame.primaryText:SetPoint("RIGHT", -inset - 6, 0)

    frame.secondaryText = Theme:CreateText(frame, "small")
    frame.secondaryText:SetPoint("TOPLEFT", frame.primaryText, "BOTTOMLEFT", 0, -3)
    frame.secondaryText:SetPoint("RIGHT", -inset - 6, 0)

    -- Short border flash used as feedback when the lock state changes.
    local flash = frame:CreateAnimationGroup()
    local fade = flash:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.35)
    fade:SetDuration(0.12)
    fade:SetOrder(1)
    local back = flash:CreateAnimation("Alpha")
    back:SetFromAlpha(0.35)
    back:SetToAlpha(1)
    back:SetDuration(0.18)
    back:SetOrder(2)
    frame.flash = flash

    self:SetupScripts(frame)
    self.frame = frame
end

function Launcher:SetupScripts(frame)
    frame:SetScript("OnDragStart", function(selfFrame)
        if not Launcher:IsLocked() then
            selfFrame.dragging = true
            selfFrame:StartMoving()
        end
    end)
    frame:SetScript("OnDragStop", function(selfFrame)
        selfFrame:StopMovingOrSizing()
        selfFrame.dragging = false
        selfFrame.dragStoppedAt = GetTime()
        local point, _, relativePoint, x, y = selfFrame:GetPoint(1)
        SavePosition({ point, relativePoint, ns.Round(x, 1), ns.Round(y, 1) })
    end)
    frame:SetScript("OnClick", function(selfFrame, button)
        -- Ignore the click generated when a drag ends over the frame.
        if selfFrame.dragStoppedAt and GetTime() - selfFrame.dragStoppedAt < 0.2 then
            return
        end
        if button == "RightButton" then
            Launcher:SetLocked(not Launcher:IsLocked())
        elseif ns.MainPanel then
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
    local scale = Settings().scale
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
    frame:SetAlpha(Settings().alpha)
    self:ApplyPosition()
    self:UpdateVisibility()
    self:Update()
end

function Launcher:UpdateVisibility()
    local settings = Settings()
    -- Passive at the level cap: the history stays available from /xpl.
    self.frame:SetShown(settings.shown and not ns.Compat.IsAtMaxLevel())
end

--- Locks or unlocks the position, with visual and chat feedback.
function Launcher:SetLocked(locked)
    Settings().locked = locked and true or false
    if self.frame then
        self.frame.flash:Play()
        if self.frame.hovered then
            self.frame:GetScript("OnEnter")(self.frame)
        end
    end
    ns:Print(locked and ns.L["LAUNCHER_LOCKED"] or ns.L["LAUNCHER_UNLOCKED"])
    ns:SendMessage("XPL_SETTINGS_CHANGED")
end

--- Shows or hides the launcher permanently (saved setting).
function Launcher:SetShown(shown)
    Settings().shown = shown and true or false
    self:UpdateVisibility()
    if not shown then
        ns:Print(ns.L["LAUNCHER_HIDDEN"])
    end
    ns:SendMessage("XPL_SETTINGS_CHANGED")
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

--- Returns the primary and secondary texts of a text mode (eta, percent,
--- rate or remaining). Also used by the pet.
function Launcher.BuildTexts(estimate, mode)
    local L = ns.L
    if estimate.disabled then
        return L["TOOLTIP_XP_DISABLED"], ""
    end
    if estimate.atMaxLevel or estimate.blocked then
        return L["LAUNCHER_MAX_LEVEL"], ""
    end

    local percent = ("%.1f%%"):format(estimate.progress * 100)
    local rate = estimate.rate or estimate.sessionRate
    local eta = estimate.eta and ns.FormatDuration(estimate.eta) or L["DURATION_UNKNOWN"]
    if estimate.idle and estimate.eta then
        eta = L["LAUNCHER_IDLE"]
    end

    if mode == "percent" then
        return percent, eta .. "  ·  " .. FormatRate(rate)
    elseif mode == "rate" then
        return FormatRate(rate), percent .. "  ·  " .. eta
    elseif mode == "remaining" then
        return L["SESSION_XP"]:format(ns.FormatNumber(estimate.remaining)), percent .. "  ·  " .. eta
    end
    return eta, percent .. "  ·  " .. FormatRate(rate)
end

--- Returns the values of an experience bar: progress, end of the rested
--- overlay and end of the completed quests overlay. Also used by the pet.
function Launcher.GetBarValues(estimate)
    local progress = ns.Clamp(estimate.progress, 0, 1)
    local hasBar = estimate.maxXP > 0
    local restedEnd = hasBar and ns.Clamp((estimate.xp + estimate.rested) / estimate.maxXP, 0, 1) or 0
    local questEnd = hasBar and ns.Clamp((estimate.xp + (estimate.questReadyXP or 0)) / estimate.maxXP, 0, 1) or 0
    return progress, math.max(progress, restedEnd), math.max(progress, questEnd)
end

function Launcher:Update()
    local frame = self.frame
    if not frame or not frame:IsShown() then
        return
    end
    local estimate = ns.Tracker:GetEstimate()
    frame.levelText:SetText(estimate.level)

    local primary, secondary = Launcher.BuildTexts(estimate, Settings().textMode)
    frame.primaryText:SetText(primary)
    frame.secondaryText:SetText(secondary)

    frame.xpBar:SetProgress(Launcher.GetBarValues(estimate))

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
    ns:RegisterMessage("XPL_TICK", function()
        self:Update()
    end)
    ns:RegisterMessage("XPL_STATE_CHANGED", Refresh)
    ns:RegisterMessage("XPL_XP_GAINED", Refresh)
    ns:RegisterMessage("XPL_LOCALE_CHANGED", Refresh)
    ns:RegisterMessage("XPL_SETTINGS_CHANGED", function()
        self:ApplySettings()
    end)
end
