--[[----------------------------------------------------------------------------
    XPLedger - Views of the statistics
    Dozens of leveling statistics of the selected character or of the whole
    account, in four views:
      Figures   what the history adds up to (levels, sessions, runs...)
      When      experience per weekday and per hour, days played, streaks
      Zones     experience per zone
      Prey      most killed creatures and best rewarded quests
    The friends ranking has its own view (see Friends), built from the same
    blocks (ns.StatsBlocks).
------------------------------------------------------------------------------]]

local _, ns = ...

local Theme = ns.Theme
local L = ns.L

local CONTENT_WIDTH = ns.MainPanel.CONTENT_WIDTH
local TILE_GAP = 8
local TILE_HEIGHT = 48
local COLUMN_GAP = 16
local COLUMN_WIDTH = (CONTENT_WIDTH - COLUMN_GAP) / 2

-- The tables of Zones and Prey: the mark of where the list is goes at their right.
local THUMB_ROOM = 10
local TABLE_TOP, ZONE_ROWS, ZONE_ROW_HEIGHT = -60, 10, 28
local PREY_HEADING_TOP, PREY_TABLE_TOP, PREY_ROWS, PREY_ROW_HEIGHT = -58, -92, 8, 26
local LIVE_REFRESH_SECONDS = 30 -- the running session keeps growing without gains

-- A group of Figures: a heading, and a row for each figure.
local GROUP_ROW_HEIGHT, GROUP_GAP = 20, 7
local GROUP_COLUMNS = {
    { x = 8, width = 150, justify = "LEFT", role = "muted" },
    { x = 160, width = 174, justify = "RIGHT", role = "normal" },
}
local SOURCES_TOP, SOURCES_HEIGHT, SOURCES_GAP = 6, 16, 5 -- the bar under the last heading, and its legend
local SWATCH_SIZE, LEGEND_SPACE = 8, "   "

-- The graphs and the tiles of When, from the top of the page.
local GRAPH_TOP, GRAPH_HEIGHT = -36, 176
local DAY_TILES_TOP, STREAK_TILES_TOP = -232, -288

--------------------------------------------------------------------------------
-- Formatting helpers
--------------------------------------------------------------------------------

local UNKNOWN = function()
    return L["DURATION_UNKNOWN"]
end

local function Percent(share)
    return share and ns.FormatPercent(share) or UNKNOWN()
end

local function Count(value)
    return value and ns.FormatInteger(value) or UNKNOWN()
end

local function Rate(value)
    return value and ns.FormatNumber(value) or UNKNOWN()
end

--- How long the bar of a value is, beside the one of the best.
local function Share(value, best)
    return best > 0 and value / best or 0
end

local function WeekdayName(weekday)
    return L["STATS_WEEKDAY_" .. weekday]
end

local function HourRange(hour)
    return ("%02d:00 - %02d:00"):format(hour, (hour + 1) % 24)
end

--- Name of the character holding a value (account scope only).
local function Holder(entry)
    local record = entry and entry.key and ns.db.characters[entry.key]
    return record and ns.MainPanel.FormatCharacterName(record) or nil
end

--- Tooltip that names the holder of an account-wide best.
local function HolderTooltip(entry, extra)
    if not extra and not ns.MainPanel:IsAccountViewed() then
        return nil
    end
    return function(tooltip)
        if extra then
            extra(tooltip)
        end
        local holder = ns.MainPanel:IsAccountViewed() and Holder(entry)
        if holder then
            Theme.AddPair(tooltip, L["STATS_HOLDER"], holder)
        end
    end
end

--------------------------------------------------------------------------------
-- The figures, in the groups of each side of the page. A figure is { label, function(data) return value, tooltip end }
--------------------------------------------------------------------------------

