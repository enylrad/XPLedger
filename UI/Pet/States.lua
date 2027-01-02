--[[----------------------------------------------------------------------------
    XPLedger - Pet: states
    Shows what the pet is doing, which picks its animation and its particles.
    Core/PetState.lua decides it, and says what every state and reaction is.
------------------------------------------------------------------------------]]

local _, ns = ...

local Pet = ns.Pet
local PetState = ns.PetState

-- Every state, in the order of the demo and of the options preview.
Pet.STATES = {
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
    "ride",
    "swim",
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
}

--- Applies the resolved state. `force` restarts the animation and replays
--- the entry effects even when the state did not change.
function Pet:UpdateState(force)
    local state, reaction = PetState:Resolve()
    local effect = reaction and reaction.effect or state
    if state == self.state and effect == self.effect and not force then
        return
    end
    self.state, self.effect, self.stateSince = state, effect, GetTime()
    self.sprite:SetAnimation(state, force)
    self.effects:SetEmitter(effect)
end

--- Starts a temporary reaction of PetState. Returns true when it plays.
function Pet:React(name)
    if not PetState:React(name) then
        return false
    end
    self:UpdateState(true)
    return true
end
