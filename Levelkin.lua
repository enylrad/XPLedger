--[[----------------------------------------------------------------------------
    Levelkin - Bootstrap
    Loaded last. Wires the saved variables, the module lifecycle and the slash
    commands together.
------------------------------------------------------------------------------]]

local ADDON_NAME, ns = ...

ns:RegisterEvent("ADDON_LOADED", function(_, loadedName)
    if loadedName ~= ADDON_NAME then
        return
    end
    ns:CallModules("OnInitialize")
end)

ns:RegisterEvent("PLAYER_LOGIN", function()
    ns:CallModules("OnLogin")
end)

--------------------------------------------------------------------------------
-- Slash commands
--------------------------------------------------------------------------------

local function PrintHelp()
    local L = ns.L
    ns:Print(L["HELP_HEADER"])
    for _, line in ipairs({
        "HELP_TOGGLE",
        "HELP_OPTIONS",
        "HELP_LOCK",
        "HELP_UNLOCK",
        "HELP_SHOW",
        "HELP_HIDE",
        "HELP_RESET",
        "HELP_GOAL",
        "HELP_GOAL_SESSION",
        "HELP_GOAL_CLEAR",
        "HELP_SESSION",
        "HELP_EXPORT",
        "HELP_PET",
        "HELP_WELCOME",
        "HELP_NOTICES",
        "HELP_LEVELUP",
        "HELP_FRIENDS",
        "HELP_DEBUG",
        "HELP_LOG",
        "HELP_HELP",
    }) do
        DEFAULT_CHAT_FRAME:AddMessage("  " .. L[line])
    end
end

--- /xpl goal [<level> [days] | session <xp> | clear]
local function GoalCommand(args)
    local L, Goals = ns.L, ns.Goals
    local first, second = args:match("^(%S*)%s*(%S*)")
    if first == "" then
        local text = Goals:FormatGoal(ns.char)
        ns:Print(text or L["GOAL_NONE"])
        local sessionGoal = ns.settings.goals.sessionXP
        if sessionGoal > 0 then
            ns:Print(
                L["GOAL_SESSION_STATUS"]:format(
                    ns.FormatInteger(ns.Tracker:GetSession().xp),
                    ns.FormatInteger(sessionGoal)
                )
            )
        end
    elseif first == "clear" then
        Goals:ClearLevelGoal()
        ns:Print(L["GOAL_CLEARED"])
    elseif first == "session" then
        local amount = tonumber(second)
        if not amount then
            ns:Print(L["HELP_GOAL_SESSION"])
            return
        end
        Goals:SetSessionGoal(amount)
        ns:Print(amount > 0 and L["GOAL_SESSION_SET"]:format(ns.FormatInteger(amount)) or L["GOAL_SESSION_OFF"])
    else
        local ok, errorKey = Goals:SetLevelGoal(tonumber(first), second ~= "" and tonumber(second) or nil)
        if ok then
            ns:Print(Goals:FormatGoal(ns.char))
        else
            ns:Print(L[errorKey])
        end
    end
end

--- /xpl pet [demo]
local function PetCommand(args)
    local Pet = ns.Pet
    local action = args:match("^(%S*)")
    if action == "reset" then -- up to 0.5.2 the pet had a position of its own
        ns.Bar:ResetPosition()
    elseif action == "demo" then
        Pet:Demo()
    else
        Pet:SetEnabled(not ns.settings.pet.enabled)
    end
end

-- Maps each subcommand to its action.
local commands = {
    [""] = function()
        ns.MainPanel:Toggle()
    end,
    options = function()
        ns.Options:Open()
    end,
    lock = function()
        ns.Bar:SetLocked(true)
    end,
    unlock = function()
        ns.Bar:SetLocked(false)
    end,
    show = function()
        ns.Bar:SetShown(true)
    end,
    hide = function()
        ns.Bar:SetShown(false)
    end,
    reset = function()
        ns.Bar:ResetPosition()
    end,
    goal = GoalCommand,
    export = function(args)
        ns.MainPanel:ShowExport(args == "runs" and "runs" or "levels")
    end,
    session = function()
        ns.Sessions:PrintCurrent()
    end,
    pet = PetCommand,
    welcome = function()
        ns.Welcome:Open()
    end,
    friends = function(args)
        if args == "hello" or args == "hola" then
            ns.Ranking:SayHello()
        elseif args == "test" or args == "prueba" then
            ns.Ranking:SelfTest()
        end
        ns.Ranking:PrintReport()
    end,
    notices = function()
        ns.Notices:Demo()
    end,
    levelup = function(args)
        if args == "demo" then
            ns.LevelUp:Demo()
        else
            ns.LevelUp:Preview()
        end
    end,
    debug = function()
        ns.Trace:Toggle()
    end,
    log = function(args)
        if args == "clear" then
            ns.Trace:Clear()
        else
            ns.Trace:Print()
        end
    end,
    help = PrintHelp,
}

-- Other names of a command.
local ALIASES = { config = "options", amigos = "friends" }

SLASH_LEVELKIN1 = "/levelkin"
SLASH_LEVELKIN2 = "/xpl"
SLASH_LEVELKIN3 = "/xpledger"
SlashCmdList.LEVELKIN = function(input)
    local command, args = strtrim(input or ""):lower():match("^(%S*)%s*(.-)$")
    local action = commands[ALIASES[command] or command] or ns.commands[command]
    if action then
        action(args)
    else
        PrintHelp()
    end
end
