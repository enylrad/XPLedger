--[[----------------------------------------------------------------------------
    XPLedger - Probe (developer tool, never packaged)
    /xpl probe env | xp | friends

    Asks the game what it answers, because no document says it for sure. Each
    question saves a report in XPLedgerDB.dev, which the game writes to the disk
    on /reload. What is asked and how to read it is in docs/WORKFLOW.md.

    A report never holds a name, a GUID, an account or anything somebody wrote.
    Numbers, true and false are kept. A text is kept only where it can only be a
    word of the client; of any other one, only its length.

    The functions of the game are called by their name, unlike in the rest of the
    addon, so that one which a client does not have is an answer too.
------------------------------------------------------------------------------]]

local _, ns = ...

local Compat = ns.Compat

local MAX_REPORTS = 40
local MAX_LINES = 400 -- in a report
local WATCH_SECONDS = 600
local GLANCE_INTERVAL = 0.1 -- seconds: the bar and the level may change a moment apart
local MESSAGE_INTERVAL = 5 -- seconds: the game puts off who sends more than one each second

local SECRET, MISSING, FAILED, NOTHING = "<secret>", "<missing>", "<error>", "<nil>"

local CHAT_RESTRICTION = 5 -- of Enum.AddOnRestrictionType, which starts at 0. It is the last one
local PREFIX = "XPLProbe" -- what tells these messages from the ones of the ranking
local PING = "ping"

--------------------------------------------------------------------------------
-- Reading
--------------------------------------------------------------------------------

