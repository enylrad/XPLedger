--[[----------------------------------------------------------------------------
    Levelkin - Pet state
    Decides what the pet is doing, from what happens to the player. It draws
    nothing: UI/Pet tells it what happens and shows the state it answers.

    States (highest priority first):
      dead / ghost  the player is dead (a ghost after releasing the spirit)
      reactions     a few seconds after an event, see REACTIONS: the rage form
                    and the apology after it, achievement (party), back to life (revive), level up
                    (happy), boss beaten, end of a fight (victory or relief), quest turned
                    in, fish caught, emotes, clicks, jumps, idle fidgets (which
                    stop as soon as the state under them is not idle)
                    and what only some species do
      gasp          almost without air under the water
      panic / fight in combat (panic with little health, where it is readable)
      fish          fishing
      dive          under the water, with air left
      swim          swimming, with all the air or while it comes back
      ride          on a mount, on a flight path or flying
      dash          in stealth, and faster than usual
      sneak, hide   in stealth, moving and still
      run           on foot, and faster than usual
      walk          moving
      dance         from the emote until the player moves
      sleep         away from keyboard
      rest          in an inn or a city
      excited       the level bar is almost full
      idle

    Facts about the player, which UI/Pet keeps up to date: fishing, swimming,
    diving, breathless, riding, stealthed, running, moving, afk, resting and
    excited. `rush` is how much it runs, from 0 to 1, and `demo` the state that
    /xpl pet demo shows instead of any other.
    The ones that only change here: dead, ghost, inCombat, lowHealth, dancing and
    reaction (the last one that started, see React).
------------------------------------------------------------------------------]]

local _, ns = ...

local PetState = { combatKills = 0 }
ns.PetState = PetState

local Compat = ns.Compat

local OUTCOME_DELAY = 1 -- seconds: the experience of the last kill arrives after the fight
local LOW_HEALTH = 0.3 -- panic below this health fraction
local LITTLE_BREATH = 0.25 -- the part of the air that is left. How long it lasts depends on the game
local FOOT_SPEED = 7 -- yards per second, with nothing that makes the player faster
-- Times that speed: where it starts to run, more than what an enchantment or a race gives, and where it runs the most.
local RUN_PACE, FULL_PACE = 1.2, 2
-- A jump is followed until the player lands.
local JUMP_WAIT = 0.5 -- seconds that the game has to tell that the key made the player jump
local LONG_FALL = 0.4 -- seconds in the air without the key, more than the bumps of a path
local JUMP_TIME = 0.8 -- seconds in the air, in a game that does not tell it
local LANDING_TIME, LEAP_LANDING_TIME = 0.35, 0.45 -- hidden, what covers it takes longer to fall
local FIDGET_PRIORITY = 0 -- the one of the fidgets, below every other reaction

