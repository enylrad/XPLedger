--[[----------------------------------------------------------------------------
    XPLedger - Pet
    Optional pixel art companion (a murloc hatchling or Nihil, a Void hatchling)
    that keeps the player company, reacts to what happens in game, can show
    the experience bar and, when asked, cheers the player on (see Talk).

    Settings (settings.pet): enabled, asked, species ("murloc" or "void"),
    locked, scale, position, bar, textMode, badge, clickAction ("poke" or
    "panel"), summaryTooltip, showAtMaxLevel (unlike the shortcut, the pet
    stays at the level cap), and the ones of what it says (see Talk): cheer,
    cheerSeconds, locale, harsh and deathCount.

      Left-click   say hello, or open the main window (clickAction)
      Right-click  lock / unlock the position
      Drag         move (when unlocked, or in Edit Mode on Retail)

    The rest of the module is in the files that load after this one, which add
    their functions to it. Rage goes first, as States reads how long it lasts:
      Rage       what a click does, up to the rage form
      States     what the pet is doing, and its reactions to an event
      Frame      the badge, the bar, the bubble and the tooltip around it
      Situation  what happens to the player, and what the pet makes of it
    Sprite and Effects draw it, and Talk is what it says: they load before.
------------------------------------------------------------------------------]]

local _, ns = ...

local Pet = ns:NewModule("Pet")
local Compat = ns.Compat
local PetSprite = ns.PetSprite

local DEFAULT_POSITION = { "CENTER", "CENTER", 0, -150 }

local POLL_INTERVAL = 0.25 -- seconds between checks of the player's situation
local INTRO_DELAY = 3 -- seconds after login before asking about the pet
local DEMO_STEP = 2 -- seconds per state in /xpl pet demo
local GHOST_FLOAT = 1.5 -- pixels that a ghost goes up and down
local GHOST_FLOAT_SPEED = 2.2

Pet.EVENT_SPEECH = 3 -- seconds in the bubble of a line about what happens to the player

--------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------

function Pet:IsLocked()
    return ns.settings.pet.locked
end

local function GetLevel()
    local _, _, level = ns.Tracker:GetSnapshot()
    return level or ns.SafeNumber(UnitLevel("player")) or 1
end

--- The chosen companion: "murloc" or "void".
function Pet:GetSpecies()
    local species = ns.settings.pet.species
    return PetSprite.SHEETS[species] and species or "murloc"
end

--- Localized name of a species (the active one by default).
function Pet:GetName(species)
    return ns.L["PET_NAME_" .. (species or self:GetSpecies())]
end

--- Switches the companion and greets the player in its own words.
function Pet:SetSpecies(species)
    ns.settings.pet.species = species
    if self.frame then
        -- The rage form is drawn only on the sheet of the species that has it.
        if self:IsRaging() then
            self.reaction = nil
            self:EndRage()
        end
        self:Refresh()
        if self.frame:IsShown() then
            self:React("wave")
            self:Say(ns.PetTalk:Event("hello"), Pet.EVENT_SPEECH)
        end
    end
end

--- Size of a sprite pixel in screen pixels.
function Pet:GetPixel()
    return ns.settings.pet.scale
end

-- Dedication of a species' unfiltered voice (see UI\Pet\Talk.lua), shown
-- under its checkbox in the options (a locale key).
Pet.DEDICATIONS = {
    void = "PET_DEDICATION_void",
}

--- Inline pixel art heart for a text: the heart icon of the effects (ICONS
--- in tools/pet/murloc-art.js, first icon of the last row of the sheet).
function Pet.HeartIcon(size)
    local sheetWidth = PetSprite.SIZE * PetSprite.COLUMNS
    local sheetHeight = PetSprite.SIZE * PetSprite.ROWS
    local top = (PetSprite.ROWS - 1) * PetSprite.SIZE
    return ("|T%s:%d:%d:0:0:%d:%d:0:8:%d:%d|t"):format(
        PetSprite.GetTexture("murloc"),
        size,
        size,
        sheetWidth,
        sheetHeight,
        top,
        top + 8
    )
end

--------------------------------------------------------------------------------
-- Update loop
--------------------------------------------------------------------------------

function Pet:OnUpdate(elapsed)
    self.sprite:Update(elapsed)
    self.effects:Update(elapsed)
    local now = GetTime()

    -- The rage form (see UpdateRage).
    local reaction = self.reaction
    if reaction and reaction.name == "rage" and now >= reaction.untilTime then
        self:UpdateState()
        reaction = self.reaction
    end
    local scale, shake = 1, 0
    if self.state == "rage" and reaction and reaction.name == "rage" then
        scale, shake = self:UpdateRage(reaction, now)
        self.raging = true
    elseif self.raging then
        self:EndRage()
    end
    if scale ~= self.sprite.scale then
        self.sprite:SetScale(scale)
        self:PlaceSpeech(scale)
    end

    -- Vertical offset of the drawing: jump arc or ghostly floating.
    local offset = 0
    if reaction and reaction.lift and now < reaction.untilTime and self.state == reaction.state then
        local progress = (now - reaction.startedAt) / (reaction.untilTime - reaction.startedAt)
        offset = math.sin(progress * math.pi) * reaction.lift
    elseif self.state == "ghost" then
        offset = GHOST_FLOAT + math.sin(now * GHOST_FLOAT_SPEED) * GHOST_FLOAT
    end
    local pixel = self:GetPixel()
    offset = ns.Round(offset * pixel)
    shake = ns.Round(shake * pixel)
    if offset ~= self.offset or shake ~= self.shake then
        self.offset, self.shake = offset, shake
        self.sprite:SetOffset(shake, offset)
    end

    local speech = self.frame.speech
    if speech:IsShown() and now >= speech.hideAt then
        speech:Hide()
    end

    self.pollElapsed = (self.pollElapsed or 0) + elapsed
    if self.pollElapsed >= POLL_INTERVAL then
        self.pollElapsed = 0
        self:Poll()
    end
