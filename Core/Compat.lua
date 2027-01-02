--[[----------------------------------------------------------------------------
    Levelkin - Compatibility layer
    Hides the API differences between game flavors behind a small interface.

    Supported flavors:
      retail   Midnight and later (mainline client, 12.x)
      forever  WoW: Forever ("Camelot"): runs the mainline UI and API but
               reports a 1.x build and the mainline WOW_PROJECT_ID
      era      Classic Era / Anniversary realms (legacy classic API)
      classic  Classic progression realms (TBC, Wrath, Cata, Mists...)

    Rule of thumb: always probe for an API instead of branching on the flavor.
    The flavor is for what no API tells: a feature or a name that only one game
    has, what is shown about the game, and what is stored alongside records.
------------------------------------------------------------------------------]]

local ADDON_NAME, ns = ...

local Compat = {}
ns.Compat = Compat

--------------------------------------------------------------------------------
-- Flavor detection
--------------------------------------------------------------------------------

local _, _, _, interfaceVersion = GetBuildInfo()

local function DetectFlavor()
    local projectID = WOW_PROJECT_ID
    -- Future-proofing: if Blizzard ever gives Forever its own project constant.
    local foreverID = _G.WOW_PROJECT_CAMELOT or _G.WOW_PROJECT_FOREVER
    if foreverID and projectID == foreverID then
        return "forever"
    end
    if projectID == WOW_PROJECT_MAINLINE then
        -- Forever shares the mainline project id but ships a 1.x build.
        if (interfaceVersion or 0) < 20000 then
            return "forever"
        end
        return "retail"
    end
    if WOW_PROJECT_CLASSIC and projectID == WOW_PROJECT_CLASSIC then
        return "era"
    end
    return "classic"
end

Compat.flavor = DetectFlavor()

--------------------------------------------------------------------------------
-- Generic API shims
--------------------------------------------------------------------------------

--- Reads a TOC metadata field of this addon.
function Compat.GetAddOnMetadata(field)
    local getter = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
    return getter and getter(ADDON_NAME, field)
end

--- What the processor does for this addon since the game was opened, loading included, as the game measures it. Nil if
--- it does not. For some minutes after a login the share may be up to twice the real one: see docs/KNOWLEDGE.md.
--- @return number|nil share in percent, of what the game does without the other addons
--- @return number|nil peak milliseconds in the worst frame
--- @return number|nil slow frames where the addon took more than 5 milliseconds
--- @return number|nil frozen the same with more than 50
function Compat.GetProcessorCost()
    local profiler, metrics = _G.C_AddOnProfiler, Enum and Enum.AddOnProfilerMetric
    if not (profiler and metrics and profiler.IsEnabled()) then
        return nil
    end
    local own = profiler.GetAddOnMetric(ADDON_NAME, metrics.SessionAverageTime)
    local others = profiler.GetOverallMetric(metrics.SessionAverageTime) - own
    local total = profiler.GetApplicationMetric(metrics.SessionAverageTime) - others
    return total > 0 and 100 * own / total or 0,
        profiler.GetAddOnMetric(ADDON_NAME, metrics.PeakTime),
        profiler.GetAddOnMetric(ADDON_NAME, metrics.CountTimeOver5Ms),
        profiler.GetAddOnMetric(ADDON_NAME, metrics.CountTimeOver50Ms)
end

--- Kilobytes that this addon takes. To know it the game counts the ones of every addon, which stops it for some 100 to
--- 200 milliseconds: only for when the player asks.
function Compat.GetMemoryCost()
    UpdateAddOnMemoryUsage()
    return GetAddOnMemoryUsage(ADDON_NAME)
end

--- Packs a table into a text of letters, digits, + / and =. Nil if this game cannot.
function Compat.PackData(value)
    local encoding = C_EncodingUtil
    if not (encoding and encoding.SerializeCBOR) then
        return nil
    end
    return encoding.EncodeBase64(encoding.CompressString(encoding.SerializeCBOR(value)))
end

