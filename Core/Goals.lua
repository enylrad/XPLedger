--[[----------------------------------------------------------------------------
    XPLedger - Goals and alerts
    A level goal per character (optionally with a deadline), an experience
    goal per session and the alerts of the addon.

    Stored data:
      char.goal = { level, deadline, setAt, reachedAt }
      settings.goals.sessionXP        0 disables the session goal
      settings.alerts.<kind>          rested, goals, records, milestones, sound
------------------------------------------------------------------------------]]

local _, ns = ...

local Goals = ns:NewModule("Goals")

--------------------------------------------------------------------------------
-- Alerts
--------------------------------------------------------------------------------

--- Writes an alert in the chat and tells the interface to show its notice (MESSAGES.ALERT),
--- unless the alert kind is disabled in the options.
--- A notice has an id ("goal", "session", "record" or "rested"), a title, a text if there is something else to say, and
--- what the record was before (previous).
function Goals:Alert(kind, message, notice)
    if kind and ns.settings.alerts[kind] == false then
        return
    end
    ns:Print(message)
    ns:SendMessage(ns.MESSAGES.ALERT, notice)
end

--------------------------------------------------------------------------------
-- Level goal
--------------------------------------------------------------------------------

--- Sets the level goal of the logged character. `days` is optional.
--- @return boolean ok, string|nil error locale key
function Goals:SetLevelGoal(level, days)
    local _, _, current = ns.Tracker:GetSnapshot()
    current = current or ns.char.level or 1
    if not level or level <= current or level > ns.Compat.GetMaxLevel() then
        return false, "GOAL_INVALID_LEVEL"
    end
    if days and days <= 0 then
        return false, "GOAL_INVALID_DAYS"
    end
    ns.char.goal = {
        level = level,
        deadline = days and time() + days * ns.DAY or nil,
        setAt = time(),
    }
    ns:SendMessage(ns.MESSAGES.STATE_CHANGED)
    return true
end

function Goals:ClearLevelGoal()
    ns.char.goal = nil
    ns:SendMessage(ns.MESSAGES.STATE_CHANGED)
end

--- Projection of the level goal of a character record, or nil without goal.
--- Fields: level, deadline, reachedAt, levelsLeft, playedLeft (seconds, at the
--- recent pace), timeLeft (until the deadline), hoursPerDay (played hours
--- needed every day), share (0 to 1, of the way since the goal was set) and
--- arrivesAt (when it will be reached if the days go on like the ones since
--- then, known after the first one).
function Goals:GetProjection(record)
    local goal = record.goal
    if type(goal) ~= "table" or not goal.level then
        return nil
    end
    local projection = { level = goal.level, deadline = goal.deadline, reachedAt = goal.reachedAt }
    if goal.reachedAt then
        return projection
    end

    local level, fraction = record.level or 1, 0
    if record == ns.char then
        local xp, maxXP, current = ns.Tracker:GetSnapshot()
        if xp and maxXP and current and maxXP > 0 then
            level, fraction = current, xp / maxXP
        end
    end
    local progress = math.max(level + fraction, ns.History:GetProgressAt(record) or 0)
    projection.levelsLeft = math.max(0, goal.level - progress)
    local start = goal.setAt and ns.History:GetProgressAt(record, goal.setAt)
    if start and start < goal.level then
        projection.share = ns.Clamp((progress - start) / (goal.level - start), 0, 1)
        local elapsed = time() - goal.setAt
        if projection.share > 0 and elapsed >= ns.DAY then
            projection.arrivesAt = time() + elapsed * (1 - projection.share) / projection.share
        end
    end

    local _, _, recentAverage = ns.History:GetRecentPace(record)
    if recentAverage then
        projection.playedLeft = projection.levelsLeft * recentAverage
    end
    if goal.deadline then
        projection.timeLeft = goal.deadline - time()
        if projection.playedLeft and projection.timeLeft > 0 then
            projection.hoursPerDay = projection.playedLeft / ns.HOUR / math.max(1, projection.timeLeft / ns.DAY)
        end
    end
    return projection
end

