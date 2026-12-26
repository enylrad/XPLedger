--[[----------------------------------------------------------------------------
    XPLedger - Friends ranking: the report
    Counters of what is sent, received and refused, and `/xpl friends`, which
    prints them to find out why nothing arrives.
------------------------------------------------------------------------------]]

local _, ns = ...

local Ranking = ns.Ranking

local MAX_REJECTED_LENGTH = 120 -- of a refused message, in the report
local MAX_ERROR_LENGTH = 160 -- of an error, in the report

-- Counters of this login for `/xpl friends` (never saved).
Ranking.diag = {
    sent = 0,
    failed = 0,
    received = 0,
    accepted = 0,
    rejected = {},
    blockedWaits = 0,
    hellos = 0,
    errors = { encode = { count = 0 }, receive = { count = 0 } }, -- with the `last` one of each
}

--- Counts something that was refused, or ignored, by its reason. `text` is the message it came in.
function Ranking.Reject(reason, text)
    local diag = Ranking.diag
    diag.rejected[reason] = (diag.rejected[reason] or 0) + 1
    if type(text) == "string" then
        diag.lastRejected = text:sub(1, MAX_REJECTED_LENGTH)
    end
end

--- Calls a function that builds a message ("encode") or reads one ("receive"). Its error does not stop the addon, but
--- it is known: the report tells of it. Returns what the function returns, or nil after an error.
function Ranking.Try(action, run, ...)
    local ok, result = pcall(run, ...)
    if ok then
        return result
    end
    local errors = Ranking.diag.errors[action]
    errors.count = errors.count + 1
    errors.last = tostring(result):sub(1, MAX_ERROR_LENGTH)
    return nil
end

--- Sends the question to the player's own game account: if it comes back (as
--- "own character" in the report), sending and receiving work.
function Ranking:SelfTest()
    local id = ns.Compat.GetOwnGameAccountID()
    self.diag.selfTest = id and "sent" or "no own account"
    if id then
        Ranking.Enqueue(id, Ranking.QUESTION, Ranking.EncodeQuestion())
    end
end

--- Prints why friends may not be seen: sharing, lockdown, friends online,
--- messages sent, received and rejected (by reason).
function Ranking:PrintReport()
    local L, diag = ns.L, self.diag
    local online = 0
    ns.Compat.ForEachOnlineWoWFriend(function()
        online = online + 1
    end)
    local function Line(key, ...)
        DEFAULT_CHAT_FRAME:AddMessage("  " .. L[key]:format(...))
    end
    ns:Print(L["RANK_DIAG_HEADER"])
    Line(
        "RANK_DIAG_SHARING",
        L[self:IsActive() and "RANK_DIAG_YES" or "RANK_DIAG_NO"],
        L[ns.Compat.IsAddonMessagingBlocked() and "RANK_DIAG_YES" or "RANK_DIAG_NO"]
    )
    Line("RANK_DIAG_FRIENDS", online, self:CountPeers())
    Line("RANK_DIAG_SENT", diag.hellos, diag.sent, diag.failed, diag.blockedWaits)
    if diag.lastError then
        Line("RANK_DIAG_ERROR", diag.lastError)
    end
    Line("RANK_DIAG_RESULT", tostring(diag.sendFunction or "-"), tostring(diag.lastResult or "-"))
    Line("RANK_DIAG_EVENTS", diag.events or 0, tostring(diag.lastPrefix or "-"))
    Line("RANK_DIAG_RECEIVED", diag.received, diag.accepted, tostring(diag.senderType or "-"))
    local reasons = {}
    for reason, count in pairs(diag.rejected) do
        reasons[#reasons + 1] = ("%s: %d"):format(reason, count)
    end
    table.sort(reasons)
    Line("RANK_DIAG_REJECTED", #reasons > 0 and table.concat(reasons, ", ") or "-")
    local building, reading = diag.errors.encode, diag.errors.receive
    if building.last then
        Line("RANK_DIAG_ENCODE_ERROR", building.count, building.last)
    end
    if reading.last then
        Line("RANK_DIAG_RECEIVE_ERROR", reading.count, reading.last)
    end
    if diag.selfTest then
        Line("RANK_DIAG_SELF", diag.selfTest, diag.rejected["own character"] or 0)
    end
    if diag.lastRejected then
        Line("RANK_DIAG_LAST", (diag.lastRejected:gsub("|", "||")))
    end
end
