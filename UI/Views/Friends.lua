--[[----------------------------------------------------------------------------
    XPLedger - Friends view
    The friends ranking (see Ranking): the account's characters and the
    Battle.net friends who share, in the order of what the player chooses.
    Clicking a row compares it, figure by figure, with the character that is
    playing, and also where the experience of each one came from.
------------------------------------------------------------------------------]]

local _, ns = ...

local Theme = ns.Theme
local TooltipParts = ns.TooltipParts
local L = ns.L

local Friends = { id = "friends", label = "PAGE_FRIENDS" }

local COLUMN_GAP = 16
local COLUMN_WIDTH = (ns.MainPanel.CONTENT_WIDTH - COLUMN_GAP) / 2
local RIGHT_COLUMN = COLUMN_WIDTH + COLUMN_GAP
local THUMB_ROOM = 10 -- the mark of where the list is goes at the right of the table
local ROWS, ROW_HEIGHT = 8, 37
local VALUE_TITLE, BAR = 4, 4 -- the column of the bar, whose title is also the one of the value beside it
local NOTE_BOTTOM = 2
local OPTIONS_WIDTH, BUTTON_HEIGHT, SORT_WIDTH, HEADER_GAP = 100, 22, 130, 8

-- The comparison, from the top of the page.
local NAMES_TOP, FIGURES_TOP, FIGURE_HEIGHT = -36, -54, 23
local FIGURE_PADDING, VALUE_WIDTH = 8, 92
local SHARES_TOP, SHARES_STEP, SHARES_HEIGHT = -292, 15, 10
local SHARES_NAME_WIDTH = 72
local LEGEND_TOP = -324

local SORTS = {
    { value = "deaths", label = "RANK_SORT_DEATHS" },
    { value = "level", label = "RANK_SORT_LEVEL" },
    { value = "rate", label = "RANK_SORT_RATE" },
    { value = "speed", label = "RANK_SORT_SPEED" },
    { value = "optimization", label = "RANK_SORT_OPTIMIZATION" },
}

--------------------------------------------------------------------------------
-- What is written
--------------------------------------------------------------------------------

--- Level with the part of it done, if it is known: "23 (45%)".
local function FormatLevel(entry)
    if not entry.progress then
        return tostring(entry.level)
    end
    -- Not rounded up: a level almost done is not a whole one.
    return ("%d (%d%%)"):format(entry.level, math.floor(entry.progress * 100 / ns.Ranking.PROGRESS_SCALE))
end

local function FormatRatio(ratio)
    return L["RANK_SPEED_VALUE"]:format(ratio)
end

local function FormatEfficiency(efficiency)
    return L["RANK_EFFICIENCY_VALUE"]:format(efficiency)
end

-- The name of each figure of Ranking.FIGURES, and how it is written.
local FIGURE_TEXTS = {
    level = { "CHAR_COL_LEVEL" }, -- see FormatFigure
    rate = { "STATS_COL_RATE", ns.FormatNumber },
    eta = { "STAT_ETA", ns.FormatDuration },
    efficiency = { "RANK_SORT_OPTIMIZATION", FormatEfficiency },
    speed = { "RANK_SPEED", FormatRatio },
    played = { "RANK_PLAYED", ns.FormatDuration },
    deaths = { "RANK_SORT_DEATHS", ns.FormatInteger },
    kills = { "STATS_KILLS", ns.FormatInteger },
    quests = { "STATS_QUESTS", ns.FormatInteger },
    runs = { "PAGE_RUNS", ns.FormatInteger },
}

local function FormatFigure(figure, entry)
    local value = entry and ns.Ranking.GetFigure(entry, figure.id)
    if not value then
        return L["DURATION_UNKNOWN"]
    end
    return figure.id == "level" and FormatLevel(entry) or FIGURE_TEXTS[figure.id][2](value)
end

-- How the table writes the value that gives the order, in little room.
local SORT_FORMATS = {
    deaths = ns.FormatInteger,
    level = math.floor,
    rate = ns.FormatNumber,
    speed = FormatRatio,
    optimization = FormatRatio,
}

