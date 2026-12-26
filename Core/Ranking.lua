--[[----------------------------------------------------------------------------
    XPLedger - Friends ranking
    Optional (settings.ranking.enabled, off by default): Battle.net friends
    who run XPLedger with sharing on see each other's progress in a ranking
    (Friends view): level and level progress, deaths, XP/hour,
    time to level, time played, kills, quests and runs. They can be told
    when one of them dies (settings.ranking.notifyDeaths) or levels up
    (settings.ranking.notifyLevels).

    Everything travels as hidden Battle.net addon data (Compat.
    SendBattleNetData). Light on traffic:
      - Q goes to every Battle.net friend online in WoW, to find who shares.
        It says who asks and nothing about the progress;
      - everything else only goes to the friends that share (peers): the
        ones who asked or sent their own progress;
      - a pending message gives way to a newer one of its kind, and U to any
        that carries the progress;
      - one message every SEND_INTERVAL at most. One that the game puts off
        (too many messages, or blocked in an instance) waits and is tried
        again;
      - progress updates at most every PROGRESS_INTERVAL, and only when the
        progress moved at least PROGRESS_STEP.

    Messages are one line of `;` separated fields:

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
    unknown (see Ranking.GetEfficiency). The
    <% ...> fields split the experience earned by source (see Sources),
    empty while the character has earned none.

    Older protocols are still read, without the fields they lack (see
    LAYOUTS): 3 (0.4.2) and 2 (0.4.1). Protocol 1 (0.4.0) carried a group
    code; those messages are ignored. A malformed message, or one whose
    required values (level, deaths, time) are out of range, is dropped; an
    optional value out of range is taken as unknown, so one odd figure does
    not lose the whole message. Sent values are always kept in range.
    Received names never carry UI escape sequences.

    When the game does not give the sender as a plain number, the sender is
    looked up among the online Battle.net friends by character name. A
    message in the name of a character its sender is not playing is dropped,
    so nobody writes in the row of another friend. The
    question is repeated now and then (HELLO_INTERVAL), so a lost one does not
    leave the session without peers. `/xpl friends` prints the counters of
    Ranking.diag to find out why nothing arrives.

    Stored for the whole account:
      XPLedgerDB.ranking = {
          members = { ["Name-Realm"] = { class, level, progress, deaths, rate,
                      eta, played, kills, quests, runs, seen, at } },
      }
    `seen` is the local time of the last message, `at` the sender's server
    time. The account's own characters come from the local records, never
    from messages.
------------------------------------------------------------------------------]]

local _, ns = ...

local Ranking = ns:NewModule("Ranking")

Ranking.PREFIX = "XPLedger"
local PROTOCOL = "4"
local QUESTION_PROTOCOL = "5" -- another one, so that older versions ignore the question instead of misreading it
local SEND_INTERVAL = 0.5 -- seconds between two messages
local BLOCKED_RETRY = 5 -- seconds to wait while the game blocks them or puts them off
local LOGIN_DELAY = 8 -- seconds after login before saying hello
local FRESH_NOTICE = 120 -- older deaths and level ups update the ranking silently
local NOTICE_INTERVAL = 30 -- seconds between two notices of the same kind from one friend
local MAX_MEMBERS = 200
local MAX_NAME_LENGTH = 64
local PROGRESS_INTERVAL = 300 -- seconds between two progress updates
local PROGRESS_STEP = 20 -- thousandths of a level worth an update
local HELLO_INTERVAL = 600 -- seconds between hellos while no friend answered
local HELLO_INTERVAL_PEERS = 1800 -- the same once some friend did
local MAX_BLOCKED_WAIT = 120 -- seconds waiting for the lockdown before sending anyway
Ranking.RATE_FRESH = 900 -- seconds: an older XP/hour is not shown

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

-- Values that belong to one level: dropped when an older message moves
-- the member to another level without them.
local PER_LEVEL = { progress = true, eta = true }
local MIN_EFFICIENCY_ACTIVE = 1800 -- active seconds before the efficiency means something
local MIN_EFFICIENCY_LEVELS = 0.25

