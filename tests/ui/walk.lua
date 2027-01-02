--[[----------------------------------------------------------------------------
    Loads the whole addon in the made-up interface and goes through it as a player
    would: the commands, the buttons by what they say, the events of the game and
    the time that goes by. It uses as little of the inside of the addon as it can,
    so it also walks through earlier versions: see tools/compare-ui.mjs.

    Returns every call to the interface and the errors of the addon.
------------------------------------------------------------------------------]]

local readAddon, readTests, addonFiles, flavor, visit = ...

local ADDON_NAME = "Levelkin"
local RANKING_PREFIX = "XPLedger" -- the old name, which the messages of the ranking keep
local HOUR = 3600
local FRIEND_ACCOUNT = 77
local DEADMINES, FISHING = 36, 131474 -- the numbers of a dungeon and of a spell
local NOTICE_WAIT = 40 -- seconds: longer than the wait between two notices of the same kind from one friend
local PET_REST = 15 -- seconds without clicks that leave the pet calm, and its rage over
local SECRET_WAIT = 32 -- seconds: longer than the wait between two fidgets
local CHEER_WAIT = 30 -- seconds in which the pet cheers, when it does as often as it can
local RECENT_DEED = 130 -- and in which it stops talking about the last kill, quest or dance
local PET_PATIENCE = 20 -- clicks in a row, more than any pet takes
local CALM_CLICKS = 3 -- the ones that any pet takes well
local KITTEN_LEFT = 340 -- pixels: where its card is in the welcome, as nothing is laid out here
local LONG_LIST = 12 -- more than any list shows at once, so that the wheel moves them all
local PET_DEMO_STEP = 2 -- seconds of each state in the demo of the pet
local PREVIEW_WAIT = 7 -- seconds in which the preview of the pet changes its state two times
local WHEEL_TURNS = 7 -- more than any list has out of sight, so that the wheel gets to both ends

local VISITS = {
    ["Blizzard style"] = { style = "blizzard", hasTemplates = true },
    ["Blizzard style of Classic"] = { style = "blizzard", hasTemplates = false },
    ["Minimal style"] = { style = "minimal", hasTemplates = true, species = "void" },
    ["first login"] = { isFirst = true, hasTemplates = true },
}
visit = assert(VISITS[visit], "unknown visit")

local function LoadFile(read, path, ...)
    return assert(loadstring(read(path), "@" .. path))(...)
end

local game = LoadFile(readTests, "tests/game.lua", flavor)
local interface = LoadFile(readTests, "tests/ui/widgets.lua", game, visit.hasTemplates)
LoadFile(readTests, "tests/ui/options.lua", interface, interface.record)

local ns = {}
for path in addonFiles:gmatch("[^\n]+") do
    if path:match("%.xml$") then
        interface.loadTemplates(readAddon(path))
    else
        LoadFile(readAddon, path, ADDON_NAME, ns)
    end
end
local L = ns.L

--------------------------------------------------------------------------------
-- What was saved before
--------------------------------------------------------------------------------

local now = time()

local function Session(hoursAgo, xp)
    local startedAt = now - hoursAgo * HOUR
    return { startedAt = startedAt, endedAt = startedAt + HOUR, active = HOUR, xp = xp, rate = xp }
end

local function Run(hoursAgo, name, xp)
    local startedAt = now - hoursAgo * HOUR
    return {
        name = name,
        kind = "dungeon",
        level = 9,
        startedAt = startedAt,
        endedAt = startedAt + HOUR,
        xp = xp or 900,
    }
end

local function Level(hoursAgo, xp, played)
    local startedAt = now - hoursAgo * HOUR
    return {
        startedAt = startedAt,
        endedAt = startedAt + HOUR,
        playedStart = 0,
        playedEnd = played or HOUR,
        xp = xp,
        kills = 9,
        sources = { mob = xp },
    }
end

