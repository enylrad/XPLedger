--[[----------------------------------------------------------------------------
    XPLedger - Pet: the situation of the player
    Follows what happens to the player (fights, deaths, levels, fishing, jumps,
    emotes, doing nothing) and tells it to Core/PetState.lua, which decides how
    the pet feels about it.
------------------------------------------------------------------------------]]

local _, ns = ...

local Pet = ns.Pet
local PetState = ns.PetState
local Compat = ns.Compat

local IDLE_DELAY = 20 -- seconds idle before the first fidget
local IDLE_MIN, IDLE_MAX = 15, 30
local ACHIEVEMENT_SPEECH = 3.5 -- seconds in the bubble
local HELLO_DELAY = 3 -- seconds after entering the game, for the loading screen to go
local EMOTE_ECHO = 0.3 -- seconds in which the same emote arrives twice

local IDLE_FIDGETS = { "idleYawn", "idleJuggle", "idleScratch", "idleEat" }
local OWN_FIDGETS = { -- by species, instead of those
    kitten = { "idleYawn", "idleJuggle", "idleScratch", "idleEat", "idleGroom" },
}

-- What a species lets see of what it really is, by the state in which it does. Nothing tells of it, and it is seldom
-- seen: this part of the times that a fidget comes.
local SECRETS = {
    kitten = { idle = "idleSneeze", sleep = "sleepShadow" },
}
local SECRET_CHANCE = 0.05

local DANCE = "dance" -- not a reaction: it lasts until the player moves

-- Emote tokens (the same in every language) and the reaction they trigger.
local EMOTES = {
    DANCE = DANCE,
    WAVE = "wave",
    HELLO = "wave",
    BYE = "wave",
    GREET = "wave",
    CHEER = "cheer",
    APPLAUD = "cheer",
    CLAP = "cheer",
    ROAR = "roar",
    FLEX = "roar",
    CHARGE = "roar",
    VICTORY = "roar",
    SLEEP = "nap",
    KISS = "love",
    LOVE = "love",
    HUG = "love",
    EAT = "eat",
    YAWN = "yawn",
    TIRED = "yawn",
}

-- The ones that give the name of the skill, on Retail and on the older games.
local FISHING_SPELL, CLASSIC_FISHING_SPELL = 131474, 7620
-- Fishing spells of every expansion (the localized name is also checked).
local FISHING_SPELLS = {
    [CLASSIC_FISHING_SPELL] = true,
    [7731] = true,
    [7732] = true,
    [18248] = true,
    [33095] = true,
    [51294] = true,
    [88868] = true,
    [110410] = true,
    [FISHING_SPELL] = true,
    [131490] = true,
    [158743] = true,
    [271990] = true,
}

local function Random(low, high)
    return low + math.random() * (high - low)
end

local function IsFishingSpell(spellID)
    spellID = ns.SafeNumber(spellID)
    if not spellID then
        return false
    end
    if FISHING_SPELLS[spellID] then
        return true
    end
    local name = Compat.GetSpellName(spellID)
    local fishing = Compat.GetSpellName(FISHING_SPELL) or Compat.GetSpellName(CLASSIC_FISHING_SPELL)
    return name ~= nil and name == fishing
end

--- Follows death, release and resurrection.
function Pet:UpdateLife(silent)
    local changed, moment = PetState:UpdateLife()
    if not changed then
        return
    end
    -- With the death count on, the count line comes from MESSAGES.DEATH.
    if moment == "dead" and not silent and not ns.settings.pet.deathCount then
        self:Say(ns.PetTalk:Event("dead"))
    elseif moment == "revive" and not silent then
        self:React("revive")
        self:Say(ns.PetTalk:Event("revive"), Pet.EVENT_SPEECH)
    end
    self:UpdateState()
end

function Pet:OnCombatStart()
    PetState:StartCombat()
    self:UpdateState()
end

function Pet:OnCombatEnd()
    PetState:EndCombat()
    self:UpdateState()
end

