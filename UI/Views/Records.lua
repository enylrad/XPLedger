--[[----------------------------------------------------------------------------
    XPLedger - Records view
    The goals, each with how far it is, the records of the account and the
    fastest time of every level.
------------------------------------------------------------------------------]]

local _, ns = ...

local Theme = ns.Theme
local L = ns.L

local CONTENT_WIDTH = ns.MainPanel.CONTENT_WIDTH
local COLUMN_GAP = 16
local COLUMN_WIDTH = (CONTENT_WIDTH - COLUMN_GAP) / 2
local RIGHT_COLUMN = COLUMN_WIDTH + COLUMN_GAP

-- From the top of the page.
local GOALS_TOP, GOAL_HEIGHT, GOAL_GAP = -34, 64, 6
local RECORDS_TOP = -180 -- the heading of the records, under the two goals
local RECORD_TILES_TOP, RECORD_HEIGHT, RECORD_GAP, RECORD_COLUMNS = -214, 60, 8, 2
local LEVELS_TOP, LEVEL_ROWS, LEVEL_ROW_HEIGHT = -32, 11, 27
local THUMB_ROOM = 10 -- the mark of where the list is goes at the right of the table

local PADDING, TITLE_TOP, NOTE_BOTTOM, VALUE_GAP = 10, -8, 7, -3
local GOAL_BAR_TOP, GOAL_BAR_HEIGHT = -27, 10
local GOAL_BAR_WIDTH = COLUMN_WIDTH - 2 * PADDING
local LEFT_WIDTH = 120 -- what is left of a goal, at the right of its title
local SEPARATOR = "  ·  "

local Records = { id = "records", label = "PAGE_RECORDS", followsSelection = true }

--------------------------------------------------------------------------------
-- What is written
--------------------------------------------------------------------------------

local function FormatXPPerHour(entry)
    return L["RATE_PER_HOUR"]:format(ns.FormatNumber(entry.value))
end

local function FormatXP(entry)
    return L["SESSION_XP"]:format(ns.FormatInteger(entry.value))
end

local RECORD_FORMATS = {
    sessionRate = FormatXPPerHour,
    bestHour = FormatXP,
    biggestGain = FormatXP,
    bestRun = FormatXPPerHour,
}

--- Colored name of the character holding a record.
local function HolderName(key)
    local record = key and ns.db.characters[key]
    if record then
        return ns.MainPanel.FormatCharacterName(record)
    end
    return key and key:match("^[^-]+") or "?"
end

local function AddHolder(tooltip, entry)
    Theme.AddPair(tooltip, L["RECORDS_HOLDER"], HolderName(entry.key))
    Theme.AddPair(tooltip, L["RUNS_COL_DATE"], ns.FormatDate(entry.at))
end

