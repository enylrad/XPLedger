local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

test("a number above zero is what the game knows, and nothing else is", function()
    local SECRET = 7 -- stands for a value that raises an error on any use
    _G.issecretvalue = function(value)
        return value == SECRET
    end
    local ns = suite.load()
    equal({ ns.PositiveNumber(12), ns.PositiveNumber(0.5) }, { 12, 0.5 })
    for _, value in ipairs({ 0, -1, "12", SECRET, false }) do
        equal(ns.PositiveNumber(value), nil, tostring(value))
    end
    equal(ns.PositiveNumber(nil), nil)
end)

test("numbers are shortened from a thousand on", function()
    local ns = suite.load()
    equal(ns.FormatNumber(nil), "0")
    equal(ns.FormatNumber(999), "999")
    equal(ns.FormatNumber(1234), "1.2k")
    equal(ns.FormatNumber(45678), "46k")
    equal(ns.FormatNumber(2500000), "2.5M")
end)

test("whole numbers get thousands separators", function()
    local ns = suite.load()
    equal(ns.FormatInteger(0), "0")
    equal(ns.FormatInteger(999.6), "1,000")
    equal(ns.FormatInteger(1234567), "1,234,567")
    equal(ns.FormatInteger(-1234), "-1,234")
end)

test("a duration shows its two largest units", function()
    local ns = suite.load()
    equal(ns.FormatDuration(0), "0s")
    equal(ns.FormatDuration(59), "59s")
    equal(ns.FormatDuration(125), "2m")
    equal(ns.FormatDuration(125, true), "2m 5s")
    equal(ns.FormatDuration(3 * 3600 + 7 * 60), "3h 7m")
    equal(ns.FormatDuration(2 * 86400 + 5 * 3600), "2d 5h")
end)

test("how long ago something was shows only its largest unit", function()
    local ns = suite.load()
    equal(ns.FormatAge(20 * 60 + 59), "20m")
    equal(ns.FormatAge(3600), "1h")
    equal(ns.FormatAge(23 * 3600 + 59 * 60), "23h")
    equal(ns.FormatAge(18 * 86400 + 23 * 3600), "18d")
end)

test("a duration that cannot be known is not shown as a number", function()
    local ns = suite.load()
    for _, seconds in ipairs({ -1, math.huge, 0 / 0 }) do
        equal(ns.FormatDuration(seconds), "--")
    end
    equal(ns.FormatDuration(nil), "--")
end)

test("a text of the game becomes a pattern that finds its values", function()
    local ns = suite.load()
    local pattern = ns.FormatToPattern("%s dies, you gain %d experience. (+%d bonus)")
    local name, amount, bonus = ("Hogger dies, you gain 120 experience. (+60 bonus)"):match(pattern)
    equal({ name, amount, bonus }, { "Hogger", "120", "60" })
    equal(("Hogger dies."):match(pattern), nil)
end)

test("only the ruleset of a Forever realm is shown", function()
    local ns = suite.load()
    equal(ns.ShortRealm("CAMWOWEU4Realm1PvE"), "PvE")
    equal(ns.ShortRealm("Argent Dawn"), "Argent Dawn")
    equal(ns.ShortRealm(nil), nil)
end)

test("missing settings are filled in without touching the saved ones", function()
    local ns = suite.load()
    local saved = { scale = 2, shown = false }
    equal(ns.ApplyDefaults(saved, { scale = 1, shown = true, alerts = { sound = true } }), {
        scale = 2,
        shown = false,
        alerts = { sound = true },
    })
end)

test("texts follow the language of the game, and English where there is none", function()
    game.locale = "esMX"
    equal(suite.load().activeLocale, "esES")
    game.locale = "frFR"
    equal(suite.load().activeLocale, "frFR")
    game.locale = "deDE"
    equal(suite.load().activeLocale, "deDE")
    game.locale = "ptBR"
    equal(suite.load().activeLocale, "ptBR")
    game.locale = "itIT"
    equal(suite.load().activeLocale, "itIT")
    game.locale = "koKR"
    equal(suite.load().activeLocale, "enUS")
end)

test("a text can be asked for in a language that is not the one of the addon", function()
    local ns = suite.load()
    ns:SetLocale("esES")
    equal(ns.GetTextIn("enUS", "WELCOME_KIND_none"), "Just the bar")
    equal(ns.GetTextIn("auto", "WELCOME_KIND_none"), "Solo la barra")
    equal(ns.GetTextIn("xxXX", "WELCOME_KIND_none"), "Solo la barra", "a language that is not there")
end)

local MARCH_9_2026_AT_18_05 = 1773079500

test("a date follows the order of the active language", function()
    local ns = suite.load()
    local moment = MARCH_9_2026_AT_18_05
    ns:SetLocale("enUS")
    equal(ns.FormatDate(moment), "Mar 09, 2026")
    equal(ns.FormatShortDate(moment, true), "Mar 09 18:05")
    ns:SetLocale("esES")
    equal(ns.FormatDate(moment, true), "09/03/2026 18:05")
    equal(ns.FormatShortDate(moment), "09/03")
end)

test("the day a goal was reached is written in the active language", function()
    local ns = suite.load()
    local record = { goal = { level = 20, reachedAt = MARCH_9_2026_AT_18_05 } }
    ns:SetLocale("enUS")
    equal(ns.Goals:FormatGoal(record):find("Mar 09, 2026", 1, true) ~= nil, true)
    ns:SetLocale("esES")
    equal(ns.Goals:FormatGoal(record):find("09/03/2026", 1, true) ~= nil, true)
end)
