--[[----------------------------------------------------------------------------
    Levelkin - Options: the page of the data
    What is in it, one table for each section. What a line can say is in
    UI\Options.lua, which makes the page. What the data takes is the only line
    that the addon draws.
------------------------------------------------------------------------------]]

local _, ns = ...

local Options = ns.Options
local Theme = ns.Theme
local L = ns.L

--------------------------------------------------------------------------------
-- What the data takes: a bar for each character
--------------------------------------------------------------------------------

local KILOBYTE = 1024
local LEFT = 37 -- where the game writes the names of the other lines
local TOTAL_HEIGHT, ROW_HEIGHT = 26, 20
local NAME_WIDTH, BAR_WIDTH, SIZE_WIDTH = 190, 270, 70
local BAR_X = NAME_WIDTH + 10
local BAR_HEIGHT = 8
local WIDTH = BAR_X + BAR_WIDTH + SIZE_WIDTH
local MAX_CHARACTERS = 6 -- the others go together
local MAX_ROWS = MAX_CHARACTERS + 2

local function FormatSize(bytes)
    return L["SIZE_KB"]:format(math.max(1, ns.Round(bytes / KILOBYTE)))
end

local function CreateSizeRow(frame, index)
    local row = CreateFrame("Frame", nil, frame)
    row:SetSize(WIDTH, ROW_HEIGHT)
    row:SetPoint("TOPLEFT", LEFT, -TOTAL_HEIGHT - (index - 1) * ROW_HEIGHT)
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.name:SetPoint("LEFT")
    row.name:SetWidth(NAME_WIDTH)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.size = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.size:SetPoint("RIGHT")
    local track = Theme:CreateTexture(row, Theme.colors.track, "BACKGROUND")
    track:SetSize(BAR_WIDTH, BAR_HEIGHT)
    track:SetPoint("LEFT", BAR_X, 0)
    row.bar = Theme:CreateTexture(row, Theme.colors.accent, "ARTWORK")
    row.bar:SetHeight(BAR_HEIGHT)
    row.bar:SetPoint("LEFT", track)
    return row
end

--- What each row says: the largest characters, the others together, and what is of none of them.
local function ListSizes()
    local total, characters, rest = ns.Transfer:GetSizes()
    local list, others, count = {}, 0, 0
    for i, character in ipairs(characters) do
        if i <= MAX_CHARACTERS then
            list[i] = { name = ns.MainPanel.FormatCharacterName(character.record), size = character.size }
        else
            others, count = others + character.size, count + 1
        end
    end
    if count > 0 then
        list[#list + 1] = { name = L["OPT_SIZE_OTHERS"]:format(count), size = others }
    end
    list[#list + 1] = { name = L["OPT_SIZE_REST"], size = rest }
    return total, list
end

local function CreateSizes(frame)
    Theme:FixStyle()
    local name = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    name:SetPoint("TOPLEFT", LEFT, -4)
    name:SetText(L["OPT_SIZE_TOTAL"])
    local total = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    total:SetPoint("TOPRIGHT", frame, "TOPLEFT", LEFT + WIDTH, -4)
    local rows = {}
    for i = 1, MAX_ROWS do
        rows[i] = CreateSizeRow(frame, i)
    end

    function frame:ShowSizes()
        local bytes, list = ListSizes()
        total:SetText(FormatSize(bytes))
        for i, row in ipairs(rows) do
            local entry = list[i]
            row:SetShown(entry ~= nil)
            if entry then
                row.name:SetText(entry.name)
                row.size:SetText(FormatSize(entry.size))
                row.bar:SetWidth(math.max(1, BAR_WIDTH * entry.size / bytes))
            end
        end
    end
    ns:RegisterMessage(ns.MESSAGES.DATA_RESET, function()
        if frame:IsVisible() then
            frame:ShowSizes()
        end
    end)
end

--- The game uses the same frame again each time the line comes into view.
local function DrawSizes(frame)
    if not frame.ShowSizes then
        CreateSizes(frame)
    end
    frame:ShowSizes()
end

--------------------------------------------------------------------------------
-- Exporting
--------------------------------------------------------------------------------

local ALL, CURRENT, SETTINGS = "all", "current", "settings"
local exported = ALL -- what the player chose to export

local function Export()
    local characters = {}
    if exported == ALL then
        characters = ns.db.characters
    elseif exported == CURRENT then
        characters = { [ns.charKey] = true }
    end
    local text = ns.Transfer:Export(characters, exported ~= CURRENT)
    if text then
        local hint = exported == SETTINGS and "TRANSFER_COPY_SETTINGS" or "TRANSFER_COPY"
        Theme:ShowTextDialog(L["TRANSFER_EXPORT_TITLE"], text, hint)
    else
        ns:Print(L["TRANSFER_MISSING"])
    end
end

--------------------------------------------------------------------------------
-- The page
--------------------------------------------------------------------------------

Options.DATA_SECTIONS = {
    {
        title = "OPT_SECTION_SIZE",
        help = "OPT_SIZE_DESC",
        { template = "LevelkinDataSizesTemplate", text = "OPT_SIZE_TOTAL", draw = DrawSizes },
    },
    {
        title = "OPT_SECTION_TRANSFER",
        {
            name = "transfer.what",
            choices = { ALL, CURRENT, SETTINGS },
            text = "OPT_EXPORT_WHAT",
            prefix = "OPT_EXPORT_",
            get = function()
                return exported
            end,
            change = function(what)
                exported = what
            end,
        },
        { text = "OPT_EXPORT", help = "OPT_EXPORT_DESC", button = "OPT_EXPORT_BUTTON", click = Export },
        {
            text = "OPT_IMPORT",
            help = "OPT_IMPORT_DESC",
            button = "OPT_IMPORT_BUTTON",
            click = function()
                ns.ImportDialog:Open()
            end,
        },
    },
    {
        title = "OPT_SECTION_DELETE",
        {
            text = "OPT_RESET_CHAR",
            button = "OPT_RESET_CHAR_BUTTON",
            click = function()
                Theme:Confirm(L["OPT_RESET_CHAR_CONFIRM"], function()
                    ns.Database:ResetCharacter(ns.charKey)
                end)
            end,
        },
        {
            text = "OPT_DATA_INFO",
            count = function()
                return ns.Database:CountCharacters()
            end,
            button = "OPT_RESET_ALL",
            click = function()
                Theme:Confirm(L["OPT_RESET_ALL_CONFIRM"], function()
                    ns.Database:ResetAll()
                end)
            end,
        },
    },
    {
        title = "OPT_SECTION_FAULT",
        { path = "debugLog", text = "OPT_DEBUG_LOG", fullText = "OPT_DEBUG_LOG_FULL", help = "OPT_DEBUG_LOG_DESC" },
    },
}
