--[[----------------------------------------------------------------------------
    XPLedger - Table
    A table with the titles of its columns over rows that light up, slide with
    the wheel (see UI\ListMotion.lua) and can tell more in a tooltip.

      table:SetEntries(entries, format, emptyKey)
                       format(entry, rank) returns what each column shows: a
                       text or, for a column with a bar, a part from 0 to 1
      table:Redraw()   writes the same entries again

    What a table can also have:
      table.tooltip(tooltip, entry), table.onClick(entry)
      table.isSelected(entry)          true gives the row a background
      table.paint(cells, entry)        after the row is written
      table.titles                     the texts over the columns
------------------------------------------------------------------------------]]

local _, ns = ...

local Theme = ns.Theme
local L = ns.L

local Table = { HEADER_HEIGHT = 20 }
ns.Table = Table

local TITLE_TOP = -2

local function CreateRow(tableFrame, columns, height, index)
    local row = Theme:CreateRow("Button", tableFrame.list, height, index)
    row.selected = Theme:CreateTexture(row, Theme.colors.selection, "BACKGROUND")
    row.selected:SetAllPoints()
    Theme:AddRowCells(row, columns)
    row:SetScript("OnEnter", function(self)
        if self.entry and tableFrame.tooltip then
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            tableFrame.tooltip(GameTooltip, self.entry)
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", Theme.HideTooltip)
    row:SetScript("OnClick", function(self)
        if self.entry and tableFrame.onClick then
            tableFrame.onClick(self.entry)
        end
    end)
    ns.RowLight.Add(row)
    return row
end

--- Writes what the format of the table returned for a row. It makes no list: a table can be written every second.
local function Write(cells, ...)
    for i, cell in ipairs(cells) do
        local value = select(i, ...)
        if cell.barWidth then
            cell:SetShown((value or 0) > 0)
            ns.PageMotion:Grow(cell, "SetWidth", cell.barWidth * ns.Clamp(value or 0, 0, 1))
        else
            cell:SetText(value or "")
        end
    end
end

--- Creates a table that shows `rowCount` rows. See Theme:CreateTableHeader for the columns, which this places.
function Table.New(parent, columns, width, rowCount, rowHeight)
    local tableFrame = CreateFrame("Frame", nil, parent)
    tableFrame:SetSize(width, Table.HEADER_HEIGHT + rowCount * rowHeight)
    tableFrame.entries = {}
    tableFrame.titles =
        Theme:CreateTableHeader(tableFrame, Theme.PlaceColumns(columns), TITLE_TOP, 1 - Table.HEADER_HEIGHT)

    local list = CreateFrame("Frame", nil, tableFrame)
    list:SetPoint("BOTTOMLEFT")
    list:SetSize(width, rowCount * rowHeight)
    tableFrame.list, tableFrame.rows = list, {}
    for i = 1, rowCount + 1 do
        tableFrame.rows[i] = CreateRow(tableFrame, columns, rowHeight, i)
    end
    tableFrame.empty = Theme:CreateText(tableFrame, "muted", "CENTER")
    tableFrame.empty:SetAllPoints(list)

    function tableFrame:Redraw()
        for i, row in ipairs(self.rows) do
            local index = self.scroll:IndexOf(i)
            local entry = self.entries[index]
            row.entry = entry
            row:SetShown(entry ~= nil)
            if entry then
                Write(row.cells, self.format(entry, index))
                row.selected:SetShown(self.isSelected ~= nil and self.isSelected(entry) == true)
                if self.paint then
                    self.paint(row.cells, entry)
                end
            end
        end
    end

    function tableFrame:SetEntries(entries, format, emptyKey)
        self.entries, self.format = entries, format
        self.scroll:SetCount(#entries)
        self.empty:SetText(#entries == 0 and L[emptyKey] or "")
        self:Redraw()
    end

    tableFrame.scroll = ns.ListScroll.New(list, tableFrame.rows, function()
        tableFrame:Redraw()
    end)
    return tableFrame
end
