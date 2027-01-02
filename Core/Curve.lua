--[[----------------------------------------------------------------------------
    XPLedger - Curve
    Turns the points of a graph into the ones of a smooth line. A point is a
    table with its x and its y, in pixels. UI/Graph.lua draws what comes out.
------------------------------------------------------------------------------]]

local _, ns = ...

local Curve = {}
ns.Curve = Curve

local STEP = 3 -- pixels between two points of a curve: short enough to look round
local MAX_STEPS = 12 -- between two points that were given
local STRAIGHT = 0.01 -- a turn smaller than this does not show

--- Returns how far a point is from the line between two others.
local function DistanceToLine(point, from, to)
    local x, y = to.x - from.x, to.y - from.y
    local length = math.sqrt(x * x + y * y)
    if length == 0 then
        return math.sqrt((point.x - from.x) ^ 2 + (point.y - from.y) ^ 2)
    end
    return math.abs(x * (point.y - from.y) - y * (point.x - from.x)) / length
end

--- Adds to `kept` the points after `first`, up to `last`, without which the line would change more than `tolerance`.
local function KeepBends(points, first, last, tolerance, kept)
    local farthest, distance = nil, tolerance
    for i = first + 1, last - 1 do
        local own = DistanceToLine(points[i], points[first], points[last])
        if own > distance then
            farthest, distance = i, own
        end
    end
    if farthest then
        KeepBends(points, first, farthest, tolerance, kept)
        KeepBends(points, farthest, last, tolerance, kept)
    else
        kept[#kept + 1] = points[last]
    end
end

--- Returns the points that give a line its shape: the ends and the bends. The others are at most `tolerance` pixels
--- away from the line that is left.
function Curve.Simplify(points, tolerance)
    local kept = { points[1] }
    if #points > 1 then
        KeepBends(points, 1, #points, tolerance, kept)
    end
    return kept
end

--- Returns the height of a line at `x`, and the point to go on looking from for an `x` further on.
local function HeightAt(points, x, index)
    while index < #points - 1 and points[index + 1].x < x do
        index = index + 1
    end
    local from, to = points[index], points[index + 1]
    if not to or to.x <= from.x then
        return (to or from).y, index
    end
    return from.y + (to.y - from.y) * ns.Clamp((x - from.x) / (to.x - from.x), 0, 1), index
end

--- Returns a line with the trend of the one given: each height is the mean of the ones up to `radius` pixels away, and
--- the closest count more. So the steps that are narrower than it are gone: playing and resting by turns is a climb,
--- and not a staircase. It starts and ends where the line does, and what only grows is never seen to fall.
function Curve.Soften(points, radius)
    local first, last = points[1], points[#points]
    local width = #points > 1 and last.x - first.x or 0
    if width <= 0 then
        return points
    end

    local count = math.ceil(width / STEP)
    local step = width / count
    local heights, index = { [0] = first.y }, 1
    for i = 1, count - 1 do
        heights[i], index = HeightAt(points, first.x + i * step, index)
    end
    heights[count] = last.y

    -- Past an end the line goes on as it came, turned around that end: this is what keeps the end in its place.
    local function GetHeight(i)
        if i < 0 then
            return 2 * first.y - heights[math.min(count, -i)]
        elseif i > count then
            return 2 * last.y - heights[math.max(0, 2 * count - i)]
        end
        return heights[i]
    end

    local reach = math.max(1, ns.Round(radius / step))
    local result = {}
    for i = 0, count do
        local sum, weights = 0, 0
        for offset = -reach, reach do
            local weight = 1 + math.cos(math.pi * offset / (reach + 1))
            sum, weights = sum + weight * GetHeight(i + offset), weights + weight
        end
        result[i + 1] = { x = first.x + i * step, y = sum / weights }
    end
    return result
end

--- Moves each point up or down to a line. Both go from left to right.
function Curve.MoveTo(points, line)
    local index = 1
    for _, point in ipairs(points) do
        point.y, index = HeightAt(line, point.x, index)
    end
end

--- Returns how fast a coordinate changes at a point, from how fast it does before and after it. It is 0 where the line
--- turns back or stops, so that the curve never goes past its points.
local function Slope(before, after)
    if before * after <= 0 then
        return 0
    end
    return 2 * before * after / (before + after)
end

--- Returns a coordinate at `part` (0 to 1) of the way between two points, with its slope at each one.
local function Between(from, to, slopeFrom, slopeTo, length, part)
    local square, cube = part * part, part * part * part
    return (2 * cube - 3 * square + 1) * from
        + (cube - 2 * square + part) * length * slopeFrom
        + (3 * square - 2 * cube) * to
        + (cube - square) * length * slopeTo
end

--- Returns the points of a curve that goes through all the ones given, in order. Between two of them it never goes back
--- nor past them, so what only grows is never seen to fall.
function Curve.Smooth(points)
    local lengths, across, up = {}, {}, {} -- of each segment: its length, and how much of it goes each way
    for i = 1, #points - 1 do
        local x, y = points[i + 1].x - points[i].x, points[i + 1].y - points[i].y
        local length = math.sqrt(x * x + y * y)
        lengths[i] = length
        across[i], up[i] = length > 0 and x / length or 0, length > 0 and y / length or 0
    end

    local result = { points[1] }
    for i = 1, #points - 1 do
        local from, to, length = points[i], points[i + 1], lengths[i]
        local xFrom = Slope(across[i - 1] or across[i], across[i])
        local yFrom = Slope(up[i - 1] or up[i], up[i])
        local xTo = Slope(across[i], across[i + 1] or across[i])
        local yTo = Slope(up[i], up[i + 1] or up[i])
        local turn = math.abs(xFrom * yTo - yFrom * xTo)
            + math.abs(xFrom * up[i] - yFrom * across[i])
            + math.abs(xTo * up[i] - yTo * across[i])
        local steps = turn < STRAIGHT and 1 or ns.Clamp(math.ceil(length / STEP), 1, MAX_STEPS)
        for step = 1, steps - 1 do
            result[#result + 1] = {
                x = Between(from.x, to.x, xFrom, xTo, length, step / steps),
                y = Between(from.y, to.y, yFrom, yTo, length, step / steps),
            }
        end
        result[#result + 1] = to
    end
    return result
end
