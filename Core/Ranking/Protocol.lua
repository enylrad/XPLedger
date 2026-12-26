--[[----------------------------------------------------------------------------
    XPLedger - Friends ranking: the messages
    What a message says and how it is written and read. They are one line of `;`
    separated fields:

      5;Q;<Name-Realm>;<CLASS>

      4;<kind>;<Name-Realm>;<CLASS>;<level>;<progress>;<deaths>;<xp/hour>;
        <eta>;<played>;<kills>;<quests>;<runs>;<efficiency>;<% mob>;<% quest>;
        <% exploration>;<% pet battle>;<% other>;<server time>

      Q  question: sent on login and when sharing is turned on; the friends
         who share answer with U
      U  update: as the answer to Q, H or the first message of a friend (to
         that friend only), and while gaining experience
      H  hello of 0.5.1 and older, in place of Q: it carried the progress to
         every friend. Only read. Those versions do not understand Q, so
         they are found when they say hello
      L  level up: like U, and the friends may be told
      D  death: like U, and the friends may be told

    <progress> is the part of the level done in thousandths (0-999); <eta>
    and <played> are seconds. <progress>, <xp/hour>, <eta> and <played> are
    empty when unknown (level cap, no rate yet, /played not read).
    <efficiency> is the "optimization": hundredths of a level gained per
    active hour (AFK time left out) since tracking started, empty when
    unknown (see Ranking.GetEfficiency). The <% ...> fields split the
    experience earned by source (see Sources), empty while the character has
    earned none.

    Older protocols are still read, without the fields they lack (see
    LAYOUTS): 3 (0.4.2) and 2 (0.4.1). Protocol 1 (0.4.0) carried a group
    code; those messages are ignored. A malformed message, or one whose
    required values (level, deaths, time) are out of range, is dropped; an
    optional value out of range is taken as unknown, so one odd figure does
    not lose the whole message. Sent values are always kept in range.
    Received names never carry UI escape sequences.
------------------------------------------------------------------------------]]

local _, ns = ...

local Ranking = ns.Ranking

local PROTOCOL = "4"
local QUESTION_PROTOCOL = "5" -- another one, so that older versions ignore the question instead of misreading it
local MAX_MESSAGE_LENGTH = 255 -- what the game lets an addon send at once
local MAX_NAME_LENGTH = 64
local MAX_CLASS_LENGTH = 20
local HEADER_FIELDS = 4 -- protocol, kind, name and class, before the values

-- Values after <CLASS>, per readable protocol.
local LAYOUTS = {
    ["2"] = { "level", "deaths", "at" },
    ["3"] = { "level", "progress", "deaths", "at" },
    ["4"] = {
        "level",
        "progress",
        "deaths",
        "rate",
        "eta",
        "played",
        "kills",
        "quests",
        "runs",
        "efficiency",
        "shareMob",
        "shareQuest",
        "shareExploration",
        "sharePetbattle",
        "shareOther",
        "at",
    },
    [QUESTION_PROTOCOL] = {},
}

-- Range of every value; `optional` values may be empty.
Ranking.VALUES = {
    level = { 1, 200 },
    progress = { 0, 999, optional = true },
    deaths = { 0, 1000000 },
    rate = { 0, 1000000000, optional = true },
    eta = { 0, 10000000, optional = true },
    played = { 0, 1000000000, optional = true },
    kills = { 0, 10000000, optional = true },
    quests = { 0, 10000000, optional = true },
    runs = { 0, 10000000, optional = true },
    efficiency = { 0, 100000, optional = true },
    shareMob = { 0, 100, optional = true },
    shareQuest = { 0, 100, optional = true },
    shareExploration = { 0, 100, optional = true },
    sharePetbattle = { 0, 100, optional = true },
    shareOther = { 0, 100, optional = true },
    at = { 0, 4294967295 },
}

-- Kinds of the messages that carry the progress. The question is the only one that does not.
local PROGRESS_KINDS = { H = true, U = true, L = true, D = true }
Ranking.QUESTION = "Q"

--- The question for a friend: who asks, and nothing about the progress.
function Ranking.EncodeQuestion()
    return table.concat({ QUESTION_PROTOCOL, Ranking.QUESTION, ns.charKey, ns.char.class or "UNKNOWN" }, ";")
end

--- The progress of the character as a message of `kind`. `level` overrides the one read from the game.
function Ranking.Encode(kind, level)
    local values = Ranking.GetCurrentValues(level)
    local fields = { PROTOCOL, kind, ns.charKey, ns.char.class or "UNKNOWN" }
    for _, key in ipairs(LAYOUTS[PROTOCOL]) do
        local value, range = Ranking.Whole(values[key]), Ranking.VALUES[key]
        if value and (value < range[1] or value > range[2]) then
            value = not range.optional and ns.Clamp(value, range[1], range[2]) or nil
        end
        if not value and not range.optional then
            value = range[1]
        end
        fields[#fields + 1] = value and tostring(value) or ""
    end
    return table.concat(fields, ";")
end

local function ToInteger(text, low, high)
    if type(text) ~= "string" or not text:match("^%d+$") then
        return nil
    end
    local value = tonumber(text)
    if not value or value < low or value > high then
        return nil
    end
    return value
end

--- Parses a received line. Returns a message table, or nil when the line is
--- not a valid message. `message.carried` lists the values the protocol has.
function Ranking.Decode(text)
    if type(text) ~= "string" or #text > MAX_MESSAGE_LENGTH then
        Ranking.Reject("text", text)
        return nil
    end
    local fields = {}
    for field in (text .. ";"):gmatch("([^;]*);") do
        fields[#fields + 1] = field
    end
    local layout = LAYOUTS[fields[1]]
    if not layout then
        Ranking.Reject("protocol " .. tostring(fields[1]), text)
        return nil
    end
    if #fields ~= #layout + HEADER_FIELDS then
        Ranking.Reject("fields " .. #fields, text)
        return nil
    end
    local kind, name, class = fields[2], fields[3], fields[4]
    local isKnownKind = PROGRESS_KINDS[kind]
    if fields[1] == QUESTION_PROTOCOL then
        isKnownKind = kind == Ranking.QUESTION
    end
    if not isKnownKind then
        Ranking.Reject("kind", text)
        return nil
    end
    -- "Name-Realm", without pipes (UI escape sequences) or control characters.
    -- The realm may be empty: 0.5.0 on clients that hide it.
    if #name > MAX_NAME_LENGTH or name:find("[|%c]") or not name:match("^[^%-]+%-[^%-]*$") then
        Ranking.Reject("name", text)
        return nil
    end
    if #class > MAX_CLASS_LENGTH or not class:match("^[A-Z]+$") then
        Ranking.Reject("class", text)
        return nil
    end
    local message = { kind = kind, name = name, class = class, carried = {} }
    for index, key in ipairs(layout) do
        local field, range = fields[index + HEADER_FIELDS], Ranking.VALUES[key]
        message.carried[key] = true
        if not (range.optional and field == "") then
            local value = ToInteger(field, range[1], range[2])
            if value then
                message[key] = value
            elseif range.optional then
                -- One odd figure (a huge time to level...) is just unknown.
                Ranking.Reject("ignored " .. key)
            else
                Ranking.Reject("value " .. key, text)
                return nil
            end
        end
    end
    return message
end
