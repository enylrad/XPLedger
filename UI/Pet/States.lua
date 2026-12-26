--[[----------------------------------------------------------------------------
    XPLedger - Pet: states and reactions
    What the pet is doing, which picks its animation and its particles.

    States (highest priority first):
      dead / ghost  the player is dead (a ghost after releasing the spirit)
      reactions     a few seconds after an event, see REACTIONS: the rage form,
                    achievement (party), back to life (revive), level up
                    (happy), end of a fight (victory or relief), quest turned
                    in, fish caught, emotes, clicks, jumps, idle fidgets
      panic / fight in combat (panic with little health, where it is readable)
      fish          fishing
      swim          swimming or underwater
      sleep         away from keyboard
      rest          in an inn or a city
      excited       the level bar is almost full
      idle
------------------------------------------------------------------------------]]

local _, ns = ...

local Pet = ns.Pet

-- Temporary reactions. A reaction does not interrupt another one with a
-- higher priority. `effect` overrides the particles of the state, `lift` is
-- the height of a jump in sprite pixels.
local REACTIONS = {
    party = { state = "party", duration = 6, priority = 5 },
    revive = { state = "revive", duration = 3, priority = 4 },
    happy = { state = "happy", duration = 3.5, priority = 3 },
    victory = { state = "victory", duration = 2.4, priority = 3 },
    relief = { state = "relief", duration = 2.7, priority = 3 },
    quest = { state = "happy", duration = 1.5, priority = 2, effect = "quest" },
    catch = { state = "eat", duration = 3, priority = 2 },
    dance = { state = "dance", duration = 6, priority = 2 },
    wave = { state = "wave", duration = 2.5, priority = 2 },
    cheer = { state = "happy", duration = 2.5, priority = 2 },
    roar = { state = "victory", duration = 2, priority = 2 },
    nap = { state = "sleep", duration = 6, priority = 2 },
    love = { state = "happy", duration = 2.5, priority = 2, effect = "love" },
    yawn = { state = "yawn", duration = 2.2, priority = 2 },
    eat = { state = "eat", duration = 3, priority = 2 },
    poke = { state = "happy", duration = 1.2, priority = 1 },
    annoyed = { state = "fight", duration = 1.5, priority = 1, effect = "quest" },
    jump = { state = "jump", duration = 0.6, priority = 1, lift = 7 },
    rage = { state = "rage", duration = Pet.RAGE_DURATION, priority = 6, effect = "rage" },
    -- Fidgets while idle.
    idleYawn = { state = "yawn", duration = 2.2, priority = 0 },
    idleJuggle = { state = "juggle", duration = 4, priority = 0 },
    idleScratch = { state = "scratch", duration = 2.4, priority = 0 },
    idleEat = { state = "eat", duration = 3, priority = 0 },
}

-- Every state, in the order of the demo and of the options preview.
Pet.STATES = {
    "idle",
    "happy",
    "party",
    "fight",
    "victory",
    "relief",
    "panic",
    "dead",
    "ghost",
    "revive",
    "swim",
    "fish",
    "eat",
    "sleep",
    "rest",
    "dance",
    "wave",
    "yawn",
    "juggle",
    "scratch",
    "excited",
    "jump",
}

Pet.GHOST_TINT = { 0.6, 0.85, 1, 0.55 }

--- Picks the state to show. Returns the state and the active reaction, if
--- any. `ignoreReactions` gives the state underneath the reactions.
function Pet:ResolveState(ignoreReactions)
    if self.demo then
        return self.demo.state
    end
    if self.dead then
        return "dead"
    elseif self.ghost then
        return "ghost"
    end
    if not ignoreReactions then
        local reaction = self.reaction
        if reaction then
            if GetTime() < reaction.untilTime then
                return reaction.state, reaction
            end
            self.reaction = nil
        end
    end
    if self.inCombat or self.pendingOutcome then
        return self.lowHealth and "panic" or "fight"
    elseif self.fishing then
        return "fish"
    elseif self.underwater then
        return "swim"
    elseif self.afk then
        return "sleep"
    elseif self.resting then
        return "rest"
    elseif self.excited then
        return "excited"
    end
    return "idle"
end

--- Applies the resolved state. `force` restarts the animation and replays
--- the entry effects even when the state did not change.
function Pet:UpdateState(force)
    local state, reaction = self:ResolveState()
    local effect = reaction and reaction.effect or state
    if state == self.state and effect == self.effect and not force then
        return
    end
    self.state, self.effect = state, effect
    self.sprite:SetAnimation(state, force)
    if state == "ghost" then
        self.sprite:SetTint(unpack(Pet.GHOST_TINT))
    else
        self.sprite:SetTint()
    end
    self.effects:SetEmitter(effect)
end

--- Starts a temporary reaction (see REACTIONS). Returns true when it plays.
function Pet:React(name)
    local definition = REACTIONS[name]
    if (self.dead or self.ghost) and name ~= "revive" then
        return false
    end
    local now = GetTime()
    local current = self.reaction
    if current and now < current.untilTime and definition.priority < current.priority then
        return false
    end
    self.reaction = {
        name = name,
        state = definition.state,
        effect = definition.effect,
        priority = definition.priority,
        lift = definition.lift,
        startedAt = now,
        untilTime = now + definition.duration,
    }
    self:UpdateState(true)
    return true
end
