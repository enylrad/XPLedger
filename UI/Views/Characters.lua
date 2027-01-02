--[[----------------------------------------------------------------------------
    XPLedger - Characters view
    What the characters of the account add up to, and a table with all of them.
    Selecting a row does the same as choosing it at the top of the window: the
    views with followsSelection inspect it.
------------------------------------------------------------------------------]]

local _, ns = ...

local Theme = ns.Theme
local TooltipParts = ns.TooltipParts
local L = ns.L

local Characters = { id = "characters", label = "PAGE_CHARACTERS", followsSelection = true }

local THUMB_ROOM = 10 -- the mark of where the list is goes at the right of the table
local TABLE_WIDTH = ns.MainPanel.CONTENT_WIDTH - THUMB_ROOM
local TABLE_TOP, ROWS, ROW_HEIGHT = -58, 7, 36 -- under the tiles
local LEVEL_BOX_WIDTH, LEVEL_BOX_HEIGHT = 32, 26
local RESTED_BAR = 5 -- column
local FILLING_ALPHA = 0.6 -- of the bar of a pool that is not full yet
local BUTTON_WIDTH, BUTTON_HEIGHT, BUTTON_GAP = 100, 22, 8
local HINT_BOTTOM = 6

--------------------------------------------------------------------------------
-- What is written
--------------------------------------------------------------------------------

local function FormatLastSeen(record)
    if record == ns.char then
        return L["CHAR_SEEN_NOW"]
    end
    if not record.lastSeen then
        return L["DURATION_UNKNOWN"]
    end
    return L["CHAR_SEEN_AGO"]:format(ns.FormatDuration(time() - record.lastSeen))
end

local function IsFull(fraction)
    return fraction ~= nil and fraction >= ns.Rested.MAX_FRACTION
end

--- Rested pool as a percentage of the level bar, which stands out when it is full.
local function FormatRested(fraction)
    if not fraction then
        return L["DURATION_UNKNOWN"]
    end
    local text = ns.FormatPercent(fraction)
    return IsFull(fraction) and Theme.Hex(Theme.colors.rested) .. text .. "|r" or text
end

local function FormatName(record)
    local name = ns.MainPanel.FormatCharacterName(record)
    if record ~= ns.char then
        return name
    end
    return ("%s  %s%s|r"):format(name, Theme.Hex(Theme.colors.muted), L["CHAR_CURRENT"])
end

--- What each column of the table shows of a character.
local function FormatRow(entry)
    local record = entry.record
    local _, fraction = ns.Rested:Estimate(record)
    return record.level or "?",
        FormatName(record),
        ns.FormatDuration(ns.History:GetPlayed(record)),
        ns.FormatDuration(ns.History:GetCharacterStats(record).average),
        (fraction or 0) / ns.Rested.MAX_FRACTION,
        FormatRested(fraction),
        FormatLastSeen(record)
end

--- Tells how far the level of a character is, and its rested experience.
local function AddDetails(tooltip, entry)
    local record = entry.record
    local name = ns.MainPanel.FormatCharacterName(record, true)
    local pool, restedFraction, fullIn, resting = ns.Rested:Estimate(record)
    local fraction = not record.atMaxLevel and ns.History:GetLevelFraction(record)
    TooltipParts.AddHead(tooltip, name, record.level and L["TOOLTIP_LEVEL"]:format(record.level))
    if fraction then
        TooltipParts.AddLevelProgress(tooltip, fraction, restedFraction)
    end
    if not pool then
        TooltipParts.AddNote(tooltip, L["RESTED_UNKNOWN"])
        return
    end
    TooltipParts.AddTitle(tooltip, L["CHAR_COL_RESTED"])
    Theme.AddPair(tooltip, L["RESTED_STORED"], L["SESSION_XP"]:format(ns.FormatInteger(pool)))
    Theme.AddPair(tooltip, L["RESTED_FULL_IN"], fullIn == 0 and L["RESTED_FULL"] or ns.FormatDuration(fullIn))
    TooltipParts.AddNote(tooltip, resting and L["RESTED_IN_INN"] or L["RESTED_OUTSIDE"])
    if record ~= ns.char then
        TooltipParts.AddNote(tooltip, L["RESTED_ESTIMATED"])
    end
