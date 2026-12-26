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
      - progress updates at most every PROGRESS_INTERVAL, and only when the
        progress moved at least PROGRESS_STEP.

    When the game does not give the sender as a plain number, the sender is
    looked up among the online Battle.net friends by character name. A
    message in the name of a character its sender is not playing is dropped,
    so nobody writes in the row of another friend. The
    question is repeated now and then (HELLO_INTERVAL), so a lost one does not
    leave the session without peers.

    Stored for the whole account:
      XPLedgerDB.ranking = {
          members = { ["Name-Realm"] = { class, level, progress, deaths, rate,
                      eta, played, kills, quests, runs, seen, at } },
      }
    `seen` is the local time of the last message, `at` the sender's server
    time. The account's own characters come from the local records, never
    from messages.

    The rest of the module is in Core\Ranking, in files that load after this
    one and add their functions to it:
      Protocol  what a message says, and how it is written and read
      Figures   what is compared of a character
      Queue     the messages that wait for their turn to be sent
      Entries   the rows of the Friends view
      Report    the counters, and what `/xpl friends` prints
------------------------------------------------------------------------------]]

local _, ns = ...

local Ranking = ns:NewModule("Ranking")

Ranking.PREFIX = "XPLedger" -- of every message, so that the game hands them to the addon

local LOGIN_DELAY = 8 -- seconds after login before saying hello
local FRESH_NOTICE = 120 -- older deaths and level ups update the ranking silently
local NOTICE_INTERVAL = 30 -- seconds between two notices of the same kind from one friend
local MAX_MEMBERS = 200
local PROGRESS_INTERVAL = 300 -- seconds between two progress updates
local PROGRESS_STEP = 20 -- thousandths of a level worth an update
local MAX_ERROR_LENGTH = 160 -- of an error, in the report
local HELLO_INTERVAL = 600 -- seconds between hellos while no friend answered
local HELLO_INTERVAL_PEERS = 1800 -- the same once some friend did

-- Values that belong to one level: dropped when an older message moves
-- the member to another level without them.
local PER_LEVEL = { progress = true, eta = true }

local peers = {} -- game accounts that sent a valid message this login
local lastNoticeAt = {} -- by sender and kind
local lastProgressAt = 0
local lastProgress

local function GetSettings()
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
    return GetSettings().enabled == true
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
    GetSettings().enabled = enabled and true or false
    if not enabled then
        Ranking.ClearQueue()
        wipe(peers)
    end
    ns:SendMessage("XPL_RANKING_CHANGED")
    self:SayHello()
end

--------------------------------------------------------------------------------
-- Sending
--------------------------------------------------------------------------------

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
        self.diag.lastEncodeError = tostring(text):sub(1, MAX_ERROR_LENGTH)
        return
    end
    lastProgressAt, lastProgress = time(), Ranking.GetProgress()
    for target in pairs(peers) do
        Ranking.Enqueue(target, kind, text)
    end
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
        diag.lastEncodeError = tostring(reply):sub(1, MAX_ERROR_LENGTH)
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

    if message.kind == "D" and GetSettings().notifyDeaths and CanNotify(message, sender) then
        Notify(message, "frienddeath", message.deaths)
    elseif message.kind == "L" and GetSettings().notifyLevels and CanNotify(message, sender) then
        Notify(message, "friendlevel", message.level)
    end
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
                self.diag.lastReceiveError = tostring(problem):sub(1, MAX_ERROR_LENGTH)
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
