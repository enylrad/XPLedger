--[[----------------------------------------------------------------------------
    XPLedger - Summary tooltip
    Fills any GameTooltip-like object with the current experience summary: the
    bar of the level, and then what is left of it, the pace, the experience that
    is still to be added and the session, each under its title.
    Shared by the launcher, the pet, the data broker feed and the addon
    compartment.
------------------------------------------------------------------------------]]

local _, ns = ...

local SummaryTooltip = {}
ns.SummaryTooltip = SummaryTooltip

local Theme = ns.Theme
local L = ns.L

local BAR_WIDTH, BAR_HEIGHT, BAR_MARGIN = 246, 10, 3 -- its least width: it is as wide as the tooltip
local TOOLTIP_PADDING = 10 -- from the side of a tooltip of the game to its texts

--------------------------------------------------------------------------------
-- The bar
--------------------------------------------------------------------------------

local bar

local function DrawBar()
    bar:SetProgress(bar.progress, bar.restedEnd, bar.questEnd)
end

local function CreateBar(tooltip)
    bar = Theme:CreateXPBar(tooltip, true)
    bar:SetHeight(BAR_HEIGHT)
    -- The game sets the width of a tooltip after its last line.
    bar:SetScript("OnSizeChanged", DrawBar)
    -- The next thing that the tooltip shows is not ours.
    bar:SetScript("OnHide", bar.ClearAllPoints)
end

--- Adds the bar as one more line. What another addon gives may not be a tooltip of the game, and then it has no bar.
local function AddBar(tooltip, estimate)
    if not (GameTooltip_InsertFrame and tooltip.GetCustomLineSpacing and tooltip:GetName()) then
        return
    end
    if not bar then
        CreateBar(tooltip)
    end
    bar.progress, bar.restedEnd, bar.questEnd = ns.Launcher.GetBarValues(estimate)
    bar:SetWidth(BAR_WIDTH)
    GameTooltip_InsertFrame(tooltip, bar, BAR_MARGIN)
    bar:SetPoint("RIGHT", tooltip, -TOOLTIP_PADDING, 0)
    DrawBar()
end

--------------------------------------------------------------------------------
-- The parts
--------------------------------------------------------------------------------

local function AddNote(tooltip, text, color)
    color = color or Theme.colors.muted
    tooltip:AddLine(text, color[1], color[2], color[3], true)
end

local function AddTitle(tooltip, key)
    local accent = Theme.colors.accent
    tooltip:AddLine(" ")
    tooltip:AddLine(L[key], accent[1], accent[2], accent[3])
end

local function FormatCount(count)
    return count and ns.FormatInteger(count) or L["DURATION_UNKNOWN"]
end

local function FormatPace(rate)
    return rate and ns.FormatNumber(rate) or L["DURATION_UNKNOWN"]
end

--- An amount of experience with the part of the level that it is: "21,250 (25%)".
local function FormatPart(xp, maxXP)
    return ("%s (%s)"):format(ns.FormatInteger(xp), ns.FormatPercent(maxXP > 0 and xp / maxXP or 0))
end

--- What is left of the level, and what it takes.
local function AddToLevel(tooltip, estimate)
    AddTitle(tooltip, "TOOLTIP_TO_LEVEL")
    Theme.AddPair(tooltip, L["TOOLTIP_TIME"], ns.FormatDuration(estimate.eta))
    Theme.AddPair(tooltip, L["TOOLTIP_XP"], ns.FormatInteger(estimate.remaining))
    local kills, quests, runs = estimate.killsToLevel, estimate.questsToLevel, estimate.runsToLevel
    if kills or quests or runs then
        local ways = ("%s / %s / %s"):format(FormatCount(kills), FormatCount(quests), FormatCount(runs))
        Theme.AddPair(tooltip, L["TOOLTIP_WAYS"], ways)
    end
    if not estimate.eta then
        AddNote(tooltip, L["TOOLTIP_NO_DATA"])
    elseif estimate.idle then
        AddNote(tooltip, L["TOOLTIP_IDLE"], Theme.colors.warning)
    end
end