if not visit.isFirst then
    _G.LevelkinDB = {
        settings = {
            style = visit.style,
            pet = { asked = true, enabled = true, species = visit.species },
            ranking = { enabled = true },
        },
        characters = {
            [game.key] = {
                name = game.player.name,
                surname = game.player.surname,
                realm = game.key:match("%-(.+)$"),
                guid = game.player.guid,
                class = "MAGE",
                level = 10,
                levels = { [8] = Level(30, 800), [9] = Level(20, 900) },
                samples = { t = { now - 9 * HOUR, now - 7 * HOUR, now - 6 * HOUR }, v = { 9, 9.2, 9.9 } },
                runs = {},
                stats = { zones = {}, mobs = {} },
                sessions = { Session(30, 1000), Session(20, 2000) },
                -- Left open by a logout: its summary is the first thing in the chat.
                session = { startedAt = now - 5 * HOUR, lastUpdate = now - 4 * HOUR, xp = 1500, activeTime = HOUR },
            },
            ["Other-Testrealm"] = {
                played = 30 * HOUR,
                restedXP = 0,
                restedMax = 1000,
                restedAt = now - 90 * 24 * HOUR,
                isResting = true,
                name = "Other",
                realm = "Testrealm",
                guid = "Player-1234-00000002",
                class = "MAGE",
                level = 20,
                lastSeen = now - HOUR,
                totals = {
                    xp = 2700,
                    kills = 5,
                    quests = 6,
                    sources = { mob = 810, quest = 1620, exploration = 270 },
                    contexts = { world = 2700 },
                },
                levels = {
                    [8] = Level(90, 800, 2 * HOUR),
                    [9] = Level(80, 900, HOUR / 2),
                    [20] = {
                        startedAt = now - 2 * HOUR,
                        xp = 1000,
                        kills = 5,
                        quests = 6,
                        rested = 150,
                        sources = { mob = 300, quest = 600, exploration = 100 },
                        contexts = { world = 1000 },
                    },
                },
                runs = { Run(9, "Stockade", 1500), Run(6, "Gnomeregan", 6000), Run(3, "Uldaman", 3000) },
                stats = {
                    zones = {
                        Westfall = { xp = 4000, kills = 20, quests = 10, active = 2 * HOUR },
                        Durotar = { xp = 1000, kills = 30, quests = 2, active = HOUR },
                    },
                    weekday = { [1] = { xp = 5000, active = 2.5 * HOUR } },
                    mobs = { Boar = { kills = 30, xp = 600 }, Wolf = { kills = 15, xp = 900 } },
                    quests = {
                        { title = "The Lost Map", xp = 800, level = 20, at = now - HOUR },
                        { title = "A Letter", xp = 200, level = 19, at = now - HOUR },
                    },
                },
            },
        },
        records = { levels = {} },
    }
    local saved = _G.LevelkinDB
    local record = saved.characters[game.key]
    for level = 1, 7 do
        record.levels[level] = Level(50 - level, 700)
    end
    for i = 1, LONG_LIST do
        local name = "Alt " .. i
        saved.characters[name .. "-Testrealm"] = { name = name, realm = "Testrealm", class = "ROGUE", level = 5 }
        saved.records.levels[i] = { value = i * HOUR, key = game.key, at = now - HOUR }
        record.runs[i] = Run(30 - i, i % 2 == 0 and "The Deadmines" or "Wailing Caverns")
        record.stats.zones["Zone " .. i] = { xp = i * 100, kills = i, quests = i, active = HOUR }
        record.stats.mobs["Creature " .. i] = { kills = i, xp = i * 50 }
    end
end

--------------------------------------------------------------------------------
-- What the player does
--------------------------------------------------------------------------------

_G.COMBATLOG_XPGAIN_FIRSTPERSON = "%s dies, you gain %d experience."

function _G.GetInstanceInfo()
    if game.inInstance then
        return "The Deadmines", game.instanceType, 1, "Normal", 5, 0, false, DEADMINES
    end
    return "Eastern Kingdoms", "none", 0, "", 0, 0, false, 0
end

local function Type(command)
    interface.step("/xpl " .. command)
    SlashCmdList.LEVELKIN(command)
    interface.wait(0.5)
end

--- Points at everything on the screen, and turns the wheel over it.
local function LookAround()
    interface.wait(1)
    interface.play("OnEnter")
    interface.wait(0.5)
    interface.play("OnLeave")
    for _, delta in ipairs({ -1, 1 }) do
        for _ = 1, WHEEL_TURNS do
            interface.play("OnMouseWheel", delta)
        end
    end
end

--- Jumps with the key, stays in the air for some seconds and lands.
local function Jump(seconds)
    JumpOrAscendStart()
    game.player.falling = true
    interface.wait(seconds)
    game.player.falling = false
    interface.wait(1)
end

local function Press(text)
    interface.click(assert(interface.find(text), "nothing to click says " .. text))
end

-- Every tab of the window, with each of its views if it has several.
local VIEWS = {
    { "OVERVIEW" },
    { "LEVELS" },
    { "ORIGIN", "SOURCES" },
    { "ORIGIN", "ZONES" },
    { "ORIGIN", "PREY" },
    { "ORIGIN", "RUNS" },
    { "STATS", "FIGURES" },
    { "STATS", "WHEN" },
    { "STATS", "RECORDS" },
    { "CHARACTERS", "CHARACTERS" },
    { "CHARACTERS", "FRIENDS" },
}