--- The opposite of PackData. Nil if the text is not one of those: the game raises an error for some, or gives nothing.
function Compat.UnpackData(text)
    local encoding = C_EncodingUtil
    local isRead, value = pcall(function()
        return encoding.DeserializeCBOR(encoding.DecompressString(encoding.DecodeBase64(text)))
    end)
    return isRead and value or nil
end

--- Returns true if this game draws the options of an addon with its own controls.
function Compat.HasNativeOptions()
    return Settings ~= nil
        and Settings.RegisterVerticalLayoutCategory ~= nil
        and Settings.RegisterProxySetting ~= nil
        and CreateSettingsListSectionHeaderInitializer ~= nil
        and CreateSettingsButtonInitializer ~= nil
end

--- Returns true if this game has a piece of art. One that it does not have is drawn as nothing, without an error.
function Compat.HasAtlas(name)
    local getInfo = C_Texture and C_Texture.GetAtlasInfo
    return getInfo ~= nil and getInfo(name) ~= nil
end

--- Returns the class color of a class file name as r, g, b.
function Compat.GetClassColor(classFile)
    local colors = CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS
    local color = classFile and colors and colors[classFile]
    if color then
        return color.r, color.g, color.b
    end
    return 0.8, 0.8, 0.8
end

--- Returns true while the player is in combat (secret-safe).
function Compat.InCombat()
    if InCombatLockdown() then
        return true
    end
    local affecting = UnitAffectingCombat("player")
    return not ns.IsSecret(affecting) and affecting == true
end

--- Returns true while the player is flying on a mount (secret-safe).
function Compat.IsFlying()
    local flying = IsFlying and IsFlying()
    return not ns.IsSecret(flying) and (flying == true or flying == 1)
end

--- Returns true while the player is flagged away from keyboard (secret-safe).
function Compat.IsAFK()
    local afk = UnitIsAFK and UnitIsAFK("player")
    return not ns.IsSecret(afk) and (afk == true or afk == 1)
end

--- Returns true when an API answer is a plain true (secret-safe).
local function IsTrue(value)
    return not ns.IsSecret(value) and (value == true or value == 1)
end

--- Returns true while the player swims, on the water or under it.
function Compat.IsSwimming()
    return IsTrue(IsSwimming and IsSwimming()) or IsTrue(IsSubmerged and IsSubmerged())
end

-- The bars that the game shows for the air, the tiredness far from land and others, in no order.
local MIRROR_TIMERS = 3
local BREATH_TIMER = "BREATH"

--- The part of the air that is left, from 0 to 1. It is nil without its bar: out of the water, or for who does not need
--- to breathe.
function Compat.GetBreath()
    if not (GetMirrorTimerInfo and GetMirrorTimerProgress) then
        return nil
    end
    for index = 1, MIRROR_TIMERS do
        local timer, _, longest = GetMirrorTimerInfo(index)
        if ns.SafeString(timer) == BREATH_TIMER then
            local left, whole = ns.SafeNumber(GetMirrorTimerProgress(BREATH_TIMER)), ns.PositiveNumber(longest)
            return left and whole and left / whole or nil
        end
    end
    return nil
end

--- Returns whether the player is in the air without flying, or nil when the game does not tell.
function Compat.IsFalling()
    local falling = IsFalling and IsFalling()
    if falling == nil or ns.IsSecret(falling) then
        return nil
    end
    return IsTrue(falling)
end

--- Returns true while the player moves, also without walking.
function Compat.IsMoving()
    return IsTrue(IsPlayerMoving and IsPlayerMoving())
end

--- How fast the player goes now, in yards per second. It is nil when the game does not tell: Retail and Forever hide it
--- while they hide the statistics.
function Compat.GetSpeed()
    local speed = GetUnitSpeed and GetUnitSpeed("player")
    return ns.SafeNumber(speed)
end

--- Returns true while the player is in stealth, also the one of a druid on the prowl.
function Compat.IsStealthed()
    return IsTrue(IsStealthed and IsStealthed())
end

