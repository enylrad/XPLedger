--[[----------------------------------------------------------------------------
    Levelkin - Pet: clicks and rage
    What a click does to the pet. The first ones get a cheer; clicked over and
    over it gets annoyed, line after line, and a species with a rage form ends
    up turning into it.

    The rage of each species is in a file of its own (UI\Pet\VoidRage.lua and
    UI\Pet\SandRage.lua) and has:
      lasts     how long it is, in seconds
      name      its text for the tooltip
      after     the reaction that follows it
      Load      asks for its images, before they are needed
      Play      shows it in a moment, every frame. Returns the scale of the pet,
                how much it moves to a side and how tall it is, compared with
                its frame. Also, if it is not 0, how high it goes and the part
                of its width that it gains
      Stop      puts it away at once. What flies around it falls by itself
      Land      shows that the pet is back on its feet
      Update    moves what flies around it, every frame, also after it ends
      Clear     takes that away too
------------------------------------------------------------------------------]]

local _, ns = ...

local Pet = ns.Pet
local PetClicks = ns.PetClicks
local PetState = ns.PetState

local ANNOY_DURATION = 2.5 -- seconds an annoyed line stays up

-- Once it is back it says sorry, with a hand on its head.
local LANDING = 0.22 -- seconds
local LANDING_SQUASH = 0.16 -- part of its height
local CALM_AFTER = 0.5 -- seconds until it finds the words
local CALM_DURATION = 3.5 -- seconds the line after the rage stays up

--- Left-click. The first clicks get a cheer or the pet's usual sound; keep
--- clicking without a pause and it gets more and more annoyed, line after
--- line (events.annoyed), until it is left alone (see PetClicks).
function Pet:Poke()
    -- Nothing gets through to it while it is a horror, nor while it says sorry for it.
    if self:IsRaging() or PetState:IsReacting("sorry") then
        return
    end
    local species, step = self:GetSpecies(), PetClicks:Count()
    -- A fight ends the rage form (see Poll), so it does not start in one.
    local canRage = self.rages[species] and not PetState.inCombat
    if canRage and PetClicks:IsFedUp(species, step, ns.PetTalk:GetAnnoyedCount()) then
        self:Transform()
        return
    end
    local reaction = PetClicks:GetReaction(species, step)
    self:React(reaction)
    if step > 0 then
        self:Say(ns.PetTalk:GetAnnoyedLine(step, reaction), ANNOY_DURATION)
    else
        self:Say(ns.PetTalk:GetPokeLine())
    end
end

--- Turns into the rage form for a few seconds. OnUpdate plays it, and EndRage is the way back.
function Pet:Transform()
    local rage = self.rages[self:GetSpecies()]
    if self:React("rage", rage.lasts) then
        self.rage = rage -- kept when it ends, for what still flies
        rage:Load()
        self:Say(ns.PetTalk:Event("transform"), rage.lasts)
    end
end

function Pet:IsRaging()
    return PetState:IsReacting("rage")
end

--- Leaves the rage form at once, without a word.
function Pet:StopRage()
    if PetState.reaction and PetState.reaction.name == "rage" then
        PetState:StopReaction()
    end
    self.raging = false
    self.rage:Stop()
    PetClicks:Reset()
    self.sprite:SetShown(true)
    self.sprite:SetScale(1)
    self.tall = 1
    self:PlaceSpeech(1)
end

--- Back to its usual size after the rage form, ashamed or as if nothing had
--- happened. Combat or death cut it short without a word.
function Pet:EndRage()
    self:StopRage()
    if PetState:IsDown() or PetState.inCombat then
        self.frame.speech:Hide()
    else
        self.rage:Land()
        self:React(self.rage.after)
    end
end

--- Called every frame while it says sorry. Returns how much it is squashed: it has just fallen on its feet.
function Pet:UpdateApology(reaction, now)
    local since = now - reaction.startedAt
    if since >= CALM_AFTER and not reaction.hasSpoken then
        reaction.hasSpoken = true
        self:Say(ns.PetTalk:Event("calm"), CALM_DURATION)
    end
    return since < LANDING and math.sin(since / LANDING * math.pi) * LANDING_SQUASH or 0
end
