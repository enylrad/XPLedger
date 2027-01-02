--[[----------------------------------------------------------------------------
    Levelkin - Levels view
    What each level took to the selected character:
      - tiles (current level, recent pace, total, comparison)
      - a bar for each level, beside the one of another character if the
        player compares them
      - a scrollable table with the details of every level
------------------------------------------------------------------------------]]

local _, ns = ...

local Theme = ns.Theme
local TooltipParts = ns.TooltipParts
local L = ns.L

local Levels = { id = "levels", label = "TAB_LEVELS", followsSelection = true }

local CONTENT_WIDTH = ns.MainPanel.CONTENT_WIDTH
local GAP = 8

-- Where each part of the page starts, from its top.
local HEADING_TOP, GRAPH_TOP, TABLE_TOP = -56, -92, -214

local GRAPH_HEIGHT = 118
local COMPARE_WIDTH = 150
local PLAQUE_ROOM = 214 -- what the heading leaves for its text at the left

local TABLE_WIDTH = 690 -- the mark of where the list is goes at its right
local HEADER_HEIGHT = 20
local ROW_HEIGHT = 26
local VISIBLE_ROWS = 6
local BAR_X, BAR_WIDTH, BAR_HEIGHT = 131, 86, 6
local SOURCES_WIDTH, SOURCES_HEIGHT = 150, 10
local SWATCH_SIZE = 8
local LIVE_REFRESH_SECONDS = 30 -- the level in progress grows with the time played

local COLUMNS = {
    { key = "LEVELS_COL_LEVEL", x = 0, width = 52, justify = "CENTER" },
    { key = "LEVELS_COL_PLAYED", x = 52, width = 65, justify = "RIGHT", role = "normal" },
    { key = "LEVELS_COL_REAL", x = 231, width = 78, justify = "RIGHT" },
    { key = "LEVELS_COL_XP", x = 313, width = 72, justify = "RIGHT", role = "normal" },
    { key = "LEVELS_COL_SOURCE", x = 399, width = SOURCES_WIDTH, justify = "LEFT" },
    { key = "LEVELS_COL_DIFF", x = 557, width = 126, justify = "RIGHT" },
}
local SOURCE_COLUMN, DIFF_COLUMN = 5, 6

--------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------

