--[[----------------------------------------------------------------------------
    XPLedger - Overview view
    Live figures of the logged character: where the level is, how long the
    next one takes and in how many kills, quests or runs, the XP/hour of the
    session in time blocks and the progress over a selectable time range.
------------------------------------------------------------------------------]]

local _, ns = ...

local Theme = ns.Theme
local L = ns.L

local Overview = { id = "overview", label = "TAB_OVERVIEW" }

local CONTENT_WIDTH = ns.MainPanel.CONTENT_WIDTH
local GAP = 8

-- Where each part of the page starts, from its top.
local LEGEND_TOP, TILES_TOP, WAYS_TOP, GRAPHS_TOP = -32, -56, -114, -154

local LEVEL_WIDTH = 36 -- at each side of the bar
local BAR_HEIGHT, LEVEL_HEIGHT = 22, 26
local BAR_TEXT_PADDING, BAR_TEXT_LEVEL = 9, 6 -- the text is over the light of the bar (see ProgressMotion)
local SWATCH_SIZE = 8
local LEGEND_SPACE = "     "

local WAY_HEIGHT, WAY_TEXT_GAP = 26, 6
-- What levels up: the figure of the estimate, and its texts for many and for one.
local WAYS = {
    { "killsToLevel", "ACTIONS_KILLS", "ACTIONS_KILLS_ONE" },
    { "questsToLevel", "ACTIONS_QUESTS", "ACTIONS_QUESTS_ONE" },
    { "runsToLevel", "ACTIONS_RUNS", "ACTIONS_RUNS_ONE" },
}

local GRAPH_WIDTH, GRAPH_HEIGHT = (CONTENT_WIDTH - 2 * GAP) / 2, 200
local RANGE_WIDTH = 110
local CLOCK_WIDTH = 40 -- what "20:15" needs under a bar
local MAX_RATE_BLOCKS = 36
local BLOCK_STEP_MINUTES = 5 -- a block lasts this, or a multiple of it in a long session
local GRAPH_REFRESH_SECONDS = 30

local RANGES = { "session", "day", "week", "all" }
local RANGE_LABELS = { session = "RANGE_SESSION", day = "RANGE_DAY", week = "RANGE_WEEK", all = "RANGE_ALL" }

--------------------------------------------------------------------------------
-- Formatting helpers
--------------------------------------------------------------------------------

--- Formats a level value without trailing zeros (34.50 -> 34.5, 35.00 -> 35).
local function FormatLevelValue(value)
    local text = ("%.2f"):format(value)
    text = text:gsub("(%..-)0+$", "%1"):gsub("%.$", "")
    return text
end

local function GetRangeStart(range)
    local now = time()
    if range == "day" then
        return now - ns.DAY
    elseif range == "week" then
        return now - ns.WEEK
    elseif range == "all" then
        return 0
    end
    return ns.Tracker:GetSession().startedAt
end

--------------------------------------------------------------------------------
-- Data builders
--------------------------------------------------------------------------------

