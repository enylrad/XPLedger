local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

--- What the table of settings holds for a player who never changed anything, in the shape that 0.5.2 saved.
local function UntouchedSettings()
    return {
        locale = "auto",
        style = "blizzard",
        rateWindow = 15,
        afkThreshold = 5,
        dingSummary = true,
        silentPlayed = true,
        sessionSummary = true,
        debugLog = false,
        levelUpSplash = true,
        levelUpScale = 1,
        levelUpParts = { portrait = true, stats = true, spells = true, zones = true },
        goals = { sessionXP = 0 },
        alerts = { rested = true, goals = true, milestones = true, sound = true },
        launcher = { shown = true, locked = false, perCharacter = false, scale = 1, alpha = 1, textMode = "eta" },
        pet = {
            enabled = false,
            asked = false,
            locked = false,
            scale = 2,
            bar = true,
            textMode = "eta",
            badge = true,
            clickAction = "poke",
            summaryTooltip = false,
            showAtMaxLevel = true,
            species = "murloc",
            cheer = false,
            cheerSeconds = 300,
            locale = "auto",
            harsh = false,
            deathCount = true,
        },
        ranking = { enabled = false, notifyDeaths = true, notifyLevels = true },
        panel = {
            tab = "overview",
            pages = {},
            range = "session",
            sourcesScope = "level",
            statsScope = "character",
            rankingSort = "deaths",
        },
    }
end

--- Counts the times the addon tells that a preference changed.
local function CountChanges(ns)
    local changes = { count = 0 }
    ns:RegisterMessage(ns.MESSAGES.SETTINGS_CHANGED, function()
        changes.count = changes.count + 1
    end)
    return changes
end

--------------------------------------------------------------------------------
-- Loading
--------------------------------------------------------------------------------

test("a new player starts with the defaults, saved where they always were", function()
    local ns = suite.login()
    equal(ns.settings, UntouchedSettings())
    equal(_G.XPLedgerDB.settings, UntouchedSettings(), "what the game saves")
end)

test("what the player chose before is loaded as it was, up to the end of each slider", function()
    local function Choose()
        local chosen = UntouchedSettings()
        chosen.style, chosen.rateWindow, chosen.afkThreshold, chosen.dingSummary = "minimal", 60, 1, false
        chosen.levelUpScale = 24 * 0.05 -- what the slider saves for 1.2, and a bit more than it
        chosen.launcher.alpha, chosen.launcher.textMode = 4 * 0.05, "remaining"
        chosen.launcher.position = { "TOP", "TOP", 10, -20 }
        chosen.pet.cheerSeconds, chosen.pet.species, chosen.pet.asked = 1800, "void", true
        chosen.pet.position = { "CENTER", "CENTER", 0, -150 }
        chosen.goals.sessionXP, chosen.panel.tab = 5000, "levels"
        return chosen
    end
    equal(suite.login({ schema = 5, settings = Choose() }).settings, Choose())
end)

test("a damaged value goes back to its default, and the ones beside it stay", function()
    local ns = suite.login({
        schema = 5,
        settings = {
            locale = {},
            style = "neon",
            rateWindow = "15",
            afkThreshold = 31,
            dingSummary = 1,
            silentPlayed = false,
            alerts = "all",
            launcher = { scale = 0, alpha = 0.5, textMode = false },
            pet = { scale = -2, cheerSeconds = 21, species = "dragon", enabled = true, asked = true },
        },
    })
    local expected = UntouchedSettings()
    expected.silentPlayed = false
    expected.launcher.alpha = 0.5
    expected.pet.enabled, expected.pet.asked = true, true
    equal(ns.settings, expected)
end)

test("the addon speaks the language that was chosen from the start", function()
    equal(suite.login({ schema = 5, settings = { locale = "esES" } }).activeLocale, "esES")
    game.logout()
    equal(suite.login({ schema = 5, settings = { locale = "xxXX" } }).activeLocale, "enUS", "a damaged one")
end)

--------------------------------------------------------------------------------
-- Changing one
--------------------------------------------------------------------------------

test("a change is saved and told once", function()
    local ns = suite.login()
    local changes = CountChanges(ns)
    ns.Preferences:Set("pet.scale", 3.5)
    equal({ ns.settings.pet.scale, ns.Preferences:Get("pet.scale"), changes.count }, { 3.5, 3.5, 1 })
    ns.Preferences:Set("style", "minimal")
    equal({ ns.settings.style, ns.Preferences:Get("style"), changes.count }, { "minimal", "minimal", 2 })
    ns.Preferences:Set("style", "minimal")
    equal(changes.count, 2, "told after choosing the same again")
    equal(ns.Preferences:GetDefault("pet.scale"), 2, "default")
end)

test("a value that the preference does not take changes nothing", function()
    local ns = suite.login()
    local changes = CountChanges(ns)
    for _, attempt in ipairs({
        { "pet.scale", 4.5 },
        { "pet.scale", "3" },
        { "launcher.alpha", 0 },
        { "launcher.alpha", 0 / 0 },
        { "style", "neon" },
        { "launcher.textMode", "none" },
        { "pet.cheerSeconds", 25 },
        { "ranking.enabled", 1 },
        { "ranking.enabled", nil },
    }) do
        ns.Preferences:Set(attempt[1], attempt[2])
    end
    equal(ns.settings, UntouchedSettings())
    equal(changes.count, 0)
end)

test("a path that is not a preference is an error, also for what the addon remembers by itself", function()
    local ns = suite.login()
    for _, path in ipairs({ "pet.size", "pet", "panel.tab", "goals.sessionXP", "pet.position" }) do
        equal({ pcall(ns.Preferences.Get, ns.Preferences, path) == false, path }, { true, path })
        equal({ pcall(ns.Preferences.Set, ns.Preferences, path, 1) == false, path }, { true, path })
    end
end)

test("the values of a preference are known, for who shows it", function()
    local ns = suite.login()
    equal({ ns.Preferences:GetRange("launcher.scale") }, { 0.6, 2, 0.05 })
    equal(ns.Preferences:GetChoices("pet.textMode"), { "none", "eta", "percent", "rate", "remaining" })
end)