local function DisplayName(entry, withRealm)
    return ns.ColorizeByClass(ns.Ranking.ShortName(entry.key, withRealm), entry.class)
end

local function FormatSeen(entry)
    if entry.mine then
        return Theme.Hex(Theme.colors.accent) .. L["RANK_MINE"] .. "|r"
    end
    local age = entry.seen and time() - entry.seen
    if not age then
        return L["DURATION_UNKNOWN"]
    end
    return age < ns.MINUTE and L["CHAR_SEEN_NOW"] or L["CHAR_SEEN_AGO"]:format(ns.FormatAge(age))
end

--- The shares of an entry, by the source of Sources that each one is of.
local function SharesBySource(entry)
    local sources = {}
    for _, item in ipairs(ns.Ranking.SOURCES) do
        sources[item.source] = entry and entry.shares and entry.shares[item.key]
    end
    return sources
end

--------------------------------------------------------------------------------
-- The ranking
--------------------------------------------------------------------------------

function Friends:CreateHeader(content)
    local options = Theme:CreateButton(content, "RANK_OPTIONS", OPTIONS_WIDTH, BUTTON_HEIGHT, function()
        ns.Options:Open()
    end)
    options:SetPoint("RIGHT", content.header)

    self.sortSelector = Theme:CreateDropdown(content, SORT_WIDTH, function()
        local sorts = {}
        for index, sort in ipairs(SORTS) do
            sorts[index] = { value = sort.value, label = L[sort.label] }
        end
        return sorts
    end, function()
        return ns.settings.panel.rankingSort
    end, function(value)
        ns.settings.panel.rankingSort = value
        self:Refresh()
    end)
    self.sortSelector:SetPoint("RIGHT", options, "LEFT", -HEADER_GAP, 0)

    local label = Theme:CreateText(content, "muted", "RIGHT")
    label:SetPoint("RIGHT", self.sortSelector, "LEFT", -HEADER_GAP, 0)
    Theme:SetLocalizedText(label, "RANK_SORT_BY")
end

function Friends:CreateTable(content)
    local columns = {
        { key = "RANK_COL_RANK", width = 18, justify = "CENTER" },
        { key = "RANK_COL_NAME", width = 84, justify = "LEFT", role = "normal" },
        { width = 32, justify = "LEFT" },
        { width = 66, bar = Theme.colors.plot },
        { width = 44, justify = "RIGHT", role = "normal" },
        { key = "RANK_COL_SEEN", width = 60, justify = "RIGHT" },
    }
    local ranking = ns.Table.New(content, columns, COLUMN_WIDTH - THUMB_ROOM, ROWS, ROW_HEIGHT)
    ranking:SetPoint("TOPLEFT")
    ranking.scroll:AddThumb(ranking.list)
    ranking.titles[VALUE_TITLE]:SetWidth(columns[BAR].width + columns[BAR + 1].width)
    ranking.tooltip = function(tooltip, entry)
        local sort = ns.settings.panel.rankingSort
        TooltipParts.AddHead(tooltip, DisplayName(entry, true), L["TOOLTIP_LEVEL"]:format(entry.level or 0))
        if entry.progress then
            TooltipParts.AddLevelProgress(tooltip, entry.progress / ns.Ranking.PROGRESS_SCALE)
        end
        -- The row already has the one that gives the order.
        if sort ~= "rate" and entry.rate then
            Theme.AddPair(tooltip, L["STATS_COL_RATE"], ns.FormatNumber(entry.rate))
        end
        if sort ~= "deaths" then
            Theme.AddPair(tooltip, L["RANK_SORT_DEATHS"], ns.FormatInteger(entry.deaths))
        end
        if not entry.current then
            TooltipParts.AddNote(tooltip, L["RANK_CLICK_HINT"])
        end
    end
    ranking.onClick = function(entry)
        if not entry.current then -- who is playing is always in the comparison
            self.selectedKey = entry.key
            self:Refresh()
        end
    end
    ranking.isSelected = function(entry)
        return entry.key == self.selectedKey
    end
    ranking.paint = function(cells, entry)
        local color = ns.GetClassColor(entry.class)
        if color then
            cells[BAR]:SetVertexColor(color.r, color.g, color.b)
        end
    end
    return ranking