-- Kinds of the messages that carry the progress. The question is the only one that does not.
local PROGRESS_KINDS = { H = true, U = true, L = true, D = true }
Ranking.QUESTION = "Q"

-- Experience sources, in the order shown, and the value carrying each share.
Ranking.SOURCES = {
    { source = "mob", key = "shareMob" },
    { source = "quest", key = "shareQuest" },
    { source = "exploration", key = "shareExploration" },
    { source = "petbattle", key = "sharePetbattle" },
    { source = "other", key = "shareOther" },
}

local queue = {} -- { target, kind, text }, oldest first
local flushing = false
local blockedSince
local peers = {} -- game accounts that sent a valid message this login
local lastNoticeAt = {} -- by sender and kind
local lastProgressAt = 0
local lastProgress

-- Counters of this login for `/xpl friends` (never saved).
Ranking.diag = { sent = 0, failed = 0, received = 0, accepted = 0, rejected = {}, blockedWaits = 0, hellos = 0 }

function Ranking.Reject(reason, text)
    local diag = Ranking.diag
    diag.rejected[reason] = (diag.rejected[reason] or 0) + 1
    if type(text) == "string" then
        diag.lastRejected = text:sub(1, 120)
    end
end

local function Settings()
    return ns.settings.ranking
end

local function Members()
    return ns.db.ranking.members
end

--------------------------------------------------------------------------------
-- Sharing
--------------------------------------------------------------------------------

--- True when the player shares with Battle.net friends.
function Ranking:IsActive()
    return Settings().enabled == true
end

--- Number of friends' game accounts that sent a valid message this login.
function Ranking:CountPeers()
    local count = 0
    for _ in pairs(peers) do
        count = count + 1
    end
    return count
end

--- Turns sharing on or off.
function Ranking:SetEnabled(enabled)
    Settings().enabled = enabled and true or false
    if not enabled then
        Ranking.ClearQueue()
        wipe(peers)
    end
    ns:SendMessage("XPL_RANKING_CHANGED")
    self:SayHello()
end

--------------------------------------------------------------------------------
-- Messages
--------------------------------------------------------------------------------

--- Part of the current level done, in thousandths (0-999), or nil at the
--- level cap or when unknown.
function Ranking.GetProgress()
    if ns.Compat.IsAtMaxLevel() then
        return nil
    end
    local xp, maxXP = ns.Tracker:GetSnapshot()
    if not xp or not maxXP or maxXP <= 0 then
        return nil
    end
    return math.max(0, math.min(999, math.floor(xp / maxXP * 1000)))
end

--- Finished runs of a character record that gave experience.
function Ranking.CountRuns(record)
    local count = 0
    for _, run in ipairs(type(record.runs) == "table" and record.runs or {}) do
        if (run.xp or 0) > 0 then
            count = count + 1
        end
    end
    return count
end

--- A value of the game or of a record as a whole number, or nil.
function Ranking.Whole(value)
    value = ns.SafeNumber(value)
    return value and value >= 0 and math.floor(value) or nil
end

--- Percent of the experience earned from each source (keys of
--- Ranking.SOURCES, rounded), or nil when nothing was earned yet.
function Ranking.GetShares(record)
    local totals = type(record.totals) == "table" and record.totals
    local sources = totals and type(totals.sources) == "table" and totals.sources
    if not sources then
        return nil
    end
    local sum = 0
    for _, amount in pairs(sources) do
        sum = sum + (ns.SafeNumber(amount) or 0)
    end
    if sum <= 0 then
        return nil
    end
    local shares = {}
    for _, item in ipairs(Ranking.SOURCES) do
        local amount = ns.SafeNumber(sources[item.source]) or 0
        shares[item.key] = math.floor(amount / sum * 100 + 0.5)
    end
    -- Unknown sources count as "other".
    local known = 0
    for _, item in ipairs(Ranking.SOURCES) do
        known = known + (ns.SafeNumber(sources[item.source]) or 0)
    end
    shares.shareOther = math.floor(((ns.SafeNumber(sources.other) or 0) + sum - known) / sum * 100 + 0.5)
    return shares
end

