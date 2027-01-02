--[[----------------------------------------------------------------------------
    Levelkin - Pet talk
    What the companion says, as text in its speech bubble (there is no audio).
    Every species has its own way of talking, registered by the
    Locales\PetPhrases_<locale>.lua files in ns.PetPhrases[locale][species]:

      events  a list of lines (or a single one) per event: hello, level (%d
              in every line), achievement, boss, dead, revive, catch, excited,
              gasp, poke, and annoyed:
              the lines said IN ORDER when the player keeps clicking the pet,
              from mildly bothered to fed up (it starts over at the end).
              A species with a rage form (PetSprite.RAGE_FORMS) turns into
              it instead of starting over, roaring a `transform` line, and
              says a `calm` line once it is back to normal.
              Deaths (settings.pet.deathCount): `deathcount` (%d, the
              player's deaths) on each death, `deathmilestone` (a table by
              count: [5], [10], [20]... [100], plain text) on those deaths,
              `deathhundreds` (%d) on 200, 300...; and `frienddeath` (%s,
              %d: the friend's name and deaths, in that order) when a
              Battle.net friend who shares dies, and `friendlevel` (%s, %d:
              the friend's name and new level) when one levels up (see
              Ranking)
      cheer   cheering lines grouped by what the player is doing (CONTEXTS)
      sounds  for a species without words, which has none of the others: what
              it does in each state of the pet, a single text. A state may
              have none

    Lines of a list come in shuffled rounds: every line is said once before
    any of them comes back, and never the same one twice in a row.

    The murloc is an optimist that speaks mostly in murloc, and the rest like
    somebody who is learning the language: short, with its verbs as they come, in
    every language ("You back!", "¡Tú volver!"). Nihil, the Void
    hatchling, is sweet and cheerfully gloomy (the Void will swallow it all,
    but first: your next level). The kitten says no word, only sounds of a
    cat: the news that have a name or a number are told elsewhere.

    A line has to be true whenever it is said, so it takes for granted only
    what its moment makes sure of:
      - `dungeon` is also a raid and `battleground` also an arena, both out of
        combat. `resting` is an inn or any city, and `maxlevel` is never said
        in a city. `swimming` is under the water or on it;
      - `kill` comes only after an enemy that gave experience;
      - `fishing` comes at random, so it never tells the player to reel in;
      - `level` is also the last one, and `deathcount` goes from 1 to any
        number, at any level;
      - the friend of `frienddeath` and `friendlevel` may be of a higher or a
        lower level than the player, and may have died less.

    Cheers are optional (settings.pet.cheer): every cheerSeconds seconds, a
    bit earlier or later, the pet says a line that fits the moment.

    The pet has its own language setting (settings.pet.locale): "auto"
    follows the addon's language, a locale code forces that one.

    A species may also have an unfiltered voice, <species>_harsh (Nihil has
    one: void_harsh), with the same keys and harsher lines. It is used when
    settings.pet.harsh is on; a key it lacks falls back to the usual voice.
    Whatever the voice, the last one asked is the usual one in English.

    Adding a new pet
    ----------------
    Every pet has a personality, and everything it says must be written for
    it: the murloc gurgles in murloc, Nihil is a sweet pessimist. A new pet
    needs, in EVERY locale file (Locales\PetPhrases_<locale>.lua):
      - every key of `events`, about 5 lines each (8 for poke and
        deathcount, 6 for frienddeath and friendlevel, 3 for deathhundreds, one per count
        in deathmilestone), `annoyed` included (about 10 lines, in order of
        growing annoyance, in its own way of getting annoyed);
      - every context of CONTEXTS in `cheer`, at least 12 lines each (24 in
        general and 16 in maxlevel), and the same number in each language;
      - if it has a rage form, `transform` and `calm` (a few lines each):
        what it roars as it turns into a horror and how it comes back to
        itself, both in character.
    A pet without words needs only `sounds`, in every locale file: one for
    each state, and the ones of its rage form (UI/Pet/SandRage.lua).
    Write new lines in the pet's own voice; do not copy or adapt another
    pet's lines, and do not quote other games or franchises (inspiration in
    tone only). Then add its sprite (tools/pet/<species>-art.js and SPECIES
    in tools/pet/build-pets.js), its entries in PetSprite.SHEETS and
    SPECIES_ANIMATIONS (UI\Pet\Sprite.lua), in Pet.MOVES (UI\Pet\Moves.lua)
    and in the choices of "pet.species" (Core\Preferences.lua), and PET_NAME_<species> and PET_SPECIES_<species> in
    Locales\enUS.lua and the other languages. An unfiltered voice is optional too: it
    is still the same personality, only crueler, and it mocks how the player
    plays (deaths, slowness, choices), never the person, their real traits
    or any group of people; no swearing. A rage form is optional: its
    drawings (see tools/pet/rage-art.js), an entry in PetSprite.RAGE_FORMS
    and what it does (see UI/Pet/Rage.lua).
------------------------------------------------------------------------------]]