--- Shows how a fight ended: "victory", "relief" or nil, when there is nothing to tell yet.
function Pet:ShowOutcome(outcome)
    if outcome and not self:React(outcome) then
        self:UpdateState()
    end
end

function Pet:OnExperienceGained(gain)
    if gain.action and gain.source == "mob" then
        self:Remember("kill")
        self:ShowOutcome(PetState:AddKill())
    elseif gain.action and gain.source == "quest" then
        self:Remember("quest")
        self:React("quest")
    end
    self:UpdateExperience()
end

--- Notes the time of something the player did, so the cheers can talk
--- about it (see PetTalk:GetContext).
function Pet:Remember(action)
    self.recent = self.recent or {}
    self.recent[action] = GetTime()
end

function Pet:OnJump()
    if self.frame:IsShown() then
        PetState:PressJump()
    end
end

function Pet:OnEmote(token)
    token = ns.SafeString(token)
    local reaction = token and EMOTES[token:upper()]
    local now = GetTime()
    -- DoEmote and C_ChatInfo.PerformEmote may both fire for one emote.
    if not reaction or (self.lastEmoteAt and now - self.lastEmoteAt < EMOTE_ECHO) then
        return
    end
    self.lastEmoteAt = now
    if reaction ~= DANCE then
        self:React(reaction)
    elseif PetState:Dance() then
        self:Remember("dancing")
        self:UpdateState(true)
    end
end