local function AddPace(tooltip, estimate)
    AddTitle(tooltip, "TOOLTIP_RATE")
    Theme.AddPair(tooltip, L["TOOLTIP_WINDOW"]:format(estimate.windowMinutes), FormatPace(estimate.rate))
    Theme.AddPair(tooltip, L["TOOLTIP_SESSION"], FormatPace(estimate.sessionRate))
end

--- The experience that the bar does not have yet: the rested bonus and the quests. Without any, it has no title either.
local function AddPending(tooltip, estimate)
    local maxXP, readyXP, logXP = estimate.maxXP, estimate.questReadyXP or 0, estimate.questLogXP or 0
    local _, _, fullIn, resting = ns.Rested:Estimate(ns.char)
    local isFilling = resting and fullIn ~= nil
    if estimate.rested <= 0 and readyXP <= 0 and logXP <= 0 and not isFilling then
        return
    end
    AddTitle(tooltip, "TOOLTIP_PENDING")
    if estimate.rested > 0 then
        Theme.AddPair(tooltip, L["TOOLTIP_RESTED"], FormatPart(estimate.rested, maxXP))
    end
    if isFilling then
        Theme.AddPair(tooltip, L["RESTED_FULL_IN"], fullIn == 0 and L["RESTED_FULL"] or ns.FormatDuration(fullIn))
    end
    if readyXP > 0 and maxXP > 0 then
        local after = (estimate.xp + readyXP) / maxXP
        Theme.AddPair(
            tooltip,
            L["TOOLTIP_QUESTS_READY"]:format(estimate.questReadyCount),
            ("%s  %s>|r %s"):format(
                ns.FormatInteger(readyXP),
                Theme.Hex(Theme.colors.accent),
                after >= 1 and L["TOOLTIP_QUESTS_LEVEL_UP"] or ns.FormatPercent(after)
            )
        )
    end
    if logXP > 0 then
        Theme.AddPair(tooltip, L["TOOLTIP_QUESTS_LOG"]:format(estimate.questLogCount), FormatPart(logXP, maxXP))
    end
end

local function AddSession(tooltip, estimate)
    AddTitle(tooltip, "TOOLTIP_SESSION")
    Theme.AddPair(tooltip, L["TOOLTIP_XP"], ns.FormatInteger(estimate.sessionXP))
    Theme.AddPair(tooltip, L["TOOLTIP_TIME"], ns.FormatDuration(estimate.sessionTime))
    local levelPlayed = ns.History:GetLevelPlayed(ns.char, estimate.level)
    if levelPlayed then
        Theme.AddPair(tooltip, L["TOOLTIP_LEVEL_TIME"], ns.FormatDuration(levelPlayed))
    end
end

--------------------------------------------------------------------------------
-- The summary
--------------------------------------------------------------------------------

--- Adds the summary lines to a tooltip.
--- @param tooltip table GameTooltip or compatible object
--- @param hints boolean include the mouse usage hints of the launcher
function SummaryTooltip:Fill(tooltip, hints)
    local accent = Theme.colors.accent
    local estimate = ns.Tracker:GetEstimate()
    local level = L["TOOLTIP_LEVEL"]:format(estimate.level)
    tooltip:AddDoubleLine("XPLedger", level, accent[1], accent[2], accent[3], 1, 1, 1)

    if estimate.disabled then
        AddNote(tooltip, L["TOOLTIP_XP_DISABLED"])
    elseif estimate.atMaxLevel or estimate.blocked then
        AddNote(tooltip, L["TOOLTIP_MAX_LEVEL"])
    else
        AddBar(tooltip, estimate)
        local xp = ("%s / %s"):format(ns.FormatInteger(estimate.xp), ns.FormatInteger(estimate.maxXP))
        Theme.AddPair(tooltip, xp, ("%.1f%%"):format(estimate.progress * 100))
        AddToLevel(tooltip, estimate)
        AddPace(tooltip, estimate)
        AddPending(tooltip, estimate)
        AddSession(tooltip, estimate)
    end

    if hints then
        tooltip:AddLine(" ")
        AddNote(tooltip, L[ns.Launcher:IsLocked() and "TOOLTIP_HINTS_LOCKED" or "TOOLTIP_HINTS"])
    end
end
