--[[----------------------------------------------------------------------------
    XPLedger - Source attribution
    PLAYER_XP_UPDATE does not say where experience came from, so the source is
    inferred from "hints" observed around the moment of the gain:

      kill         CHAT_MSG_COMBAT_XP_GAIN matching a "<mob> dies" message
                   (the creature name is kept for the statistics)
      combat       CHAT_MSG_COMBAT_XP_GAIN that is unnamed or unreadable
      quest        QUEST_TURNED_IN (carries the quest xp reward)
      exploration  CHAT_MSG_SYSTEM matching the "Discovered <zone>" message

    Since Midnight, chat payloads can be secret values while in combat or in
    instances. The text is then never inspected: the mere arrival of the event
    plus the combat state is enough to classify the gain as a kill.

    Message patterns are built from the client's own global strings, so the
    attribution works with any client language.

    Every gain also receives an activity context (world, dungeon, raid,
    battleground, scenario) captured by the Tracker when it was queued.
------------------------------------------------------------------------------]]

local _, ns = ...

local Sources = ns:NewModule("Sources")

-- Ordered list of the source buckets, also used for display order and colors.
Sources.SOURCES = { "mob", "quest", "exploration", "petbattle", "other" }
Sources.CONTEXTS = { "world", "dungeon", "raid", "battleground", "scenario" }

-- Hints are matched when they arrive within this window around the gain.
local HINT_BEFORE = 2.0
local HINT_AFTER = 0.6
-- Experience shortly after leaving combat still counts as a kill.
local POST_COMBAT_GRACE = 3.0
-- Part of a gain by which the announced reward of a quest may differ.
local AMOUNT_TOLERANCE = 0.15
-- Hints older than this are discarded.
local HINT_LIFETIME = 10

local hints = {}
local killPatterns, unnamedPatterns, explorationPatterns = {}, {}, {}
local lastCombatClock = 0

--------------------------------------------------------------------------------
-- Pattern building
--------------------------------------------------------------------------------

local FormatToPattern = ns.FormatToPattern

