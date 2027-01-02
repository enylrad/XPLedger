--[[----------------------------------------------------------------------------
    Levelkin - Pet: the frame
    Everything on the screen around the drawing: the speech bubble, the tooltip
    and the highlight of the Edit Mode, and what the mouse does. Where it is and
    what it stands on are in UI\Bar.lua.
------------------------------------------------------------------------------]]

local _, ns = ...

local Pet = ns.Pet
local Theme = ns.Theme
local Compat = ns.Compat
local PetSprite = ns.PetSprite
local PetState = ns.PetState

local LEVEL = 10 -- above every part of the bar, so that the pet is in front of it
local EXCITED_PROGRESS = 0.9 -- nervous when the level bar is this full
local SPEECH_WIDTH = 190 -- longest line of the speech bubble before it wraps
local SPEECH_DURATION = 2.5 -- seconds a line stays, unless the caller says another time
local FRIEND_SPEECH = 4 -- the same for the news of a friend

--- Creates a speech bubble, hidden. Its Say shows a text, and long ones wrap at SPEECH_WIDTH.
function Pet.CreateSpeech(parent)
    local speech = CreateFrame("Frame", nil, parent)
    speech:SetFrameLevel(parent:GetFrameLevel() + 3)
    if Theme.ApplyBackdrop(speech, { bgFile = Theme.WHITE, edgeFile = Theme.WHITE, edgeSize = 1 }) then
        speech:SetBackdropColor(0.05, 0.07, 0.06, 0.88)
        speech:SetBackdropBorderColor(0.37, 0.68, 0.31, 1)
    end
    local label = Theme:CreateText(speech, "normal", "CENTER")
    label:SetPoint("CENTER")
    label:SetWordWrap(true) -- the other texts stay on one line
    if label.SetMaxLines then
        label:SetMaxLines(0)
    end
    speech:Hide()

    function speech:Say(text)
        -- Measure the text on one line, then wrap it if it is too long.
        label:SetWidth(0)
        label:SetText(text)
        local width = math.min(label:GetStringWidth(), SPEECH_WIDTH)
        label:SetWidth(width + 1)
        self:SetSize(width + 15, label:GetStringHeight() + 10)
        self:Show()
    end
    return speech
end

function Pet:Build()
    local frame = CreateFrame("Button", "LevelkinPet", UIParent)
    frame:SetFrameStrata("MEDIUM")
    frame:SetFrameLevel(LEVEL)
    frame:EnableMouse(true)
    frame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    frame:Hide()

    self.sprite = PetSprite.Create(frame)
    local function GetPixel()
        return self:GetPixel()
    end
    self.effects = ns.PetEffects.Create(frame, GetPixel)
    local function MakeSound(sound, duration)
        self:Say(ns.PetTalk:GetSound(sound), duration)
    end
    self.rages = {
        void = ns.PetVoidRage.Create("void", frame, self.sprite, GetPixel),
        kitten = ns.PetSandRage.Create("kitten", frame, self.sprite, GetPixel, MakeSound),
    }

    -- Edit Mode highlight.
    local selection = CreateFrame("Frame", nil, frame)
    selection:SetAllPoints()
    selection:SetFrameLevel(frame:GetFrameLevel() + 4)
    local selectionFill = Theme:CreateTexture(selection, { 0.25, 0.6, 1, 0.3 }, "OVERLAY")
    selectionFill:SetAllPoints()
    selection:Hide()
    frame.selection = selection

    self.frame = frame
    self:UseTexts()
    ns.Bar:AddHandle(frame, function()
        return self.editing
    end)
    self:SetupScripts(frame)
end

local function CreateTexts(frame)
    local speech = Pet.CreateSpeech(frame)
    speech:SetPoint("BOTTOM", frame, "TOP", 0, 2)
    local label = Theme:CreateText(frame.selection, "small", "CENTER")
    label:SetPoint("BOTTOM", frame.selection, "TOP", 0, 2)
    label:SetTextColor(0.6, 0.85, 1)
    label:SetText(ns.title)
    return { speech = speech, label = label }
end

local textsOfStyle = {} -- the ones of each style that has been on the screen

