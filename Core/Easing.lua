--[[----------------------------------------------------------------------------
    XPLedger - Easing
    How much of a motion is done at each moment. UI/Motion.lua moves what is seen
    with it.
------------------------------------------------------------------------------]]

local _, ns = ...

local Easing = {}
ns.Easing = Easing

local POWER = 3

--- Starts fast and ends slowly. `part` is the time that went by, from 0 to 1, and may go past either end.
function Easing.Out(part)
    return 1 - (1 - ns.Clamp(part, 0, 1)) ^ POWER
end

--- Returns the `part` that Easing.Out turns into `value`, to go on from there.
function Easing.OutAt(value)
    return 1 - (1 - ns.Clamp(value, 0, 1)) ^ (1 / POWER)
end

--- Returns how much of what is left is covered in a frame by something that follows a goal. `ease` is how long it takes
--- to cover most of it (63 %), whatever the frames of the client.
function Easing.Approach(elapsed, ease)
    return 1 - math.exp(-elapsed / ease)
end

--- Returns the time of its own motion, from 0 to 1, of the number `turn` of several things that move one after another.
--- Each one takes `time`, and the last one starts less than `spread` after the first.
function Easing.Turn(age, turn, turns, time, spread)
    return ns.Clamp((age - (turn - 1) * spread / turns) / time, 0, 1)
end