local LEFT_GROUPS = {
    {
        title = "TAB_LEVELS",
        {
            "STATS_PLAYED",
            function(data)
                return ns.FormatDuration(data.totalPlayed > 0 and data.totalPlayed or nil)
            end,
        },
        {
            "STATS_LEVELS_DONE",
            function(data)
                return ns.FormatInteger(data.completed)
            end,
        },
        {
            "STATS_LEVEL_AVERAGE",
            function(data)
                return ns.FormatDuration(data.averageLevel)
            end,
        },
        {
            "STATS_LEVEL_FASTEST",
            function(data)
                local entry = data.fastest
                if not entry then
                    return UNKNOWN()
                end
                return ("%s · %s"):format(L["LEVEL_SHORT"]:format(entry.level), ns.FormatDuration(entry.value)),
                    HolderTooltip(entry)
            end,
        },
        {
            "STATS_LEVEL_SLOWEST",
            function(data)
                local entry = data.slowest
                if not entry then
                    return UNKNOWN()
                end
                return ("%s · %s"):format(L["LEVEL_SHORT"]:format(entry.level), ns.FormatDuration(entry.value)),
                    HolderTooltip(entry)
            end,
        },
    },
    {
        title = "STATS_SESSIONS",
        {
            "STATS_SESSIONS",
            function(data)
                return ns.FormatInteger(data.sessions)
            end,
        },
        {
            "STATS_SESSION_AVERAGE",
            function(data)
                return ns.FormatDuration(data.averageSession)
            end,
        },
        {
            "STATS_SESSION_LONGEST",
            function(data)
                local entry = data.longestSession
                if not entry then
                    return UNKNOWN()
                end
                return ns.FormatDuration(entry.value),
                    HolderTooltip(entry, function(tooltip)
                        Theme.AddPair(tooltip, L["STATS_DATE"], ns.FormatDate(entry.at))
                    end)
            end,
        },
        {
            "STATS_SESSION_BEST",
            function(data)
                local entry = data.bestSession
                if not entry then
                    return UNKNOWN()
                end
                return L["RATE_PER_HOUR"]:format(Rate(entry.value)),
                    HolderTooltip(entry, function(tooltip)
                        Theme.AddPair(tooltip, L["STATS_DATE"], ns.FormatDate(entry.at))
                    end)
            end,
        },
    },
    {
        title = "PAGE_RUNS",
        {
            "STATS_RUNS_DONE",
            function(data)
                return ns.FormatInteger(data.runs)
            end,
        },
        {
            "STATS_RUN_FAVORITE",
            function(data)
                local entry = data.favoriteRun
                if not entry then
                    return UNKNOWN()
                end
                return entry.name,
                    function(tooltip)
                        Theme.AddPair(tooltip, L["STATS_TIMES"], ns.FormatInteger(entry.count))
                    end
            end,
        },
        {
            "STATS_RUN_BEST",
            function(data)
                local entry = data.bestRun
                if not entry then
                    return UNKNOWN()
                end
                return ("%s · %s"):format(Rate(entry.value), entry.name or "?"), HolderTooltip(entry)
            end,
        },
        {
            "STATS_INSTANCE_SHARE",
            function(data)
                return Percent(data.instanceShare)
            end,
        },
    },
}
local RIGHT_GROUPS = {
    {
        title = "STATS_GROUP_XP",
        {
            "STATS_XP_TOTAL",
            function(data)
                return ns.FormatInteger(data.xp)
            end,
        },
        {
            "STATS_RATE_AVERAGE",
            function(data)
                return Rate(data.averageRate)
            end,
        },
        {
            "STATS_BIGGEST_GAIN",
            function(data)
                local entry = data.biggestGain
                if not entry then
                    return UNKNOWN()
                end
                return ns.FormatInteger(entry.value),
                    HolderTooltip(entry, function(tooltip)
                        Theme.AddPair(tooltip, L["STATS_SOURCE"], L["SOURCE_" .. (entry.source or "other")])
                        Theme.AddPair(tooltip, L["STATS_LEVEL"], entry.level or "?")
                        Theme.AddPair(tooltip, L["STATS_DATE"], ns.FormatDate(entry.at, true))
                    end)
            end,
        },
        {
            "STATS_RESTED_SHARE",
            function(data)
                return Percent(data.restedShare)
            end,
        },
        {
            "STATS_TOP_SOURCE",
            function(data)
                local entry = data.topSource
                if not entry then
                    return UNKNOWN()
                end
                return ("%s · %s"):format(L["SOURCE_" .. entry.source], Percent(entry.share))
            end,
        },
    },
    {
        title = "STATS_GROUP_COMBAT",
        {
            "STATS_KILLS",
            function(data)
                return ns.FormatInteger(data.kills)
            end,
        },
        {
            "STATS_KILL_AVERAGE",
            function(data)
                return Rate(data.averageKill)
            end,
        },
        {
            "STATS_QUESTS",
            function(data)
                return ns.FormatInteger(data.quests)
            end,
        },
        {
            "STATS_QUEST_AVERAGE",
            function(data)
                return Rate(data.averageQuest)
            end,
        },
        {
            "STATS_DEATHS",
            function(data)
                return ns.FormatInteger(data.deaths)
            end,
        },
        {
            "STATS_DEADLIEST",
            function(data)
                local entry = data.deadliest
                if not entry then
                    return UNKNOWN()
                end
                return L["STATS_DEADLIEST_VALUE"]:format(entry.level, entry.value), HolderTooltip(entry)
            end,
        },
    },
}