-- Temporary reactions. A reaction does not interrupt another one with a
-- higher priority. `effect` overrides the particles of the state. A fight ends
-- the ones with `endsInFight`, and the ones with `endsDance` end the dance that
-- was going on under them. The ones with `landing`, the seconds that they take
-- to land, are jumps, and last as long as the one of the player, see
-- UpdateJump. The ones with `during` stop as soon as the state under them is
-- another. `next` is the one that follows when nothing interrupts it. One that
-- `stays` goes on, instead of starting again, when it is asked for twice.
-- `isExact` is for the ones that cannot wait for the next check to end. How long
-- the rage lasts depends on the species, so React is told.
local EMOTE_PRIORITY = 2 -- the one of the emotes below
local REACTIONS = {
    party = { state = "party", duration = 6, priority = 6 },
    revive = { state = "revive", duration = 3, priority = 4 },
    happy = { state = "happy", duration = 3.5, priority = 5 },
    boss = { state = "boss", duration = 4, priority = 4 },
    victory = { state = "victory", duration = 2.4, priority = 3 },
    relief = { state = "relief", duration = 2.7, priority = 3 },
    quest = { state = "happy", duration = 1.5, priority = 2, effect = "quest" },
    catch = { state = "eat", duration = 3, priority = 2 },
    wave = { state = "wave", duration = 2.5, priority = 2 },
    cheer = { state = "happy", duration = 2.5, priority = 2 },
    roar = { state = "victory", duration = 2, priority = 2 },
    nap = { state = "sleep", duration = 6, priority = 2, endsDance = true },
    love = { state = "happy", duration = 2.5, priority = 2, effect = "love" },
    yawn = { state = "yawn", duration = 2.2, priority = 2 },
    eat = { state = "eat", duration = 3, priority = 2 },
    poke = { state = "happy", duration = 1.2, priority = 1 },
    annoyed = { state = "fight", duration = 1.5, priority = 1, effect = "quest" },
    jump = {
        state = "jump",
        duration = math.huge,
        priority = 1,
        endsDance = true,
        isExact = true,
        landing = LANDING_TIME,
    },
    -- The one in stealth, without coming out of where it hides.
    leap = { state = "leap", duration = math.huge, priority = 1, isExact = true, landing = LEAP_LANDING_TIME },
    rage = { state = "rage", priority = 7, effect = "rage", isExact = true },
    sorry = { state = "sorry", duration = 3.6, priority = 2, endsInFight = true },
    -- Only of the kitten: a level up, and what it does with too many clicks.
    level = { state = "level", duration = 3.5, priority = 5 },
    swat = { state = "swat", duration = 1.5, priority = 1 },
    turn = { state = "turn", duration = 4, priority = 1, endsInFight = true },
    box = { state = "box", duration = 6, priority = 1, endsInFight = true, stays = true, next = "hop", isExact = true },
    hop = { state = "hop", duration = 0.67, priority = 1, endsInFight = true, next = "groom", isExact = true },
    groom = { state = "groom", duration = 3, priority = 1, endsInFight = true },
    -- Fidgets while idle.
    idleYawn = { state = "yawn", duration = 2.2, priority = FIDGET_PRIORITY, during = "idle" },
    idleJuggle = { state = "juggle", duration = 4, priority = FIDGET_PRIORITY, during = "idle" },
    idleScratch = { state = "scratch", duration = 2.4, priority = FIDGET_PRIORITY, during = "idle" },
    idleEat = { state = "eat", duration = 3, priority = FIDGET_PRIORITY, during = "idle" },
    idleGroom = { state = "groom", duration = 3, priority = FIDGET_PRIORITY, during = "idle" },
    idleSneeze = { state = "sneeze", duration = 3.5, priority = FIDGET_PRIORITY, during = "idle" },
    sleepShadow = { state = "shadow", duration = 4, priority = FIDGET_PRIORITY, during = "sleep" },
}

--- Reads what no event tells at login.
function PetState:Start()
    self.inCombat = Compat.InCombat()
    self:UpdateMovement()
    self.afk = Compat.IsAFK()
    self.resting = Compat.IsResting()
end

--- It dives while the air runs out and gasps with the last of it, and does neither while it comes back. At the end, or
--- when the bar stands still, nothing changes.
function PetState:UpdateBreath()
    local breath, before = Compat.GetBreath(), self.breath
    self.breath = breath
    if not breath then
        self.diving, self.breathless = false, false
    elseif breath ~= before then
        local isRunningOut = breath < (before or 1)
        self.breathless = isRunningOut and breath <= LITTLE_BREATH
        self.diving = isRunningOut and not self.breathless
    end
end

--- It runs with what makes the player faster: an aspect, a form, a sprint. It walks when the game hides the speed.
function PetState:UpdatePace()
    local pace = self.moving and (Compat.GetSpeed() or 0) / FOOT_SPEED or 0
    self.running = pace > RUN_PACE
    self.rush = math.max(0, math.min(1, (pace - RUN_PACE) / (FULL_PACE - RUN_PACE)))
end

--- Reads how the player goes, which no event tells in every game.
function PetState:UpdateMovement()
    self:UpdateBreath()
    self.swimming = Compat.IsSwimming()
    self.riding = Compat.IsRiding()
    self.stealthed = Compat.IsStealthed()
    self.moving = Compat.IsMoving()
    self:UpdatePace()
    if self.moving or self.riding or self.swimming or self.stealthed then
        self.dancing = false
    end