--- Opens a tab and, if it has several views, one of them.
local function OpenView(tab, view)
    local text = L["TAB_" .. tab]
    local function Find()
        return interface.findTab(text) or interface.find(text)
    end
    if not Find() then
        Type("")
    end
    interface.click(assert(Find(), "no tab says " .. text))
    if view then
        Press(L["PAGE_" .. view])
    end
end

--- Kills a creature in a fight that lasts a moment.
local function Kill(xp)
    local player = game.player
    game.fire("PLAYER_REGEN_DISABLED")
    interface.wait(1)
    game.fire("CHAT_MSG_COMBAT_XP_GAIN", _G.COMBATLOG_XPGAIN_FIRSTPERSON:format("Hogger", xp))
    player.xp = player.xp + xp
    if player.xp >= player.maxXP then
        player.xp, player.level = player.xp - player.maxXP, player.level + 1
        game.fire("PLAYER_LEVEL_UP", player.level, 10, 5, 0, 0, 1, 1, 1, 1)
    end
    game.fire("PLAYER_XP_UPDATE", "player")
    game.fire("PLAYER_REGEN_ENABLED")
    interface.wait(3)
end

--- Leaves a fight badly hurt, without killing anything.
local function Flee()
    game.fire("PLAYER_REGEN_DISABLED")
    game.player.health = 25
    interface.wait(1)
    game.player.health = 100
    game.fire("PLAYER_REGEN_ENABLED")
    interface.wait(5)
end

--- Kills a creature that gives no experience, as at the level cap.
local function KillWithoutExperience()
    game.fire("PLAYER_REGEN_DISABLED")
    interface.wait(1)
    game.fire("PARTY_KILL", "Player-1", "Creature-1")
    game.fire("PLAYER_REGEN_ENABLED")
    interface.wait(5)
end

--- Ends the encounter with a boss: `success` is 1 when it is beaten.
local function EndEncounter(success)
    game.fire("PLAYER_REGEN_DISABLED")
    interface.wait(1)
    game.fire("ENCOUNTER_END", 1, "Hogger", 1, 5, success)
    interface.wait(1)
    game.fire("PLAYER_REGEN_ENABLED")
    interface.wait(5)
end

--- Clicks the pet some times in a row, and leaves it until it is calm.
local function PokePet(times)
    for _ = 1, times do
        interface.click(_G.LevelkinPet)
        interface.wait(0.5)
    end
    interface.wait(PET_REST)
end

local function Travel(isInside)
    game.inInstance, game.instanceType = isInside, isInside and "party" or "none"
    game.fire("PLAYER_ENTERING_WORLD", false, false)
end

--- A friend tells of a death ("D") or a level ("L"), in a message of Core/Ranking/Protocol.lua.
local function HearFromFriend(kind, level, deaths)
    local message = "4;%s;Friend-Testrealm;MAGE;%d;500;%d;9000;1200;36000;150;40;2;85;60;30;5;0;5;%d"
    message = message:format(kind, level, deaths, time())
    game.fire("BN_CHAT_MSG_ADDON", RANKING_PREFIX, message, "WHISPER", FRIEND_ACCOUNT)
    interface.wait(1)
end

--------------------------------------------------------------------------------
-- The walk
--------------------------------------------------------------------------------

