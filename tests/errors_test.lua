local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local function Break()
    error("broken on purpose")
end

--- Loads the addon with two more modules at the end, the first one broken, and logs in.
--- Returns the namespace and what the second one was asked to do.
local function LoginWithBrokenModule(hook)
    local ns = suite.load()
    local calls = {}
    ns:NewModule("Broken")[hook] = Break
    local after = ns:NewModule("After")
    function after:OnInitialize()
        calls[#calls + 1] = "initialize"
    end
    function after:OnLogin()
        calls[#calls + 1] = "login"
    end
    game.fire("ADDON_LOADED", "XPLedger")
    game.fire("PLAYER_LOGIN")
    return ns, calls
end

--- The game was told about `count` errors, and each one says where it was.
local function ExpectReported(count)
    local errors = game.takeErrors()
    equal(#errors, count, "errors told to the game")
    for _, problem in ipairs(errors) do
        equal(problem:match("errors_test%.lua:%d+: (.*)"), "broken on purpose")
    end
end

test("a module that fails to start does not stop the next ones", function()
    for _, hook in ipairs({ "OnInitialize", "OnLogin" }) do
        local _, calls = LoginWithBrokenModule(hook)
        equal(calls, { "initialize", "login" }, hook)
        ExpectReported(1)
        game.logout()
    end
end)

test("a handler that fails does not stop the next ones of the same event", function()
    local ns = suite.login()
    local received
    ns:RegisterEvent("PLAYER_DEAD", Break)
    ns:RegisterEvent("PLAYER_DEAD", function(event, ...)
        received = { event, ... }
    end)
    game.fire("PLAYER_DEAD", 1, nil, 3)
    equal(received, { "PLAYER_DEAD", 1, nil, 3 })
    ExpectReported(1)
end)

test("a handler that fails does not stop the next ones of the same message", function()
    local ns = suite.login()
    local received
    ns:RegisterMessage("XPL_TEST", Break)
    ns:RegisterMessage("XPL_TEST", function(message, ...)
        received = { message, ... }
    end)
    ns:SendMessage("XPL_TEST", 1, nil, 3)
    equal(received, { "XPL_TEST", 1, nil, 3 })
    ExpectReported(1)
end)

test("a message that does not exist cannot be sent or heard, so a typo is noticed", function()
    local ns = suite.login()
    local function Unknown()
        return ns.MESSAGES.XP_GAINDE
    end
    local isKnown, problem = pcall(Unknown)
    equal({ isKnown, problem:match("errors_test%.lua:%d+: (.*)") }, { false, "unknown message: XP_GAINDE" })
end)

test("each message has a name of its own", function()
    local ns = suite.load()
    local owners = {}
    for key, name in pairs(ns.MESSAGES) do
        equal(owners[name], nil, key .. " is also")
        owners[name] = key
    end
    equal(owners[ns.MESSAGES.XP_GAINED], "XP_GAINED")
end)

test("without the saved data nothing starts, and the data stays as it was", function()
    for _, hook in ipairs({ "OnInitialize", "OnLogin" }) do
        _G.XPLedgerDB = { characters = { ["Other-Testrealm"] = { level = 40 } } }
        local ns = suite.load()
        ns.Database[hook] = Break
        local hasStarted = false
        ns:NewModule("After").OnLogin = function()
            hasStarted = true
        end
        game.fire("ADDON_LOADED", "XPLedger")
        game.fire("PLAYER_LOGIN")
        equal(hasStarted, false, hook)
        equal(_G.XPLedgerDB.characters["Other-Testrealm"].level, 40)
        ExpectReported(1)
        game.logout()
    end
end)
