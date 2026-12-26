local suite = ...
local test, equal = suite.test, suite.equal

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
    ns:SendMessage("XPL_XP_GAINED", {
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