interface.step("login")
game.friends = { { id = FRIEND_ACCOUNT, name = "Friend", realm = "Testrealm" } }
game.fire("ADDON_LOADED", ADDON_NAME)
game.fire("PLAYER_LOGIN")
game.fire("PLAYER_ENTERING_WORLD", true, false)
interface.wait(10)
if visit.isFirst then
    interface.step("the other style, tried")
    Press(L["WELCOME_STYLE_minimal"])
    interface.wait(1)
    interface.step("the welcome, closed with Escape")
    interface.pressEscape()
    interface.wait(1)
    Type("welcome")
    interface.step("the card of a pet, pointed at")
    local card = interface.find(L["WELCOME_NAME_void"])
    card:GetScript("OnEnter")(card)
    interface.wait(3)
    card:GetScript("OnLeave")(card)
    interface.wait(1)
    interface.step("one pet, and then another")
    Press(L["WELCOME_NAME_murloc"])
    interface.wait(1)
    interface.putAt(interface.find(L["WELCOME_NAME_kitten"]).slot, KITTEN_LEFT)
    Press(L["WELCOME_NAME_kitten"])
    interface.wait(1)
    interface.step("the voice without a filter, ticked")
    Press(L["WELCOME_UNFILTERED"])
    interface.step("the language of the pet, chosen")
    Press("Français")
    interface.step("the welcome, with the unfiltered pet")
    Press(L["WELCOME_START"]:format(L["WELCOME_NAME_void"]))
    interface.wait(1)
    Type("welcome")
    assert(ns.settings.pet.locale == "frFR", "the language of the pet was not saved")
    interface.step("the language of the kitten, chosen")
    Press(ns.Locales.frFR.WELCOME_NAME_kitten)
    Press("Italiano")
    interface.step("the welcome, with no pet")
    Press(L["WELCOME_NAME_none"])
    Press(L["WELCOME_START_ALONE"])
    interface.wait(1)
    Type("welcome")
    interface.step("the welcome, in the other style")
    Press(L["WELCOME_STYLE_minimal"])
    Press(L["WELCOME_START_ALONE"])
    interface.wait(1)
    interface.step("the bar in the other style")
    assert(ns.settings.style == "minimal", "the style was not saved")
    interface.wait(2)
    Type("welcome")
    interface.step("the language of the game, for the pet")
    Press(L["WELCOME_STYLE_blizzard"])
    Press(L["WELCOME_NAME_murloc"])
    Press(L["WELCOME_LANGUAGE_GAME"])
    interface.step("the welcome, with the murloc")
    Press(L["WELCOME_START"]:format(L["WELCOME_NAME_murloc"]))
    interface.wait(1)
    ns.Preferences:Set("pet.harsh", false)
    Type("options")
    interface.setOption(L["OPT_RANK_SHARE"], true)
    interface.closeOptions()
end

Type("goal 12 5")
Type("goal session 300")
interface.step("experience")
game.player.rested = 300
game.fire("UPDATE_EXHAUSTION")
for _ = 1, 3 do
    Kill(120)
end
game.player.rested = 0
game.fire("UPDATE_EXHAUSTION")
Travel(true)
for _ = 1, 6 do
    Kill(500)
end
Travel(false)

interface.step("friend, with the pet")
HearFromFriend("D", 20, 4)
interface.wait(NOTICE_WAIT)
HearFromFriend("L", 21, 4)
Type("pet")
interface.step("friend, without the pet")
HearFromFriend("D", 21, 5)
interface.wait(NOTICE_WAIT)
HearFromFriend("L", 22, 5)
Type("pet")
Type("session")

interface.step("a death")
game.player.dead = true
game.fire("PLAYER_DEAD")
interface.wait(5)
game.player.dead = false
game.fire("PLAYER_ALIVE")
interface.wait(5)

interface.step("the pet, on the way")
game.player.moving = true
interface.wait(1)
game.player.speed = 14
interface.wait(1)
game.player.mounted, game.player.speed = true, 7
interface.wait(1)
Jump(0.8)
game.player.mounted, game.player.swimming = false, true
interface.wait(1)
game.player.breath = { left = 50, whole = 60 }
interface.wait(1)
game.player.breath = { left = 10, whole = 60 }
interface.wait(1)
game.player.moving, game.player.swimming, game.player.breath = false, false, nil
interface.step("the pet, in the air")
Jump(0.8)
Jump(3)
interface.step("the pet, in stealth")
game.player.stealthed, game.player.moving = true, true
interface.wait(1)
game.player.moving = false
interface.wait(1)
interface.step("the pet, in stealth and fast")
game.player.moving, game.player.speed = true, 14
interface.wait(1, 0.01) -- enough frames to see each of its drawings
game.player.moving, game.player.speed = false, 7
interface.wait(1)
interface.step("the pet, jumping in stealth")
Jump(0.8)
interface.step("the pet, out of stealth")
game.player.stealthed = false
interface.wait(1)
interface.step("the pet, against a boss")
EndEncounter(0)
interface.step("the pet, with a boss beaten")
EndEncounter(1)
interface.step("the pet, at its place")
interface.wait(1)

interface.step("the pet")
Flee()
KillWithoutExperience()
game.fire("ACHIEVEMENT_EARNED")
interface.wait(8)
game.fire("UNIT_SPELLCAST_CHANNEL_START", "player", nil, FISHING)
interface.wait(1)
game.fire("UNIT_SPELLCAST_CHANNEL_STOP", "player")
DoEmote("DANCE")
interface.wait(8)
Jump(0.8)
interface.wait(PET_REST)
PokePet(PET_PATIENCE)