--- XP/hour and time to level of the logged character, or nil.
function Ranking.GetPace()
    if ns.Compat.IsAtMaxLevel() then
        return nil, nil
    end
    local estimate = ns.Tracker:GetEstimate()
    return Ranking.Whole(estimate.rate or estimate.sessionRate), Ranking.Whole(estimate.eta)
end

--- Levels gained per active hour of a character record since tracking
--- started (the "optimization"), or nil with too little data. Both the
--- levels and the time come from the progress samples (History), which
--- keep their first point; each gap between two samples counts at most the
--- AFK threshold, as the Tracker does.
function Ranking.GetEfficiency(record)
    local samples = type(record) == "table" and type(record.samples) == "table" and record.samples
    local t, v = samples and samples.t, samples and samples.v
    if type(t) ~= "table" or type(v) ~= "table" or #t < 2 or #v ~= #t then
        return nil
    end
    local afkSeconds = (ns.SafeNumber(ns.settings.afkThreshold) or 5) * 60
    local active = 0
    for i = 2, #t do
        active = active + ns.Clamp((ns.SafeNumber(t[i]) or 0) - (ns.SafeNumber(t[i - 1]) or 0), 0, afkSeconds)
    end
    local levels = (ns.SafeNumber(v[#v]) or 0) - (ns.SafeNumber(v[1]) or 0)
    if active < MIN_EFFICIENCY_ACTIVE or levels < MIN_EFFICIENCY_LEVELS then
        return nil
    end
    return levels / (active / 3600)
end

--- Values of the logged character, as LAYOUTS name them.
function Ranking.GetCurrentValues(level)
    local totals = type(ns.char.totals) == "table" and ns.char.totals or {}
    local rate, eta = Ranking.GetPace()
    local values = Ranking.GetShares(ns.char) or {}
    local base = {
        level = level or ns.SafeNumber(UnitLevel("player")) or ns.char.level or 1,
        progress = Ranking.GetProgress(),
        deaths = ns.Deaths:GetCount(),
        rate = rate,
        eta = eta,
        played = Ranking.Whole(ns.History and ns.History:GetPlayedNow()),
        kills = Ranking.Whole(totals.kills) or 0,
        quests = Ranking.Whole(totals.quests) or 0,
        runs = Ranking.CountRuns(ns.char),
        efficiency = Ranking.Whole((Ranking.GetEfficiency(ns.char) or -1) * 100),
        at = GetServerTime(),
    }
    for key, value in pairs(base) do
        values[key] = value
    end
    return values
end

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
    if type(text) ~= "string" or #text > 255 then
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
    if #fields ~= #layout + 4 then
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
    if #class > 20 or not class:match("^[A-Z]+$") then
        Ranking.Reject("class", text)
        return nil
    end
    local message = { kind = kind, name = name, class = class, carried = {} }
    for index, key in ipairs(layout) do
        local field, range = fields[index + 4], Ranking.VALUES[key]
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

local function Flush()
    if not Ranking:IsActive() then
        wipe(queue)
        flushing = false
        return
    end
    if ns.Compat.IsAddonMessagingBlocked() then
        blockedSince = blockedSince or time()
        -- After waiting long enough it tries anyway: a stuck lockdown must not stop sharing.
        if time() - blockedSince < MAX_BLOCKED_WAIT then
            C_Timer.After(BLOCKED_RETRY, Flush)
            return
        end
    end
    local item = queue[1]
    if item then
        local diag = Ranking.diag
        local status, problem, result, used = ns.Compat.SendBattleNetData(item.target, Ranking.PREFIX, item.text)
        diag.sendFunction = used
        diag.lastResult = result == nil and "nil" or tostring(result)
        if status == "later" then
            blockedSince = nil
            C_Timer.After(BLOCKED_RETRY, Flush)
            return
        end
        table.remove(queue, 1)
        if status == "sent" then
            diag.sent = diag.sent + 1
            diag.blockedWaits = diag.blockedWaits + (blockedSince and 1 or 0)
        else
            diag.failed = diag.failed + 1
            diag.lastError = problem and tostring(problem):sub(1, 120) or "?"
        end
    end
    blockedSince = nil
    if #queue > 0 then
        C_Timer.After(SEND_INTERVAL, Flush)
    else
        flushing = false
    end
end

--- Forgets every message that waits.
function Ranking.ClearQueue()
    wipe(queue)
end

--- Leaves a message for a friend, who gets it when its turn comes.
function Ranking.Enqueue(target, kind, text)
    -- Every message but the question carries all the progress, so the ones it leaves out of date go. It is always
    -- added at the end: the friend keeps what the last one says.
    for i = #queue, 1, -1 do
        local item = queue[i]
        if item.target == target and (item.kind == kind or item.kind == "U" and kind ~= Ranking.QUESTION) then
            table.remove(queue, i)
        end
    end
    queue[#queue + 1] = { target = target, kind = kind, text = text }
    if not flushing then
        flushing = true
        C_Timer.After(0, Flush)
    end
end

--- Asks every Battle.net friend online in WoW whether it shares.
function Ranking:SayHello()
    if not self:IsActive() or not ns.char then
        return
    end
    self.diag.hellos = self.diag.hellos + 1
    self.diag.lastHelloAt = time()
    local text = Ranking.EncodeQuestion()
    ns.Compat.ForEachOnlineWoWFriend(function(target)
        Ranking.Enqueue(target, Ranking.QUESTION, text)
    end)
end

--- Sends the progress as a message of `kind` (U, L or D) to the friends who share.
--- `level` overrides the level read from the game (right after a level up).
function Ranking:Announce(kind, level)
    if not self:IsActive() or not ns.char then
        return
    end
    -- A failing message must not stop the addon, but it must be known.
    local ok, text = pcall(Ranking.Encode, kind, level)
    if not ok then
        self.diag.encodeErrors = (self.diag.encodeErrors or 0) + 1
        self.diag.lastEncodeError = tostring(text):sub(1, 160)
        return
    end
    lastProgressAt, lastProgress = time(), Ranking.GetProgress()
    for target in pairs(peers) do
        Ranking.Enqueue(target, kind, text)
    end
end

--------------------------------------------------------------------------------
-- Receiving
--------------------------------------------------------------------------------

--- Drops the members not seen for longest until there is room for another one.
local function MakeRoomForMember()
    local members = Members()
    local count, oldestKey, oldestSeen
    repeat
        count, oldestKey, oldestSeen = 0, nil, math.huge
        for key, member in pairs(members) do
            count = count + 1
            local seen = ns.SafeNumber(member.seen) or 0
            if seen < oldestSeen then
                oldestKey, oldestSeen = key, seen
            end
        end
        if count >= MAX_MEMBERS then
            members[oldestKey] = nil
        end
    until count <= MAX_MEMBERS
end

--- True when the player may be told about this message now. The ranking is updated anyway.
local function CanNotify(message, sender)
    if math.abs(GetServerTime() - message.at) > FRESH_NOTICE then
        return false
    end
    local source = message.kind .. (sender or message.name)
    if lastNoticeAt[source] and time() - lastNoticeAt[source] < NOTICE_INTERVAL then
        return false
    end
    lastNoticeAt[source] = time()
    return true
end

--- Sends the own progress to a friend who shares.
local function Answer(sender)
    local diag = Ranking.diag
    local ok, reply = pcall(Ranking.Encode, "U")
    if ok then
        Ranking.Enqueue(sender, "U", reply)
    else
        diag.encodeErrors = (diag.encodeErrors or 0) + 1
        diag.lastEncodeError = tostring(reply):sub(1, 160)
    end
end

local function SplitKey(key)
    return key:match("^(.+)%-([^%-]*)$")
end

--- Name shown for a member: without the realm when it is the player's (or
--- always with it when `withRealm`), and with a short realm name (see
--- ns.ShortRealm).
function Ranking.ShortName(key, withRealm)
    local name, realm = SplitKey(key)
    if not name then
        return key
    end
    if realm == "" or not withRealm and ns.char and realm == ns.char.realm then
        return name
    end
    return name .. "-" .. ns.ShortRealm(realm)
end

--- Name used in death notices: the first name only (no Forever surname),
--- plus the short realm when it is not the player's.
function Ranking.NoticeName(key)
    local name, realm = SplitKey(key)
    if not name then
        return key
    end
    local separator = ns.Compat.GetSurnameSeparator and ns.Compat.GetSurnameSeparator() or " "
    local cut = name:find(separator, 1, true)
    if cut and cut > 1 then
        name = name:sub(1, cut - 1)
    end
    if realm == "" or ns.char and realm == ns.char.realm then
        return name
    end
    return name .. "-" .. ns.ShortRealm(realm)
end

--- Tells the interface something about a friend, for the player to know.
local function Notify(message, event, value)
    local name = ns.ColorizeByClass(Ranking.NoticeName(message.name), message.class)
    ns:SendMessage("XPL_FRIEND_NOTICE", event, name, value)
end

function Ranking:OnData(text, sender)
    if not self:IsActive() then
        return
    end
    local diag = self.diag
    diag.received = diag.received + 1
    diag.senderType = ns.IsSecret(sender) and "secret" or type(sender)
    local message = Ranking.Decode(text)
    if not message then
        return
    end
    if ns.db.characters[message.name] then
        Ranking.Reject("own character")
        return
    end
    sender = ns.SafeNumber(sender)
    if not sender then
        -- Some clients hide the sender: find it among the online friends.
        local name, realm = SplitKey(message.name)
        sender = ns.Compat.FindWoWFriendAccount(name, realm)
        diag.senderLookups = (diag.senderLookups or 0) + 1
        if not sender then
            Ranking.Reject("sender unknown")
        end
    end
    if sender then
        -- A friend who sends its progress for the first time does not have the one of this character yet.
        if not peers[sender] or message.kind == Ranking.QUESTION or message.kind == "H" then
            peers[sender] = true
            Answer(sender)
        end
        -- Checked after answering: the friend shares, although the game may still show the character it left.
        local character = SplitKey(message.name)
        if ns.Compat.IsFriendPlaying(sender, character) == false then
            Ranking.Reject("name of another character")
            return
        end
    end
    diag.accepted = diag.accepted + 1
    if message.kind == Ranking.QUESTION then
        ns:SendMessage("XPL_RANKING_CHANGED")
        return
    end
    local members = Members()
    local member = members[message.name]
    if not member then
        MakeRoomForMember()
        member = {}
        members[message.name] = member
    end
    local levelChanged = member.level ~= message.level
    for key in pairs(Ranking.VALUES) do
        if message.carried[key] then
            member[key] = message[key]
        elseif levelChanged and PER_LEVEL[key] then
            -- An older version: values of another level are meaningless.
            member[key] = nil
        end
    end
    member.class, member.seen = message.class, time()
    -- The same friend on 0.5.0 without a realm: drop that copy.
    local plain, realm = SplitKey(message.name)
    if plain and realm ~= "" and members[plain .. "-"] then
        members[plain .. "-"] = nil
    end
    ns:SendMessage("XPL_RANKING_CHANGED")

    if message.kind == "D" and Settings().notifyDeaths and CanNotify(message, sender) then
        Notify(message, "frienddeath", message.deaths)
    elseif message.kind == "L" and Settings().notifyLevels and CanNotify(message, sender) then
        Notify(message, "friendlevel", message.level)
    end
end

--------------------------------------------------------------------------------
-- Ranking rows
--------------------------------------------------------------------------------

--- Progress of another character of the account, from its last sample
--- (level + fraction), or nil.
local function SavedProgress(record)
    local samples = type(record.samples) == "table" and record.samples
    local values = samples and samples.v
    local value = values and ns.SafeNumber(values[#values])
    if not value or not record.level or math.floor(value) ~= record.level then
        return nil
    end
    return math.floor((value - record.level) * 1000)
end

--- Sends the level progress while gaining experience, now and then.
function Ranking:OnExperienceGained()
    local progress = Ranking.GetProgress()
    if not progress or time() - lastProgressAt < PROGRESS_INTERVAL then
        return
    end
    if lastProgress and math.abs(progress - lastProgress) < PROGRESS_STEP then
        return
    end
    self:Announce("U")
end

--- Levels gained per hour played (level 1 counts as none), or nil.
function Ranking.GetSpeed(entry)
    if not entry.level or not entry.played or entry.played < 600 then
        return nil
    end
    return (entry.level - 1 + (entry.progress or 0) / 1000) / (entry.played / 3600)
end

local SORTS = {
    deaths = function(entry)
        return entry.deaths
    end,
    level = function(entry)
        return (entry.level or 0) + (entry.progress or 0) / 1000
    end,
    speed = function(entry)
        return Ranking.GetSpeed(entry)
    end,
    optimization = function(entry)
        return entry.efficiency
    end,
}

local function OwnEntry(key, record)
    local current = key == ns.charKey
    local totals = type(record.totals) == "table" and record.totals or {}
    local entry = {
        key = key,
        class = record.class,
        level = record.level,
        progress = current and Ranking.GetProgress() or SavedProgress(record),
        deaths = ns.Deaths:GetCount(record),
        played = Ranking.Whole(record.played),
        kills = Ranking.Whole(totals.kills) or 0,
        quests = Ranking.Whole(totals.quests) or 0,
        runs = Ranking.CountRuns(record),
        shares = Ranking.GetShares(record),
        efficiency = Ranking.GetEfficiency(record),
        seen = current and time() or record.lastSeen,
        mine = true,
        current = current,
    }
    if current then
        entry.rate, entry.eta = Ranking.GetPace()
        entry.played = Ranking.Whole(ns.History and ns.History:GetPlayedNow()) or entry.played
    end
    return entry
end

local function FriendEntry(key, member)
    local entry = {
        key = key,
        class = member.class,
        level = member.level,
        progress = member.progress,
        deaths = member.deaths or 0,
        played = member.played,
        kills = member.kills,
        quests = member.quests,
        runs = member.runs,
        efficiency = member.efficiency and member.efficiency / 100,
        seen = member.seen,
    }
    if member.shareMob then
        entry.shares = {}
        for _, item in ipairs(Ranking.SOURCES) do
            entry.shares[item.key] = member[item.key] or 0
        end
    end
    -- The pace only means something while the friend is still playing.
    local age = member.seen and time() - member.seen
    if age and age <= Ranking.RATE_FRESH then
        entry.rate = member.rate
        entry.eta = member.eta and math.max(0, member.eta - age) or nil
    end
    return entry
end

--- Every row of the ranking: the account's characters (`mine` = true) and
--- the friends who share, sorted by `sort` ("deaths", "level", "speed" or
--- "optimization" (levels per active hour),
--- highest first; rows without a value go last).
function Ranking:GetEntries(sort)
    local entries = {}
    for key, record in pairs(ns.db.characters) do
        if type(record) == "table" then
            entries[#entries + 1] = OwnEntry(key, record)
        end
    end
    if self:IsActive() then
        for key, member in pairs(ns.db.ranking.members) do
            if not ns.db.characters[key] then
                entries[#entries + 1] = FriendEntry(key, member)
            end
        end
    end
    local value = SORTS[sort] or SORTS.deaths
    local keys = {}
    for _, entry in ipairs(entries) do
        keys[entry] = value(entry)
    end
    table.sort(entries, function(a, b)
        local va, vb = keys[a], keys[b]
        if va ~= vb then
            if va == nil or vb == nil then
                return vb == nil
            end
            return va > vb
        end
        return a.key < b.key
    end)
    return entries
end

--------------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------------

function Ranking:OnInitialize()
    local data = ns.db.ranking
    if type(data) ~= "table" then
        data = {}
        ns.db.ranking = data
    end
    data.members = type(data.members) == "table" and data.members or {}
    -- 0.4.0 had group codes.
    ns.settings.ranking.code = nil
end

function Ranking:OnLogin()
    ns.Compat.RegisterAddonPrefix(Ranking.PREFIX)
    ns:RegisterEvent("BN_CHAT_MSG_ADDON", function(_, prefix, text, _, sender)
        -- Every hidden Battle.net message counts, from any addon: tells
        -- whether the event arrives at all.
        local diag = self.diag
        diag.events = (diag.events or 0) + 1
        diag.lastPrefix = ns.IsSecret(prefix) and "secret" or tostring(prefix)
        if prefix == Ranking.PREFIX then
            local ok, problem = pcall(self.OnData, self, text, sender)
            if not ok then
                self.diag.receiveErrors = (self.diag.receiveErrors or 0) + 1
                self.diag.lastReceiveError = tostring(problem):sub(1, 160)
            end
        end
    end)
    ns:RegisterMessage("XPL_DEATH", function()
        self:Announce("D")
    end)
    ns:RegisterMessage("XPL_LEVEL_UP", function(_, _, newLevel)
        self:Announce("L", ns.SafeNumber(newLevel))
    end)
    ns:RegisterMessage("XPL_DEATH_SYNC", function()
        self:Announce("U")
    end)
    ns:RegisterMessage("XPL_XP_GAINED", function()
        self:OnExperienceGained()
    end)
    -- Battle.net friends are not known right away after logging in.
    C_Timer.After(LOGIN_DELAY, function()
        self:SayHello()
        self:ScheduleHello()
    end)
end

--- Says hello again now and then: often while no friend answered, rarely
--- once some did (to find the friends who log in later).
function Ranking:ScheduleHello()
    local delay = self:CountPeers() > 0 and HELLO_INTERVAL_PEERS or HELLO_INTERVAL
    C_Timer.After(delay, function()
        self:SayHello()
        self:ScheduleHello()
    end)
end

--------------------------------------------------------------------------------
-- Diagnostics (/xpl friends)
--------------------------------------------------------------------------------

--- Sends a hello to the player's own game account: if it comes back (as
--- "own character" in the report), sending and receiving work.
function Ranking:SelfTest()
    local id = ns.Compat.GetOwnGameAccountID()
    self.diag.selfTest = id and "sent" or "no own account"
    if id then
        Ranking.Enqueue(id, Ranking.QUESTION, Ranking.EncodeQuestion())
    end
end

--- Prints why friends may not be seen: sharing, lockdown, friends online,
--- messages sent, received and rejected (by reason).
function Ranking:PrintReport()
    local L, diag = ns.L, self.diag
    local online = 0
    ns.Compat.ForEachOnlineWoWFriend(function()
        online = online + 1
    end)
    local function Line(key, ...)
        DEFAULT_CHAT_FRAME:AddMessage("  " .. L[key]:format(...))
    end
    ns:Print(L["RANK_DIAG_HEADER"])
    Line(
        "RANK_DIAG_SHARING",
        L[self:IsActive() and "RANK_DIAG_YES" or "RANK_DIAG_NO"],
        L[ns.Compat.IsAddonMessagingBlocked() and "RANK_DIAG_YES" or "RANK_DIAG_NO"]
    )
    Line("RANK_DIAG_FRIENDS", online, self:CountPeers())
    Line("RANK_DIAG_SENT", diag.hellos, diag.sent, diag.failed, diag.blockedWaits)
    if diag.lastError then
        Line("RANK_DIAG_ERROR", diag.lastError)
    end
    Line("RANK_DIAG_RESULT", tostring(diag.sendFunction or "-"), tostring(diag.lastResult or "-"))
    Line("RANK_DIAG_EVENTS", diag.events or 0, tostring(diag.lastPrefix or "-"))
    Line("RANK_DIAG_RECEIVED", diag.received, diag.accepted, tostring(diag.senderType or "-"))
    local reasons = {}
    for reason, count in pairs(diag.rejected) do
        reasons[#reasons + 1] = ("%s: %d"):format(reason, count)
    end
    table.sort(reasons)
    Line("RANK_DIAG_REJECTED", #reasons > 0 and table.concat(reasons, ", ") or "-")
    if diag.lastEncodeError then
        Line("RANK_DIAG_ENCODE_ERROR", diag.encodeErrors, diag.lastEncodeError)
    end
    if diag.lastReceiveError then
        Line("RANK_DIAG_RECEIVE_ERROR", diag.receiveErrors, diag.lastReceiveError)
    end
    if diag.selfTest then
        Line("RANK_DIAG_SELF", diag.selfTest, diag.rejected["own character"] or 0)
    end
    if diag.lastRejected then
        Line("RANK_DIAG_LAST", (diag.lastRejected:gsub("|", "||")))
    end
end