--- Writes the goal of a level: its title, what is left of it, how far it is and what it takes.
local function DescribeLevelGoal(record)
    local goal = ns.Goals:GetProjection(record)
    if not goal then
        return L["RECORDS_GOAL"], "", 0, L["GOAL_LEVEL_HINT"]
    end
    local title = L["GOAL_LEVEL_TITLE"]:format(goal.level)
    if goal.reachedAt then
        return title, L["GOAL_DONE"], 1, L["GOAL_REACHED_ON"]:format(goal.level, ns.FormatDate(goal.reachedAt))
    end
    local notes = { L["GOAL_LEVELS_LEFT"]:format(("%.1f"):format(goal.levelsLeft)) }
    if goal.timeLeft and goal.timeLeft <= 0 then
        notes[#notes + 1] = L["GOAL_DEADLINE_PASSED"]
    end
    if goal.hoursPerDay then
        notes[#notes + 1] = L["GOAL_PER_DAY"]:format(ns.FormatDuration(goal.hoursPerDay * ns.HOUR))
    elseif goal.arrivesAt then
        notes[#notes + 1] = L["GOAL_ARRIVES"]:format(ns.FormatShortDate(goal.arrivesAt))
    end
    local left = goal.playedLeft and L["GOAL_TIME_LEFT"]:format(ns.FormatDuration(goal.playedLeft)) or ""
    return title, left, goal.share or 0, table.concat(notes, SEPARATOR)
end

--- The same for the goal of the session, which is of who is playing.
local function DescribeSessionGoal(record)
    local goal = ns.Goals:GetSessionProjection()
    if not goal then
        return L["RECORDS_SESSION_GOAL"], "", 0, L["GOAL_SESSION_HINT"]
    end
    local title = L["GOAL_SESSION_TITLE"]:format(ns.FormatInteger(goal.target))
    if record ~= ns.char then
        return title, "", 0, L["GOAL_SESSION_OTHER"]
    end
    local note = L["GOAL_SESSION_SO_FAR"]:format(ns.FormatInteger(goal.xp))
    if goal.share >= 1 then
        return title, L["GOAL_DONE"], 1, note
    end
    if goal.timeLeft then
        note = note .. SEPARATOR .. L["GOAL_ABOUT_LEFT"]:format(ns.FormatDuration(goal.timeLeft))
    end
    return title, ns.FormatPercent(goal.share), goal.share, note
end

--------------------------------------------------------------------------------
-- View
--------------------------------------------------------------------------------

local function AddHeading(content, key, left, top)
    local heading = Theme:CreateHeading(content, key)
    heading:SetPoint("TOPLEFT", left, top)
    heading:SetWidth(COLUMN_WIDTH)
end

--- Creates the box of a goal. Write(title, left, share, note) fills it.
local function CreateGoal(content, top)
    local goal = Theme:CreateCard(content)
    goal:SetSize(COLUMN_WIDTH, GOAL_HEIGHT)
    goal:SetPoint("TOPLEFT", 0, top)

    goal.left = Theme:CreateText(goal, "accent", "RIGHT")
    goal.left:SetPoint("TOPRIGHT", -PADDING, TITLE_TOP)
    goal.left:SetWidth(LEFT_WIDTH)
    goal.title = Theme:CreateText(goal, "normal")
    goal.title:SetPoint("TOPLEFT", PADDING, TITLE_TOP)
    goal.title:SetPoint("RIGHT", goal.left, "LEFT")

    local track = Theme:CreateTexture(goal, Theme.colors.track, "BORDER")
    track:SetPoint("TOPLEFT", PADDING, GOAL_BAR_TOP)
    track:SetSize(GOAL_BAR_WIDTH, GOAL_BAR_HEIGHT)
    goal.bar = Theme:CreateTexture(goal, Theme.colors.xp)
    goal.bar:SetPoint("LEFT", track, "LEFT")
    goal.bar:SetHeight(GOAL_BAR_HEIGHT)

    goal.note = Theme:CreateText(goal, "muted")
    goal.note:SetPoint("BOTTOMLEFT", PADDING, NOTE_BOTTOM)
    goal.note:SetPoint("RIGHT", -PADDING, 0)

    function goal:Write(title, left, share, note)
        self.title:SetText(title)
        self.left:SetText(left)
        self.note:SetText(note)
        self.bar:SetShown(share > 0)
        ns.PageMotion:Grow(self.bar, "SetWidth", GOAL_BAR_WIDTH * share)
    end
    return goal
end

--- Creates the tile of a record of the account, which also says who holds it and since when.
local function CreateRecord(content, kind, index)
    local tile = Theme:CreateStat(content, "RECORD_KIND_" .. kind)
    local width = (COLUMN_WIDTH - RECORD_GAP * (RECORD_COLUMNS - 1)) / RECORD_COLUMNS
    local column, row = (index - 1) % RECORD_COLUMNS, math.floor((index - 1) / RECORD_COLUMNS)
    tile:SetSize(width, RECORD_HEIGHT)
    tile:SetPoint("TOPLEFT", column * (width + RECORD_GAP), RECORD_TILES_TOP - row * (RECORD_HEIGHT + RECORD_GAP))
    tile.value:ClearAllPoints()
    tile.value:SetPoint("TOPLEFT", tile.label, "BOTTOMLEFT", 0, VALUE_GAP)
    tile.value:SetPoint("RIGHT", -PADDING, 0)
    tile.note = Theme:CreateText(tile, "muted")
    tile.note:SetPoint("BOTTOMLEFT", PADDING, NOTE_BOTTOM)
    tile.note:SetPoint("RIGHT", -PADDING, 0)
    tile.tooltip = function(tooltip)
        local muted, entry = Theme.colors.muted, ns.Records:Get()[kind]
        tooltip:AddLine(L["RECORD_KIND_" .. kind .. "_DESC"], muted[1], muted[2], muted[3], true)
        if entry then
            if entry.name then
                Theme.AddPair(tooltip, L["RUNS_COL_NAME"], entry.name)
            end
            AddHolder(tooltip, entry)
        end
    end
    return tile
end

function Records:Build(content)
    AddHeading(content, "RECORDS_GOALS", 0, 0)
    self.levelGoal = CreateGoal(content, GOALS_TOP)
    self.sessionGoal = CreateGoal(content, GOALS_TOP - GOAL_HEIGHT - GOAL_GAP)

    AddHeading(content, "RECORDS_ACCOUNT", 0, RECORDS_TOP)
    self.tiles = {}
    for index, kind in ipairs(ns.Records.KINDS) do
        self.tiles[kind] = CreateRecord(content, kind, index)
    end

    AddHeading(content, "RECORDS_LEVELS", RIGHT_COLUMN, 0)
    self.levels = ns.Table.New(content, {
        { key = "LEVELS_COL_LEVEL", width = 52, justify = "CENTER" },
        { key = "RECORDS_TIME", width = 74, justify = "RIGHT", role = "normal" },
        { width = 90, bar = Theme.colors.plot },
        { key = "RECORDS_HOLDER", width = 100, justify = "LEFT", role = "normal" },
    }, COLUMN_WIDTH - THUMB_ROOM, LEVEL_ROWS, LEVEL_ROW_HEIGHT)
    self.levels:SetPoint("TOPLEFT", RIGHT_COLUMN, LEVELS_TOP)
    self.levels.scroll:AddThumb(self.levels.list)
    self.levels.tooltip = function(tooltip, entry)
        tooltip:AddLine(L["LEVEL_SHORT"]:format(entry.level), 1, 1, 1)
        AddHolder(tooltip, entry)
    end
end

function Records:Refresh()
    local record = ns.MainPanel:GetViewedRecord()
    if not record then
        return
    end
    self.levelGoal:Write(DescribeLevelGoal(record))
    self.sessionGoal:Write(DescribeSessionGoal(record))

    local records = ns.Records:Get()
    for kind, tile in pairs(self.tiles) do
        local entry = records[kind]
        tile.value:SetText(entry and RECORD_FORMATS[kind](entry) or L["DURATION_UNKNOWN"])
        tile.note:SetText(entry and HolderName(entry.key) .. " · " .. ns.FormatShortDate(entry.at) or "")
    end

    local levels = ns.Records:GetLevelRecords()
    local slowest = 0
    for _, entry in ipairs(levels) do
        slowest = math.max(slowest, entry.value)
    end
    self.levels:SetEntries(levels, function(entry)
        return entry.level, ns.FormatDuration(entry.value), entry.value / slowest, HolderName(entry.key)
    end, "RECORDS_EMPTY")
end

ns.MainPanel:RegisterView(Records)