interface.step("the bar, hidden under the pet")
ns.Bar:SetShown(false)
_G.LevelkinPet:GetScript("OnEnter")(_G.LevelkinPet)
_G.LevelkinPet:GetScript("OnLeave")(_G.LevelkinPet)
interface.step("the bar, as it was")
ns.Bar:SetShown(true)
interface.step("the pet, locked")
interface.rightClick(_G.LevelkinPet)
interface.wait(1)
interface.step("the pet, as it was")
interface.rightClick(_G.LevelkinPet)
interface.step("the pet, pointed at with the level cap")
local capOfTheGame = game.maxLevel
game.maxLevel = game.player.level
_G.LevelkinPet:GetScript("OnEnter")(_G.LevelkinPet)
_G.LevelkinPet:GetScript("OnLeave")(_G.LevelkinPet)
interface.step("the pet, with a right click at the level cap")
interface.rightClick(_G.LevelkinPet)
interface.step("the pet, with another right click at the level cap")
interface.rightClick(_G.LevelkinPet)
interface.step("the bar, locked at the level cap")
ns.Bar:SetLocked(true)
ns.Bar:SetLocked(false)
game.maxLevel = capOfTheGame
interface.step("the bar, twice as large")
ns.Preferences:Set("bar.scale", 2)
ns.Preferences:Set("bar.scale", 1)
if ns.settings.pet.enabled then
    interface.step("without the pet")
    ns.Pet:SetEnabled(false)
    interface.step("with the pet again")
    ns.Pet:SetEnabled(true)
end

interface.step("moving things")
interface.setEditMode(true)
interface.play("OnDragStart")
interface.play("OnDragStop")
interface.setEditMode(false)
for _, place in ipairs(VIEWS) do
    interface.step("open " .. table.concat(place, ", "))
    OpenView(unpack(place))
end
for _, place in ipairs(VIEWS) do
    interface.step(table.concat(place, ", "))
    OpenView(unpack(place))
    LookAround()
    interface.play("OnMouseUp")
    interface.clickAll()
    interface.wait(1)
    interface.closeOptions() -- a button of Friends opens them
end
if not visit.isFirst then
    ns.MainPanel:SetViewedKey(game.key)
    OpenView("OVERVIEW")
    interface.step("the progress of every day")
    interface.choose(L["RANGE_SESSION"], L["RANGE_ALL"])
    OpenView("LEVELS")
    interface.step("against another character")
    interface.choose(L["LEVELS_COMPARE_NONE"], "Other (20)")
    interface.wait(1)
    interface.play("OnMouseWheel", -1)
    interface.wait(1)
    interface.step("the details of a level")
    interface.pointAt("9")
    interface.pointAt(nil)
    interface.choose("Other (20)", L["LEVELS_COMPARE_NONE"])
    ns.MainPanel:SetViewedKey("Other-Testrealm")
    ns.settings.panel.sourcesScope = "level"
    interface.step("the sources of a level")
    OpenView("ORIGIN", "SOURCES")
    -- Each view with a text that only one of its rows has: the experience of Westfall, the kills of the wolves...
    for _, place in ipairs({ { "ZONES", "4,000" }, { "PREY", "15" }, { "RUNS", "Uldaman" } }) do
        local view, text = unpack(place)
        interface.step("another character, " .. view)
        OpenView("ORIGIN", view)
        interface.wait(1)
        interface.step("the details of a row, " .. view)
        interface.pointAt(text)
        interface.pointAt(nil)
    end
    interface.step("another character, FIGURES")
    OpenView("STATS", "FIGURES")
    interface.step("the first character again")
    ns.MainPanel:SetViewedKey(game.key)
    local usualSort = ns.settings.panel.rankingSort
    ns.settings.panel.rankingSort = "level" -- the friend is the first one
    for _, place in ipairs({ { "CHARACTERS", "150%" }, { "FRIENDS", ns.L["LEVEL_SHORT"]:format(22) } }) do
        local view, text = unpack(place)
        OpenView("CHARACTERS", view)
        interface.wait(1)
        interface.step("the details of a row, " .. view)
        interface.pointAt(text)
        interface.pointAt(nil)
    end
    ns.settings.panel.rankingSort = usualSort
end
OpenView("STATS", "RECORDS")
interface.pointAt(L["RECORD_KIND_bestRun"])
interface.pointAt(nil)
OpenView("STATS", "FIGURES")
interface.wait(1)
interface.step("from row to row")
for _, figure in ipairs({ "STATS_PLAYED", "STATS_LEVEL_SLOWEST" }) do
    interface.pointAt(L[figure])
    interface.wait(0.5)
