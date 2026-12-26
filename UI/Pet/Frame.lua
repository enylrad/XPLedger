--[[----------------------------------------------------------------------------
    XPLedger - Pet: the frame
    Everything on the screen around the drawing: the level badge, the experience
    bar and its text, the speech bubble, the tooltip and the highlight of the
    Edit Mode, and what the mouse does.
------------------------------------------------------------------------------]]

local _, ns = ...

local Pet = ns.Pet
local Theme = ns.Theme
local Compat = ns.Compat
local PetSprite = ns.PetSprite

local EXCITED_PROGRESS = 0.9 -- nervous when the level bar is this full
local SPEECH_WIDTH = 190 -- longest line of the speech bubble before it wraps

function Pet:Build()
    local frame = CreateFrame("Button", "XPLedgerPet", UIParent)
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
    frame:Hide()

    self.sprite = PetSprite.Create(frame)
    self.effects = ns.PetEffects.Create(frame, function()
        return self:GetPixel()
    end)

    -- Level badge in the bottom right corner.
    local badge = CreateFrame("Frame", nil, frame)
    badge:SetPoint("BOTTOMRIGHT", 0, 2)
    badge:SetSize(20, 13)
    badge:SetFrameLevel(frame:GetFrameLevel() + 2)
    local badgeBackground = Theme:CreateTexture(badge, { 0, 0, 0, 0.6 }, "BACKGROUND")
    badgeBackground:SetAllPoints()
    badge.text = Theme:CreateText(badge, "small", "CENTER")
    badge.text:SetPoint("CENTER", 0, 0)
    badge.text:SetTextColor(1, 1, 1)
    frame.badge = badge

    -- Experience bar and text under the murloc.
    frame.xpBar = Theme:CreateXPBar(frame)
    frame.xpBar:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 2, -1)
    frame.xpBar:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", -2, -1)
    frame.xpText = Theme:CreateText(frame, "small", "CENTER")
    frame.xpText:SetTextColor(1, 1, 1)

    -- Speech bubble above the head.
    local speech = CreateFrame("Frame", nil, frame)
    speech:SetPoint("BOTTOM", frame, "TOP", 0, 2)
    speech:SetFrameLevel(frame:GetFrameLevel() + 3)
    if Theme.ApplyBackdrop(speech, { bgFile = Theme.WHITE, edgeFile = Theme.WHITE, edgeSize = 1 }) then
        speech:SetBackdropColor(0.05, 0.07, 0.06, 0.88)
        speech:SetBackdropBorderColor(0.37, 0.68, 0.31, 1)
    end
    speech.text = Theme:CreateText(speech, "normal", "CENTER")
    speech.text:SetPoint("CENTER")
    -- Theme texts stay on one line; long phrases need to wrap (see Pet:Say).
    speech.text:SetWordWrap(true)
    if speech.text.SetMaxLines then
        speech.text:SetMaxLines(0)
    end
    speech:Hide()
    frame.speech = speech

    -- Edit Mode highlight.
    local selection = CreateFrame("Frame", nil, frame)
    selection:SetAllPoints()
    selection:SetFrameLevel(frame:GetFrameLevel() + 4)
    local selectionFill = Theme:CreateTexture(selection, { 0.25, 0.6, 1, 0.3 }, "OVERLAY")
    selectionFill:SetAllPoints()
    selection.label = Theme:CreateText(selection, "small", "CENTER")
    selection.label:SetPoint("BOTTOM", selection, "TOP", 0, 2)
    selection.label:SetTextColor(0.6, 0.85, 1)
    selection.label:SetText(ns.title)
    selection:Hide()
    frame.selection = selection

    -- Short fade used as feedback when the lock state changes.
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

    self.frame = frame
    self:SetupScripts(frame)
end

function Pet:SetupScripts(frame)
    frame:SetScript("OnDragStart", function(selfFrame)
        if self.editing or not self:IsLocked() then
            selfFrame:StartMoving()
        end
    end)
    frame:SetScript("OnDragStop", function(selfFrame)
        selfFrame:StopMovingOrSizing()
        selfFrame.dragStoppedAt = GetTime()
        local point, _, relativePoint, x, y = selfFrame:GetPoint(1)
        ns.settings.pet.position = { point, relativePoint, ns.Round(x, 1), ns.Round(y, 1) }
    end)
    frame:SetScript("OnClick", function(selfFrame, button)
        -- Ignore the click generated when a drag ends over the frame.
        if selfFrame.dragStoppedAt and GetTime() - selfFrame.dragStoppedAt < 0.2 then
            return
        end
        if button == "RightButton" then
            self:SetLocked(not self:IsLocked())
        elseif ns.settings.pet.clickAction == "panel" and ns.MainPanel then
            ns.MainPanel:Toggle()
        else
            self:Poke()
        end
    end)
    frame:SetScript("OnEnter", function(selfFrame)
        GameTooltip:SetOwner(selfFrame, "ANCHOR_NONE")
        self:FillTooltip(GameTooltip)
        GameTooltip:Show()
        self:PlaceTooltip(GameTooltip)
    end)
    frame:SetScript("OnLeave", function(selfFrame)
        if GameTooltip:IsOwned(selfFrame) then
            GameTooltip:Hide()
        end
    end)
    frame:SetScript("OnUpdate", function(_, elapsed)
        self:OnUpdate(elapsed)
    end)
end

--------------------------------------------------------------------------------
-- Tooltip
--------------------------------------------------------------------------------

--- Lowest shown part of the pet: the text, the bar or the pet itself.
function Pet:GetBottomPart()
    local frame = self.frame
    if frame.xpText:IsShown() then
        return frame.xpText
    elseif frame.xpBar:IsShown() then
        return frame.xpBar
    end
    return frame
