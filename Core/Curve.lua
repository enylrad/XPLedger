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