--- Returns true while something carries the player: a mount, a flight path or wings of its own.
function Compat.IsRiding()
    return IsTrue(IsMounted and IsMounted()) or IsTrue(UnitOnTaxi and UnitOnTaxi("player")) or Compat.IsFlying()
end

--- Returns true while the player lies dead, before releasing the spirit.
function Compat.IsDead()
    return IsTrue(UnitIsDead("player"))
end

--- Returns true while the player is a ghost (spirit released).
function Compat.IsGhost()
    return UnitIsGhost ~= nil and IsTrue(UnitIsGhost("player"))
end

--- Returns true when the current target is a dead enemy (secret-safe).
function Compat.IsTargetDead()
    return IsTrue(UnitExists("target")) and IsTrue(UnitIsDead("target")) and IsTrue(UnitCanAttack("player", "target"))
end

--- Returns the player's health as a fraction, or nil when the client hides it.
function Compat.GetHealthPercent()
    local health = ns.SafeNumber(UnitHealth("player"))
    local maxHealth = ns.SafeNumber(UnitHealthMax("player"))
    if not health or not maxHealth or maxHealth <= 0 then
        return nil
    end
    return health / maxHealth
end

--- Returns the localized name of a spell, or nil.
function Compat.GetSpellName(spellID)
    local name
    if C_Spell and C_Spell.GetSpellName then
        name = C_Spell.GetSpellName(spellID)
    elseif GetSpellInfo then
        name = GetSpellInfo(spellID)
    end
    return ns.SafeString(name)
end

--------------------------------------------------------------------------------
-- Experience
--------------------------------------------------------------------------------

--- Returns the level cap that applies to this character right now.
function Compat.GetMaxLevel()
    local maxLevel
    if GetMaxLevelForPlayerExpansion then
        maxLevel = ns.PositiveNumber(GetMaxLevelForPlayerExpansion())
    end
    if not maxLevel and GetMaxPlayerLevel then
        maxLevel = ns.PositiveNumber(GetMaxPlayerLevel())
    end
    maxLevel = maxLevel or MAX_PLAYER_LEVEL or 60
    -- Trial and restricted accounts have a lower cap.
    if GameLimitedMode_IsActive and GameLimitedMode_IsActive() and GetRestrictedAccountData then
        local restrictedLevel = ns.PositiveNumber(GetRestrictedAccountData())
        if restrictedLevel then
            maxLevel = math.min(maxLevel, restrictedLevel)
        end
    end
    return maxLevel
end

--- Returns true when the character has reached the level cap. Unlike
--- IsExperienceBlocked, experience turned off by the player does not count.
function Compat.IsAtMaxLevel()
    local level = ns.SafeNumber(UnitLevel("player"))
    return level ~= nil and level >= Compat.GetMaxLevel()
end

--- Returns current xp, xp needed for the level and the level.
--- Any of them is nil when the client hands out a secret value.
function Compat.GetPlayerExperience()
    return ns.SafeNumber(UnitXP("player")), ns.SafeNumber(UnitXPMax("player")), ns.SafeNumber(UnitLevel("player"))
end

--- Returns the rested experience pool (0 when not rested).
function Compat.GetRestedExperience()
    return ns.SafeNumber(GetXPExhaustion and GetXPExhaustion()) or 0
end

--- Returns true while the character is in an inn or a city (secret-safe).
function Compat.IsResting()
    local resting = IsResting and IsResting()
    return not ns.IsSecret(resting) and resting == true
end

--- Returns true when the character cannot gain experience at all.
function Compat.IsExperienceBlocked()
    if IsXPUserDisabled and IsXPUserDisabled() then
        return true
    end
    local _, maxXP, level = Compat.GetPlayerExperience()
    if level and level >= Compat.GetMaxLevel() then
        return true
    end
    return maxXP ~= nil and maxXP <= 0
end

--- Returns true when experience was turned off by the player (XP elixir / NPC).
function Compat.IsExperienceDisabledByUser()
    return IsXPUserDisabled ~= nil and IsXPUserDisabled() == true
end

