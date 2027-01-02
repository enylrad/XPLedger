--[[----------------------------------------------------------------------------
    Levelkin - Sources view
    Where the experience of the selected character came from, on the current
    level or on all of them:
      - tiles (experience, kills, quests, rested bonus)
      - a bar with the share of each source
      - the sources and the activities, the one that gave the most first
------------------------------------------------------------------------------]]

local _, ns = ...

local Theme = ns.Theme
local L = ns.L

local Sources = { id = "sources", label = "PAGE_SOURCES", followsSelection = true }

local CONTENT_WIDTH = ns.MainPanel.CONTENT_WIDTH
local COLUMN_GAP = 16
local COLUMN_WIDTH = (CONTENT_WIDTH - COLUMN_GAP) / 2

-- Where each part of the page starts, from its top.
local STACK_TOP, COLUMNS_TOP = -60, -116

local STACK_HEIGHT = 30
local ROWS_TOP = Theme.HEADING_HEIGHT + 6 -- from the top of a column
local ROW_HEIGHT = 38
local BAR_TOP, BAR_HEIGHT = -18, 9
local AMOUNT_WIDTH = 70 -- what the experience takes at the right of its share

local SCOPES = {
    { value = "level", label = "SCOPE_LEVEL" },
    { value = "all", label = "SCOPE_ALL" },
}

--------------------------------------------------------------------------------
-- A column
--------------------------------------------------------------------------------

local function CreateColumnRow(column, index)
    local row = CreateFrame("Frame", nil, column)
    row:SetPoint("TOPLEFT", 0, -ROWS_TOP - (index - 1) * ROW_HEIGHT)
    row:SetSize(COLUMN_WIDTH, ROW_HEIGHT)
    row.name = Theme:CreateText(row, "normal")
    row.name:SetPoint("TOPLEFT")
    row.amount = Theme:CreateText(row, "muted", "RIGHT")
    row.amount:SetPoint("TOPRIGHT")
    row.share = Theme:CreateText(row, "normal", "RIGHT")
    row.share:SetPoint("TOPRIGHT", -AMOUNT_WIDTH, 0)

    local track = Theme:CreateTexture(row, Theme.colors.track, "BACKGROUND")
    track:SetPoint("TOPLEFT", 0, BAR_TOP)
    track:SetSize(COLUMN_WIDTH, BAR_HEIGHT)
    row.bar = Theme:CreateTexture(row, { 1, 1, 1 })
    row.bar:SetPoint("TOPLEFT", track, "TOPLEFT")
    row.bar:SetHeight(BAR_HEIGHT)
    return row
end

--- Creates a column with a heading, a row for each bucket that gave something and a line with the ones that did not.
local function CreateColumn(parent, titleKey, buckets, colors, labelPrefix)
    local column = CreateFrame("Frame", nil, parent)
    column:SetSize(COLUMN_WIDTH, ROWS_TOP + #buckets * ROW_HEIGHT)
    local heading = Theme:CreateHeading(column, titleKey)
    heading:SetPoint("TOPLEFT")
    heading:SetPoint("TOPRIGHT")

    local rows, order, values = {}, {}, {}
    for i in ipairs(buckets) do
        rows[i], order[i] = CreateColumnRow(column, i), i
    end
    local others = Theme:CreateText(column, "muted")
    others:SetWidth(COLUMN_WIDTH)

    local function GaveMore(one, other)
        local oneXP, otherXP = values[buckets[one]] or 0, values[buckets[other]] or 0
        if oneXP == otherXP then
            return one < other
        end
        return oneXP > otherXP
    end

    --- Fills the column with an { [bucket] = xp } map.
    function column:SetValues(newValues)
        values = newValues
        table.sort(order, GaveMore)
        local total = 0
        for _, bucket in ipairs(buckets) do
            total = total + (values[bucket] or 0)
        end

        local shown, missing = 0, nil
        for i, row in ipairs(rows) do
            local bucket = buckets[order[i]]
            local xp, name = values[bucket] or 0, L[labelPrefix .. bucket]
            row:SetShown(xp > 0)
            if xp > 0 then
                shown = i
                row.name:SetText(name)
                row.share:SetText(ns.FormatPercent(xp / total))
                row.amount:SetText(ns.FormatInteger(xp))
                row.bar:SetVertexColor(unpack(colors[bucket]))
                ns.PageMotion:Grow(row.bar, "SetWidth", COLUMN_WIDTH * xp / total)
            else
                missing = missing and missing .. ", " .. name or name
            end
        end

        others:SetPoint("TOPLEFT", 0, -ROWS_TOP - shown * ROW_HEIGHT)
        if total == 0 then
            others:SetText(L["SOURCES_EMPTY"])
        else
            others:SetText(missing and L["SOURCES_WITHOUT_XP"]:format(missing) or "")
        end
    end

    return column
end

--------------------------------------------------------------------------------
-- View
--------------------------------------------------------------------------------

function Sources:Build(content)
    self.scope = Theme:CreateSegmented(content, SCOPES, function()
        return ns.settings.panel.sourcesScope
    end, function(value)
        ns.settings.panel.sourcesScope = value
        self:Refresh()
    end)
    self.scope:SetPoint("RIGHT", content.header)

    self.tiles =
        ns.MainPanel.CreateTiles(content, { "STATS_XP_TOTAL", "STATS_KILLS", "STATS_QUESTS", "SOURCES_RESTED" })

    self.stack = Theme:CreateSourceBar(content, CONTENT_WIDTH, STACK_HEIGHT, true)
    self.stack:SetPoint("TOPLEFT", 0, STACK_TOP)
    Theme:AddRim(self.stack)

    self.bySource = CreateColumn(content, "SOURCES_BY_SOURCE", ns.Sources.SOURCES, Theme.sourceColors, "SOURCE_")
    self.bySource:SetPoint("TOPLEFT", 0, COLUMNS_TOP)
    self.byContext = CreateColumn(content, "SOURCES_BY_CONTEXT", ns.Sources.CONTEXTS, Theme.contextColors, "CONTEXT_")
    self.byContext:SetPoint("TOPLEFT", COLUMN_WIDTH + COLUMN_GAP, COLUMNS_TOP)
end

--- The experience of the rested bonus in all the levels, which the totals do not keep.
local function SumRested(record)
    local rested = 0
    for _, level in pairs(record.levels or {}) do
        rested = rested + (level.rested or 0)
    end
    return rested
end

function Sources:Refresh()
    self.scope:Refresh()
    local record = ns.MainPanel:GetViewedRecord()
    local isLevel = ns.settings.panel.sourcesScope == "level"
    local data, rested
    if isLevel then
        data = record.levels and record.levels[record.level] or {}
        rested = data.rested
    else
        data, rested = record.totals or {}, SumRested(record)
    end

    local tiles = self.tiles
    Theme:SetLocalizedText(tiles[1].label, isLevel and "SOURCES_LEVEL_XP" or "STATS_XP_TOTAL")
    tiles[1].value:SetText(ns.FormatInteger(data.xp))
    tiles[2].value:SetText(ns.FormatInteger(data.kills))
    tiles[3].value:SetText(ns.FormatInteger(data.quests))
    tiles[4].value:SetText(ns.FormatInteger(rested))

    self.stack:SetSources(data.sources or {})
    self.bySource:SetValues(data.sources or {})
    self.byContext:SetValues(data.contexts or {})
end

ns.MainPanel:RegisterView(Sources)
