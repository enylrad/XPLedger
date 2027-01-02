--[[----------------------------------------------------------------------------
    XPLedger - Runs view
    The dungeon, delve and scenario runs of the selected character: summary
    tiles and a table of the latest ones.
------------------------------------------------------------------------------]]

local _, ns = ...

local Theme = ns.Theme
local TooltipParts = ns.TooltipParts
local L = ns.L

local Runs = { id = "runs", label = "PAGE_RUNS", followsSelection = true }

local RUNS_TOP, RUN_ROWS, RUN_ROW_HEIGHT = -60, 9, 28
local RUNS_WIDTH = 690 -- the mark of where the list is goes at its right
local RATE_COLUMN, BAR_COLUMN = 5, 6

--------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------

--- Runs of a record, newest first, with the active run on top.
local function CollectRuns(record)
    local list = {}
    if record.activeRun then
        list[1] = record.activeRun
    end
    local runs = record.runs or {}
    for i = #runs, 1, -1 do
        list[#list + 1] = runs[i]
    end
    return list
end

local function FormatRate(rate)
    return rate and ns.FormatNumber(rate) or L["DURATION_UNKNOWN"]
end

--- Tells what was done in a run, and how its pace is next to the others, whose figures are `stats` (see Runs:GetStats).
local function FillTooltip(tooltip, run, stats)
    local rate = ns.Runs:GetRate(run)
    local kind = run.difficulty or L["RUNS_KIND_" .. (run.kind or "dungeon")]
    TooltipParts.AddHead(tooltip, run.name or "?", kind)
    if rate and stats.bestRate and stats.count > 1 then
        local share = math.min(1, rate / stats.bestRate)
        TooltipParts.AddShareBar(tooltip, { { share = share, color = Theme.colors.plot } })
        Theme.AddPair(tooltip, L["RUNS_SHARE"], ns.FormatPercent(share))
        TooltipParts.AddTitle(tooltip, L["TOOLTIP_RATE"])
        Theme.AddPair(tooltip, L["RUNS_OWN_BEST"], FormatRate(stats.bestRate))
        Theme.AddPair(tooltip, L["RUNS_OWN_AVERAGE"], FormatRate(stats.rate))
    end
    TooltipParts.AddTitle(tooltip, L["RUNS_DONE"])
    Theme.AddPair(tooltip, L["RUNS_KILLS"], ns.FormatInteger(run.kills))
    Theme.AddPair(tooltip, L["RUNS_QUESTS"], ns.FormatInteger(run.quests))
    Theme.AddPair(tooltip, L["RUNS_STARTED"], ns.FormatShortDate(run.startedAt, true))
    if not run.endedAt then
        TooltipParts.AddNote(tooltip, run.leftAt and L["RUNS_OUTSIDE"] or L["RUNS_IN_PROGRESS"], Theme.colors.accent)
    end
end

--------------------------------------------------------------------------------
-- View
--------------------------------------------------------------------------------

function Runs:Build(content)
    local exportButton = Theme:CreateButton(content, "EXPORT_RUNS", 100, 22, function()
        ns.MainPanel:ShowExport("runs", ns.MainPanel:GetViewedKey())
    end)
    exportButton:SetPoint("RIGHT", content.header)

    self.tiles = ns.MainPanel.CreateTiles(content, { "RUNS_BEST", "RUNS_AVG_RATE", "RUNS_AVG_XP", "RUNS_COUNT" })

    self.table = ns.Table.New(content, {
        { key = "RUNS_COL_NAME", width = 206, justify = "LEFT" },
        { key = "RUNS_COL_LEVEL", width = 40, justify = "CENTER", role = "normal" },
        { key = "RUNS_COL_DURATION", width = 74, justify = "RIGHT", role = "normal" },
        { key = "RUNS_COL_XP", width = 74, justify = "RIGHT", role = "normal" },
        { key = "RUNS_COL_RATE", width = 74, justify = "RIGHT", role = "normal" },
        { width = 94, bar = Theme.colors.plot },
        { key = "RUNS_COL_DATE", width = 96, justify = "RIGHT" },
    }, RUNS_WIDTH, RUN_ROWS, RUN_ROW_HEIGHT)
    self.table:SetPoint("TOPLEFT", 0, RUNS_TOP)
    self.table.scroll:AddThumb(self.table.list)
    self.table.tooltip = function(tooltip, run)
        FillTooltip(tooltip, run, self.stats)
    end
    self.table.isSelected = function(run)
        return not run.endedAt
    end
    self.table.paint = function(cells, run)
        local isBest = run == self.stats.best
        cells[RATE_COLUMN]:SetTextColor(unpack(isBest and Theme.colors.better or Theme.colors.text))
        cells[BAR_COLUMN]:SetVertexColor(unpack(isBest and Theme.colors.better or Theme.colors.plot))
    end

    local hint = Theme:CreateText(content, "muted")
    hint:SetPoint("BOTTOMLEFT", 0, 6)
    Theme:SetLocalizedText(hint, "RUNS_HINT")
end

function Runs:RefreshTiles()
    local stats, tiles = self.stats, self.tiles
    local best = stats.best
    tiles[1].value:SetText(
        best and ("%s · %s"):format(FormatRate(stats.bestRate), best.name or "?") or L["DURATION_UNKNOWN"]
    )
    tiles[1].tooltip = best
        and function(tooltip)
            tooltip:AddLine(best.name or "?", 1, 1, 1)
            Theme.AddPair(tooltip, L["RUNS_COL_RATE"], FormatRate(stats.bestRate))
            Theme.AddPair(tooltip, L["RUNS_COL_DURATION"], ns.FormatDuration(ns.Runs:GetDuration(best)))
            Theme.AddPair(tooltip, L["RUNS_COL_LEVEL"], best.level or "?")
        end
    tiles[2].value:SetText(FormatRate(stats.rate))
    tiles[3].value:SetText(stats.averageXP and ns.FormatInteger(stats.averageXP) or L["DURATION_UNKNOWN"])
    tiles[3].tooltip = stats.averageDuration
        and function(tooltip)
            Theme.AddPair(tooltip, L["RUNS_AVG_DURATION"], ns.FormatDuration(stats.averageDuration))
        end
    tiles[4].value:SetText(ns.FormatInteger(stats.count))
end

function Runs:Refresh()
    local record = ns.MainPanel:GetViewedRecord()
    if not record then
        return
    end
    self.stats = ns.Runs:GetStats(record)
    self:RefreshTiles()
    local inProgress = Theme.Hex(Theme.colors.accent) .. L["LEVELS_IN_PROGRESS"] .. "|r"
    self.table:SetEntries(CollectRuns(record), function(run)
        local rate = ns.Runs:GetRate(run)
        return run.name or "?",
            run.level or "?",
            ns.FormatDuration(ns.Runs:GetDuration(run)),
            ns.FormatInteger(run.xp),
            FormatRate(rate),
            rate and rate / (self.stats.bestRate or rate) or 0,
            run.endedAt and ns.FormatShortDate(run.startedAt, true) or inProgress
    end, "RUNS_EMPTY")
end

function Runs:OnTick()
    -- Keeps the duration and rate of the active run live.
    local record = ns.MainPanel:GetViewedRecord()
    if record and record.activeRun then
        self.table:Redraw()
    end
end

ns.MainPanel:RegisterView(Runs)
