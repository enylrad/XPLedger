local suite = ...
local test, equal = suite.test, suite.equal

local function Points(...)
    local points = {}
    for i, pair in ipairs({ ... }) do
        points[i] = { x = pair[1], y = pair[2] }
    end
    return points
end

local function Has(points, wanted)
    for _, point in ipairs(points) do
        if point.x == wanted.x and point.y == wanted.y then
            return true
        end
    end
    return false
end

--- Checks that no point is before or under the last one.
local function CheckItOnlyGrows(points)
    for i = 2, #points do
        equal(points[i].x >= points[i - 1].x, true, "x at " .. i)
        equal(points[i].y >= points[i - 1].y, true, "y at " .. i)
    end
end

--- Returns the sharpest turn of a line, in degrees.
local function SharpestTurn(points)
    local sharpest = 0
    for i = 2, #points - 1 do
        local before = math.atan2(points[i].y - points[i - 1].y, points[i].x - points[i - 1].x)
        local after = math.atan2(points[i + 1].y - points[i].y, points[i + 1].x - points[i].x)
        sharpest = math.max(sharpest, math.abs(math.deg(after - before)))
    end
    return sharpest
end

test("a curve goes through its points, and its corners are gone", function()
    local Curve = suite.load().Curve
    local points = Points({ 0, 0 }, { 30, 0 }, { 60, 30 }, { 90, 40 })
    local curve = Curve.Smooth(points)
    for _, point in ipairs(points) do
        equal(Has(curve, point), true)
    end
    equal(SharpestTurn(points) > 40, true)
    equal(SharpestTurn(curve) < 20, true)
end)

test("a curve never falls nor goes back where its points do not", function()
    local Curve = suite.load().Curve
    CheckItOnlyGrows(Curve.Smooth(Points({ 0, 0 }, { 5, 40 }, { 80, 41 }, { 81, 90 }, { 81, 120 }, { 200, 120 })))
end)

test("a time without experience stays flat", function()
    local Curve = suite.load().Curve
    for _, point in ipairs(Curve.Smooth(Points({ 0, 0 }, { 20, 10 }, { 90, 10 }, { 110, 30 }))) do
        if point.x >= 20 and point.x <= 90 then
            equal(point.y, 10)
        end
    end
end)

test("a straight line needs no more points, and neither does a line without any length", function()
    local Curve = suite.load().Curve
    equal(Curve.Smooth(Points({ 0, 0 }, { 100, 50 })), Points({ 0, 0 }, { 100, 50 }))
    equal(Curve.Smooth(Points({ 0, 0 }, { 50, 25 }, { 100, 50 })), Points({ 0, 0 }, { 50, 25 }, { 100, 50 }))
    equal(Curve.Smooth(Points({ 7, 7 }, { 7, 7 })), Points({ 7, 7 }, { 7, 7 }))
    equal(Curve.Smooth(Points({ 7, 7 })), Points({ 7, 7 }))
end)

test("the points that do not change the shape of a line are left out", function()
    local Curve = suite.load().Curve
    local points = Points({ 0, 0 }, { 10, 0.5 }, { 20, 0 }, { 30, 10 }, { 40, 20.5 }, { 50, 30 })
    equal(Curve.Simplify(points, 1), Points({ 0, 0 }, { 20, 0 }, { 50, 30 }))
    equal(Curve.Simplify(Points({ 3, 3 }), 1), Points({ 3, 3 }))
end)

--- Returns a climb of ten days: up while playing, and flat for the rest of the day.
local function Staircase()
    local pairs = {}
    for day = 0, 9 do
        pairs[#pairs + 1] = { day * 10, day * 8 }
        pairs[#pairs + 1] = { day * 10 + 2, day * 8 + 8 }
    end
    pairs[#pairs + 1] = { 100, 80 }
    return Points(unpack(pairs))
end

test("the steps of the days are gone from a softened line", function()
    local Curve = suite.load().Curve
    local stairs = Staircase()
    local soft = Curve.Soften(stairs, 12)
    equal(SharpestTurn(Curve.Smooth(stairs)) > 20, true)
    equal(SharpestTurn(soft) < 10, true)
    CheckItOnlyGrows(soft)
end)

test("a softened line starts and ends where its points do", function()
    local Curve = suite.load().Curve
    local soft = Curve.Soften(Staircase(), 12)
    equal(math.abs(soft[1].x) + math.abs(soft[1].y) < 0.001, true)
    equal(math.abs(soft[#soft].x - 100) + math.abs(soft[#soft].y - 80) < 0.001, true)
end)

test("a softened line stays flat in a long time without experience", function()
    local Curve = suite.load().Curve
    for _, point in ipairs(Curve.Soften(Points({ 0, 0 }, { 20, 50 }, { 200, 50 }, { 210, 60 }), 12)) do
        if point.x >= 35 and point.x <= 185 then
            equal(math.abs(point.y - 50) < 0.001, true, "y at " .. point.x)
        end
    end
end)

test("a line without any width is left as it is", function()
    local Curve = suite.load().Curve
    equal(Curve.Soften(Points({ 7, 7 }), 12), Points({ 7, 7 }))
    equal(Curve.Soften(Points({ 7, 7 }, { 7, 9 }), 12), Points({ 7, 7 }, { 7, 9 }))
end)

test("points are moved up or down to a line", function()
    local Curve = suite.load().Curve
    local points = Points({ 0, 9 }, { 5, 0 }, { 15, 0 }, { 20, 0 })
    Curve.MoveTo(points, Points({ 0, 0 }, { 10, 10 }, { 20, 30 }))
    equal(points, Points({ 0, 0 }, { 5, 5 }, { 15, 20 }, { 20, 30 }))
end)
