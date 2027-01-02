local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

--- Remembers what the interface is asked to show.
local function ListenToAlerts(ns)
    local alerts = {}
    ns:RegisterMessage(ns.MESSAGES.ALERT, function(_, message)
        alerts[#alerts + 1] = message
    end)
    return alerts
end

test("reaching the level goal is written in the chat and told to the interface, once", function()
    local ns = suite.login()
    local alerts = ListenToAlerts(ns)
    ns.char.goal = { level = 20 }
    game.chat = {}
    ns.Goals:OnLevelUp(18, 19)
    equal(alerts, {}, "not there yet")
    ns.Goals:OnLevelUp(19, 20)
    ns.Goals:OnLevelUp(20, 21)
    equal(alerts, { ns.L["ALERT_LEVEL_GOAL"]:format(20) })
    equal(#game.chat, 1)
end)

test("an alert that is turned off is not shown anywhere", function()
    local ns = suite.login({ settings = { alerts = { goals = false } } })
    local alerts = ListenToAlerts(ns)
    game.chat = {}
    ns.Goals:Alert("goals", "Goal")
    ns.Goals:Alert("records", "Record")
    equal(alerts, { "Record" })
    equal(#game.chat, 1)
end)

test("a record that is beaten is told, and the first one is not", function()
    local ns = suite.login()
    local alerts = ListenToAlerts(ns)
    ns.Records:CheckRun({ name = "First", startedAt = 0, endedAt = 1800, xp = 300 })
    equal(alerts, {}, "the first one")
    ns.Records:CheckRun({ name = "Worse", startedAt = 0, endedAt = 1800, xp = 200 })
    equal(alerts, {}, "a worse one")
    ns.Records:CheckRun({ name = "Better", startedAt = 0, endedAt = 1800, xp = 400 })
    equal(alerts, { "New record: Better at 800 XP per hour (previous best 600)." })
end)

local DAY = 86400

--- A character that was at 10.0 when it set a goal, two days ago, and is halfway now.
local function RecordWithGoal(goal)
    goal.setAt = game.now - 2 * DAY
    return {
        level = 12,
        goal = goal,
        samples = { t = { game.now - 3 * DAY, game.now - DAY, game.now }, v = { 10, 11, 12.5 } },
    }
end

test("a level goal counts from where the character was when it was set", function()
    local ns = suite.login()
    local projection = ns.Goals:GetProjection(RecordWithGoal({ level = 15 }))
    equal(projection.levelsLeft, 2.5)
    equal(projection.share, 0.5)
    equal(projection.arrivesAt, game.now + 2 * DAY, "the other half takes as long as the first one")
end)

test("the day of a level goal is not guessed in its first day, nor without any progress", function()
    local ns = suite.login()
    local record = RecordWithGoal({ level = 15 })
    record.goal.setAt = game.now - DAY / 2
    equal(ns.Goals:GetProjection(record).arrivesAt, nil)
    record = RecordWithGoal({ level = 15 })
    record.samples = { t = { game.now - 3 * DAY }, v = { 12 } }
    local projection = ns.Goals:GetProjection(record)
    equal(projection.share, 0)
    equal(projection.arrivesAt, nil)
end)

test("a level goal without any sample has no share", function()
    local ns = suite.login()
    local projection = ns.Goals:GetProjection({ level = 12, goal = { level = 15, setAt = game.now } })
    equal(projection.levelsLeft, 3)
    equal(projection.share, nil)
end)

test("the session goal tells how far it is, and nothing when it is off", function()
    local ns = suite.login()
    equal(ns.Goals:GetSessionProjection(), nil)
    ns.Goals:SetSessionGoal(400)
    equal(ns.Goals:GetSessionProjection(), { target = 400, xp = 0, share = 0 })
    ns.Tracker:GetSession().xp = 100
    equal(ns.Goals:GetSessionProjection().share, 0.25)
    ns.Tracker:GetSession().xp = 500
    equal(ns.Goals:GetSessionProjection().share, 1, "past the goal")
end)

test("the fastest levels start with the highest one", function()
    local ns = suite.login()
    ns.db.records.levels = { [8] = { value = 800, key = "a", at = 1 }, [11] = { value = 950, key = "b", at = 2 } }
    local levels = {}
    for i, entry in ipairs(ns.Records:GetLevelRecords()) do
        levels[i] = entry.level
    end
    equal(levels, { 11, 8 })
end)
