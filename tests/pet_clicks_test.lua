local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local QUICK, SLOW, LONG = 1, 3, 4 -- seconds between two clicks: in a streak, out of it, and enough to calm down

--- Clicks the pet of a new addon some times in a row. Returns what counts the clicks, and the last answer.
local function Click(times)
    local clicks = suite.load().PetClicks
    local step
    for _ = 1, times do
        game.advance(QUICK)
        step = clicks:Count()
    end
    return clicks, step
end

test("the pet takes three clicks in a row, and each one more annoys it", function()
    local clicks, step = Click(3)
    equal(step, 0)
    equal(clicks:Count(), 1)
    equal(clicks:Count(), 2)
end)

test("clicks without hurry never annoy it", function()
    local clicks = Click(3)
    for _ = 1, 10 do
        game.advance(SLOW)
        equal(clicks:Count(), 0)
    end
end)

test("once it is annoyed the slow ones count too, until it is left alone", function()
    local clicks, step = Click(4)
    equal(step, 1)
    game.advance(SLOW)
    equal(clicks:Count(), 2)
    game.advance(LONG)
    equal(clicks:Count(), 0)
end)

test("it forgets the clicks at once when it is told to", function()
    local clicks = Click(6)
    clicks:Reset()
    equal(clicks:Count(), 0)
end)

test("the kitten gives up after sixteen clicks in a row, and the others when they have said all their lines", function()
    local function CountClicks(species, lines)
        local clicks, count = suite.load().PetClicks, 1
        while not clicks:IsFedUp(species, clicks:Count(), lines) do
            count = count + 1
        end
        return count
    end
    equal(CountClicks("kitten", 0), 16)
    equal(CountClicks("void", 10), 14)
end)

test("the kitten swats, then turns its back and ends up in its box", function()
    local clicks = suite.load().PetClicks
    local function GetReactions(species)
        local reactions = {}
        for step = 0, 9 do
            reactions[#reactions + 1] = clicks:GetReaction(species, step)
        end
        return table.concat(reactions, " ")
    end
    equal(GetReactions("kitten"), "poke swat swat swat swat turn turn turn box box")
    equal(clicks:GetReaction("kitten", 100), "box")
    equal(GetReactions("murloc"), "poke" .. (" annoyed"):rep(9))
end)