end

--- Returns the state to show and the active reaction, if any.
--- `ignoreReactions` gives the state underneath the reactions.
function PetState:Resolve(ignoreReactions)
    if self.demo then
        return self.demo
    elseif self.dead then
        return "dead"
    elseif self.ghost then
        return "ghost"
    end
    if not ignoreReactions then
        local reaction = self.reaction
        if reaction then
            local isInterrupted = reaction.endsInFight and self.inCombat
                or reaction.during and self:Resolve(true) ~= reaction.during
            if GetTime() < reaction.untilTime and not isInterrupted then
                return reaction.state, reaction
            end
            self.reaction = nil
            if reaction.next and not isInterrupted then
                self:React(reaction.next)
                return self:Resolve()
            end
        end
    end
    if self.breathless then
        return "gasp"
    elseif self.inCombat or self.pendingOutcome then
        return self.lowHealth and "panic" or "fight"
    elseif self.fishing then
        return "fish"
    elseif self.diving then
        return "dive"
    elseif self.swimming then
        return "swim"
    elseif self.riding then
        return "ride"
    elseif self.stealthed then
        if not self.moving then
            return "hide"
        end
        return self.running and "dash" or "sneak"
    elseif self.running then
        return "run"
    elseif self.moving then
        return "walk"
    elseif self.dancing then
        return "dance"
    elseif self.afk then
        return "sleep"
    elseif self.resting then
        return "rest"
    elseif self.excited then
        return "excited"
    end
    return "idle"
end

--------------------------------------------------------------------------------
-- Reactions
--------------------------------------------------------------------------------

--- Returns true while a reaction lasts: the one called `name`, or any.
function PetState:IsReacting(name)
    local reaction = self.reaction
    return reaction ~= nil and (not name or reaction.name == name) and GetTime() < reaction.untilTime
end

--- Starts a temporary reaction (see REACTIONS). Returns true when it plays, and true again if it was already playing
--- and only goes on for longer. `duration` is only for the ones that have none of their own.
function PetState:React(name, duration)
    local definition = REACTIONS[name]
    if self:IsDown() and name ~= "revive" then
        return false
    elseif self:IsReacting() and definition.priority < self.reaction.priority then
        return false
    end
    if definition.endsDance then
        self.dancing = false
    end
    local now = GetTime()
    if definition.stays and self:IsReacting(name) then
        self.reaction.untilTime = now + definition.duration
        return true, true
    end
    self.reaction = {
        name = name,
        state = definition.state,
        effect = definition.effect,
        priority = definition.priority,
        endsInFight = definition.endsInFight,
        during = definition.during,
        next = definition.next,
        isExact = definition.isExact,
        landing = definition.landing,
        startedAt = now,
        untilTime = now + (definition.duration or duration),
    }
    return true
end

function PetState:StopReaction()
    self.reaction = nil
end

--- Dances with the player, until they move. Returns whether it does.
function PetState:Dance()
    self:UpdateMovement()
    if self:IsDown() or self.inCombat or self.moving or self.riding or self.swimming or self.stealthed then
        return false
    end
    -- It takes the place of another emote.
    if self:IsReacting() and self.reaction.priority <= EMOTE_PRIORITY then
        self.reaction = nil
    end
    self.dancing = true
    return true
end

--- The player starts or stops fishing.
function PetState:SetFishing(fishing)
    self.fishing = fishing
    if fishing then
        self.dancing = false
    end
end

--------------------------------------------------------------------------------
-- Jumps
--------------------------------------------------------------------------------

--- Returns true while the water or a mount carries the player.
local function IsCarried()
    return Compat.IsSwimming() or Compat.IsRiding()
end

--- The player pressed the key to jump, which does nothing in the air, stunned or in the water.
function PetState:PressJump()
    if not self.fallingSince then
        self.jumpPressedAt = GetTime()
    end
end