--------------------------------------------------------------------------------
-- Quest log
--------------------------------------------------------------------------------

--- Returns the quests of the log as an array of { questID, xp, complete }.
--- Quests under collapsed headers are only visible on mainline clients.
function Compat.GetQuestLogExperience()
    local quests = {}
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo and GetQuestLogRewardXP then
        -- Mainline API: every entry is addressable by quest id.
        local count = ns.SafeNumber(C_QuestLog.GetNumQuestLogEntries()) or 0
        for i = 1, count do
            local info = C_QuestLog.GetInfo(i)
            local questID = info and ns.PositiveNumber(info.questID)
            if questID and not info.isHeader and not info.isHidden then
                local complete = (C_QuestLog.ReadyForTurnIn and C_QuestLog.ReadyForTurnIn(questID))
                    or (C_QuestLog.IsComplete and C_QuestLog.IsComplete(questID))
                quests[#quests + 1] = {
                    questID = questID,
                    xp = ns.PositiveNumber(GetQuestLogRewardXP(questID)) or 0,
                    complete = complete == true,
                }
            end
        end
    elseif GetNumQuestLogEntries and GetQuestLogTitle and GetQuestLogRewardXP and SelectQuestLogEntry then
        -- Legacy API: the reward functions read the selected entry.
        local selected = GetQuestLogSelection and GetQuestLogSelection() or 0
        local count = ns.SafeNumber(GetNumQuestLogEntries()) or 0
        for i = 1, count do
            local _, _, _, isHeader, _, isComplete, _, questID = GetQuestLogTitle(i)
            if not isHeader then
                SelectQuestLogEntry(i)
                quests[#quests + 1] = {
                    questID = ns.SafeNumber(questID) or 0,
                    xp = ns.PositiveNumber(GetQuestLogRewardXP()) or 0,
                    complete = isComplete == 1 or isComplete == true,
                }
            end
        end
        SelectQuestLogEntry(selected)
    end
    return quests
end

--------------------------------------------------------------------------------
-- Activity context
--------------------------------------------------------------------------------

-- Maps the instance type reported by IsInInstance() to a context bucket.
local INSTANCE_CONTEXTS = {
    party = "dungeon",
    raid = "raid",
    pvp = "battleground",
    arena = "battleground",
    scenario = "scenario",
}

--- Returns where the player currently is: world, dungeon, raid, battleground
--- or scenario (scenarios and delves).
function Compat.GetActivityContext()
    local inInstance, instanceType = IsInInstance()
    if ns.IsSecret(inInstance) or ns.IsSecret(instanceType) then
        return "world"
    end
    if inInstance and instanceType then
        return INSTANCE_CONTEXTS[instanceType] or "world"
    end
    return "world"
end

--- Returns the instance the player is in as a table { name, instanceType,
--- difficultyName, instanceID }, or nil outside instances or when the client
--- hides the values.
function Compat.GetInstanceInfo()
    if not GetInstanceInfo then
        return nil
    end
    local name, instanceType, _, difficultyName, _, _, _, instanceID = GetInstanceInfo()
    name, instanceType = ns.SafeString(name), ns.SafeString(instanceType)
    if not name or not instanceType or instanceType == "none" then
        return nil
    end
    return {
        name = name,
        instanceType = instanceType,
        difficultyName = ns.SafeString(difficultyName),
        instanceID = ns.SafeNumber(instanceID) or name,
    }
end

--- Returns true while a pet battle is running (mainline-API clients only).
function Compat.InPetBattle()
    return C_PetBattles ~= nil and C_PetBattles.IsInBattle ~= nil and C_PetBattles.IsInBattle() == true
end

--------------------------------------------------------------------------------
-- Statistics
--------------------------------------------------------------------------------

local TOTAL_DEATHS_STATISTIC = 60 -- Statistics > Deaths > Total deaths

