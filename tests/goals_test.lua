local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

--- Remembers what the interface is asked to show.
local function ListenToAlerts(ns)
    local alerts = {}
    ns:RegisterMessage("XPL_ALERT", function(_, message)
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