--- Builds the level progress points (time, level + fraction) of the range.
local function BuildProgressPoints(range)
    local since = GetRangeStart(range)
    local samples = ns.char.samples
    local points = {}
    for i = 1, #samples.t do
        if samples.t[i] >= since then
            points[#points + 1] = { samples.t[i], samples.v[i] }
        end
    end
    -- Live point so the line always reaches "now".
    local xp, maxXP, level = ns.Tracker:GetSnapshot()
    if xp and maxXP and level and maxXP > 0 then
        points[#points + 1] = { time(), level + xp / maxXP }
    end
    return points
end

--- Groups the session gains into time blocks expressed as XP/hour.
local function BuildRateBlocks()
    local session = ns.Tracker:GetSession()
    local now = time()
    local elapsed = math.max(ns.MINUTE, now - session.startedAt)
    local steps = math.max(1, math.ceil(elapsed / ns.MINUTE / MAX_RATE_BLOCKS / BLOCK_STEP_MINUTES))
    local blockSeconds = steps * BLOCK_STEP_MINUTES * ns.MINUTE
    local count = math.max(1, math.ceil(elapsed / blockSeconds))

    local sums = {}
    local times, amounts = session.gains.t, session.gains.a
    for i = 1, #times do
        local index = math.floor((times[i] - session.startedAt) / blockSeconds) + 1
        if index >= 1 and index <= count then
            sums[index] = (sums[index] or 0) + amounts[i]
        end
    end

    local groups = {}
    local color = Theme.colors.plot
    for index = 1, count do
        local blockStart = session.startedAt + (index - 1) * blockSeconds
        local blockEnd = math.min(now, blockStart + blockSeconds)
        local duration = math.max(ns.MINUTE, blockEnd - blockStart)
        local xp = sums[index] or 0
        local rate = xp * ns.HOUR / duration
        groups[index] = {
            label = date("%H:%M", blockStart),
            stacks = { { { value = rate, color = color } } },
            blockStart = blockStart,
            blockEnd = blockEnd,
            xp = xp,
            rate = rate,
        }
    end
    return groups
end

--------------------------------------------------------------------------------
-- View
--------------------------------------------------------------------------------

--- Creates the bar of the level, between this level and the next one, and its legend.
function Overview:BuildLevel(content)
    self.level = Theme:CreateText(content, "level")
    self.level:SetPoint("LEFT", content, "TOPLEFT", 0, -LEVEL_HEIGHT / 2)
    self.nextLevel = Theme:CreateText(content, "level", "RIGHT")
    self.nextLevel:SetPoint("RIGHT", content, "TOPRIGHT", 0, -LEVEL_HEIGHT / 2)
    self.nextLevel:SetTextColor(unpack(Theme.colors.muted))

    local bar = Theme:CreateXPBar(content, true)
    bar:SetSize(CONTENT_WIDTH - 2 * LEVEL_WIDTH, BAR_HEIGHT)
    bar:SetPoint("TOP", 0, (BAR_HEIGHT - LEVEL_HEIGHT) / 2)
    self.xpMotion = ns.ProgressMotion.New(bar)

    local texts = CreateFrame("Frame", nil, bar)
    texts:SetAllPoints()
    texts:SetFrameLevel(bar:GetFrameLevel() + BAR_TEXT_LEVEL)
    self.xp = Theme:CreateText(texts, "normal")
    self.xp:SetPoint("LEFT", BAR_TEXT_PADDING, 0)
    self.percent = Theme:CreateText(texts, "normal", "RIGHT")
    self.percent:SetPoint("RIGHT", -BAR_TEXT_PADDING, 0)

    self.remaining = Theme:CreateText(content, "muted", "RIGHT")
    self.remaining:SetPoint("TOPRIGHT", -LEVEL_WIDTH, LEGEND_TOP)
    self.legend = Theme:CreateText(content, "muted")
    self.legend:SetPoint("TOPLEFT", LEVEL_WIDTH, LEGEND_TOP)
    self.legend:SetPoint("RIGHT", self.remaining, "LEFT", -GAP, 0)
end

function Overview:BuildTiles(content)
    local width = (CONTENT_WIDTH - GAP * 3) / 4
    self.tiles = {}
    for index, key in ipairs({ "STAT_ETA", "STAT_RATE", "STAT_SESSION_XP", "STAT_SESSION_TIME" }) do
        local tile = Theme:CreateStat(content, key)
        tile:SetWidth(width)
        tile:SetPoint("TOPLEFT", (index - 1) * (width + GAP), TILES_TOP)
        self.tiles[index] = tile
    end
end

--- Creates "about 163 kills or 14 quests or 3 runs", each in a box. What is not known yet has none.
function Overview:BuildWays(content)
    local line = CreateFrame("Frame", nil, content)
    line:SetSize(CONTENT_WIDTH, WAY_HEIGHT)
    line:SetPoint("TOPLEFT", 0, WAYS_TOP)
    line.intro = Theme:CreateText(line, "muted")
    line.intro:SetPoint("LEFT")
    Theme:SetLocalizedText(line.intro, "ACTIONS_TO_LEVEL")
    for index in ipairs(WAYS) do
        local box = CreateFrame("Frame", nil, line)
        box:SetHeight(WAY_HEIGHT)
        Theme:CreateTexture(box, Theme.colors.soft, "BACKGROUND"):SetAllPoints()
        box.count = Theme:CreateText(box, "value")
        box.unit = Theme:CreateText(box, "muted")
        box.unit:SetPoint("LEFT", box.count, "RIGHT", WAY_TEXT_GAP, 0)
        box.before = Theme:CreateText(box, "muted") -- the "or" between this box and the last one
        box.before:SetPoint("RIGHT", box, "LEFT", -GAP, 0)
        Theme:SetLocalizedText(box.before, "ACTIONS_OR")
        line[index] = box
    end
    self.ways = line
end

function Overview:BuildGraphs(content)
    local function AddGraph(key, side)
        local heading = Theme:CreateHeading(content, key)
        heading:SetWidth(GRAPH_WIDTH)
        heading:SetPoint("TOP" .. side, 0, GRAPHS_TOP)
        local graph = ns.Graph:Create(content)
        graph:SetSize(GRAPH_WIDTH, GRAPH_HEIGHT)
        graph:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -GAP)
        return graph, heading
    end
    self.rateGraph = AddGraph("GRAPH_RATE_TITLE", "LEFT")
    local heading
    self.progressGraph, heading = AddGraph("GRAPH_PROGRESS_TITLE", "RIGHT")

    self.range = Theme:CreateDropdown(heading, RANGE_WIDTH, function()
        local options = {}
        for index, range in ipairs(RANGES) do
            options[index] = { value = range, label = L[RANGE_LABELS[range]] }
        end
        return options
    end, function()
        return ns.settings.panel.range
    end, function(range)
        ns.settings.panel.range = range
        self:RefreshGraphs()
    end)
    self.range:SetPoint("RIGHT")
end

function Overview:Build(content)
    self:BuildLevel(content)
    self:BuildTiles(content)
    self:BuildWays(content)
    self:BuildGraphs(content)
end

--- True when there is no next level. A player who turned the experience off still has one.
local function IsAtCap(estimate)
    return estimate.atMaxLevel or (estimate.blocked and not estimate.disabled)
end

--- What the colors of the bar are, for the ones it has.
local function FormatLegend(estimate)
    local rested, quests = "", ""
    if estimate.rested > 0 then
        rested = ("%s %s %s"):format(
            Theme.Swatch(Theme.colors.rested, SWATCH_SIZE),
            L["TOOLTIP_RESTED"],
            ns.FormatInteger(estimate.rested)
        )
    end
    if estimate.questReadyXP > 0 and estimate.maxXP > 0 then
        local reached = math.floor((estimate.xp + estimate.questReadyXP) / estimate.maxXP * 100)
        local key = reached >= 100 and "OVERVIEW_QUESTS_LEVEL_UP" or "OVERVIEW_QUESTS_REACH"
        local text = L[key]:format(estimate.questReadyCount, reached)
        quests = Theme.Swatch(Theme.sourceColors.quest, SWATCH_SIZE) .. " " .. text
    end
    return rested .. (rested ~= "" and quests ~= "" and LEGEND_SPACE or "") .. quests
end

function Overview:RefreshLevel(estimate)
    local isAtCap = IsAtCap(estimate)
    self.level:SetText(estimate.level)
    self.nextLevel:SetText(isAtCap and "" or estimate.level + 1)
    if isAtCap then
        self.xpMotion:Set(1, 1, 1)
    else
        self.xpMotion:Set(ns.Launcher.GetBarValues(estimate))
    end
    if isAtCap or estimate.disabled then
        self.xp:SetText(L[isAtCap and "LAUNCHER_MAX_LEVEL" or "TOOLTIP_XP_DISABLED"])
        self.percent:SetText("")
        self.legend:SetText("")
        self.remaining:SetText("")
        return
    end
    self.xp:SetText(ns.FormatInteger(estimate.xp) .. " / " .. ns.FormatInteger(estimate.maxXP))
    self.percent:SetText(("%.1f%%"):format(estimate.progress * 100))
    self.legend:SetText(FormatLegend(estimate))
    self.remaining:SetText(L["OVERVIEW_LEFT"]:format(ns.FormatInteger(estimate.remaining)))
end

--- Shares the line among the ways to level up that are known.
function Overview:RefreshWays(estimate)
    local line, known = self.ways, 0
    local isLeveling = not (estimate.atMaxLevel or estimate.blocked)
    for index, way in ipairs(WAYS) do
        local count = isLeveling and estimate[way[1]]
        line[index]:SetShown(count and true or false)
        if count then
            known = known + 1
            line[index].count:SetText(ns.FormatInteger(count))
            line[index].unit:SetText(L[count == 1 and way[3] or way[2]])
        end
    end
    line:SetShown(known > 0)
    if known == 0 then
        return
    end
    local left = line.intro:GetStringWidth() + GAP
    local between = line[1].before:GetStringWidth() + 2 * GAP
    local width = (CONTENT_WIDTH - left - (known - 1) * between) / known
    local isFirst = true
    for _, box in ipairs(line) do
        if box:IsShown() then
            box:SetWidth(width)
            box:SetPoint("LEFT", left, 0)
            box.count:SetPoint(
                "LEFT",
                (width - box.count:GetStringWidth() - WAY_TEXT_GAP - box.unit:GetStringWidth()) / 2,
                0
            )
            box.before:SetShown(not isFirst)
            left, isFirst = left + width + between, false
        end
    end
end

function Overview:RefreshStats()
    local estimate = ns.Tracker:GetEstimate()
    local rate = estimate.rate or estimate.sessionRate
    if IsAtCap(estimate) then
        self.tiles[1].value:SetText(L["LAUNCHER_MAX_LEVEL"])
    else
        self.tiles[1].value:SetText(ns.FormatDuration(estimate.eta))
    end
    self.tiles[2].value:SetText(rate and ns.FormatNumber(rate) or L["DURATION_UNKNOWN"])
    self.tiles[3].value:SetText(ns.FormatInteger(estimate.sessionXP))
    self.tiles[4].value:SetText(ns.FormatDuration(estimate.sessionTime))
    self:RefreshLevel(estimate)
    self:RefreshWays(estimate)
end

function Overview:RefreshGraphs()
    local range = ns.settings.panel.range
    local points = BuildProgressPoints(range)
    local span = #points > 1 and (points[#points][1] - points[1][1]) or 0
    local showsDays = span > 2 * ns.DAY

    self.progressGraph:SetData({
        kind = "line",
        series = { { points = points, color = Theme.colors.plot } },
        yFormatter = FormatLevelValue,
        xFormatter = function(value)
            return showsDays and ns.FormatShortDate(value) or date("%H:%M", value)
        end,
        tooltip = function(tooltip, point)
            tooltip:AddLine(ns.FormatShortDate(point[1], true), 1, 1, 1)
            tooltip:AddLine(
                L["GRAPH_POINT_LEVEL"]:format(point[2]),
                Theme.colors.accent[1],
                Theme.colors.accent[2],
                Theme.colors.accent[3]
            )
        end,
    })

    self.rateGraph:SetData({
        kind = "bars",
        groups = BuildRateBlocks(),
        labelWidth = CLOCK_WIDTH,
        yFormatter = ns.FormatNumber,
        tooltip = function(tooltip, group)
            local muted = Theme.colors.muted
            tooltip:AddLine(("%s - %s"):format(date("%H:%M", group.blockStart), date("%H:%M", group.blockEnd)), 1, 1, 1)
            tooltip:AddDoubleLine(L["TOOLTIP_XP"], ns.FormatInteger(group.xp), muted[1], muted[2], muted[3], 1, 1, 1)
            tooltip:AddDoubleLine(L["STAT_RATE"], ns.FormatNumber(group.rate), muted[1], muted[2], muted[3], 1, 1, 1)
        end,
    })
    self.lastGraphRefresh = GetTime()
end

function Overview:Refresh()
    self.range:Refresh()
    self:RefreshStats()
    self:RefreshGraphs()
end

function Overview:OnTick()
    self:RefreshStats()
    if not self.lastGraphRefresh or GetTime() - self.lastGraphRefresh >= GRAPH_REFRESH_SECONDS then
        self:RefreshGraphs()
    end
end

ns.MainPanel:RegisterView(Overview)