--- Gives the pet its bubble and its label of the Edit Mode in the style of now.
function Pet:UseTexts()
    local frame = self.frame
    if frame.speech then
        frame.speech:Hide()
        frame.label:Hide()
    end
    local texts = textsOfStyle[Theme.style] or CreateTexts(frame)
    textsOfStyle[Theme.style] = texts
    frame.speech, frame.label = texts.speech, texts.label
    frame.label:Show()
end

function Pet:SetupScripts(frame)
    frame:SetScript("OnClick", function(selfFrame, button)
        if Theme.IsDragClick(selfFrame) then
            return
        end
        if button ~= "RightButton" then
            self:Poke()
        elseif Compat.IsAtMaxLevel() then
            ns.MainPanel:Toggle() -- there is no bar to open it from
        else
            ns.Bar:SetLocked(not ns.Bar:IsLocked())
        end
    end)
    frame:SetScript("OnEnter", function(selfFrame)
        GameTooltip:SetOwner(selfFrame, "ANCHOR_NONE")
        self:FillTooltip(GameTooltip)
        GameTooltip:Show()
        ns.Bar:PlaceTooltip(GameTooltip)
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

function Pet:FillTooltip(tooltip)
    local L = ns.L
    local accent, muted = Theme.colors.accent, Theme.colors.muted
    tooltip:AddLine(self:GetName(), accent[1], accent[2], accent[3])
    tooltip:AddLine(L["TOOLTIP_LEVEL"]:format(self.level), 1, 1, 1)
    local doing = self:IsRaging() and self.rage.name or "PET_STATE_" .. (self.state or "idle")
    tooltip:AddLine(L[doing], 0.6, 0.85, 1)
    tooltip:AddLine(" ")
    local clickHint = ns.PetTalk:HasWords(self:GetSpecies()) and "PET_HINT_CLICK" or "PET_HINT_CLICK_STROKE"
    tooltip:AddLine(L[clickHint], muted[1], muted[2], muted[3])
    local isLocked = ns.Bar:IsLocked()
    local rightHint = isLocked and L["TOOLTIP_HINT_UNLOCK"] or L["TOOLTIP_HINT_LOCK"]
    if Compat.IsAtMaxLevel() then
        rightHint = L["TOOLTIP_HINT_HISTORY"]
    end
    tooltip:AddLine(rightHint, muted[1], muted[2], muted[3])
    if not isLocked then
        tooltip:AddLine(L["TOOLTIP_HINT_DRAG"], muted[1], muted[2], muted[3])
    end
end

function Pet:RefreshTooltip()
    if self.frame and GameTooltip:IsOwned(self.frame) then
        GameTooltip:ClearLines()
        self:FillTooltip(GameTooltip)
        GameTooltip:Show()
        -- The height may have changed.
        ns.Bar:PlaceTooltip(GameTooltip)
    end
end

--------------------------------------------------------------------------------
-- Speech bubble
--------------------------------------------------------------------------------

--- Shows a text in the speech bubble.
function Pet:Say(text, duration)
    if not text then
        return
    end
    local speech = self.frame.speech
    speech:Say(text)
    speech.hideAt = GetTime() + (duration or SPEECH_DURATION)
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
    self:Say(line, FRIEND_SPEECH)
    return true
end

--- Keeps the speech bubble above the drawing when it grows.
function Pet:PlaceSpeech(scale)
    local speech = self.frame.speech
    speech:ClearAllPoints()
    speech:SetPoint("BOTTOM", self.frame, "TOP", 0, 2 + self.frame:GetHeight() * (scale - 1))
end

--------------------------------------------------------------------------------
-- Experience
--------------------------------------------------------------------------------

--- Updates the "almost there" nerves. `silent` skips the
--- speech bubble (at login).
function Pet:UpdateExperience(silent)
    local frame = self.frame
    if not frame then
        return
    end
    local xp, maxXP, level = ns.Tracker:GetSnapshot()
    local capped = Compat.IsExperienceBlocked()
    local progress = (xp and maxXP and maxXP > 0) and xp / maxXP or 0

    local excited = not capped and progress >= EXCITED_PROGRESS
    if excited and level and self.excitedLevel ~= level then
        self.excitedLevel = level
        if not silent and frame:IsShown() then
            self:Say(ns.PetTalk:Event("excited"), Pet.EVENT_SPEECH)
        end
    end
    PetState.excited = excited
end