end

--- Places the (already filled and shown) tooltip under the pet, never above
--- it: the speech bubble goes there, wider than the pet. When the pet is too
--- close to the bottom of the screen, the tooltip opens beside it instead,
--- towards the side with more room, growing upwards.
function Pet:PlaceTooltip(tooltip)
    local frame = self.frame
    local below = self:GetBottomPart()
    tooltip:ClearAllPoints()
    -- Room under the pet and height of the tooltip, both in screen pixels.
    local bottom = below:GetBottom()
    local room = bottom and bottom * below:GetEffectiveScale() or 0
    local needed = (tooltip:GetHeight() + 4) * tooltip:GetEffectiveScale()
    if room >= needed then
        tooltip:SetPoint("TOP", below, "BOTTOM", 0, -4)
        return
    end
    local centerX = frame:GetCenter()
    if centerX and centerX > UIParent:GetWidth() / 2 then
        tooltip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", -4, 0)
    else
        tooltip:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", 4, 0)
    end
end

function Pet:FillTooltip(tooltip)
    local L = ns.L
    local accent, muted = Theme.colors.accent, Theme.colors.muted
    tooltip:AddLine(self:GetName(), accent[1], accent[2], accent[3])
    tooltip:AddLine(L["TOOLTIP_LEVEL"]:format(self.level), 1, 1, 1)
    tooltip:AddLine(L["PET_STATE_" .. (self.state or "idle")], 0.6, 0.85, 1)
    if ns.settings.pet.summaryTooltip then
        tooltip:AddLine(" ")
        ns.SummaryTooltip:Fill(tooltip, false)
    end
    tooltip:AddLine(" ")
    local clickHint = ns.settings.pet.clickAction == "panel" and "TOOLTIP_HINT_CLICK" or "PET_HINT_CLICK"
    tooltip:AddLine(L[clickHint], muted[1], muted[2], muted[3])
    local lockHint = self:IsLocked() and L["TOOLTIP_HINT_UNLOCK"] or L["TOOLTIP_HINT_LOCK"]
    tooltip:AddLine(lockHint, muted[1], muted[2], muted[3])
    if not self:IsLocked() then
        tooltip:AddLine(L["TOOLTIP_HINT_DRAG"], muted[1], muted[2], muted[3])
    end
end

function Pet:RefreshTooltip()
    if self.frame and GameTooltip:IsOwned(self.frame) then
        GameTooltip:ClearLines()
        self:FillTooltip(GameTooltip)
        GameTooltip:Show()
        -- The height may have changed.
        self:PlaceTooltip(GameTooltip)
    end
end

--------------------------------------------------------------------------------
-- Speech bubble
--------------------------------------------------------------------------------

--- Shows a text in the speech bubble. Long lines wrap at SPEECH_WIDTH.
function Pet:Say(text, duration)
    if not text then
        return
    end
    local speech = self.frame.speech
    local label = speech.text
    -- Measure the text on one line, then wrap it if it is too long.
    label:SetWidth(0)
    label:SetText(text)
    local width = math.min(label:GetStringWidth(), SPEECH_WIDTH)
    label:SetWidth(width + 1)
    speech:SetSize(width + 15, label:GetStringHeight() + 10)
    speech.hideAt = GetTime() + (duration or 2.5)
    speech:Show()
end

--- Tells news about a Battle.net friend of the ranking (see Ranking):
--- `event` is "frienddeath" (value = deaths) or "friendlevel" (value = the
--- new level). Returns false when the pet is not on screen, so the caller
--- can tell it another way.
function Pet:SayFriend(event, name, value)
    if not (self.frame and self.frame:IsShown()) then
        return false
    end
    local line = ns.PetTalk:Event(event, name, value)
    if not line then
        return false
    end
    self:Say(line, 4)
    return true
end

--- Keeps the speech bubble above the drawing when it grows.
function Pet:PlaceSpeech(scale)
    local speech = self.frame.speech
    speech:ClearAllPoints()
    speech:SetPoint("BOTTOM", self.frame, "TOP", 0, 2 + self.frame:GetHeight() * (scale - 1))
end

--------------------------------------------------------------------------------
-- Experience display
--------------------------------------------------------------------------------

--- Updates the bar, the text and the "almost there" nerves. `silent` skips
--- the speech bubble (at login).
function Pet:UpdateExperience(silent)
    local frame = self.frame
    if not frame then
        return
    end
    local settings = ns.settings.pet
    local xp, maxXP, level = ns.Tracker:GetSnapshot()
    local capped = Compat.IsExperienceBlocked()
    local progress = (xp and maxXP and maxXP > 0) and xp / maxXP or 0

    local excited = not capped and progress >= EXCITED_PROGRESS
    if excited and level and self.excitedLevel ~= level then
        self.excitedLevel = level
        if not silent and frame:IsShown() then
            self:Say(ns.PetTalk:Event("excited"), 3)
        end
    end
    self.excited = excited

    local showBar = settings.bar and not capped
    local showText = settings.textMode ~= "none" and not capped
    frame.xpBar:SetShown(showBar)
    frame.xpText:SetShown(showText)
    if not frame:IsShown() or not (showBar or showText) then
        return
    end
    local estimate = ns.Tracker:GetEstimate()
    if showBar then
        frame.xpBar:SetProgress(ns.Launcher.GetBarValues(estimate))
    end
    if showText then
        frame.xpText:ClearAllPoints()
        frame.xpText:SetPoint("TOP", showBar and frame.xpBar or frame, "BOTTOM", 0, -2)
        frame.xpText:SetText((ns.Launcher.BuildTexts(estimate, settings.textMode)))
    end
end
