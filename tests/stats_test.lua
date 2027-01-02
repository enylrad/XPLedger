local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local MAX_MOBS = 300
local MAX_ZONES = 150

local function Count(map)
    local count = 0
    for _ in pairs(map) do
        count = count + 1
    end
    return count
end

--- Logs in a character whose saved statistics are `stats`.
local function LoginWithStats(stats)
    return suite.login({
        characters = { ["Tester-Testrealm"] = { guid = "Player-1234-00000001", realm = "Testrealm", stats = stats } },
    })
end

local function Kill(ns, mobName, zone)
    ns:SendMessage(ns.MESSAGES.XP_GAINED, {
        amount = 10,
        action = 10,
        level = 10,
        time = _G.time(),
        rested = 0,
        context = "world",
        source = "mob",
        mobName = mobName,
        zone = zone,
    })
end

test("a new creature is counted when the list is full, in place of the least killed", function()
    local mobs = {}
    for i = 1, MAX_MOBS do
        mobs["Mob " .. i] = { kills = i + 4, xp = 100 }
    end
    local ns = LoginWithStats({ mobs = mobs })
    Kill(ns, "Hogger")
    Kill(ns, "Hogger")
    equal(ns.char.stats.mobs["Hogger"], { kills = 2, xp = 20 })
    equal(ns.char.stats.mobs["Mob 1"], nil, "the least killed")
    equal(ns.char.stats.mobs["Mob 2"], { kills = 6, xp = 100 }, "the next one")
    equal(Count(ns.char.stats.mobs), MAX_MOBS)
end)

test("a new zone is counted when the list is full, in place of the one with the least experience", function()
    local zones = {}
    for i = 1, MAX_ZONES do
        zones["Zone " .. i] = { xp = 1000 + i, kills = 0, quests = 0, active = 0 }
    end
    local ns = LoginWithStats({ zones = zones })
    Kill(ns, "Hogger", "Elwynn Forest")
    equal(ns.char.stats.zones["Elwynn Forest"], { xp = 10, kills = 1, quests = 0, active = 0 })
    equal(ns.char.stats.zones["Zone 1"], nil, "the one with the least experience")
    equal(Count(ns.char.stats.zones), MAX_ZONES)
end)

test("nothing is dropped while there is room", function()
    local mobs = {}
    for i = 1, MAX_MOBS - 1 do
        mobs["Mob " .. i] = { kills = 1, xp = 10 }
    end
    local ns = LoginWithStats({ mobs = mobs })
    Kill(ns, "Hogger")
    equal(Count(ns.char.stats.mobs), MAX_MOBS)
end)

test("the time in a zone counts up to five minutes between two gains", function()
    local ns = suite.login()
    local function ActiveAfter(seconds)
        game.advance(seconds)
        Kill(ns, "Hogger", "Elwynn Forest")
        return ns.char.stats.zones["Elwynn Forest"].active
    end
    equal(ActiveAfter(0), 0, "the first gain")
    equal(ActiveAfter(60), 60, "a minute later")
    equal(ActiveAfter(3600), 360, "an hour later")
    game.now = game.now - 7200
    equal(ActiveAfter(0), 360, "with the clock of the computer set back")
end)

test("only the fifteen best rewarded quests are kept, the best one first", function()
    local ns = suite.login()
    for id = 1, 17 do
        ns:SendMessage(ns.MESSAGES.XP_GAINED, {
            amount = id * 10,
            action = id * 10,
            level = 10,
            time = _G.time(),
            rested = 0,
            context = "world",
            source = "quest",
            questID = id,
        })
    end
    local quests = ns.char.stats.quests
    equal({ #quests, quests[1].id, quests[15].id }, { 15, 17, 3 })
end)

test("the share and the pace are of the experience since the statistics are kept", function()
    local ns = LoginWithStats({
        weekday = { [1] = { xp = 3000, active = 1800 }, [5] = { xp = 1000, active = 1800 } },
    })
    local data = ns.Stats:Collect(ns.charKey)
    equal({ data.timedXP, data.timedRate, ns.Stats.GetShare(data, 1000) }, { 4000, 4000, 0.25 })
end)

test("there is no share and no pace without experience", function()
    local ns = suite.login()
    local data = ns.Stats:Collect(ns.charKey)
    equal({ data.timedXP, data.timedRate, ns.Stats.GetShare(data, 0) }, { 0 })
end)