end

--------------------------------------------------------------------------------
-- View
--------------------------------------------------------------------------------

function Characters:CreateTable(content)
    local list = ns.Table.New(content, {
        {
            key = "CHAR_COL_LEVEL",
            width = 54,
            justify = "CENTER",
            role = "accent",
            boxWidth = LEVEL_BOX_WIDTH,
            boxHeight = LEVEL_BOX_HEIGHT,
        },
        { key = "CHAR_COL_NAME", width = 180, justify = "LEFT", role = "normal" },
        { key = "CHAR_COL_PLAYED", width = 84, justify = "RIGHT", role = "normal" },
        { key = "CHAR_COL_AVG", width = 92, justify = "RIGHT", role = "normal" },
        { key = "CHAR_COL_RESTED", width = 98, bar = Theme.colors.rested },
        { width = 44, justify = "LEFT", role = "normal" },
        { key = "CHAR_COL_SEEN", width = 104, justify = "RIGHT" },
    }, TABLE_WIDTH, ROWS, ROW_HEIGHT)
    list:SetPoint("TOPLEFT", 0, TABLE_TOP)
    list.scroll:AddThumb(list.list)
    list.tooltip = AddDetails
    list.onClick = function(entry)
        ns.MainPanel:SetViewedKey(entry.key)
        self:Refresh()
    end
    list.isSelected = function(entry)
        return entry.key == ns.MainPanel:GetViewedKey()
    end
    list.paint = function(cells, entry)
        local _, fraction = ns.Rested:Estimate(entry.record)
        cells[RESTED_BAR]:SetAlpha(IsFull(fraction) and 1 or FILLING_ALPHA)
    end
    return list
end

--- Asks, and then deletes the character that the window shows.
function Characters:DeleteViewed()
    local key = ns.MainPanel:GetViewedKey()
    local record = ns.db.characters[key]
    if not record or key == ns.charKey then
        return
    end
    Theme:Confirm(L["CHAR_DELETE_CONFIRM"]:format(ns.MainPanel.FormatCharacterName(record, true)), function()
        ns.Database:DeleteCharacter(key)
        ns.MainPanel:SetViewedKey(nil)
        self:Refresh()
    end)
end

function Characters:Build(content)
    self.tiles =
        ns.MainPanel.CreateTiles(content, { "TAB_CHARACTERS", "CHAR_HIGHEST", "CHAR_PLAYED_ALL", "CHAR_RESTED_FULL" })
    self.table = self:CreateTable(content)

    local hint = Theme:CreateText(content, "muted")
    hint:SetPoint("BOTTOMLEFT", 0, HINT_BOTTOM)
    Theme:SetLocalizedText(hint, "CHAR_HINT")

    self.deleteButton = Theme:CreateButton(content, "CHAR_DELETE", BUTTON_WIDTH, BUTTON_HEIGHT, function()
        self:DeleteViewed()
    end)
    self.deleteButton:SetPoint("BOTTOMRIGHT")

    local exportButton = Theme:CreateButton(content, "EXPORT_LEVELS", BUTTON_WIDTH, BUTTON_HEIGHT, function()
        ns.MainPanel:ShowExport("levels", ns.MainPanel:GetViewedKey())
    end)
    exportButton:SetPoint("BOTTOMRIGHT", -(BUTTON_WIDTH + BUTTON_GAP), 0)
end

function Characters:Refresh()
    local entries = ns.Database:GetCharacterList()
    local highest = entries[1].record -- there is always the one that is playing
    local count, highestTile, played, rested = unpack(self.tiles)
    count.value:SetText(ns.FormatInteger(#entries))
    highestTile.value:SetText(("%s · %s"):format(ns.MainPanel.FormatCharacterName(highest), highest.level or "?"))
    played.value:SetText(ns.FormatDuration(ns.History:GetAccountPlayed()))
    rested.value:SetText(ns.FormatInteger(ns.Rested:CountFull()))

    self.table:SetEntries(entries, FormatRow)
    self.deleteButton:SetShown(ns.MainPanel:GetViewedKey() ~= ns.charKey)
end

ns.MainPanel:RegisterView(Characters)