--------------------------------------------------------------------------------
-- Building blocks
--------------------------------------------------------------------------------

local function SetTile(tile, value, tooltip)
    tile.value:SetText(value or UNKNOWN())
    tile.tooltip = tooltip
end

--------------------------------------------------------------------------------
-- Views
--------------------------------------------------------------------------------

--- Creates a view that gets the statistics of who is viewed in its Show(data).
local function CreateView(id, label)
    local view = { id = id, label = label, followsSelection = true, hasAccount = true }

    function view:Refresh()
        self.lastRefresh = GetTime()
        local isAccount = ns.MainPanel:IsAccountViewed()
        self:Show(isAccount and ns.Stats:CollectAccount() or ns.Stats:Collect(ns.MainPanel:GetViewedKey()))
    end

    function view:OnTick()
        if self.lastRefresh and GetTime() - self.lastRefresh < LIVE_REFRESH_SECONDS then
            return
        end
        if ns.MainPanel:IsAccountViewed() or ns.MainPanel:GetViewedKey() == ns.charKey then
            self:Refresh()
        end
    end

    return view
end

local Figures = CreateView("figures", "PAGE_FIGURES")
local When = CreateView("when", "PAGE_WHEN")
local Zones = CreateView("zones", "PAGE_ZONES")
local Prey = CreateView("prey", "PAGE_PREY")

--- Creates the heading of a part of the page, at the left half or at the right one.
local function CreateSideHeading(page, titleKey, left, top)
    local heading = Theme:CreateHeading(page, titleKey)
    heading:SetPoint("TOPLEFT", left, top)
    heading:SetWidth(COLUMN_WIDTH)
end

