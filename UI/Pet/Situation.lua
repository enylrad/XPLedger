--[[----------------------------------------------------------------------------
    XPLedger - Pet: the situation of the player
    Follows what happens to the player (fights, deaths, levels, fishing, jumps,
    emotes, doing nothing) and tells the pet how to feel about it.
------------------------------------------------------------------------------]]

local _, ns = ...

local Pet = ns.Pet
local Compat = ns.Compat

local OUTCOME_DELAY = 1 -- wait for the kill experience after a fight
local LOW_HEALTH = 0.3 -- panic below this health fraction
local IDLE_DELAY = 20 -- seconds idle before the first fidget
local IDLE_MIN, IDLE_MAX = 15, 30
local ACHIEVEMENT_SPEECH = 3.5 -- seconds in the bubble
local EMOTE_ECHO = 0.3 -- seconds in which the same emote arrives twice

local IDLE_FIDGETS = { "idleYawn", "idleJuggle", "idleScratch", "idleEat" }

-- Emote tokens (the same in every language) and the reaction they trigger.
local EMOTES = {
    DANCE = "dance",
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
    local dead, ghost = Compat.IsDead(), Compat.IsGhost()
    if dead == self.dead and ghost == self.ghost then
        return
    end
    local wasDown = self.dead or self.ghost
    self.dead, self.ghost = dead, ghost
    if (dead or ghost) and not wasDown then
        self.reaction, self.pendingOutcome, self.inCombat = nil, nil, false
        -- With the death count on, the count line comes from MESSAGES.DEATH.
        if not silent and not ns.settings.pet.deathCount then
            self:Say(ns.PetTalk:Event("dead"))
        end
    elseif wasDown and not dead and not ghost and not silent then
        self:React("revive")
        self:Say(ns.PetTalk:Event("revive"), Pet.EVENT_SPEECH)
    end
    self:UpdateState()
end

function Pet:OnCombatStart()
    self.inCombat = true
    self.combatKills = 0
    self.pendingOutcome = nil
    self:UpdateState()
end

--- Combat is over: it is a victory if something died, a relief otherwise.
--- The kill experience arrives a moment later, so the verdict waits a bit.
function Pet:OnCombatEnd()
    self.inCombat, self.lowHealth = false, false
    if not (self.dead or self.ghost or Compat.IsDead()) then
        self.pendingOutcome = {
            at = GetTime() + OUTCOME_DELAY,
            won = (self.combatKills or 0) > 0 or Compat.IsTargetDead(),
        }
    end
    self:UpdateState()
end

function Pet:ResolveOutcome(won)
    local pending = self.pendingOutcome
    if not pending then
        return
    end
    self.pendingOutcome = nil
    if not self:React((won or pending.won) and "victory" or "relief") then
        self:UpdateState()
    end
end

function Pet:OnExperienceGained(gain)
    if gain.action and gain.source == "mob" then
        self:Remember("kill")
        if self.inCombat then
            self.combatKills = (self.combatKills or 0) + 1
        elseif self.pendingOutcome then
            self:ResolveOutcome(true)
        end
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
    if not self.frame:IsShown() or self.underwater or (IsFlying and IsFlying()) then
        return
    end
    local current = self.reaction
    if current and current.name == "jump" and GetTime() < current.untilTime then
        return
    end
    self:React("jump")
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
    if reaction == "dance" then
        self:Remember("dancing")
    end
    self:React(reaction)
end

--- Plays a fidget now and then while nothing happens.
function Pet:UpdateIdleFidgets()
    local now = GetTime()
    if self.demo or self:ResolveState(true) ~= "idle" then
        self.idleSince = nil
        return
    end
    if not self.idleSince then
        self.idleSince = now
        self.nextFidget = now + IDLE_DELAY
    end
    local busy = self.reaction and now < self.reaction.untilTime
    if now >= self.nextFidget and not busy then
        self:React(IDLE_FIDGETS[math.random(1, #IDLE_FIDGETS)])
        self.nextFidget = now + Random(IDLE_MIN, IDLE_MAX)
    end
end

function Pet:Poll()
    self.underwater = Compat.IsUnderwater()
    self:UpdateLife()
    if self.inCombat then
        local health = Compat.GetHealthPercent()
        self.lowHealth = health ~= nil and health < LOW_HEALTH
    end
    if self.pendingOutcome and GetTime() >= self.pendingOutcome.at then
        self:ResolveOutcome(false)
    end
    -- A fight or a death ends the rage form at once.
    if self:IsRaging() and (self.inCombat or self.dead or self.ghost) then
        self.reaction = nil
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
    self:React("happy")
    self:Say(ns.PetTalk:Event("level", newLevel), Pet.EVENT_SPEECH)
end

function Pet:RegisterEvents()
    ns:RegisterEvent("PLAYER_REGEN_DISABLED", function()
        self:OnCombatStart()
    end)
    ns:RegisterEvent("PLAYER_REGEN_ENABLED", function()
        self:OnCombatEnd()
    end)
    for _, event in ipairs({ "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do
        ns:RegisterEvent(event, function()
            self:UpdateLife()
        end)
    end
    ns:RegisterEvent("PLAYER_FLAGS_CHANGED", function(_, unit)
        if unit == "player" then
            self.afk = Compat.IsAFK()
            self:UpdateState()
        end
    end)
    ns:RegisterEvent("PLAYER_UPDATE_RESTING", function()
        self.resting = Compat.IsResting()
        self:UpdateState()
    end)
    ns:RegisterEvent("ACHIEVEMENT_EARNED", function()
        if self:React("party") then
            self:Say(ns.PetTalk:Event("achievement"), ACHIEVEMENT_SPEECH)
        end
    end)
    ns:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START", function(_, unit, _, spellID)
        if unit == "player" and IsFishingSpell(spellID) then
            self.fishing = true
            self:UpdateState()
        end
    end)
    ns:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP", function(_, unit)
        if unit == "player" and self.fishing then
            self.fishing = false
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