end

--------------------------------------------------------------------------------
-- Settings and visibility
--------------------------------------------------------------------------------

function Pet:ApplyPosition()
    local position = ns.settings.pet.position or DEFAULT_POSITION
    self.frame:ClearAllPoints()
    self.frame:SetPoint(position[1], UIParent, position[2], position[3], position[4])
end

function Pet:UpdateVisibility()
    local settings = ns.settings.pet
    local wanted = settings.enabled and (settings.showAtMaxLevel or not Compat.IsAtMaxLevel())
    local shown = wanted or self.demo ~= nil
    self.frame:SetShown(shown)
    self.frame.selection:SetShown(shown and self.editing == true)
    if not shown then
        -- Nothing updates it while it is hidden, so it would come back in the middle of its rage.
        if self.raging or self:IsRaging() then
            self:StopRage()
            self:UpdateState()
        end
        self.effects:Clear()
        self.frame.speech:Hide()
    end
end

function Pet:Refresh()
    self.sprite:SetSpecies(self:GetSpecies())
    local badge = self.frame.badge
    badge:SetShown(ns.settings.pet.badge)
    badge.text:SetText(self.level)
    badge:SetWidth(math.max(13, badge.text:GetStringWidth() + 6))
    self:UpdateState()
end

--- Follows a new player level. The level messages arrive before the tracker
--- snapshot is updated, so the level is passed in instead of read back.
function Pet:SetLevel(level)
    self.level = level
    if self.frame then
        self:UpdateVisibility()
        self:Refresh()
    end
end

function Pet:ApplySettings()
    if not self.frame then
        return
    end
    local size = PetSprite.SIZE * ns.settings.pet.scale
    self.frame:SetSize(size, size)
    self.offset = nil
    self:ApplyPosition()
    self:UpdateVisibility()
    self:Refresh()
    self:UpdateExperience(true)
end

--- Shows or hides the pet permanently (saved setting).
function Pet:SetEnabled(enabled)
    ns.settings.pet.enabled = enabled and true or false
    ns.settings.pet.asked = true
    self:UpdateVisibility()
    if enabled then
        self:React("happy")
        self:Say(ns.PetTalk:Event("hello"), Pet.EVENT_SPEECH)
    else
        ns:Print(ns.L["PET_HIDDEN"])
    end
    ns:SendMessage(ns.MESSAGES.SETTINGS_CHANGED)
end

--- Locks or unlocks the position, with visual and chat feedback.
function Pet:SetLocked(locked)
    ns.settings.pet.locked = locked and true or false
    if self.frame then
        self.frame.flash:Play()
        self:RefreshTooltip()
    end
    ns:Print(locked and ns.L["PET_LOCKED"] or ns.L["PET_UNLOCKED"])
    ns:SendMessage(ns.MESSAGES.SETTINGS_CHANGED)
end

function Pet:ResetPosition()
    ns.settings.pet.position = nil
    self:ApplyPosition()
    ns:Print(ns.L["PET_POSITION_RESET"])
end

--------------------------------------------------------------------------------
-- Edit Mode (Retail): the pet can be moved while the layout is being edited.
--------------------------------------------------------------------------------

function Pet:SetEditing(editing)
    self.editing = editing
    self:UpdateVisibility()
end

function Pet:SetupEditMode()
    if not (EventRegistry and EventRegistry.RegisterCallback and EditModeManagerFrame) then
        return
    end
    EventRegistry:RegisterCallback("EditMode.Enter", function()
        self:SetEditing(true)
    end, self)
    EventRegistry:RegisterCallback("EditMode.Exit", function()
        self:SetEditing(false)
    end, self)
end

--------------------------------------------------------------------------------
-- First run question
--------------------------------------------------------------------------------

StaticPopupDialogs["XPLEDGER_PET_INTRO"] = {
    text = "%s",
    button1 = YES,
    button2 = NO,
    OnAccept = function()
        Pet:SetEnabled(true)
    end,
    OnCancel = function()
        ns.settings.pet.asked = true
        ns:Print(ns.L["PET_INTRO_DECLINED"])
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

function Pet:AskIfWanted()
    if ns.settings.pet.asked then
        return
    end
    C_Timer.After(INTRO_DELAY, function()
        if not ns.settings.pet.asked then
            StaticPopup_Show("XPLEDGER_PET_INTRO", ns.L["PET_INTRO"])
        end
    end)
end

--------------------------------------------------------------------------------
-- Demo: every state, for testing and showing off
--------------------------------------------------------------------------------

function Pet:Demo()
    if self.demoTicker then
        self.demoTicker:Cancel()
    end
    local L = ns.L
    local index = 0
    local function Next()
        index = index + 1
        local state = Pet.STATES[index]
        self.demo = state and { state = state } or nil
        if state then
            self:Say(L["PET_STATE_" .. state], DEMO_STEP)
        else
            self.demoTicker = nil
        end
        self:UpdateVisibility()
        self:Refresh()
    end
    Next()
    self.demoTicker = C_Timer.NewTicker(DEMO_STEP, Next, #Pet.STATES)
end

--------------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------------

function Pet:OnLogin()
    self:SetLevel(GetLevel())
    self.inCombat = Compat.InCombat()
    self.underwater = Compat.IsUnderwater()
    self.afk = Compat.IsAFK()
    self.resting = Compat.IsResting()
    self:Build()
    self:UpdateLife(true)
    self:ApplySettings()
    self:SetupEditMode()
    self:RegisterEvents()
    self:AskIfWanted()
end