--- Total deaths of the logged character as the game's statistics count them,
--- or nil when the client has no statistics (or no value yet, "--").
function Compat.GetTotalDeathsStatistic()
    if not GetStatistic then
        return nil
    end
    local ok, value = pcall(GetStatistic, TOTAL_DEATHS_STATISTIC)
    if not ok then
        return nil
    end
    local number = ns.SafeNumber(value)
    if number then
        return number >= 0 and math.floor(number) or nil
    end
    local text = ns.SafeString(value)
    -- Thousands separators depend on the client language ("1,234", "1.234").
    local digits = text and text:gsub("%D", "")
    if not digits or digits == "" then
        return nil
    end
    return tonumber(digits)
end

--------------------------------------------------------------------------------
-- Battle.net addon data (friends ranking)
--------------------------------------------------------------------------------

--- Registers an addon message prefix (needed to receive BN_CHAT_MSG_ADDON).
function Compat.RegisterAddonPrefix(prefix)
    local register = (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) or _G.RegisterAddonMessagePrefix
    if register then
        pcall(register, prefix)
    end
end

--- True while the game blocks addon messages (instances and encounters since
--- Midnight). Clients without the check never block.
function Compat.IsAddonMessagingBlocked()
    local check = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
    if not check then
        return false
    end
    local ok, blocked = pcall(check)
    return ok and IsTrue(blocked)
end

--- Calls `callback(gameAccountID, info)` for every game account of a
--- Battle.net friend that is online in World of Warcraft.
function Compat.ForEachOnlineWoWFriend(callback)
    local battleNet = C_BattleNet
    if
        not (
            BNGetNumFriends
            and battleNet
            and battleNet.GetFriendNumGameAccounts
            and battleNet.GetFriendGameAccountInfo
        )
    then
        return
    end
    local wow = _G.BNET_CLIENT_WOW or "WoW"
    local friends = ns.SafeNumber(BNGetNumFriends()) or 0
    for friend = 1, friends do
        local accounts = ns.SafeNumber(battleNet.GetFriendNumGameAccounts(friend)) or 0
        for account = 1, accounts do
            local info = battleNet.GetFriendGameAccountInfo(friend, account)
            local id = info and ns.SafeNumber(info.gameAccountID)
            if id and IsTrue(info.isOnline) and ns.SafeString(info.clientProgram) == wow then
                callback(id, info)
            end
        end
    end
end

-- Answers of the client that mean "not now": the same message may go out later.
local TEMPORARY_REFUSALS = { AddonMessageThrottle = true, ChannelThrottle = true, AddOnMessageLockdown = true }

--- Name of a value of Enum.SendAddonMessageResult, or nil when the client does not know it.
local function SendResultName(result)
    local results = Enum and Enum.SendAddonMessageResult
    for name, value in pairs(results or {}) do
        if value == result then
            return name
        end
    end
    return nil
end

--- Sends hidden addon data to a Battle.net game account. Nothing shows in
--- the chat. Returns "sent", "later" (the client puts it off) or "failed",
--- and the reason when it was not sent; then what the client returned and the
--- function used, for diagnostics. A client that gives no result code is
--- taken to have sent it.
function Compat.SendBattleNetData(gameAccountID, prefix, text)
    local name = (C_BattleNet and C_BattleNet.SendGameData) and "C_BattleNet.SendGameData"
        or (_G.BNSendGameData and "BNSendGameData")
    local send = (C_BattleNet and C_BattleNet.SendGameData) or _G.BNSendGameData
    if not send then
        return "failed", "no send function"
    end
    local ok, result = pcall(send, gameAccountID, prefix, text)
    if not ok then
        return "failed", result, nil, name
    end
    local answer = SendResultName(result)
    if not answer or answer == "Success" then
        return "sent", nil, result, name
    end
    return TEMPORARY_REFUSALS[answer] and "later" or "failed", answer, result, name
end

--- Game account of the player in Battle.net, or nil (to test sending).
function Compat.GetOwnGameAccountID()
    local battleNet = C_BattleNet
    if battleNet and battleNet.GetAccountInfoByGUID and UnitGUID then
        local ok, info = pcall(battleNet.GetAccountInfoByGUID, UnitGUID("player"))
        local game = ok and type(info) == "table" and info.gameAccountInfo
        local id = game and ns.SafeNumber(game.gameAccountID)
        if id then
            return id
        end
    end
    if BNGetInfo then
        local ok, _, _, toonID = pcall(BNGetInfo)
        return ok and ns.SafeNumber(toonID) or nil
    end
    return nil
