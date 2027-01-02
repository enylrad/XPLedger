local suite = ...
local test, equal = suite.test, suite.equal

test("what a character takes is what the game writes for it", function()
    local ns = suite.load()
    ns.db = { schema = 4, characters = { ["A-B"] = { level = 12, v = { 1, 2.5 }, name = "A" } } }
    local written = table.concat({
        "{",
        '["level"] = 12,',
        '["v"] = {',
        "1,",
        "2.5,",
        "},",
        '["name"] = "A",',
        "}",
    }, "\r\n")
    local _, characters = ns.Transfer:GetSizes()
    equal({ characters[1].key, characters[1].size }, { "A-B", #written })
end)

test("the sizes start with the largest character, and add up", function()
    local ns = suite.load()
    ns.db = {
        characters = {
            ["Nerwen-Testrealm"] = { name = "Nerwen", level = 1 },
            ["Brumel-Testrealm"] = { name = "Brumel", level = 12, samples = { t = { 1, 2 }, v = { 11, 11.5 } } },
        },
        records = {},
    }
    local total, characters, rest = ns.Transfer:GetSizes()
    equal({ characters[1].key, characters[2].key }, { "Brumel-Testrealm", "Nerwen-Testrealm" })
    equal(rest + characters[1].size + characters[2].size, total)
    equal(rest > 0, true)
end)