--- How the experience goal of the session goes, or nil without one. Fields: target, xp, share (0 to 1) and timeLeft
--- (seconds, at the current pace, when it is known).
function Goals:GetSessionProjection()
    local target = ns.settings.goals.sessionXP or 0
    if target <= 0 then
        return nil
    end
    local xp = ns.Tracker:GetSession().xp
    local estimate = ns.Tracker:GetEstimate()
    local rate = estimate.rate or estimate.sessionRate
    return {
        target = target,
        xp = xp,
        share = math.min(1, xp / target),
        timeLeft = rate and rate > 0 and math.max(0, target - xp) / rate * ns.HOUR or nil,
    }
end

--- One line describing the level goal of a record, or nil without goal.
function Goals:FormatGoal(record)
    local L = ns.L
    local projection = self:GetProjection(record)
    if not projection then
        return nil
    end
    if projection.reachedAt then
        return L["GOAL_REACHED_ON"]:format(projection.level, ns.FormatDate(projection.reachedAt))
    end
    local text = L["GOAL_STATUS"]:format(projection.level, ("%.1f"):format(projection.levelsLeft))
    if projection.playedLeft then
        text = text .. "  ·  " .. L["GOAL_PLAYED_LEFT"]:format(ns.FormatDuration(projection.playedLeft))
    end
    if projection.deadline then
        if projection.timeLeft <= 0 then
            text = text .. "  ·  " .. L["GOAL_DEADLINE_PASSED"]
        elseif projection.hoursPerDay then
            text = text .. "  ·  " .. L["GOAL_PER_DAY"]:format(ns.FormatDuration(projection.hoursPerDay * ns.HOUR))
        end
    end
    return text
end

--------------------------------------------------------------------------------
-- Event handlers
--------------------------------------------------------------------------------

function Goals:OnLevelUp(_, newLevel)
    local goal = ns.char.goal
    if type(goal) == "table" and goal.level and not goal.reachedAt and newLevel >= goal.level then
        goal.reachedAt = time()
        local message, margin = ns.L["ALERT_LEVEL_GOAL"]:format(goal.level), nil
        if goal.deadline then
            local left = goal.deadline - goal.reachedAt
            margin =
                ns.L[left >= 0 and "ALERT_GOAL_EARLY" or "ALERT_GOAL_LATE"]:format(ns.FormatDuration(math.abs(left)))
            message = ("%s %s."):format(message, margin)
        end
        self:Alert("goals", message, {
            id = "goal",
            title = ns.L["NOTICE_LEVEL_GOAL"]:format(goal.level),
            text = margin,
        })
    end
end

function Goals:OnExperienceGained()
    local target = ns.settings.goals.sessionXP or 0
    local session = ns.Tracker:GetSession()
    if target > 0 and not session.goalReached and session.xp >= target then
        session.goalReached = true
        local xp, duration = ns.FormatInteger(target), ns.FormatDuration(time() - session.startedAt)
        self:Alert("goals", ns.L["ALERT_SESSION_GOAL"]:format(xp, duration), {
            id = "session",
            title = ns.L["NOTICE_SESSION_GOAL"],
            text = ns.L["NOTICE_XP_IN"]:format(xp, duration),
        })
    end
end

function Goals:OnRestedChanged()
    local rested = ns.Compat.GetRestedExperience()
    if (self.lastRested or 0) > 0 and rested <= 0 and not ns.Compat.IsExperienceBlocked() then
        self:Alert("rested", ns.L["ALERT_RESTED_DEPLETED"], {
            id = "rested",
            title = ns.L["NOTICE_RESTED"],
            text = ns.L["NOTICE_RESTED_TEXT"],
        })
    end
    self.lastRested = rested
end

--- Sets the session goal (0 disables it).
function Goals:SetSessionGoal(amount)
    ns.settings.goals.sessionXP = math.max(0, math.floor(amount or 0))
    ns.Tracker:GetSession().goalReached = nil
    ns:SendMessage(ns.MESSAGES.SETTINGS_CHANGED)
end

function Goals:OnLogin()
    self.lastRested = ns.Compat.GetRestedExperience()
    ns:RegisterEvent("UPDATE_EXHAUSTION", function()
        self:OnRestedChanged()
    end)
    ns:RegisterMessage(ns.MESSAGES.LEVEL_UP, function(_, oldLevel, newLevel)
        self:OnLevelUp(oldLevel, newLevel)
    end)
    ns:RegisterMessage(ns.MESSAGES.XP_GAINED, function()
        self:OnExperienceGained()
    end)
end