local _, ns = ...

local PetState = ns.PetState

local PetTalk = {}
ns.PetTalk = PetTalk
ns.PetPhrases = ns.PetPhrases or {}

local JITTER = 0.2 -- cheers come up to 20% earlier or later
local RETRY_DELAY = 30 -- seconds to wait when the moment is not right
local RECENT_WINDOW = 120 -- seconds a kill, quest or dance stays "recent"
local RESTED_CHANCE = 0.35 -- how often rested experience is the topic
local CHEER_DURATION = 5 -- seconds the bubble stays up
local POKE_DURATION = 1.8 -- the same for the short sound on a click
local POKE_CHEER_CHANCE = 0.75 -- a click says a cheer this often (else a sound)
local DEATH_HUNDRED = 100 -- past the milestones, only the hundreds have a line of their own

-- Contexts every species has phrases for, in no particular order.
PetTalk.CONTEXTS = {
    "general",
    "maxlevel",
    "combat",
    "danger",
    "kill",
    "quest",
    "dungeon",
    "battleground",
    "resting",
    "swimming",
    "fishing",
    "dancing",
    "flying",
    "riding",
    "dead",
    "almost",
    "rested",
}

-- The places that have phrases of their own. The ones of a dungeon tell of a group and a tank, so a scenario or a
-- delve, which may be for one, has none.
local PLACES = { dungeon = "dungeon", raid = "dungeon", battleground = "battleground" }

-- Shuffle bag of every phrase list, by the list itself: the indexes still
-- to say this round (said from the end) and the last one said. Weak keys,
-- so the lists of another species, voice or language start fresh bags.
local bags = setmetatable({}, { __mode = "k" })
local nextCheerAt

local function GetSettings()
    return ns.settings.pet
end

--- Returns false for a species that only makes sounds.
function PetTalk:HasWords(species)
    return ns.PetPhrases.enUS[species].events ~= nil
end

-- Suffix of a species' unfiltered voice in ns.PetPhrases (see the header).
local HARSH_SUFFIX = "_harsh"

--- Language the pet talks in: its own setting (settings.pet.locale), or the
--- addon's language when that is "auto" or the pet has no words.
function PetTalk:GetLocale()
    local code = GetSettings().locale
    if not code or code == "auto" or not self:HasWords(ns.Pet:GetSpecies()) then
        return ns.activeLocale
    end
    return ns.PetPhrases[code] and code or ns.activeLocale
end