--- Creates the groups of a side, one under another, and adds their rows to `rows`. Returns where the next one goes.
local function CreateGroups(page, groups, left, rows)
    local top = 0
    for _, group in ipairs(groups) do
        CreateSideHeading(page, group.title, left, top)
        top = top - Theme.HEADING_HEIGHT
        local list = CreateFrame("Frame", nil, page)
        list:SetPoint("TOPLEFT", left, top)
        list:SetSize(COLUMN_WIDTH, #group * GROUP_ROW_HEIGHT)
        for index, figure in ipairs(group) do
            local row = Theme:CreateRow("Frame", list, GROUP_ROW_HEIGHT, index)
            Theme:AddRowCells(row, GROUP_COLUMNS)
            row.label, row.value = unpack(row.cells)
            Theme:SetLocalizedText(row.label, figure[1])
            row.read = figure[2]
            Theme:AttachTileTooltip(row)
            ns.RowLight.Add(row)
            rows[#rows + 1] = row
        end
        top = top - #group * GROUP_ROW_HEIGHT - GROUP_GAP
    end
    return top
end

function Figures:Build(page)
    self.rows = {}
    CreateGroups(page, LEFT_GROUPS, 0, self.rows)
    local left = COLUMN_WIDTH + COLUMN_GAP
    local top = CreateGroups(page, RIGHT_GROUPS, left, self.rows)

    CreateSideHeading(page, "STATS_GROUP_SOURCES", left, top)
    self.sources = Theme:CreateSourceBar(page, COLUMN_WIDTH, SOURCES_HEIGHT)
    self.sources:SetPoint("TOPLEFT", left, top - Theme.HEADING_HEIGHT - SOURCES_TOP)
    self.legend = Theme:CreateText(page, "muted")
    self.legend:SetPoint("TOPLEFT", self.sources, "BOTTOMLEFT", 0, -SOURCES_GAP)
    self.legend:SetWidth(COLUMN_WIDTH)
end

function When:Build(page)
    local function AddGraph(titleKey, left)
        CreateSideHeading(page, titleKey, left, 0)
        local graph = ns.Graph:Create(page)
        graph:SetPoint("TOPLEFT", left, GRAPH_TOP)
        graph:SetSize(COLUMN_WIDTH, GRAPH_HEIGHT)
        return graph
    end
    self.weekdayGraph = AddGraph("STATS_GRAPH_WEEKDAY", 0)
    self.hourGraph = AddGraph("STATS_GRAPH_HOUR", COLUMN_WIDTH + COLUMN_GAP)

    local best = { "STATS_BEST_WEEKDAY", "STATS_BEST_HOUR", "STATS_BEST_DAY", "STATS_DAY_AVERAGE" }
    local streaks = { "STATS_DAYS_PLAYED", "STATS_STREAK_LONGEST", "STATS_STREAK_CURRENT", "STATS_NIGHT_SHARE" }
    self.bestTiles = ns.MainPanel.CreateTiles(page, best, DAY_TILES_TOP)
    self.streakTiles = ns.MainPanel.CreateTiles(page, streaks, STREAK_TILES_TOP)
end

function Zones:Build(page)
    local keys = { "STATS_ZONE_TOP", "STATS_ZONE_FASTEST", "STATS_ZONE_KILLS", "STATS_ZONES" }
    self.tiles = ns.MainPanel.CreateTiles(page, keys)
    self.table = ns.Table.New(page, {
        { key = "STATS_COL_ZONE", width = 190, justify = "LEFT" },
        { key = "STATS_COL_XP", width = 74, justify = "RIGHT", role = "normal" },
        { width = 162, bar = Theme.colors.plot },
        { key = "STATS_COL_KILLS", width = 66, justify = "RIGHT" },
        { key = "STATS_COL_QUESTS", width = 72, justify = "RIGHT" },
        { key = "STATS_COL_RATE", width = 98, justify = "RIGHT", role = "normal" },
    }, CONTENT_WIDTH - THUMB_ROOM, ZONE_ROWS, ZONE_ROW_HEIGHT)
    self.table:SetPoint("TOPLEFT", 0, TABLE_TOP)
    self.table.scroll:AddThumb(self.table.list)
    self.table.tooltip = function(tooltip, zone)
        tooltip:AddLine(zone.name, 1, 1, 1)
        Theme.AddPair(tooltip, L["STATS_COL_XP"], ns.FormatInteger(zone.xp))
        Theme.AddPair(tooltip, L["STATS_ACTIVE_TIME"], ns.FormatDuration(zone.active))
    end
end

--- Creates a table under its heading, in the half of the page that starts at `left`.
local function CreatePreyTable(page, titleKey, columns, left)
    CreateSideHeading(page, titleKey, left, PREY_HEADING_TOP)
    local list = ns.Table.New(page, columns, COLUMN_WIDTH - THUMB_ROOM, PREY_ROWS, PREY_ROW_HEIGHT)
    list:SetPoint("TOPLEFT", left, PREY_TABLE_TOP)
    list.scroll:AddThumb(list.list)
    return list
end

function Prey:Build(page)
    local keys = { "STATS_MOB_TOP", "STATS_MOB_RICHEST", "STATS_MOBS", "STATS_QUEST_TOP" }
    self.tiles = ns.MainPanel.CreateTiles(page, keys)
    self.mobTable = CreatePreyTable(page, "STATS_CREATURES", {
        { key = "STATS_COL_MOB", width = 148, justify = "LEFT" },
        { key = "STATS_COL_KILLS", width = 52, justify = "RIGHT", role = "normal" },
        { width = 50, bar = Theme.sourceColors.mob },
        { key = "STATS_COL_XP", width = 62, justify = "RIGHT" },
    }, 0)
    self.mobTable.tooltip = function(tooltip, mob)
        tooltip:AddLine(mob.name, 1, 1, 1)
        Theme.AddPair(tooltip, L["STATS_COL_KILLS"], ns.FormatInteger(mob.kills))
        Theme.AddPair(tooltip, L["STATS_COL_XP"], ns.FormatInteger(mob.xp))
        Theme.AddPair(tooltip, L["STATS_XP_PER_KILL"], ns.FormatNumber(mob.xp / math.max(1, mob.kills)))
    end

    self.questTable = CreatePreyTable(page, "STATS_QUESTS", {
        { key = "STATS_COL_QUEST", width = 148, justify = "LEFT" },
        { key = "STATS_COL_XP", width = 58, justify = "RIGHT", role = "normal" },
        { width = 64, bar = Theme.sourceColors.quest },
        { key = "STATS_COL_LEVEL", width = 42, justify = "RIGHT" },
    }, COLUMN_WIDTH + COLUMN_GAP)
    self.questTable.tooltip = function(tooltip, quest)
        tooltip:AddLine(ns.Stats.QuestName(quest), 1, 1, 1, true)
        Theme.AddPair(tooltip, L["STATS_COL_XP"], ns.FormatInteger(quest.xp))
        Theme.AddPair(tooltip, L["STATS_LEVEL"], quest.level or "?")
        if quest.at then
            Theme.AddPair(tooltip, L["STATS_DATE"], ns.FormatDate(quest.at))
        end
        local holder = ns.MainPanel:IsAccountViewed() and Holder(quest)
        if holder then
            Theme.AddPair(tooltip, L["STATS_HOLDER"], holder)
        end
    end

    -- Since Midnight the kill message is often hidden from addons.
    local note = Theme:CreateText(page, "muted")
    note:SetPoint("BOTTOMLEFT", 0, 6)
    note:SetPoint("RIGHT", 0, 0)
    Theme:SetLocalizedText(note, "STATS_PREY_NOTE")
    note:SetShown(ns.Compat.flavor == "retail")
end

--------------------------------------------------------------------------------
-- Refresh
--------------------------------------------------------------------------------

function Figures:Show(data)
    for _, row in ipairs(self.rows) do
        SetTile(row, row.read(data))
    end
    self.sources:SetSources(data.sources)
    local legend = {}
    for _, source in ipairs(ns.Sources.SOURCES) do
        if (data.sources[source] or 0) > 0 then
            legend[#legend + 1] = Theme.Swatch(Theme.sourceColors[source], SWATCH_SIZE) .. " " .. L["SOURCE_" .. source]
        end
    end
    self.legend:SetText(#legend > 0 and table.concat(legend, LEGEND_SPACE) or L["SOURCES_EMPTY"])
end

--- A bar for each day or hour. The best one stands out.
local function BarGroups(buckets, first, last, label, best)
    local groups = {}
    for key = first, last do
        local bucket = buckets[key] or { xp = 0, active = 0 }
        groups[#groups + 1] = {
            label = label(key),
            stacks = { { { value = bucket.xp, color = Theme.colors[key == best and "accent" or "plotLow"] } } },
            key = key,
            xp = bucket.xp,
            active = bucket.active,
        }
    end
    return groups
end

function When:Show(data)
    local function BucketTooltip(title)
        return function(tooltip, group)
            tooltip:AddLine(title(group.key), 1, 1, 1)
            Theme.AddPair(tooltip, L["STATS_COL_XP"], ns.FormatInteger(group.xp))
            Theme.AddPair(tooltip, L["STATS_ACTIVE_TIME"], ns.FormatDuration(group.active))
            if group.active >= ns.MINUTE then
                Theme.AddPair(tooltip, L["STATS_COL_RATE"], ns.FormatNumber(group.xp / group.active * ns.HOUR))
            end
        end
    end
    local bestWeekday, bestHour, bestDay = data.bestWeekday, data.bestHour, data.bestDay
    self.weekdayGraph:SetData({
        kind = "bars",
        groups = bestWeekday and BarGroups(data.weekday, 1, 7, function(day)
            return L["STATS_WEEKDAY_SHORT_" .. day]
        end, bestWeekday.weekday),
        emptyText = L["STATS_NO_DATA"],
        tooltip = BucketTooltip(WeekdayName),
    })
    self.hourGraph:SetData({
        kind = "bars",
        groups = bestHour and BarGroups(data.hour, 0, 23, tostring, bestHour.hour),
        emptyText = L["STATS_NO_DATA"],
        tooltip = BucketTooltip(HourRange),
    })

    local best, streaks = self.bestTiles, self.streakTiles
    SetTile(best[1], bestWeekday and WeekdayName(bestWeekday.weekday))
    SetTile(best[2], bestHour and HourRange(bestHour.hour))
    SetTile(best[3], bestDay and ("%s · %s"):format(ns.Stats.FormatDay(bestDay.day), ns.FormatNumber(bestDay.xp)))
    SetTile(best[4], data.averageDay and ns.FormatNumber(data.averageDay))
    SetTile(streaks[1], ns.FormatInteger(data.daysPlayed))
    SetTile(streaks[2], L["STATS_DAYS_VALUE"]:format(data.longestStreak))
    SetTile(streaks[3], L["STATS_DAYS_VALUE"]:format(data.currentStreak))
    SetTile(streaks[4], Percent(data.nightShare))
end

function Zones:Show(data)
    local tiles = self.tiles
    local top, fastest, bloodiest = data.topZone, data.fastestZone, data.bloodiestZone
    SetTile(tiles[1], top and top.name, top and function(tooltip)
        Theme.AddPair(tooltip, L["STATS_COL_XP"], ns.FormatInteger(top.xp))
    end)
    SetTile(tiles[2], fastest and fastest.name, fastest and function(tooltip)
        Theme.AddPair(tooltip, L["STATS_COL_RATE"], ns.FormatNumber(fastest.rate))
    end)
    SetTile(tiles[3], bloodiest and bloodiest.name, bloodiest and function(tooltip)
        Theme.AddPair(tooltip, L["STATS_COL_KILLS"], ns.FormatInteger(bloodiest.kills))
    end)
    SetTile(tiles[4], ns.FormatInteger(#data.zoneList))

    self.table:SetEntries(data.zoneList, function(zone)
        return zone.name,
            ns.FormatInteger(zone.xp),
            Share(zone.xp, top.xp),
            Count(zone.kills),
            Count(zone.quests),
            Rate(zone.rate)
    end, "STATS_NO_DATA")
end

function Prey:Show(data)
    local tiles = self.tiles
    local mob, richest, quest = data.topMob, data.richestMob, data.topQuest
    SetTile(tiles[1], mob and mob.name, mob and function(tooltip)
        Theme.AddPair(tooltip, L["STATS_COL_KILLS"], ns.FormatInteger(mob.kills))
    end)
    SetTile(tiles[2], richest and richest.name, richest and function(tooltip)
        Theme.AddPair(tooltip, L["STATS_COL_XP"], ns.FormatInteger(richest.xp))
    end)
    SetTile(tiles[3], ns.FormatInteger(#data.mobList))
    SetTile(tiles[4], quest and ns.Stats.QuestName(quest), quest and HolderTooltip(quest, function(tooltip)
        Theme.AddPair(tooltip, L["STATS_COL_XP"], ns.FormatInteger(quest.xp))
    end))

    self.mobTable:SetEntries(data.mobList, function(entry)
        return entry.name, ns.FormatInteger(entry.kills), Share(entry.kills, mob.kills), ns.FormatInteger(entry.xp)
    end, "STATS_NO_DATA")
    self.questTable:SetEntries(data.questList, function(entry)
        return ns.Stats.QuestName(entry), ns.FormatInteger(entry.xp), Share(entry.xp, quest.xp), entry.level or "?"
    end, "STATS_NO_DATA")
end

-- Shared with the Friends view.
ns.StatsBlocks = {
    SetTile = SetTile,
    TILE_HEIGHT = TILE_HEIGHT,
    TILE_GAP = TILE_GAP,
}

for _, view in ipairs({ Figures, When, Zones, Prey }) do
    ns.MainPanel:RegisterView(view)
end