end

local function PlainRealm(realm)
    return (ns.SafeString(realm) or ""):gsub("[%s%-']", ""):lower()
end

--- First name of a character, without its surname.
local function FirstName(name)
    local separator = name:find(Compat.GetSurnameSeparator(), 1, true)
    return separator and name:sub(1, separator - 1) or name
end

--- Compares two names that are already in lower case. The game may show a character with its surname or without it.
local function IsSameName(shown, name)
    return shown == name or shown == FirstName(name) or FirstName(shown) == name
end

--- Says whether a Battle.net friend is playing the character `name` in that game account: true, false, or nil when
--- the game does not tell. The realm is left out, because Forever gives none.
function Compat.IsFriendPlaying(gameAccountID, name)
    local isPlaying
    Compat.ForEachOnlineWoWFriend(function(id, info)
        local shown = (ns.SafeString(info.characterName) or ""):lower()
        if id == gameAccountID and shown ~= "" then
            isPlaying = IsSameName(shown, name:lower())
        end
    end)
    return isPlaying
end

--- Game account of the online Battle.net friend playing `name` (a full
--- name, or a first name and surname) on `realm`, or nil when none or more
--- than one match.
function Compat.FindWoWFriendAccount(name, realm)
    if type(name) ~= "string" then
        return nil
    end
    local wanted = name:lower()
    local found, count = nil, 0
    Compat.ForEachOnlineWoWFriend(function(id, info)
        local character = (ns.SafeString(info and info.characterName) or ""):lower()
        if character ~= "" and IsSameName(character, wanted) then
            local theirs, mine = PlainRealm(info.realmName), PlainRealm(realm)
            if theirs == "" or mine == "" or theirs == mine then
                found, count = id, count + 1
            end
        end
    end)
    return count == 1 and found or nil
end

--------------------------------------------------------------------------------
-- Identity
--------------------------------------------------------------------------------

--- Returns the surname of the logged character, or nil. Forever characters
--- have a first name and a surname, and only the pair is unique: UnitName
--- returns the surname as its second value (other flavors: the realm, which
--- is nil for the player).
function Compat.GetPlayerSurname()
    if Compat.flavor ~= "forever" and not (C_PlayerInfo and C_PlayerInfo.ShouldDisplaySurname) then
        return nil
    end
    local _, surname = UnitName("player")
    surname = ns.SafeString(surname)
    return surname ~= "" and surname or nil
end

--- Separator between a first name and a surname.
function Compat.GetSurnameSeparator()
    local consts = Constants and Constants.CharacterNameSeparatorConsts
    return consts and consts.CHARACTERNAME_SURNAME_SEPARATOR or " "
end

--- Realm of the logged character without spaces, or "" when the client
--- does not tell it (Forever clients since late November 2026 return an
--- empty realm name; see Database:ResolveRealm).
function Compat.GetPlayerRealm()
    local realm = GetNormalizedRealmName and ns.SafeString(GetNormalizedRealmName())
    if not realm or realm == "" then
        realm = GetRealmName and (ns.SafeString(GetRealmName()) or ""):gsub("%s", "") or ""
    end
    return realm or ""
end

--- Returns the unique key of the logged character ("Name-Realm", or
--- "Name Surname-Realm" on Forever) plus the name, realm and surname.
--- `realm` replaces the realm read from the game (see Database:ResolveRealm).
function Compat.GetCharacterKey(realm)
    local name = UnitName("player")
    realm = realm or Compat.GetPlayerRealm()
    local surname = Compat.GetPlayerSurname()
    local fullName = surname and (name .. Compat.GetSurnameSeparator() .. surname) or name
    return ("%s-%s"):format(fullName, realm), name, realm, surname
end
