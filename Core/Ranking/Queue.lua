--[[----------------------------------------------------------------------------
    XPLedger - Friends ranking: the queue
    Messages wait here for their turn, so that the game does not refuse them:
      - a pending message gives way to a newer one of its kind, and U to any
        that carries the progress;
      - one message every SEND_INTERVAL at most. One that the game puts off
        (too many messages, or blocked in an instance) waits and is tried
        again.
------------------------------------------------------------------------------]]

local _, ns = ...

local Ranking = ns.Ranking

local SEND_INTERVAL = 0.5 -- seconds between two messages
local BLOCKED_RETRY = 5 -- seconds to wait while the game blocks them or puts them off
local MAX_BLOCKED_WAIT = 120 -- seconds waiting for the lockdown before sending anyway
local MAX_ERROR_LENGTH = 120 -- of an error, in the report

local queue = {} -- { target, kind, text }, oldest first
local flushing = false
local blockedSince

local function Flush()
    if not Ranking:IsActive() then
        wipe(queue)
        flushing = false
        return
    end
    if ns.Compat.IsAddonMessagingBlocked() then
        blockedSince = blockedSince or time()
        -- After waiting long enough it tries anyway: a stuck lockdown must not stop sharing.
        if time() - blockedSince < MAX_BLOCKED_WAIT then
            C_Timer.After(BLOCKED_RETRY, Flush)
            return
        end
    end
    local item = queue[1]
    if item then
        local diag = Ranking.diag
        local status, problem, result, used = ns.Compat.SendBattleNetData(item.target, Ranking.PREFIX, item.text)
        diag.sendFunction = used
        diag.lastResult = result == nil and "nil" or tostring(result)
        if status == "later" then
            blockedSince = nil
            C_Timer.After(BLOCKED_RETRY, Flush)
            return
        end
        table.remove(queue, 1)
        if status == "sent" then
            diag.sent = diag.sent + 1
            diag.blockedWaits = diag.blockedWaits + (blockedSince and 1 or 0)
        else
            diag.failed = diag.failed + 1
            diag.lastError = problem and tostring(problem):sub(1, MAX_ERROR_LENGTH) or "?"
        end
    end
    blockedSince = nil
    if #queue > 0 then
        C_Timer.After(SEND_INTERVAL, Flush)
    else
        flushing = false
    end
end

--- Forgets every message that waits.
function Ranking.ClearQueue()
    wipe(queue)
end

--- Leaves a message for a friend, who gets it when its turn comes.
function Ranking.Enqueue(target, kind, text)
    -- Every message but the question carries all the progress, so the ones it leaves out of date go. It is always
    -- added at the end: the friend keeps what the last one says.
    for i = #queue, 1, -1 do
        local item = queue[i]
        if item.target == target and (item.kind == kind or item.kind == "U" and kind ~= Ranking.QUESTION) then
            table.remove(queue, i)
        end
    end
    queue[#queue + 1] = { target = target, kind = kind, text = text }
    if not flushing then
        flushing = true
        C_Timer.After(0, Flush)
    end
end