end

function Friends:RefreshTable(entries)
    local sort = ns.settings.panel.rankingSort
    local format = SORT_FORMATS[sort] or SORT_FORMATS.deaths
    local top = entries[1] and ns.Ranking.GetSortValue(entries[1], sort) or 0
    for _, option in ipairs(SORTS) do
        if option.value == sort then
            self.table.titles[VALUE_TITLE]:SetText(L[option.label])
        end
    end
    self.table:SetEntries(entries, function(entry, rank)
        local value = ns.Ranking.GetSortValue(entry, sort)
        return rank,
            DisplayName(entry),
            L["LEVEL_SHORT"]:format(entry.level or 0),
            value and top > 0 and value / top or 0,
            value and format(value) or L["DURATION_UNKNOWN"],
            FormatSeen(entry)
    end)
end

--------------------------------------------------------------------------------
-- The comparison
--------------------------------------------------------------------------------

local function CreateFigure(list, figure, index)
    local row = Theme:CreateRow("Frame", list, FIGURE_HEIGHT, index)
    row.mine = Theme:CreateText(row, "normal")
    row.mine:SetPoint("LEFT", FIGURE_PADDING, 0)
    row.mine:SetWidth(VALUE_WIDTH)
    row.other = Theme:CreateText(row, "normal", "RIGHT")
    row.other:SetPoint("RIGHT", -FIGURE_PADDING, 0)
    row.other:SetWidth(VALUE_WIDTH)
    local label = Theme:CreateText(row, "muted", "CENTER")
    label:SetPoint("LEFT", row.mine, "RIGHT")
    label:SetPoint("RIGHT", row.other, "LEFT")
    Theme:SetLocalizedText(label, FIGURE_TEXTS[figure.id][1])
    return row
end