--- Voices of the active species, the one to use first. A line that one lacks
--- is looked for in the next.
local function GetVoices()
    local species = ns.Pet:GetSpecies()
    local english = ns.PetPhrases.enUS
    local phrases = ns.PetPhrases[PetTalk:GetLocale()] or english
    local voices = {}
    if GetSettings().harsh then
        local harsh = species .. HARSH_SUFFIX
        voices[1] = phrases[harsh] or english[harsh]
    end
    voices[#voices + 1] = phrases[species]
    voices[#voices + 1] = english[species] or english.murloc
    return voices
end

--- Lines of a `group` ("events" or "cheer") for a key, from the first voice
--- that has any, or nil. With `count`, the ones of that milestone.
local function FindLines(group, key, count)
    for _, voice in ipairs(GetVoices()) do
        local lines = voice[group] and voice[group][key]
        if lines and count then
            lines = lines[count]
        end
        if lines and #lines > 0 then
            return lines
        end
    end
    return nil
end

--- True when a species has an unfiltered voice in some language.
function PetTalk:HasHarshVoice(species)
    local voice = species .. HARSH_SUFFIX
    for _, phrases in pairs(ns.PetPhrases) do
        if phrases[voice] then
            return true
        end
    end
    return false
end

--- Refills an empty bag with every index of a list of `count` lines,
--- shuffled, so that the first one out is not `last` (no line twice in a
--- row).
local function Refill(bag, count, last)
    local order = bag.order
    for i = 1, count do
        order[i] = i
    end
    for i = count, 2, -1 do
        local swapIndex = math.random(1, i)
        order[i], order[swapIndex] = order[swapIndex], order[i]
    end
    -- Lines are taken from the end.
    if count > 1 and order[count] == last then
        local swapIndex = math.random(1, count - 1)
        order[count], order[swapIndex] = order[swapIndex], order[count]
    end
end

--- Picks a line from what FindLines gives: every line of a list once, in
--- random order, before any of them comes back.
local function Pick(lines)
    if type(lines) ~= "table" then
        return lines
    end
    local bag = bags[lines]
    if not bag then
        bag = { order = {} }
        bags[lines] = bag
    end
    if #bag.order == 0 then
        Refill(bag, #lines, bag.last)
    end
    local index = table.remove(bag.order)
    bag.last = index
    return lines[index]
end

--- Line of the active species for an event, formatted with the arguments.
function PetTalk:Event(key, ...)
    local line = Pick(FindLines("events", key))
    if line and select("#", ...) > 0 then
        line = line:format(...)
    end
    return line
end

--- Line of the active species for the player's death number `count`: the
--- milestone line on 5, 10, 20... 100, a hundreds line on 200, 300... and a
--- count line otherwise.
function PetTalk:DeathLine(count)
    local line = Pick(FindLines("events", "deathmilestone", count))
    if line then
        return line
    end
    if count > DEATH_HUNDRED and count % DEATH_HUNDRED == 0 then
        line = self:Event("deathhundreds", count)
        if line then
            return line
        end
    end
    return self:Event("deathcount", count) or self:Event("dead")
end

--- What the active species does in a state, if it is one without words.
function PetTalk:GetSound(state)
    return FindLines("sounds", state)
end

--- The same for a click, which shows `state` unless the player is dead.
function PetTalk:GetClickSound(state)
    return self:GetSound(PetState:IsDown() and PetState:Resolve() or state)
end

local function IsRecent(pet, action, now)
    local lastAt = pet.recent and pet.recent[action]
    return lastAt ~= nil and now - lastAt <= RECENT_WINDOW
end

--- What the player is doing right now, as one of CONTEXTS.
function PetTalk:GetContext()
    local pet = ns.Pet
    local now = GetTime()
    if PetState:IsDown() then
        return "dead"
    elseif PetState.inCombat then
        return PetState.lowHealth and "danger" or "combat"
    end
    -- The most recent of the remembered actions wins.
    local latest, latestAt
    for _, action in ipairs({ "kill", "quest", "dancing" }) do
        if IsRecent(pet, action, now) and (not latestAt or pet.recent[action] > latestAt) then
            latest, latestAt = action, pet.recent[action]
        end
    end
    if latest then
        return latest
    elseif PetState.fishing then
        return "fishing"
    elseif PetState.swimming then
        return "swimming"
    elseif ns.Compat.IsFlying() then
        return "flying"
    end
    local place = PLACES[ns.Compat.GetActivityContext()]
    if place then
        return place
    elseif PetState.riding then
        return "riding"
    elseif PetState.resting then
        return "resting"
    elseif PetState.excited then
        return "almost"
    elseif ns.Compat.IsAtMaxLevel() then
        return "maxlevel"
    end
    local rested = ns.SafeNumber(ns.Compat.GetRestedExperience())
    if rested and rested > 0 and math.random() < RESTED_CHANCE then
        return "rested"
    end
    return "general"
end

--- A cheering line for the current moment (or for `context`).
function PetTalk:GetCheer(context)
    return Pick(FindLines("cheer", context or self:GetContext()) or FindLines("cheer", "general"))
end

--- Says a cheering line right away (also used by the options' test button).
function PetTalk:Cheer()
    local pet = ns.Pet
    if not (pet.frame and pet.frame:IsShown()) then
        return false
    end
    pet:Say(self:GetCheer(), CHEER_DURATION)
    return true
end

--- Line number `step` of the annoyed lines (clicked over and over), in order
--- and starting over after the last one. `reaction` is what the pet does, for
--- a species without words.
function PetTalk:GetAnnoyedLine(step, reaction)
    local lines = FindLines("events", "annoyed")
    if not lines then
        return self:Event("poke") or self:GetClickSound(reaction)
    end
    return lines[(step - 1) % #lines + 1]
end

--- How many annoyed lines the pet has before it starts over (or, with a
--- rage form, transforms).
function PetTalk:GetAnnoyedCount()
    local lines = FindLines("events", "annoyed")
    return lines and #lines or 0
end

--- What the pet says when clicked: usually a cheer for the moment, now and
--- then just its usual sound. Returns the line and how long to show it.
function PetTalk:GetPokeLine()
    local sound = self:GetClickSound("happy")
    if sound then
        return sound, POKE_DURATION
    end
    if math.random() < POKE_CHEER_CHANCE then
        return self:GetCheer(), CHEER_DURATION
    end
    return self:Event("poke"), POKE_DURATION
end

--- Plans the next cheer from now.
function PetTalk:Reschedule()
    local seconds = GetSettings().cheerSeconds * (1 - JITTER + math.random() * JITTER * 2)
    nextCheerAt = GetTime() + seconds
end

--- Called by the pet's poll: says a cheer when it is time.
function PetTalk:Update()
    if not GetSettings().cheer then
        nextCheerAt = nil
        return
    end
    local now = GetTime()
    if not nextCheerAt then
        self:Reschedule()
        return
    end
    if now < nextCheerAt then
        return
    end
    local pet = ns.Pet
    local busy = PetState.demo or PetState.afk or pet.frame.speech:IsShown()
    if busy or not pet.frame:IsShown() then
        nextCheerAt = now + math.min(RETRY_DELAY, GetSettings().cheerSeconds / 2)
        return
    end
    self:Cheer()
    self:Reschedule()
end