end
interface.pointAt(nil)
interface.wait(1)
OpenView("CHARACTERS", not visit.isFirst and "CHARACTERS" or nil)
interface.wait(1)
interface.step("the wheel")
interface.play("OnMouseWheel", -1)
interface.wait(1)
interface.step("the wheel, back")
interface.play("OnMouseWheel", 1)
interface.wait(1)
interface.step("escape")
OpenView("OVERVIEW")
interface.wait(2)
interface.pressEscape()
interface.wait(1)
interface.step("open again")
SlashCmdList.LEVELKIN("")
interface.wait(1)

interface.step("the level")
local player, questXP = game.player, 250
local level, rested = player.level, player.rested
_G.C_QuestLog = {
    GetNumQuestLogEntries = function()
        return 1
    end,
    GetInfo = function()
        return { questID = 1 }
    end,
    ReadyForTurnIn = function()
        return true
    end,
}
function _G.GetQuestLogRewardXP()
    return questXP
end
player.rested = 300
game.fire("QUEST_ACCEPTED")
interface.wait(3)
local bar = _G.LevelkinBar
interface.step("the summary of the bar")
bar:GetScript("OnEnter")(bar)
interface.step("the summary of the bar, locked")
ns.Bar:SetLocked(true)
interface.step("the summary of the bar, as it was")
ns.Bar:SetLocked(false)
bar:GetScript("OnLeave")(bar)
interface.step("the summary in a tooltip that is not of the game")
ns.SummaryTooltip:Fill({
    AddLine = function(_, text)
        interface.record("foreign", text)
    end,
    AddDoubleLine = function(_, label, value)
        interface.record("foreign", label, value)
    end,
}, false)
interface.step("almost the next level")
questXP = 700
game.fire("QUEST_ACCEPTED")
Kill(300)
interface.step("the level cap")
player.level = game.maxLevel
interface.wait(3)
interface.step("the data broker, for who logs in at the level cap")
local title, feed = ns.title, ns.Broker.dataObject
ns.title = "Another" -- a name can only be given once
ns.Broker:OnLogin()
local capFeed = _G.LibStub("LibDataBroker-1.1"):GetDataObjectByName(ns.title)
interface.record("feed", capFeed and capFeed.text)
ns.title, ns.Broker.dataObject = title, feed
interface.step("the experience, turned off")
player.level = level
function _G.IsXPUserDisabled()
    return true
end
interface.wait(3)
_G.IsXPUserDisabled, _G.C_QuestLog, _G.GetQuestLogRewardXP = nil, nil, nil
player.rested = rested
game.fire("QUEST_ACCEPTED")
interface.wait(3)

interface.step("the whole account")
ns.settings.panel.statsScope = "account"
for _, place in ipairs({ { "STATS", "FIGURES" }, { "STATS", "WHEN" }, { "ORIGIN", "ZONES" }, { "ORIGIN", "PREY" } }) do
    OpenView(unpack(place))
    LookAround()
end
ns.settings.panel.statsScope = "character"
if not visit.isFirst then
    interface.step("another character")
    OpenView("CHARACTERS")
    if interface.find(L["PAGE_CHARACTERS"]) then -- without the friends there is nothing to choose
        Press(L["PAGE_CHARACTERS"])
    end
    Press("Other")
    OpenView("STATS", "FIGURES")
    OpenView("CHARACTERS")
    Press(L["CHAR_DELETE"])
    interface.accept()
end
Type("export")
Type("export runs")

interface.step("another language")
ns:SetLocale("esES")
LookAround()
interface.step("the pet, in the language of the addon")
PokePet(CALM_CLICKS)
interface.step("the pet, in a language of its own")
ns.settings.pet.locale = "enUS"
PokePet(CALM_CLICKS)
ns.settings.pet.locale = "auto"
interface.step("the pet, without a filter")
local usualSpecies = ns.settings.pet.species
ns.settings.pet.species, ns.settings.pet.harsh = "void", true
PokePet(CALM_CLICKS)
ns.settings.pet.species, ns.settings.pet.harsh = usualSpecies, false
ns:SetLocale("enUS")

interface.step("the pet, with the interface loaded again")
game.fire("PLAYER_ENTERING_WORLD", false, true)
interface.wait(RECENT_DEED)
local usualCheer, usualMaxLevel = ns.settings.pet.cheerSeconds, game.maxLevel
ns.settings.pet.cheer, ns.settings.pet.cheerSeconds = true, 20
interface.wait(CHEER_WAIT)
interface.step("the pet cheers, on a mount")
game.player.mounted = true
interface.wait(CHEER_WAIT)
game.player.mounted = false
interface.step("the pet cheers, in a dungeon")
game.inInstance, game.instanceType = true, "party"
interface.wait(CHEER_WAIT)
interface.step("the pet cheers, in a battleground")
game.instanceType = "pvp"
interface.wait(CHEER_WAIT)
interface.step("the pet cheers, in a delve at the level cap")
game.instanceType, game.maxLevel = "scenario", game.player.level
interface.wait(CHEER_WAIT)
game.inInstance, game.instanceType, game.maxLevel = false, "none", usualMaxLevel
ns.settings.pet.cheer, ns.settings.pet.cheerSeconds = false, usualCheer