--- Plays a fidget now and then while nothing happens.
function Pet:UpdateIdleFidgets()
    local now = GetTime()
    local species, state = self:GetSpecies(), PetState:Resolve(true)
    local secret = SECRETS[species] and SECRETS[species][state]
    if state ~= "idle" and not secret then
        self.fidgetState = nil
        return
    end
    if self.fidgetState ~= state then
        self.fidgetState = state
        self.nextFidget = now + IDLE_DELAY
    end
    if now >= self.nextFidget and not PetState:IsReacting() then
        local fidgets = OWN_FIDGETS[species] or IDLE_FIDGETS
        if secret and math.random() < SECRET_CHANCE then
            self:React(secret)
        elseif state == "idle" then
            self:React(fidgets[math.random(1, #fidgets)])
        end
        self.nextFidget = now + Random(IDLE_MIN, IDLE_MAX)
    end
end

--- Reads how the player goes, and tells them when they have to come up for air.
function Pet:UpdateMovement()
    local wasBreathless = PetState.breathless
    PetState:UpdateMovement()
    if PetState.breathless and not wasBreathless then
        self:Say(ns.PetTalk:Event("gasp"), Pet.EVENT_SPEECH)
    end
end

function Pet:Poll()
    self:UpdateMovement()
    self:UpdateLife()
    PetState:UpdateHealth()
    self:ShowOutcome(PetState:TakeOutcome())
    -- A fight or a death ends the rage form at once.
    if self:IsRaging() and (PetState.inCombat or PetState:IsDown()) then
        PetState:StopReaction()
    end
    self:UpdateIdleFidgets()
    self:UpdateState()
    ns.PetTalk:Update()
end

--------------------------------------------------------------------------------
-- Events
--------------------------------------------------------------------------------

function Pet:OnLevelUp(newLevel)
    self:SetLevel(newLevel)
    self:React(ns.PetSprite.HasAnimation(self:GetSpecies(), "level") and "level" or "happy")
    self:Say(ns.PetTalk:Event("level", newLevel), Pet.EVENT_SPEECH)
end

--- Greets the player who comes into the game, and not the one who loads the interface again or changes of zone.
function Pet:OnEnteringWorld(isLogin)
    if not isLogin then
        return
    end
    C_Timer.After(HELLO_DELAY, function()
        if self.frame:IsShown() and not PetState:IsDown() then
            self:Greet("wave")
        end
    end)
end

function Pet:RegisterEvents()
    ns:RegisterEvent("PLAYER_ENTERING_WORLD", function(_, isLogin)
        self:OnEnteringWorld(isLogin)
    end)
    ns:RegisterEvent("PLAYER_REGEN_DISABLED", function()
        self:OnCombatStart()
    end)
    ns:RegisterEvent("PLAYER_REGEN_ENABLED", function()
        self:OnCombatEnd()
    end)
    -- At the level cap no experience tells of a kill. Retail may hide who died, so that is not read.
    ns:RegisterEvent("PARTY_KILL", function()
        self:ShowOutcome(PetState:AddKill())
    end)
    for _, event in ipairs({ "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do
        ns:RegisterEvent(event, function()
            self:UpdateLife()
        end)
    end
    ns:RegisterEvent("PLAYER_FLAGS_CHANGED", function(_, unit)
        if unit == "player" then
            PetState.afk = Compat.IsAFK()
            self:UpdateState()
        end
    end)
    ns:RegisterEvent("ENCOUNTER_END", function(_, _, _, _, _, success)
        if ns.SafeNumber(success) == 1 and PetState:BeatBoss() then
            self:UpdateState(true)
            self:Say(ns.PetTalk:Event("boss"), Pet.EVENT_SPEECH)
        end
    end)
    ns:RegisterEvent("PLAYER_UPDATE_RESTING", function()
        PetState.resting = Compat.IsResting()
        self:UpdateState()
    end)
    ns:RegisterEvent("ACHIEVEMENT_EARNED", function()
        if self:React("party") then
            self:Say(ns.PetTalk:Event("achievement"), ACHIEVEMENT_SPEECH)
        end
    end)
    ns:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START", function(_, unit, _, spellID)
        if unit == "player" and IsFishingSpell(spellID) then
            PetState:SetFishing(true)
            self:UpdateState()
        end
    end)
    ns:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP", function(_, unit)
        if unit == "player" and PetState.fishing then
            PetState:SetFishing(false)
            self:UpdateState()
        end
    end)
    ns:RegisterEvent("LOOT_OPENED", function()
        if IsFishingLoot and IsFishingLoot() and self:React("catch") then
            self:Say(ns.PetTalk:Event("catch"))
        end
    end)

    -- Jumps and emotes have no events: follow the functions that perform them.
    if JumpOrAscendStart then
        hooksecurefunc("JumpOrAscendStart", function()
            self:OnJump()
        end)
    end
    if C_ChatInfo and C_ChatInfo.PerformEmote then
        hooksecurefunc(C_ChatInfo, "PerformEmote", function(token)
            self:OnEmote(token)
        end)
    end
    if DoEmote then
        hooksecurefunc("DoEmote", function(token)
            self:OnEmote(token)
        end)
    end

    ns:RegisterMessage(ns.MESSAGES.DEATH, function(_, count)
        if ns.settings.pet.deathCount then
            self:Say(ns.PetTalk:DeathLine(count), Pet.EVENT_SPEECH)
        end
    end)
    ns:RegisterMessage(ns.MESSAGES.LEVEL_UP, function(_, _, newLevel)
        self:OnLevelUp(newLevel)
    end)
    -- Boosts and level squishes: follow the new level without celebrating.
    ns:RegisterMessage(ns.MESSAGES.LEVEL_CHANGED, function(_, _, newLevel)
        self:SetLevel(newLevel)
    end)
    ns:RegisterMessage(ns.MESSAGES.XP_GAINED, function(_, gain)
        self:OnExperienceGained(gain)
    end)
    ns:RegisterMessage(ns.MESSAGES.STATE_CHANGED, function()
        self:UpdateExperience()
    end)
    ns:RegisterMessage(ns.MESSAGES.LOCALE_CHANGED, function()
        self:UpdateExperience(true)
    end)
    ns:RegisterMessage(ns.MESSAGES.TICK, function()
        if self.frame:IsShown() then
            self:UpdateExperience()
            if ns.settings.pet.summaryTooltip then
                self:RefreshTooltip()
            end
        end
    end)
    ns:RegisterMessage(ns.MESSAGES.SETTINGS_CHANGED, function()
        self:ApplySettings()
    end)
end