local function SortedLevels(record)
    local levels = {}
    for level in pairs(record and record.levels or {}) do
        levels[#levels + 1] = level
    end
    table.sort(levels)
    return levels
end

--- True for the level that the character is on. One that ended may not know what it took.
local function IsInProgress(entry)
    return not entry.endedAt and not entry.playedEnd
end

--- Played seconds of a level only when the level is finished, or nil.
local function CompletedPlayed(record, level)
    local entry = record.levels and record.levels[level]
    if entry and entry.playedEnd then
        return ns.History:GetLevelPlayed(record, level)
    end
    return nil
end

--- Picks the axis unit so labels stay readable.
local function ChooseUnit(maxSeconds)
    if maxSeconds >= 2 * ns.HOUR then
        return ns.HOUR, "h"
    end
    return ns.MINUTE, "m"
end

--- Formats a signed duration difference as "+1h 20m" / "-5m".
local function FormatDiff(seconds)
    local sign = seconds < 0 and "-" or "+"
    return sign .. ns.FormatDuration(math.abs(seconds))
end

--- Color of a difference: less time than the reference is better.
local function DiffColor(seconds)
    if seconds < 0 then
        return Theme.colors.better
    elseif seconds > 0 then
        return Theme.colors.worse
    end
    return Theme.colors.muted
end

--- Adds the share of each source of a level, which the table only shows with colors, and how many monsters and quests
--- it was.
local function AddSources(tooltip, entry)
    local sources, total = entry.sources or {}, 0
    for _, xp in pairs(sources) do
        total = total + xp
    end
    if total <= 0 then
        return
    end
    local counts = { mob = entry.kills, quest = entry.quests }
    local parts, lines = {}, {}
    for _, source in ipairs(ns.Sources.SOURCES) do
        local share, count = (sources[source] or 0) / total, counts[source] or 0
        if share > 0 then
            local color, name = Theme.sourceColors[source], L["SOURCE_" .. source]
            parts[#parts + 1] = { share = share, color = color }
            local label = count > 0 and ("%s (%s)"):format(name, ns.FormatInteger(count)) or name
            lines[#lines + 1] = { Theme.Swatch(color, SWATCH_SIZE) .. " " .. label, ns.FormatPercent(share) }
        end
    end
    TooltipParts.AddShareBar(tooltip, parts)
    for _, line in ipairs(lines) do
        Theme.AddPair(tooltip, line[1], line[2])
    end
end

--- Returns the lines about how long a level took, next to the ones before it, as { label, value }. `hasRow` is for the
--- one whose time is beside the pointer.
local function DescribePace(record, level, hasRow)
    local entry, lines = record.levels[level], {}
    local played = ns.History:GetLevelPlayed(record, level)
    local xp, rested = entry.xp or 0, entry.rested or 0
    if played and not hasRow then
        lines[#lines + 1] = { "LEVEL_PLAYED", ns.FormatDuration(played) }
    end
    -- What a partial level has is not all that its time gave.
    if not entry.partial and xp > 0 and played and played > 0 then
        lines[#lines + 1] = { "STATS_COL_RATE", ns.FormatNumber(xp / played * ns.HOUR) }
    end
    local change = ns.History:CompareWithAverage(record, level)
    if change and ns.Round(change) ~= 0 then
        local text = L[change < 0 and "LEVELS_AHEAD" or "LEVELS_BEHIND"]
        local difference = text:format(ns.FormatDuration(math.abs(change)))
        lines[#lines + 1] = { "LEVELS_VS_AVERAGE", Theme.Hex(DiffColor(change)) .. difference .. "|r" }
    end
    if rested > 0 then
        lines[#lines + 1] = { "SOURCES_RESTED", ns.FormatInteger(rested) }
    end
    return lines
end

--- Adds where the experience of a level of a character came from, and its pace.
local function AddLevel(tooltip, record, level, hasRow)
    local entry = record.levels[level]
    AddSources(tooltip, entry)
    for index, line in ipairs(DescribePace(record, level, hasRow)) do
        if index == 1 then
            TooltipParts.AddTitle(tooltip, L["LEVELS_PACE"])
        end
        Theme.AddPair(tooltip, L[line[1]], line[2])
    end
    if IsInProgress(entry) then
        TooltipParts.AddNote(tooltip, L["LEVELS_IN_PROGRESS"], Theme.colors.accent)
    elseif entry.partial then
        TooltipParts.AddNote(tooltip, L["LEVELS_PARTIAL"])
    end
end

--------------------------------------------------------------------------------
-- View
--------------------------------------------------------------------------------

--- Tells everything of a level, and of the same one of the other character. `hasRow` says that the pointer is on its
--- row, and not on its bar of the graph.
function Levels:FillTooltip(tooltip, level, hasRow)
    local record, compare = ns.MainPanel:GetViewedRecord(), self:GetCompareRecord()
    TooltipParts.AddHead(tooltip, L["TOOLTIP_LEVEL"]:format(level), ns.MainPanel.FormatCharacterName(record))
    if record.levels and record.levels[level] then
        AddLevel(tooltip, record, level, hasRow)
    end
    if compare and compare.levels and compare.levels[level] then
        TooltipParts.AddTitle(tooltip, ns.MainPanel.FormatCharacterName(compare))
        AddLevel(tooltip, compare, level)
    end
end

function Levels:CreateRow(index)
    local row = Theme:CreateRow("Frame", self.list, ROW_HEIGHT, index)
    row:EnableMouse(true)
    row.current = Theme:CreateTexture(row, Theme.colors.selection, "BACKGROUND")
    row.current:SetAllPoints()
    Theme:AddRowCells(row, COLUMNS)

    local track = Theme:CreateTexture(row, Theme.colors.track, "BORDER")
    track:SetPoint("LEFT", BAR_X, 0)
    track:SetSize(BAR_WIDTH, BAR_HEIGHT)
    row.bar = Theme:CreateTexture(row, Theme.colors.plot)
    row.bar:SetPoint("LEFT", track, "LEFT")
    row.bar:SetHeight(BAR_HEIGHT)
    row.sources = Theme:CreateSourceBar(row, SOURCES_WIDTH, SOURCES_HEIGHT)
    row.sources:SetPoint("LEFT", COLUMNS[SOURCE_COLUMN].x, 0)

    row:SetScript("OnEnter", function(selfRow)
        if selfRow.level then
            GameTooltip:SetOwner(selfRow, "ANCHOR_CURSOR")
            self:FillTooltip(GameTooltip, selfRow.level, true)
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", Theme.HideTooltip)
    ns.RowLight.Add(row)
    return row
end

--- Creates the graph under its heading, which also has who is who and the list to choose the other character.
function Levels:BuildGraph(content)
    local heading = Theme:CreateHeading(content, "LEVELS_TITLE")
    heading:SetPoint("TOPLEFT", 0, HEADING_TOP)
    heading:SetPoint("TOPRIGHT", 0, HEADING_TOP)

    self.compareDropdown = Theme:CreateDropdown(heading, COMPARE_WIDTH, function()
        local options = { { value = false, label = L["LEVELS_COMPARE_NONE"] } }
        local viewedKey = ns.MainPanel:GetViewedKey()
        for _, entry in ipairs(ns.Database:GetCharacterList()) do
            if entry.key ~= viewedKey then
                options[#options + 1] = {
                    value = entry.key,
                    label = ("%s (%d)"):format(ns.MainPanel.GetDisplayName(entry.record), entry.record.level or 0),
                    color = { ns.Compat.GetClassColor(entry.record.class) },
                }
            end
        end
        return options
    end, function()
        return self.compareKey or false
    end, function(value)
        self.compareKey = value or nil
        self:Refresh()
    end)
    self.compareDropdown:SetPoint("RIGHT")

    local label = Theme:CreateText(heading, "muted", "RIGHT")
    label:SetPoint("RIGHT", self.compareDropdown, "LEFT", -GAP, 0)
    Theme:SetLocalizedText(label, "LEVELS_COMPARE")
    self.legend = Theme:CreateText(heading, "muted", "RIGHT")
    self.legend:SetPoint("LEFT", PLAQUE_ROOM, 0)
    self.legend:SetPoint("RIGHT", label, "LEFT", -2 * GAP, 0)

    self.graph = ns.Graph:Create(content)
    self.graph:SetPoint("TOPLEFT", 0, GRAPH_TOP)
    self.graph:SetSize(CONTENT_WIDTH, GRAPH_HEIGHT)
end

function Levels:BuildTable(content)
    local tableFrame = CreateFrame("Frame", nil, content)
    tableFrame:SetPoint("TOPLEFT", 0, TABLE_TOP)
    tableFrame:SetSize(TABLE_WIDTH, HEADER_HEIGHT + ROW_HEIGHT * VISIBLE_ROWS)
    self.headers = Theme:CreateTableHeader(tableFrame, COLUMNS, -2, 1 - HEADER_HEIGHT)

    self.list = CreateFrame("Frame", nil, tableFrame)
    self.list:SetPoint("BOTTOMLEFT")
    self.list:SetSize(TABLE_WIDTH, ROW_HEIGHT * VISIBLE_ROWS)
    self.rows = {}
    for i = 1, VISIBLE_ROWS + 1 do
        self.rows[i] = self:CreateRow(i)
    end
    self.scroll = ns.ListScroll.New(self.list, self.rows, function()
        self:RefreshTable()
    end)
    self.scroll:AddThumb(self.list)
    self.tableEmpty = Theme:CreateText(self.list, "muted", "CENTER")
    self.tableEmpty:SetPoint("CENTER")
end

function Levels:Build(content)
    local tiles = { "LEVELS_CURRENT", "LEVELS_RECENT", "LEVELS_TOTAL", "LEVELS_RECENT_AVG" }
    self.tiles = ns.MainPanel.CreateTiles(content, tiles)
    self:BuildGraph(content)
    self:BuildTable(content)
end

function Levels:GetCompareRecord()
    return self.compareKey and ns.db.characters[self.compareKey]
end

--- Draws a bar for each level of the character, from the first one, and beside it what the other one took.
function Levels:RefreshGraph(record, compare)
    local levels, maxSeconds = self.rowLevels, 0
    for _, level in ipairs(levels) do
        local mine, theirs = ns.History:GetLevelPlayed(record, level), compare and CompletedPlayed(compare, level)
        maxSeconds = math.max(maxSeconds, mine or 0, theirs or 0)
    end
    local unitSeconds, unitSuffix = ChooseUnit(maxSeconds)

    local groups = {}
    for i = #levels, 1, -1 do
        local level = levels[i]
        local color = IsInProgress(record.levels[level]) and Theme.colors.accent or Theme.colors.plot
        local played = ns.History:GetLevelPlayed(record, level) or 0
        local stacks = { { { value = played / unitSeconds, color = color } } }
        if compare then
            local theirs = CompletedPlayed(compare, level) or 0
            stacks[2] = { { value = theirs / unitSeconds, color = Theme.compareColor } }
        end
        groups[#groups + 1] = { label = level, level = level, stacks = stacks }
    end

    self.graph:SetData({
        kind = "bars",
        groups = maxSeconds > 0 and groups or nil,
        yFormatter = function(value)
            return ("%g%s"):format(ns.Round(value, 1), unitSuffix)
        end,
        tooltip = function(tooltip, group)
            self:FillTooltip(tooltip, group.level)
        end,
    })
end

function Levels:RefreshTable()
    local record = ns.MainPanel:GetViewedRecord()
    local compare = self:GetCompareRecord()
    local levels = self.rowLevels or {}
    self.scroll:SetCount(#levels)

    local maxPlayed = 0
    for _, level in ipairs(levels) do
        maxPlayed = math.max(maxPlayed, ns.History:GetLevelPlayed(record, level) or 0)
    end

    self.headers[DIFF_COLUMN]:SetShown(compare and true or false)
    self.tableEmpty:SetText(#levels == 0 and L["LEVELS_EMPTY"] or "")

    local accent, muted, text = Theme.colors.accent, Theme.colors.muted, Theme.colors.text
    for i, row in ipairs(self.rows) do
        local level = levels[self.scroll:IndexOf(i)]
        row.level = level
        if level then
            local entry = record.levels[level]
            local played = ns.History:GetLevelPlayed(record, level)
            local cells = row.cells

            -- In progress: accent color. Partially tracked: muted with "*".
            local isCurrent = IsInProgress(entry)
            local levelText, levelColor = level, text
            if isCurrent then
                levelColor = accent
            elseif entry.partial then
                levelText, levelColor = level .. "*", muted
            end
            row.current:SetShown(isCurrent)
            cells[1]:SetText(levelText)
            cells[1]:SetTextColor(levelColor[1], levelColor[2], levelColor[3])

            cells[2]:SetText(ns.FormatDuration(played))
            local realTime = not entry.partial and entry.startedAt and entry.endedAt and entry.endedAt - entry.startedAt
                or nil
            cells[3]:SetText(ns.FormatDuration(realTime))
            cells[4]:SetText((entry.xp or 0) > 0 and ns.FormatInteger(entry.xp) or L["DURATION_UNKNOWN"])

            local hasSources = ns.History:GetTopSource(entry) ~= nil
            row.sources:SetShown(hasSources)
            row.sources:SetSources(entry.sources or {})
            cells[SOURCE_COLUMN]:SetText(hasSources and "" or L["DURATION_UNKNOWN"])

            local diffText = isCurrent and L["LEVELS_IN_PROGRESS"] or ""
            if compare and not isCurrent then
                local mine, theirs = CompletedPlayed(record, level), CompletedPlayed(compare, level)
                if mine and theirs then
                    local diff = mine - theirs
                    diffText = Theme.Hex(DiffColor(diff)) .. FormatDiff(diff) .. "|r"
                else
                    diffText = L["DURATION_UNKNOWN"]
                end
            end
            cells[DIFF_COLUMN]:SetText(diffText)

            local fill = maxPlayed > 0 and (played or 0) / maxPlayed or 0
            local barColor = isCurrent and accent or Theme.colors.plot
            row.bar:SetVertexColor(barColor[1], barColor[2], barColor[3])
            ns.PageMotion:Grow(row.bar, "SetWidth", BAR_WIDTH * fill)
            row.bar:SetShown(fill > 0)
            row:Show()
        else
            row:Hide()
        end
    end
end

function Levels:RefreshTiles(record, compare)
    local stats = ns.History:GetCharacterStats(record)
    local tiles = self.tiles

    local current = record.level and ns.History:GetLevelPlayed(record, record.level)
    tiles[1].value:SetText(
        current and ("%d  ·  %s"):format(record.level, ns.FormatDuration(current)) or L["DURATION_UNKNOWN"]
    )

    local last, previousAverage, recentAverage = ns.History:GetRecentPace(record)
    local pace = last and ns.FormatDuration(last.played) or L["DURATION_UNKNOWN"]
    tiles[2].tooltip = nil
    if last and previousAverage and previousAverage > 0 then
        local change = (last.played / previousAverage - 1) * 100
        local color = Theme.Hex(DiffColor(change))
        pace = ("%s %s%+d%%|r"):format(pace, color, ns.Round(change))
        tiles[2].tooltip = function(tooltip)
            Theme.AddPair(tooltip, L["LEVEL_SHORT"]:format(last.level), ns.FormatDuration(last.played))
            Theme.AddPair(tooltip, L["LEVELS_PREVIOUS_AVG"], ns.FormatDuration(previousAverage))
            local diff = FormatDiff(last.played - previousAverage)
            Theme.AddPair(tooltip, L["LEVELS_COL_DIFF"], ("%s%s (%+d%%)|r"):format(color, diff, ns.Round(change)))
        end
    end
    tiles[2].value:SetText(pace)

    tiles[3].value:SetText(stats.completed > 0 and ns.FormatDuration(stats.totalPlayed) or L["DURATION_UNKNOWN"])

    Theme:SetLocalizedText(tiles[4].label, compare and "LEVELS_DIFF_TOTAL" or "LEVELS_RECENT_AVG")
    tiles[4].tooltip = nil
    if compare then
        local diff, common = 0, 0
        for _, level in ipairs(SortedLevels(record)) do
            local mine, theirs = CompletedPlayed(record, level), CompletedPlayed(compare, level)
            if mine and theirs then
                diff, common = diff + mine - theirs, common + 1
            end
        end
        if common > 0 then
            local key = diff <= 0 and "LEVELS_AHEAD" or "LEVELS_BEHIND"
            local text = Theme.Hex(DiffColor(diff)) .. L[key]:format(ns.FormatDuration(math.abs(diff))) .. "|r"
            tiles[4].value:SetText(text)
            tiles[4].tooltip = function(tooltip)
                tooltip:AddLine(text, 1, 1, 1)
                tooltip:AddLine(
                    L["LEVELS_DIFF_TOTAL_DESC"]:format(common, ns.MainPanel.FormatCharacterName(compare)),
                    Theme.colors.muted[1],
                    Theme.colors.muted[2],
                    Theme.colors.muted[3],
                    true
                )
            end
        else
            tiles[4].value:SetText(L["DURATION_UNKNOWN"])
        end
    else
        tiles[4].value:SetText(ns.FormatDuration(recentAverage))
    end
end

function Levels:Refresh()
    local record = ns.MainPanel:GetViewedRecord()
    local comparesItself = self.compareKey == ns.MainPanel:GetViewedKey()
    if self.compareKey and (comparesItself or not ns.db.characters[self.compareKey]) then
        self.compareKey = nil
    end
    local compare = self:GetCompareRecord()
    self.compareDropdown:Refresh()

    local legend = ""
    if compare then
        legend = ("%s %s     %s %s"):format(
            Theme.Swatch(Theme.colors.plot, SWATCH_SIZE),
            ns.MainPanel.GetDisplayName(record),
            Theme.Swatch(Theme.compareColor, SWATCH_SIZE),
            ns.MainPanel.GetDisplayName(compare)
        )
    end
    self.legend:SetText(legend)

    -- Table rows: newest level first.
    local levels = SortedLevels(record)
    local rowLevels = {}
    for i = #levels, 1, -1 do
        rowLevels[#rowLevels + 1] = levels[i]
    end
    if self.viewedRecord ~= record then
        self.scroll:Jump(0)
        self.viewedRecord = record
    end
    self.rowLevels = rowLevels

    self:RefreshGraph(record, compare)
    self:RefreshTable()
    self:RefreshTiles(record, compare)
end

function Levels:OnTick()
    self.ticks = (self.ticks or 0) + 1
    if self.ticks % LIVE_REFRESH_SECONDS == 0 then
        self:Refresh()
    end
end

ns.MainPanel:RegisterView(Levels)