function PetState:IsInAir()
    return self:IsReacting() and self.reaction.landing ~= nil and not self.reaction.landedAt
end

--- Lands with the player, or just stops when it was not the ground.
function PetState:Land(now)
    if IsCarried() then
        self.reaction = nil
    else
        self.reaction.landedAt, self.reaction.untilTime = now, now + self.reaction.landing
    end
end

--- Follows the player through the air, every frame. Returns true when the state may have changed.
function PetState:UpdateJump()
    local now = GetTime()
    local falling = Compat.IsFalling()
    local hasPressed = self.jumpPressedAt ~= nil and now - self.jumpPressedAt <= JUMP_WAIT
    if not hasPressed then
        self.jumpPressedAt = nil
    end
    self.fallingSince = falling and (self.fallingSince or now) or nil

    if self:IsInAir() then
        local isOver = falling == false or falling == nil and now - self.reaction.startedAt >= JUMP_TIME
        if isOver then
            self:Land(now)
            return self.reaction == nil
        end
        return false
    end
    local isInAir = falling or falling == nil and hasPressed
    if not isInAir then
        return false
    end
    -- Without the key, the fall does not cut anything short but a fidget.
    local isFree = not self:IsReacting() or self.reaction.priority == FIDGET_PRIORITY
    local isLong = self.fallingSince ~= nil and now - self.fallingSince >= LONG_FALL
    if not (hasPressed or isFree and isLong) or IsCarried() then
        return false
    end
    self.jumpPressedAt = nil
    return self:React(self.stealthed and "leap" or "jump")
end

--------------------------------------------------------------------------------
-- Life
--------------------------------------------------------------------------------

--- Returns true while the player is dead or a ghost.
function PetState:IsDown()
    return self.dead or self.ghost or false
end

--- Follows death, release and resurrection. Returns whether something changed,
--- and "dead" or "revive" when the player has just died or come back.
function PetState:UpdateLife()
    local dead, ghost = Compat.IsDead(), Compat.IsGhost()
    if dead == self.dead and ghost == self.ghost then
        return false
    end
    local wasDown = self:IsDown()
    self.dead, self.ghost = dead, ghost
    if self:IsDown() == wasDown then
        return true
    elseif wasDown then
        return true, "revive"
    end
    self.reaction, self.pendingOutcome, self.inCombat, self.dancing = nil, nil, false, false
    return true, "dead"
end

--------------------------------------------------------------------------------
-- Combat
--------------------------------------------------------------------------------

function PetState:StartCombat()
    self.inCombat, self.dancing = true, false
    self.combatKills = 0
    self.pendingOutcome = nil
end

--- Combat is over: it is a victory if something died, a relief otherwise.
--- The kill experience arrives a moment later, so the verdict waits a bit.
function PetState:EndCombat()
    self.inCombat, self.lowHealth = false, false
    if not (self:IsDown() or Compat.IsDead()) then
        self.pendingOutcome = {
            at = GetTime() + OUTCOME_DELAY,
            won = self.combatKills > 0 or Compat.IsTargetDead(),
        }
    end
end

function PetState:UpdateHealth()
    if self.inCombat then
        local health = Compat.GetHealthPercent()
        self.lowHealth = health ~= nil and health < LOW_HEALTH
    end
end

--- Counts a kill, which may be told twice: by the game and by its experience.
--- Returns "victory" when a fight already over was waiting for it.
function PetState:AddKill()
    if self.inCombat then
        self.combatKills = self.combatKills + 1
    elseif self.pendingOutcome then
        self.pendingOutcome = nil
        return "victory"
    end
end

--- A boss of a dungeon or a raid is beaten, before the fight ends or just after. Returns whether the pet celebrates it.
function PetState:BeatBoss()
    self:AddKill()
    return self:React("boss")
end

--- Returns how the last fight ended, "victory" or "relief", once and when its wait is over.
function PetState:TakeOutcome()
    local pending = self.pendingOutcome
    if pending and GetTime() >= pending.at then
        self.pendingOutcome = nil
        return pending.won and "victory" or "relief"
    end
end