--- What a report keeps of a value.
local function Describe(value, isPublicText)
    if ns.IsSecret(value) then
        return SECRET
    end
    local kind = type(value)
    if kind == "number" or kind == "boolean" then
        return value
    elseif kind == "string" then
        return isPublicText and value or ("<text:%d>"):format(#value)
    end
    return kind == "nil" and NOTHING or ("<%s>"):format(kind)
end

--- The value behind a path such as "C_ChatInfo.InChatMessagingLockdown", or nil.
local function Resolve(path)
    local value = _G
    for part in path:gmatch("[^%.]+") do
        value = type(value) == "table" and value[part] or nil
    end
    return value
end

local function DescribeAll(isPublicText, ok, ...)
    if not ok then
        return FAILED
    end
    local count = select("#", ...)
    if count <= 1 then
        return Describe((...), isPublicText)
    end
    local values = {}
    for i = 1, count do
        values[i] = Describe((select(i, ...)), isPublicText)
    end
    return values
end

--- Calls a function of the game and gives what a report keeps of its answer.
local function Answer(isPublicText, path, ...)
    local call = Resolve(path)
    return call == nil and MISSING or DescribeAll(isPublicText, pcall(call, ...))
end

--- Calls a function of the game and writes its answer in the report, under the call itself.
local function Read(report, isPublicText, path, ...)
    local arguments = {}
    for i = 1, select("#", ...) do
        arguments[i] = tostring((select(i, ...)))
    end
    local key = ("%s(%s)"):format(path, table.concat(arguments, ","))
    report[key] = Answer(isPublicText, path, ...)
end

--- One or several described values as a text, for a line of a watch.
local function Join(values)
    if type(values) ~= "table" then
        return tostring(values)
    end
    local texts = {}
    for i, value in ipairs(values) do
        texts[i] = tostring(value)
    end
    return table.concat(texts, ",")
end

local function Add(counts, key)
    counts[key] = (counts[key] or 0) + 1
end

--------------------------------------------------------------------------------
-- Watching
--------------------------------------------------------------------------------

local watches = {} -- the ones that are going on, by their question

local function Note(watch, what)
    if #watch.lines < MAX_LINES then
        watch.lines[#watch.lines + 1] = ("%.3f %s"):format(GetTime() - watch.startedAt, what)
    end
end

--- Notes what was seen, unless it is the same as the last time.
local function NoteChange(watch, seen)
    if seen ~= watch.last then
        watch.last = seen
        Note(watch, seen)
    end
end

--- Calls `look` now and then, and writes in the report what it notes, each line with the seconds since the start. The
--- same question asked again ends the one before.
local function Watch(question, report, interval, look)
    if watches[question] then
        watches[question].timer:Cancel()
    end
    report.lines = {}
    local watch = { report = report, lines = report.lines, startedAt = GetTime() }
    local left = ns.Round(WATCH_SECONDS / interval)
    watch.timer = C_Timer.NewTicker(interval, function()
        look(watch)
        left = left - 1
        if left == 0 then
            watches[question] = nil
            ns:Print(("probe %s: it is over, with %d lines."):format(question, #watch.lines))
        end
    end, left)
    watches[question] = watch
    look(watch)
    ns:Print(("probe %s: looking for %d seconds."):format(question, WATCH_SECONDS))
end

--------------------------------------------------------------------------------
-- What to ask
--------------------------------------------------------------------------------

local questions = {}

--- The client, and what it hides from addons right now.
function questions.env(report)
    Read(report, true, "GetLocale")
    Read(report, true, "IsInInstance")
    for restriction = 0, CHAT_RESTRICTION do
        Read(report, false, "C_RestrictedActions.GetAddOnRestrictionState", restriction)
    end
    Read(report, false, "C_Secrets.HasSecretRestrictions")
    Read(report, false, "C_Secrets.ShouldUnitStatsBeSecret")
    Read(report, false, "C_Secrets.ShouldUnitIdentityBeSecret", "player")
    Read(report, false, "C_ChatInfo.InChatMessagingLockdown")
    Read(report, false, "C_ChatInfo.AreOutgoingAddonChatMessagesRestricted")
    for _, name in ipairs({ "Combat", "Encounter", "Map", "Chat" }) do
        Read(report, true, "C_CVar.GetCVar", ("addon%sRestrictionsForced"):format(name))
    end
end

-- What may come with a gain or a level. `kept` is how many of its values go in the report, when not all: the others of
-- a message tell who it is about.
local EXPERIENCE_EVENTS = {
    PLAYER_XP_UPDATE = { isPublicText = true },
    UPDATE_EXHAUSTION = {},
    PLAYER_LEVEL_UP = {},
    PLAYER_LEVEL_CHANGED = {},
    QUEST_TURNED_IN = {},
    CHAT_MSG_COMBAT_XP_GAIN = { kept = 1 },
    CHAT_MSG_SYSTEM = { kept = 1 },
    PLAYER_REGEN_DISABLED = {},
    PLAYER_REGEN_ENABLED = {},
    PLAYER_LOGOUT = {},
}
local EXPERIENCE = { "UnitXP", "UnitXPMax", "UnitLevel", "GetXPExhaustion" }

--- What the game says of the experience right now, in the order of EXPERIENCE.
local function ObserveExperience()
    local answers = {}
    for i, path in ipairs(EXPERIENCE) do
        answers[i] = Join(Answer(false, path, "player"))
    end
    return table.concat(answers, " ")
end

local function OnExperienceEvent(event, ...)
    local watch = watches.xp
    if not watch then
        return
    end
    local options = EXPERIENCE_EVENTS[event]
    local values = {}
    for i = 1, math.min(select("#", ...), options.kept or math.huge) do
        values[i] = Describe((select(i, ...)), options.isPublicText)
    end
    Note(watch, ("%s(%s) %s"):format(event, Join(values), ObserveExperience()))
end

local isListeningToExperience = false

--- What comes with each gain and with each level, and when what the game says of the experience changes.
function questions.xp(report)
    report.order = table.concat(EXPERIENCE, " ")
    if not isListeningToExperience then
        isListeningToExperience = true
        for event in pairs(EXPERIENCE_EVENTS) do
            ns:RegisterEvent(event, OnExperienceEvent)
        end
    end
    Watch("xp", report, GLANCE_INTERVAL, function(watch)
        NoteChange(watch, ObserveExperience())
    end)
end

--- How the game gives the character of a friend, without the name.
local function DescribeFriend(info)
    local name, realm = info.characterName, info.realmName
    local character
    if ns.IsSecret(name) then
        character = SECRET
    elseif type(name) ~= "string" or name == "" then
        character = "no name"
    else
        local hasSurname = name:find(Compat.GetSurnameSeparator(), 1, true)
        character = hasSurname and "name and surname" or "one name"
    end
    return ("%s, realm %s"):format(character, tostring(Describe(realm)))
end

--- Sends a message to the own game account, and gives what the game answers and whether it says that they are blocked.
local function ObserveMessages(report)
    local blocked = Answer(false, "C_ChatInfo.InChatMessagingLockdown")
    local restriction = Answer(false, "C_RestrictedActions.GetAddOnRestrictionState", CHAT_RESTRICTION)
    local account = Compat.GetOwnGameAccountID()
    if not account then
        return ("%s %s no own account"):format(tostring(blocked), tostring(restriction))
    end
    local status, _, result = Compat.SendBattleNetData(account, PREFIX, PING)
    Add(report.answers, status)
    return ("%s %s %s %s"):format(tostring(blocked), tostring(restriction), status, tostring(Describe(result)))
end

local function OnMessage(_, prefix, _, _, sender)
    local watch = watches.friends
    if not watch then
        return
    end
    if ns.IsSecret(prefix) then
        Add(watch.report.heard, "secret prefix")
    elseif prefix == PREFIX then
        Add(watch.report.heard, "sender is " .. (ns.IsSecret(sender) and "secret" or type(sender)))
    end
end

local isListeningToMessages = false

--- How the friends online are shown, and when the game lets the messages of the ranking go out. They are only sent to
--- the own account, so no friend gets any.
function questions.friends(report)
    report.order = "InChatMessagingLockdown GetAddOnRestrictionState status result"
    Read(report, false, "C_ChatInfo.AreOutgoingAddonChatMessagesRestricted")
    report.friends, report.answers, report.heard = {}, {}, {}
    Compat.ForEachOnlineWoWFriend(function(_, info)
        Add(report.friends, DescribeFriend(info))
    end)
    if not isListeningToMessages then
        isListeningToMessages = true
        Compat.RegisterAddonPrefix(PREFIX)
        ns:RegisterEvent("BN_CHAT_MSG_ADDON", OnMessage)
    end
    Watch("friends", report, MESSAGE_INTERVAL, function(watch)
        NoteChange(watch, ObserveMessages(report))
    end)
end

--------------------------------------------------------------------------------
-- Reports
--------------------------------------------------------------------------------

--- Adds up the values of a report, all of them and the ones that say why there is none.
local function Count(value, totals)
    if type(value) == "table" then
        for _, item in pairs(value) do
            Count(item, totals)
        end
        return totals
    end
    totals.all = totals.all + 1
    Add(totals, value)
    return totals
end

--- Saves a report, and forgets the oldest one when there are too many. What the probe saves does not exist until it is
--- used.
local function Save(question, answers)
    ns.ApplyDefaults(ns.db, { dev = { probe = {} } })
    local reports = ns.db.dev.probe
    reports[#reports + 1] = {
        question = question,
        at = time(),
        client = Answer(true, "GetBuildInfo"),
        flavor = Compat.flavor,
        context = Compat.GetActivityContext(),
        inCombat = Compat.InCombat(),
        answers = answers,
    }
    if #reports > MAX_REPORTS then
        table.remove(reports, 1)
    end
end

--- Asks a question. Its report is saved before, so that a /reload in the middle of a watch keeps it.
local function Ask(question)
    local answers = {}
    Save(question, answers)
    local ok, problem = pcall(questions[question], answers)
    if not ok then
        answers.stopped = FAILED
        geterrorhandler()(problem)
    end
    if watches[question] then
        return
    end
    local totals = Count(answers, { all = 0 })
    ns:Print(
        ("probe %s: %d values, %d nil, %d secret, %d missing, %d errors."):format(
            question,
            totals.all,
            totals[NOTHING] or 0,
            totals[SECRET] or 0,
            totals[MISSING] or 0,
            totals[FAILED] or 0
        )
    )
end

--- /xpl probe <question>
function ns.commands.probe(args)
    if questions[args] then
        Ask(args)
    else
        ns:Print("probe env | xp | friends")
    end
end
