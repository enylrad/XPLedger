local suite = ...
local test, equal = suite.test, suite.equal

local HOUR = 3600

local function Summary(rate)
    return { startedAt = 0, endedAt = HOUR, active = HOUR, xp = rate, levels = 0, rate = rate, runs = 0 }
end

test("a session says how its rate compares with the last one, in the color of a rise or a fall", function()
    local ns = suite.login()
    ns.Sessions.changeColors = { better = "<up>", worse = "<down>" }
    local rise = "<up>" .. ns.L["SESSION_VS_LAST"]:format(50) .. "|r"
    local fall = "<down>" .. ns.L["SESSION_VS_LAST"]:format(-25) .. "|r"
    equal(ns.Sessions:Format(Summary(1500), Summary(1000)):find(rise, 1, true) ~= nil, true)
    equal(ns.Sessions:Format(Summary(750), Summary(1000)):find(fall, 1, true) ~= nil, true)
end)

test("the first session is not compared with anything", function()
    local ns = suite.login()
    ns.Sessions.changeColors = { better = "<up>", worse = "<down>" }
    local text = ns.Sessions:Format(Summary(1500))
    equal({ text:find("<up>", 1, true), text:find("<down>", 1, true) }, {})
end)