interface.step("a click on the bar")
interface.click(_G.LevelkinBar)
interface.wait(1)
interface.click(_G.LevelkinBar)
interface.wait(1)

Type("config")
interface.closeOptions()
Type("options")
LookAround()
interface.clickAll()
interface.wait(1)
interface.clickAll() -- the second time leaves each one as it was
interface.closeOptions()
interface.wait(NOTICE_WAIT)
interface.step("three notices")
Type("notices")
interface.wait(2)
interface.step("a fourth notice, which waits")
ns.Goals:Alert("rested", "Rested", { id = "rested", title = "The fourth" })
interface.wait(1)
interface.step("a click on the first notice")
Press("Session goal reached")
interface.wait(1)
interface.step("the pointer on a notice")
interface.pointAt("The fourth")
interface.wait(12)
interface.step("the pointer, away")
interface.pointAt(nil)
interface.wait(1)
interface.wait(NOTICE_WAIT)
interface.step("the summary of a level")
ns.LevelUp:Demo()
interface.wait(2)
interface.step("notices with the summary")
ns.Notices:Demo()
interface.wait(2)
interface.step("the summary, twelve seconds later")
interface.wait(10)
for _, command in ipairs({ "levelup demo", "levelup", "pet demo", "friends", "goal", "goal clear", "help" }) do
    Type(command)
    LookAround()