function Friends:CreateComparison(content)
    self.heading = Theme:CreateHeading(content, "RANK_YOU")
    self.heading:SetPoint("TOPLEFT", RIGHT_COLUMN, 0)
    self.heading:SetWidth(COLUMN_WIDTH)

    self.myName = Theme:CreateText(content, "normal")
    self.myName:SetPoint("TOPLEFT", RIGHT_COLUMN + FIGURE_PADDING, NAMES_TOP)
    self.myName:SetWidth(COLUMN_WIDTH / 2 - FIGURE_PADDING)
    self.otherName = Theme:CreateText(content, "normal", "RIGHT")
    self.otherName:SetPoint("TOPRIGHT", -FIGURE_PADDING, NAMES_TOP)
    self.otherName:SetWidth(COLUMN_WIDTH / 2 - FIGURE_PADDING)

    local list = CreateFrame("Frame", nil, content)
    list:SetPoint("TOPLEFT", RIGHT_COLUMN, FIGURES_TOP)
    list:SetSize(COLUMN_WIDTH, #ns.Ranking.FIGURES * FIGURE_HEIGHT)
    self.figures = {}
    for index, figure in ipairs(ns.Ranking.FIGURES) do
        self.figures[index] = CreateFigure(list, figure, index)
    end

    self.shares = {}
    for index = 1, 2 do -- of who is playing, and of the other one
        local top = SHARES_TOP - (index - 1) * SHARES_STEP
        local name = Theme:CreateText(content, "muted")
        local bar = Theme:CreateSourceBar(content, COLUMN_WIDTH - SHARES_NAME_WIDTH, SHARES_HEIGHT)
        bar:SetPoint("TOPRIGHT", 0, top)
        name:SetPoint("RIGHT", bar, "LEFT")
        name:SetWidth(SHARES_NAME_WIDTH)
        self.shares[index] = { name = name, bar = bar }
    end
    self.legend = Theme:CreateText(content, "muted")
    self.legend:SetPoint("TOPLEFT", RIGHT_COLUMN + SHARES_NAME_WIDTH, LEGEND_TOP)
    self.legend:SetWidth(COLUMN_WIDTH - SHARES_NAME_WIDTH)
end

--- Writes one side of a figure, which stands out if it is the better one.
local function WriteFigure(text, figure, entry, isBetter)
    local color = isBetter and Theme.colors.better or Theme.colors.text
    text:SetText(FormatFigure(figure, entry))
    text:SetTextColor(color[1], color[2], color[3])
end

--- Writes where the experience of each one came from, and what the colors mean.
function Friends:RefreshShares(mine, other)
    local seen = {}
    for index, entry in ipairs({ mine, other }) do
        local row, sources = self.shares[index], SharesBySource(entry)
        row.name:SetText(entry == mine and L["RANK_YOU"] or ns.Ranking.FirstName(entry.key))
        row.bar:SetSources(sources)
        for source, share in pairs(sources) do
            seen[source] = (seen[source] or 0) + share
        end
    end
    self.shares[2].name:SetShown(other ~= nil)
    self.shares[2].bar:SetShown(other ~= nil)
    self.legend:SetText(Theme.SourceLegend(seen) or L["RANK_SHARES_NONE"])
end

--- Compares who is playing with another entry, or only shows the first one if there is no other.
function Friends:RefreshComparison(mine, other)
    self.heading.text:SetText(other and L["RANK_VERSUS"]:format(ns.Ranking.FirstName(other.key)) or L["RANK_YOU"])
    self.myName:SetText(DisplayName(mine))
    self.otherName:SetText(other and DisplayName(other) or "")
    for index, figure in ipairs(ns.Ranking.FIGURES) do
        local row = self.figures[index]
        local better = other and ns.Ranking.GetBetter(figure, mine, other)
        WriteFigure(row.mine, figure, mine, better == mine)
        WriteFigure(row.other, figure, other, better ~= nil and better == other)
        row.other:SetShown(other ~= nil)
    end
    self:RefreshShares(mine, other)
end

--------------------------------------------------------------------------------
-- View
--------------------------------------------------------------------------------

function Friends:Build(content)
    self:CreateHeader(content)
    self.table = self:CreateTable(content)
    self:CreateComparison(content)

    self.note = Theme:CreateText(content, "muted")
    self.note:SetPoint("BOTTOMLEFT", 0, NOTE_BOTTOM)
    self.note:SetWidth(COLUMN_WIDTH)
end

--- Returns the entry of who is playing and the one to compare it with: the chosen one, or the first friend, or the
--- first of the others.
function Friends:FindCompared(entries)
    local mine, chosen, friend, first
    for _, entry in ipairs(entries) do
        if entry.current then
            mine = entry
        else
            chosen = chosen or entry.key == self.selectedKey and entry
            friend = friend or not entry.mine and entry
            first = first or entry
        end
    end
    return mine, chosen or friend or first
end

function Friends:Refresh()
    self.lastRefresh = GetTime()
    self.sortSelector:Refresh()

    local entries = ns.Ranking:GetEntries(ns.settings.panel.rankingSort)
    local mine, other = self:FindCompared(entries)
    self.selectedKey = other and other.key
    self:RefreshTable(entries)
    self:RefreshComparison(mine, other)
    self.note:SetText(L[ns.Ranking:IsActive() and "RANK_FOOTER" or "RANK_DISABLED"])
end

local LIVE_REFRESH_SECONDS = 30

function Friends:OnTick()
    if not self.lastRefresh or GetTime() - self.lastRefresh >= LIVE_REFRESH_SECONDS then
        self:Refresh()
    end
end

local function RefreshIfShown()
    if ns.MainPanel.activeView == Friends then
        ns.MainPanel:Refresh()
    end
end

for _, message in ipairs({
    ns.MESSAGES.RANKING_CHANGED,
    ns.MESSAGES.DEATH,
    ns.MESSAGES.DEATH_SYNC,
    ns.MESSAGES.LEVEL_UP,
}) do
    ns:RegisterMessage(message, RefreshIfShown)
end

--- Its button only shows while sharing is on (see MainPanel:LayoutViews).
function Friends:IsAvailable()
    return ns.Ranking:IsActive()
end

ns.MainPanel:RegisterView(Friends)
