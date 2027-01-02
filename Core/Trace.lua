--[[----------------------------------------------------------------------------
    Levelkin - Trace
    The debug log: what the addon saw and decided, to find out later why it said
    what it said, and what it costs. It is off until the player turns it on, in
    the options or with /xpl debug.

    An entry is a line of LevelkinDB.log, which the game writes to the disk on
    /reload and on logout: "<epoch seconds> <what> <values...>". The values of
    each one are in WORDS.

    It never holds a name or anything somebody typed: a text is kept only if it
    is one of WORDS. Nothing of it is sent to anybody.
------------------------------------------------------------------------------]]

local _, ns = ...
local L = ns.L

local Trace = ns:NewModule("Trace")

local MAX_ENTRIES = 3000 -- some 200 KB on the disk. A guess: a long day of leveling
local SHOWN_ENTRIES = 10 -- lines that fit in the chat without scrolling
local COST_SECONDS = 300 -- between two entries of what the addon costs

local NOTHING, SECRET = "-", "<secret>"

-- The only texts that an entry keeps. They are words of the addon: a new one is added here, and never one that comes
-- from the game or from another player.
local WORDS = {
    LOGIN = true, -- the character entered the game, or the interface was loaded again: its level
    ON = true, -- the player turned the log on
    COST = true, -- see Compat.GetProcessorCost
    LEVEL = true, -- a level up: the old level and the new one
    JUMP = true, -- a change of level that is not one, such as a boost: the same

    -- A message of the game about experience that named no creature, and why.
    MESSAGE = true,
    UNREADABLE = true, -- the game hides its text
    UNNAMED = true, -- it is one of those that name none
    UNKNOWN = true, -- it is like none of the texts that the client has for them

    -- A gain: its source, its experience, the one of the whole kill or quest, its level, its context, the rule that
    -- decided, if there was a fight, and the hints at hand. Each hint is its kind, the seconds from the gain to it,
    -- which are negative when it came before, and its experience.
    GAIN = true,
    REST = true, -- the rest of the one before, which crossed a level
    PET_BATTLE = true, -- there was a battle of pets
    SAME_XP = true, -- a quest gave that experience
    DISCOVERY = true, -- a zone was discovered
    NAMED_KILL = true, -- a message named the creature
    OTHER_XP = true, -- a quest gave another experience, and nothing else explains it
    ONLY_MESSAGE = true, -- a message of experience: a kill if there was a fight
    NO_HINT = true, -- nothing at all: the same

    -- The kinds of the hints, the sources and the contexts, see Sources.
    kill = true,
    combat = true,
    quest = true,
    exploration = true,
    mob = true,
    petbattle = true,
    other = true,
    world = true,
    dungeon = true,
    raid = true,
    battleground = true,
    scenario = true,
}

--- What an entry keeps of a value.
local function Describe(value)
    if ns.IsSecret(value) then
        return SECRET
    end
    local kind = type(value)
    if kind == "number" then
        return (value == math.floor(value) and "%.0f" or "%.2f"):format(value)
    elseif kind == "string" then
        return WORDS[value] and value or ("<text:%d>"):format(#value)
    elseif kind == "nil" then
        return NOTHING
    end
    return kind == "boolean" and tostring(value) or ("<%s>"):format(kind)
end

--------------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------------

function Trace:IsOn()
    return ns.settings.debugLog
end

--- Adds an entry, and forgets the oldest one when there are too many. It does nothing while the log is off.
--- @param what string one of WORDS
--- @param ... any numbers, true or false, or more of WORDS
function Trace:Write(what, ...)
    if not self:IsOn() then
        return
    end
    local parts = { Describe(time()), Describe(what) }
    for i = 1, select("#", ...) do
        parts[#parts + 1] = Describe((select(i, ...)))
    end
    local entries = ns.db.log
    entries[#entries + 1] = table.concat(parts, " ")
    if #entries > MAX_ENTRIES then
        table.remove(entries, 1)
    end
end

--- Turns the log on or off. What it holds stays.
function Trace:Toggle()
    ns.Preferences:Set("debugLog", not self:IsOn())
    ns:Print(self:IsOn() and L["LOG_ON"] or L["LOG_OFF"])
end

function Trace:Clear()
    ns.db.log = {}
    ns:Print(L["LOG_CLEARED"])
end

--- Tells what the addon costs, and the last entries.
function Trace:Print()
    local share, peak = ns.Compat.GetProcessorCost()
    if share then
        ns:Print(L["LOG_COST"], share, peak, ns.Compat.GetMemoryCost())
    end
    local entries = ns.db.log
    ns:Print(L["LOG_ENTRIES"], #entries)
    for i = math.max(#entries - SHOWN_ENTRIES, 0) + 1, #entries do
        ns:Print(entries[i])
    end
end

--------------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------------

local wasOn

local function WriteCost()
    if Trace:IsOn() then
        Trace:Write("COST", ns.Compat.GetProcessorCost())
    end
end

function Trace:OnInitialize()
    ns.db.log = type(ns.db.log) == "table" and ns.db.log or {}
    wasOn = self:IsOn()
end

function Trace:OnLogin()
    self:Write("LOGIN", UnitLevel("player"))
    C_Timer.NewTicker(COST_SECONDS, WriteCost)
    ns:RegisterMessage(ns.MESSAGES.LEVEL_UP, function(_, oldLevel, newLevel)
        self:Write("LEVEL", oldLevel, newLevel)
    end)
    ns:RegisterMessage(ns.MESSAGES.LEVEL_CHANGED, function(_, oldLevel, newLevel)
        self:Write("JUMP", oldLevel, newLevel)
    end)
    ns:RegisterMessage(ns.MESSAGES.SETTINGS_CHANGED, function()
        if self:IsOn() and not wasOn then
            self:Write("ON")
        end
        wasOn = self:IsOn()
    end)
end