end
interface.wait((#ns.Pet:GetStates() + 1) * PET_DEMO_STEP)
Type("log")
Type("debug")
Type("log clear")
Type("debug")
Type("amigos")
Type("not a command")
interface.step("the kitten")
ns.Pet:SetSpecies("kitten")
PokePet(CALM_CLICKS)
game.fire("ACHIEVEMENT_EARNED")
interface.wait(PET_REST)
_G.LevelkinPet:GetScript("OnEnter")(_G.LevelkinPet)
_G.LevelkinPet:GetScript("OnLeave")(_G.LevelkinPet)
interface.step("the kitten, in the air")
interface.withLuck(1, function() -- without a game with its ball, which sounds the same
    Jump(0.8)
    Jump(0.8)
end)
interface.step("the kitten, running")
game.player.moving, game.player.speed = true, 14
interface.wait(1)
game.player.moving, game.player.speed = false, 7
interface.wait(1)
interface.step("the kitten, in stealth")
game.player.stealthed = true
interface.wait(1)
game.player.stealthed = false
interface.wait(1)
interface.step("the kitten, in stealth and fast")
game.player.stealthed, game.player.moving, game.player.speed = true, true, 14
interface.wait(1)
game.player.stealthed, game.player.moving, game.player.speed = false, false, 7
interface.wait(1)
interface.step("the kitten, jumping in stealth")
game.player.stealthed = true
interface.wait(1)
Jump(0.8)
game.player.stealthed = false
interface.wait(1)
interface.step("the kitten, without air")
game.player.swimming, game.player.breath = true, { left = 10, whole = 60 }
interface.wait(1)
game.player.swimming, game.player.breath = false, nil
interface.step("the kitten, with too many clicks")
PokePet(PET_PATIENCE)
interface.step("the kitten, with a level")
ns.Pet:OnLevelUp(level)
interface.wait(PET_REST)
interface.step("the secrets of the kitten")
interface.withLuck(0, function()
    interface.wait(SECRET_WAIT)
    ns.PetState.afk = true
    interface.wait(SECRET_WAIT)
    ns.PetState.afk = false
end)
Type("secret")
interface.step("the demo of the kitten")
Type("pet demo")
interface.wait((#ns.Pet:GetStates() + 1) * PET_DEMO_STEP)
interface.step("a friend, with the kitten")
HearFromFriend("L", 23, 5)
interface.wait(NOTICE_WAIT)
ns.Pet:SetSpecies(usualSpecies)
for _, command in ipairs({ "hide", "show", "lock", "unlock", "reset", "" }) do
    Type(command)
end
interface.wait(20)
interface.step("the summary of a new character")
game.player.level = 1
ns.LevelUp:Demo()
interface.step("the summary of a level without zones")
game.player.level = ns.Compat.GetMaxLevel()
Type("levelup demo")
game.player.level = level

if interface.hasOptions() then
    interface.step("the options, as they were")
    Type("options")
    interface.step("the options, one by one")
    interface.changeAllOptions()
    interface.step("the options, changed")
    Type("options")
    interface.step("a dimmed button")
    interface.pressOption(L["OPT_RANK_OPEN"])
    interface.step("the options, by default")
    interface.resetOptions()
    Type("options")
    interface.step("a change out of the options")
    Type("lock")
    interface.step("a friend, with the options open")
    interface.setOption(L["OPT_RANK_SHARE"], true)
    HearFromFriend("D", 23, 6)
    local petPage = L["OPT_SECTION_PET"]
    if interface.hasOptions(petPage) then
        interface.step("the preview of the pet")
        interface.wait(PREVIEW_WAIT)
        interface.step("the preview of another pet")
        interface.setOption(L["OPT_PET_SPECIES"], L["PET_SPECIES_void"])
        interface.step("the options, with another pet")
        Type("options")
        interface.step("the buttons of the pet")
        interface.pressOption(L["OPT_RESET_POSITION"])
        interface.pressOption(L["OPT_PET_CHEER_TEST"])
        interface.setOption(L["OPT_PET_SHOW"], true)
        interface.pressOption(L["OPT_PET_CHEER_TEST"])
        interface.step("the animations of the pet")
        interface.pressOption(L["OPT_PET_DEMO"])
        interface.step("how often the pet cheers")
        interface.setOption(L["OPT_PET_CHEER"], true)
        interface.setOption(L["OPT_PET_CHEER_INTERVAL"], 1)
        Type("options")
        interface.step("the options, with a pet without words")
        interface.setOption(L["OPT_PET_SPECIES"], L["PET_SPECIES_kitten"])
        Type("options")
    end
    interface.step("the options, in another language")
    interface.setOption(L["OPT_LANGUAGE"], "Español")
    interface.step("the options, in the language of before")
    interface.setOption("Language", "English")
    interface.step("the options, reloaded")
    interface.setOption("Language", "Español")
    interface.accept()
    interface.setOption("Language", "English")
    interface.step("the data, exported")
    interface.pressOption(L["OPT_EXPORT"])
    interface.pressEscape()
    interface.step("only the options, exported")
    interface.setOption(L["OPT_EXPORT_WHAT"], L["OPT_EXPORT_settings"])
    interface.pressOption(L["OPT_EXPORT"])
    interface.pressEscape()
    local text = assert(ns.Transfer:Export(ns.db.characters, true))
    interface.step("a text of something else, pasted")
    interface.pressOption(L["OPT_IMPORT"])
    interface.paste("hello")
    interface.step("a part of a text, pasted")
    interface.paste(text:sub(1, -10))
    interface.step("a text of another game, pasted")
    interface.paste((text:gsub(":%a+:", ":classic:", 1)))
    interface.step("nothing of it, imported")
    Press(L["OPT_IMPORT_BUTTON"])
    interface.step("its options, imported")
    Press(L["TRANSFER_OPTIONS"])
    Press(L["OPT_IMPORT_BUTTON"])
    interface.accept()
    interface.step("only options, imported")
    interface.pressOption(L["OPT_IMPORT"])
    interface.paste(ns.Transfer:Export({}, true))
    Press(L["OPT_IMPORT_BUTTON"])
    interface.accept()
    if not visit.isFirst then
        ns.Database:DeleteCharacter("Alt 1-Testrealm")
        interface.step("a text with a character that is not here, pasted")
        interface.pressOption(L["OPT_IMPORT"])
        interface.paste(text)
        LookAround()
        Press(L["OPT_IMPORT_BUTTON"])
        assert(ns.db.characters["Alt 1-Testrealm"], "the character was not brought")
    end
    interface.step("a character of a text, in place of the one here")
    interface.pressOption(L["OPT_IMPORT"])
    interface.paste(text)
    Press(L["TRANSFER_REPLACE"])
    Press(L["OPT_IMPORT_BUTTON"])
    interface.accept()
    interface.step("everything, deleted")
    interface.pressOption(L["OPT_RESET_ALL"])
    interface.accept()
    interface.wait(1)
end
if visit.isFirst then
    Type("welcome")
    interface.step("the other style, late")
    Press(L["WELCOME_STYLE_minimal"])
    interface.step("the late style, chosen")
    Press(L["WELCOME_NAME_none"])
    Press(L["WELCOME_START_ALONE"])
end
game.fire("PLAYER_LOGOUT")

return table.concat(interface.calls, "\n"), table.concat(game.takeErrors(), "\n")
