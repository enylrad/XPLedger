--[[----------------------------------------------------------------------------
    What a test file receives: how to declare a test, load the addon into the
    fake game and compare a result. tests/run.test.mjs runs it, in a new Lua for
    each test, so no test sees what another one left behind.
------------------------------------------------------------------------------]]

local ADDON_NAME = "XPLedger"

local readSource, addonFiles, flavor = ...
local traceback = debug.traceback

local function LoadFile(path, ...)
    return assert(loadstring(readSource(path), "@" .. path))(...)
end

local suite = { game = LoadFile("tests/game.lua", flavor) }
local tests = {}

-- The game has none of these, so code that uses one must fail here too.
for _, name in ipairs({ "debug", "dofile", "io", "loadfile", "module", "os", "package", "require" }) do
    _G[name] = nil
end

function suite.test(name, run)
    tests[#tests + 1] = { name = name, run = run }
end

--------------------------------------------------------------------------------
-- The addon
--------------------------------------------------------------------------------

--- Loads the addon as the game does, without its interface, and returns its namespace.
function suite.load()
    local ns = {}
    -- What Core/ still takes from UI/Theme.lua.
    ns.Theme = {
        colors = {},
        Init = function() end,
        Hex = function()
            return "ffffff"
        end,
    }
    for path in addonFiles:gmatch("[^\n]+") do
        LoadFile(path, ADDON_NAME, ns)
    end
    return ns
end

--- Loads the addon and logs the character in, with `saved` as the saved variables. Returns the namespace.
function suite.login(saved)
    _G.XPLedgerDB = saved
    local ns = suite.load()
    suite.game.fire("ADDON_LOADED", ADDON_NAME)
    suite.game.fire("PLAYER_LOGIN")
    return ns
end

--------------------------------------------------------------------------------
-- Comparing
--------------------------------------------------------------------------------

local function Describe(value)
    if type(value) == "string" then
        return ("%q"):format(value)
    elseif type(value) ~= "table" then
        return tostring(value)
    end
    local parts = {}
    for key, item in pairs(value) do
        parts[#parts + 1] = tostring(key) .. " = " .. Describe(item)
    end
    table.sort(parts)
    return "{ " .. table.concat(parts, ", ") .. " }"
end

local function IsSame(actual, expected)
    if type(actual) ~= "table" or type(expected) ~= "table" then
        return actual == expected
    end
    for key, value in pairs(expected) do
        if not IsSame(actual[key], value) then
            return false
        end
    end
    for key in pairs(actual) do
        if expected[key] == nil then
            return false
        end
    end
    return true
end

--- Fails the test unless both values are the same. Tables are compared by what they hold.
function suite.equal(actual, expected, what)
    if not IsSame(actual, expected) then
        local label = what and what .. ": " or ""
        error(("%sexpected %s, got %s"):format(label, Describe(expected), Describe(actual)), 2)
    end
end

--------------------------------------------------------------------------------
-- Running
--------------------------------------------------------------------------------

local runner = {}

--- Reads a test file and returns the names of its tests, one per line.
function runner.open(path)
    LoadFile(path, suite)
    local names = {}
    for i, test in ipairs(tests) do
        names[i] = test.name
    end
    return table.concat(names, "\n")
end

--- Runs one test. Returns nil, or what failed and where.
function runner.run(position)
    local ok, problem = xpcall(tests[position].run, traceback)
    if not ok then
        return problem
    end
    -- The addon goes on after an error of its own, so the test has to look for them.
    local errors = suite.game.takeErrors()
    return #errors > 0 and "error in the addon: " .. table.concat(errors, "\n") or nil
end

return runner
