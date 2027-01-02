--[[----------------------------------------------------------------------------
    Levelkin - Pet: states
    Shows what the pet is doing, which picks its animation and its particles.
    Core/PetState.lua decides it, and says what every state and reaction is.
------------------------------------------------------------------------------]]

local _, ns = ...

local Pet = ns.Pet
local PetState = ns.PetState

-- A player fights, jumps and stops many times in a minute, and a pet without words would meow at each one. So a state
-- waits to make its sound again, unless it is a reaction to something that happens less often.
local SOUND_GAP = 60 -- seconds
local FREQUENT_REACTIONS = { jump = true, victory = true, relief = true }
local soundAt = {} -- when each state made its sound

-- The states that every species has, in the order of the demo and of the options preview.
local STATES = {
    "idle",
    "happy",
    "party",
    "fight",
    "victory",
    "boss",
    "relief",
    "panic",
    "dead",
    "ghost",
    "revive",
    "walk",
    "run",
    "sneak",
    "dash",
    "hide",
    "ride",
    "swim",
    "dive",
    "gasp",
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
    "leap",
}

-- And the ones that only some have, after them. What a species hides is not here (SECRETS in UI/Pet/Situation.lua).
local OWN_STATES = {
    kitten = { "level", "groom", "swat", "turn", "box" },
}

-- Where it is hidden. A cloud of smoke covers it when it goes in and when it comes out.
local HIDDEN = { sneak = true, dash = true, hide = true, leap = true }
local SMOKE = 16 -- particles

local statesBySpecies = {}

--- Every state of the active species, in order.
function Pet:GetStates()
    local species = self:GetSpecies()
    local states = statesBySpecies[species]
    if not states then
        states = {}
        for _, list in ipairs({ STATES, OWN_STATES[species] or {} }) do
            for _, state in ipairs(list) do
                states[#states + 1] = state
            end
        end
        statesBySpecies[species] = states
    end
    return states
end

--- The sound of a state, for a species without words.
function Pet:MakeSound(state, isReaction)
    local sound = ns.PetTalk:GetSound(state)
    -- The demo says the name of each state.
    if not sound or PetState.demo or not self.frame:IsShown() then
        return
    end
    local now = GetTime()
    local isRare = isReaction and not FREQUENT_REACTIONS[state]
    if isRare or now - (soundAt[state] or -SOUND_GAP) >= SOUND_GAP then
        soundAt[state] = now
        self:Say(sound)
    end
end

--- Applies the resolved state. `force` restarts the animation and replays
--- the entry effects even when the state did not change.
function Pet:UpdateState(force)
    local state, reaction = PetState:Resolve()
    local effect = reaction and reaction.effect or state
    if state == self.state and effect == self.effect and not force then
        return
    end
    if HIDDEN[state] ~= HIDDEN[self.state] and self.frame:IsShown() then
        self.effects:Burst("smoke", SMOKE)
    end
    self.state, self.effect, self.stateSince = state, effect, GetTime()
    self.sprite:SetAnimation(state, force)
    self.effects:SetEmitter(effect, self:GetSpecies())
    self:MakeSound(state, reaction ~= nil)
end

--- Starts a temporary reaction, with what PetState:React takes. Returns true when it plays.
function Pet:React(name, duration)
    local isPlaying, goesOn = PetState:React(name, duration)
    if not isPlaying then
        return false
    end
    self:UpdateState(not goesOn)
    return true
end
