--[[----------------------------------------------------------------------------
    Levelkin - Transfer: how much the data takes
    An addon cannot read its own file, so it goes through what it has in memory
    and counts the letters that the game will write. It is close, not exact.
------------------------------------------------------------------------------]]

local _, ns = ...

local Transfer = ns.Transfer

-- What the game writes around each thing: ["key"] = value, and a line for each one, which in Windows ends in two
-- letters.
local QUOTES = #[[""]]
local KEY = #"[] = "
local END_OF_LINE = #",\r\n"
local BRACES = #"{\r\n}"

local function MeasureOne(value)
    return #tostring(value) + (type(value) == "string" and QUOTES or 0)
end

--- The letters that a value takes in the file. The ones of a list go without their keys.
local function Measure(value)
    if type(value) ~= "table" then
        return MeasureOne(value)
    end
    local size, count = BRACES, #value
    for key, child in pairs(value) do
        local isListed = type(key) == "number" and key >= 1 and key <= count
        size = size + Measure(child) + END_OF_LINE + (isListed and 0 or KEY + MeasureOne(key))
    end
    return size
end

--- How much is saved, in bytes. It goes through all of it, so it is for when the player asks.
--- @return number total
--- @return table characters the largest first: { { key, record, size } }
--- @return number rest what is not of a character: the options, the records, the friends and the log
function Transfer:GetSizes()
    local total = Measure(ns.db)
    local characters, rest = {}, total
    for key, record in pairs(ns.db.characters) do
        local size = Measure(record)
        characters[#characters + 1] = { key = key, record = record, size = size }
        rest = rest - size
    end
    table.sort(characters, function(first, second)
        if first.size ~= second.size then
            return first.size > second.size
        end
        return first.key < second.key
    end)
    return total, characters, rest
end
