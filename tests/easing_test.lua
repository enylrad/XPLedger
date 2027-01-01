local suite = ...
local test, equal = suite.test, suite.equal

local function Rounded(value)
    return math.floor(value * 1000 + 0.5) / 1000
end

test("a motion starts fast, ends slowly and stays inside its ends", function()
    local Easing = suite.load().Easing
    equal(Easing.Out(0), 0)
    equal(Easing.Out(0.5), 0.875)
    equal(Easing.Out(1), 1)
    equal(Easing.Out(-1), 0, "before it starts")
    equal(Easing.Out(7), 1, "after it ends")
end)

test("a motion can go on from where another one was", function()
    local Easing = suite.load().Easing
    equal(Rounded(Easing.OutAt(0.875)), 0.5)
    equal(Easing.OutAt(0), 0)
    equal(Easing.OutAt(1), 1)
end)

test("what follows a goal gets as far with many short frames as with a long one", function()
    local Easing = suite.load().Easing
    equal(Easing.Approach(0, 0.04), 0, "no time, no motion")
    equal(Rounded(Easing.Approach(0.04, 0.04)), 0.632)
    local left = 1
    for _ = 1, 4 do
        left = left * (1 - Easing.Approach(0.01, 0.04))
    end
    equal(Rounded(1 - left), 0.632)
end)

test("things that move one after another start in turn, and all of them end", function()
    local Easing = suite.load().Easing
    equal(Easing.Turn(0.1, 1, 2, 0.2, 0.1), 0.5, "the first one is halfway")
    equal(Rounded(Easing.Turn(0.1, 2, 2, 0.2, 0.1)), 0.25, "the second one started later")
    equal(Easing.Turn(0, 2, 2, 0.2, 0.1), 0, "it has not started")
    equal(Easing.Turn(0.3, 2, 2, 0.2, 0.1), 1)
end)