local function AddPattern(list, format)
    if type(format) == "string" and format ~= "" then
        list[#list + 1] = FormatToPattern(format)
    end
end

--- Collects every COMBATLOG_XPGAIN_* global string. Named ones ("<mob> dies,
--- you gain...") identify kills; unnamed ones are generic combat experience.
local function BuildPatterns()
    for key, value in pairs(_G) do
        if type(key) == "string" and type(value) == "string" and key:find("^COMBATLOG_XPGAIN") then
            if key:find("UNNAMED") or key:find("QUEST") then
                AddPattern(unnamedPatterns, value)
            else
                AddPattern(killPatterns, value)
            end
        end
    end
    AddPattern(explorationPatterns, _G.ERR_ZONE_EXPLORED_XP)

    -- Longer patterns are more specific: test them first.
    local function ByLength(first, second)
        return #first > #second
    end
    table.sort(killPatterns, ByLength)
    table.sort(unnamedPatterns, ByLength)
end

local function MatchesAny(text, patterns)
    for i = 1, #patterns do
        if text:find(patterns[i]) then
            return true
        end
    end
    return false
end

--- Returns the name of the creature of a kill message, or nil. The name is
--- the capture that is not a number, whatever its position in the locale.
local function MatchKill(text)
    for i = 1, #killPatterns do
        local captures = { text:match(killPatterns[i]) }
        if #captures > 0 then
            for _, capture in ipairs(captures) do
                if capture ~= "" and not tonumber((capture:gsub("[%s%.,]", ""))) then
                    return true, capture
                end
            end
            return true, nil
        end
    end
    return false
end

--------------------------------------------------------------------------------
-- Hint collection
--------------------------------------------------------------------------------

local function AddHint(kind, amount, extra)
    local now = GetTime()
    -- Drop stale hints so the list never grows unbounded.
    local fresh = {}
    for i = 1, #hints do
        if now - hints[i].clock <= HINT_LIFETIME and not hints[i].consumed then
            fresh[#fresh + 1] = hints[i]
        end
    end
    local hint = { kind = kind, clock = now, amount = amount }
    for key, value in pairs(extra or {}) do
        hint[key] = value
    end
    fresh[#fresh + 1] = hint
    hints = fresh
end

--- Why a message about experience says nothing of a creature, as the debug log tells it.
local function ExplainUnnamed(message)
    if not message then
        return "UNREADABLE"
    end
    return MatchesAny(message, unnamedPatterns) and "UNNAMED" or "UNKNOWN"
end

local function OnCombatExperience(_, text)
    local message = ns.SafeString(text)
    local isKill, mobName
    if message then
        isKill, mobName = MatchKill(message)
    end
    if isKill then
        AddHint("kill", nil, { mobName = mobName })
        return
    end
    AddHint("combat")
    if ns.Trace:IsOn() then
        ns.Trace:Write("MESSAGE", ExplainUnnamed(message))
    end
end

local function OnQuestTurnedIn(_, questID, xpReward)
    xpReward = ns.SafeNumber(xpReward)
    if xpReward == 0 then
        return -- no gain will come from it
    end
    AddHint("quest", xpReward, { questID = ns.SafeNumber(questID) })
end

local function OnSystemMessage(_, text)
    local message = ns.SafeString(text)
    if message and MatchesAny(message, explorationPatterns) then
        AddHint("exploration")
    end
end

function Sources:OnLogin()
    BuildPatterns()
    ns:RegisterEvent("CHAT_MSG_COMBAT_XP_GAIN", OnCombatExperience)
    ns:RegisterEvent("QUEST_TURNED_IN", OnQuestTurnedIn)
    ns:RegisterEvent("CHAT_MSG_SYSTEM", OnSystemMessage)
    ns:RegisterEvent("PLAYER_REGEN_DISABLED", function()
        lastCombatClock = GetTime()
    end)
    ns:RegisterEvent("PLAYER_REGEN_ENABLED", function()
        lastCombatClock = GetTime()
    end)
end

--------------------------------------------------------------------------------
-- Classification
--------------------------------------------------------------------------------

--- Returns the first unconsumed hint of a kind inside the gain window. When
--- `amount` is given, only a hint that carries a matching amount.
local function FindHint(gain, kind, amount)
    for i = 1, #hints do
        local hint = hints[i]
        local offset = hint.clock - gain.clock
        if not hint.consumed and hint.kind == kind and offset >= -HINT_BEFORE and offset <= HINT_AFTER then
            if not amount then
                return hint
            elseif hint.amount and math.abs(hint.amount - amount) <= math.max(1, amount * AMOUNT_TOLERANCE) then
                return hint
            end
        end
    end
    return nil
end

--- Consumes every hint of a kind inside the gain window. Used to swallow the
--- generic "You gain X experience" messages that accompany a quest reward.
local function ConsumeAll(gain, kind)
    for i = 1, #hints do
        local hint = hints[i]
        local offset = hint.clock - gain.clock
        if hint.kind == kind and offset >= -HINT_BEFORE and offset <= HINT_AFTER then
            hint.consumed = true
        end
    end
end

local function ClassifyAsQuest(gain, hint)
    hint.consumed = true
    ConsumeAll(gain, "combat")
    gain.source = "quest"
    gain.questID = hint.questID
end

local function RecentlyInCombat(gain)
    return gain.inCombat or (gain.clock - lastCombatClock) <= POST_COMBAT_GRACE
end

--- Sets gain.source based on the collected hints, and returns the rule that decided, as the debug log names it.
local function Decide(gain)
    local firstPart = gain.firstPart
    if firstPart then
        -- The rest of a gain that crossed a level: its hint was used by the first part, classified just before.
        gain.source, gain.mobName, gain.questID = firstPart.source, firstPart.mobName, firstPart.questID
        return "REST"
    end

    if gain.inPetBattle then
        gain.source = "petbattle"
        return "PET_BATTLE"
    end

    local hint = FindHint(gain, "quest", gain.action)
    if hint then
        ClassifyAsQuest(gain, hint)
        return "SAME_XP"
    end

    hint = FindHint(gain, "exploration")
    if hint then
        hint.consumed = true
        gain.source = "exploration"
        return "DISCOVERY"
    end

    hint = FindHint(gain, "kill")
    if hint then
        hint.consumed = true
        gain.source = "mob"
        gain.mobName = hint.mobName
        return "NAMED_KILL"
    end

    -- A reward with a bonus, or one the game hides, does not match its amount. Nothing else explains the gain.
    hint = FindHint(gain, "quest")
    if hint then
        ClassifyAsQuest(gain, hint)
        return "OTHER_XP"
    end

    gain.source = RecentlyInCombat(gain) and "mob" or "other"
    hint = FindHint(gain, "combat")
    if hint then
        hint.consumed = true
        return "ONLY_MESSAGE"
    end
    return "NO_HINT"
end

--- The hints that no gain has used yet, also the ones out of its window, as the debug log tells them.
--- @return table values kind, seconds from the gain and experience of each one, which may be nil
--- @return number count how many values there are
local function DescribeHints(gain)
    local values, count = {}, 0
    for i = 1, #hints do
        local hint = hints[i]
        local offset = hint.clock - gain.clock
        if not hint.consumed and offset >= -HINT_LIFETIME then
            values[count + 1], values[count + 2], values[count + 3] = hint.kind, offset, hint.amount
            count = count + 3
        end
    end
    return values, count
end

--- Sets gain.source. gain.context is already set.
function Sources:Classify(gain)
    if not ns.Trace:IsOn() then
        Decide(gain)
        return
    end
    local values, count = DescribeHints(gain) -- before they are used
    local rule = Decide(gain)
    ns.Trace:Write(
        "GAIN",
        gain.source,
        gain.amount,
        gain.action,
        gain.level,
        gain.context,
        rule,
        RecentlyInCombat(gain),
        unpack(values, 1, count)
    )
end
