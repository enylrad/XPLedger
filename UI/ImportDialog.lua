--[[----------------------------------------------------------------------------
    XPLedger - Import dialog
    Where the player pastes a text of Core\Transfer\Transfer.lua, sees what is in
    it and chooses what to bring. It is read as soon as it is pasted, and nothing
    is saved until the button is pressed.

    A character that is here too stays as it is unless the player chooses the
    other one, and then the game asks once more.
------------------------------------------------------------------------------]]

local _, ns = ...

local ImportDialog = ns:NewModule("ImportDialog")
local Theme = ns.Theme
local L = ns.L

local WIDTH, HEIGHT = 560, 360
local PADDING = 14
local LEAD_Y = -38
local CONTENT_Y = -94 -- under the lead, which has up to three lines
local BOX_BOTTOM = 48
local ROWS, ROW_HEIGHT = 5, 30 -- with more characters, the wheel goes over them
local ABOUT_GAP = 10
local OPTIONS_BOTTOM = 42
local BUTTON_WIDTH, BUTTON_HEIGHT, BUTTON_GAP, BUTTON_BOTTOM = 120, 24, 8, 12
local DISABLED_ALPHA = 0.5

local FLAVOR_NAMES = { retail = "Retail", forever = "WoW Forever", era = "Classic Era", classic = "Classic" }

local dialog

--------------------------------------------------------------------------------
-- What the player chose
--------------------------------------------------------------------------------

local content -- what was read, or nil
local chosen = {} -- the characters to bring, by their key in the text
local hasSettings = false

local function HasChoice()
    return hasSettings or next(chosen) ~= nil
end

--- The names of the characters here that would be lost.
local function ListReplaced()
    local names = {}
    for _, character in ipairs(content.characters) do
        if chosen[character.key] and character.mine then
            names[#names + 1] = ns.MainPanel.FormatCharacterName(ns.db.characters[character.mine])
        end
    end
    return table.concat(names, ", ")
end

local function Save()
    dialog:Hide()
    ns.Transfer:Import(content, chosen, hasSettings)
    ns:Print(L["TRANSFER_DONE"])
    if hasSettings then
        -- The style and the language are read when the interface loads.
        Theme:Confirm(L["TRANSFER_RELOAD"], ReloadUI)
    end
end

local function Import()
    if not HasChoice() then
        return
    end
    local replaced = ListReplaced()
    if replaced == "" then
        Save()
    else
        Theme:Confirm(L["TRANSFER_REPLACE_CONFIRM"]:format(replaced), Save)
    end
end

--------------------------------------------------------------------------------
-- What the text has
--------------------------------------------------------------------------------

local function CreateChoice(row, without, with)
    local choice = Theme:CreateSegmented(row, {
        { value = false, label = without },
        { value = true, label = with },
    }, function()
        return row.key ~= nil and chosen[row.key] == true
    end, function(isChosen)
        chosen[row.key] = isChosen or nil
        dialog:RefreshButton()
    end)
    choice:SetPoint("RIGHT")
    return choice
end

local function CreateRow(list, index)
    local row = CreateFrame("Frame", nil, list)
    row:SetHeight(ROW_HEIGHT)
    row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
    row:SetPoint("RIGHT")
    row.name = Theme:CreateText(row, "normal")
    row.name:SetPoint("LEFT")
    row.about = Theme:CreateText(row, "muted")
    row.about:SetPoint("LEFT", row.name, "RIGHT", ABOUT_GAP, 0)
    row.about:SetWordWrap(false)
    row.add = CreateChoice(row, "TRANSFER_SKIP", "TRANSFER_ADD")
    row.replace = CreateChoice(row, "TRANSFER_KEEP", "TRANSFER_REPLACE")
    return row
end

local function ShowCharacter(row, character)
    row:SetShown(character ~= nil)
    if not character then
        return
    end
    row.key = character.key
    row.name:SetText(ns.MainPanel.FormatCharacterName(character.record, true))
    local level = character.record.level
    if character.mine then
        row.about:SetText(L["TRANSFER_LEVELS"]:format(level, ns.db.characters[character.mine].level or 1))
    else
        row.about:SetText(L["TOOLTIP_LEVEL"]:format(level))
    end
    row.add:SetShown(not character.mine)
    row.replace:SetShown(character.mine ~= nil)
    row.about:SetPoint("RIGHT", character.mine and row.replace or row.add, "LEFT", -ABOUT_GAP, 0)
    row.add:Refresh()
    row.replace:Refresh()
end

local function CreateList(parent)
    local list = CreateFrame("Frame", nil, parent)
    list:SetPoint("TOPLEFT", PADDING, CONTENT_Y)
    list:SetPoint("RIGHT", -PADDING, 0)
    list:SetHeight(ROWS * ROW_HEIGHT)
    list.rows = {}
    for i = 1, ROWS do
        list.rows[i] = CreateRow(list, i)
    end

    function list:ShowFrom(offset)
        local characters = content.isSameGame and content.characters or {}
        self.offset = math.max(0, math.min(offset, #characters - ROWS))
        for i, row in ipairs(self.rows) do
            ShowCharacter(row, characters[self.offset + i])
        end
    end
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(self, delta)
        self:ShowFrom(self.offset - delta)
    end)
    return list
end

--------------------------------------------------------------------------------
-- The window
--------------------------------------------------------------------------------

--- Says where the text comes from, and what can be brought of it.
local function DescribeOrigin()
    local flavor = FLAVOR_NAMES[content.flavor] or content.flavor
    local origin = content.isSameGame and L["TRANSFER_SAME_GAME"]:format(flavor)
        or L["TRANSFER_OTHER_GAME"]:format(flavor, FLAVOR_NAMES[ns.Compat.flavor])
    local about = {}
    if content.version then
        about[#about + 1] = ns.title .. " " .. content.version
    end
    if content.at then
        about[#about + 1] = ns.FormatDate(content.at)
    end
    return #about > 0 and origin .. "\n" .. table.concat(about, " · ") or origin
end

local function CreateImportDialog()
    local window = Theme:CreateDialog("XPLedgerImportDialog", WIDTH, HEIGHT)
    Theme:SetLocalizedText(window.title, "TRANSFER_IMPORT_TITLE")
    window.lead = Theme:CreateText(window, "normal")
    window.lead:SetPoint("TOPLEFT", PADDING, LEAD_Y)
    window.lead:SetPoint("RIGHT", -PADDING, 0)
    window.lead:SetWordWrap(true)

    window.box = Theme.CreateTextBox(window, CONTENT_Y, BOX_BOTTOM, function(editBox)
        ImportDialog:Read(editBox:GetText())
    end)
    window.list = CreateList(window)
    window.options = Theme:CreateCheckbox(window, "TRANSFER_OPTIONS", function()
        return hasSettings
    end, function(isChosen)
        hasSettings = isChosen
        window:RefreshButton()
    end)
    window.options:SetPoint("BOTTOMLEFT", PADDING, OPTIONS_BOTTOM)

    window.import = Theme:CreateButton(window, "OPT_IMPORT_BUTTON", BUTTON_WIDTH, BUTTON_HEIGHT, Import)
    window.import:SetPoint("BOTTOMRIGHT", -PADDING, BUTTON_BOTTOM)
    local cancel = Theme:CreateButton(window, "TRANSFER_CANCEL", BUTTON_WIDTH, BUTTON_HEIGHT, function()
        window:Hide()
    end)
    cancel:SetPoint("RIGHT", window.import, "LEFT", -BUTTON_GAP, 0)

    function window:RefreshButton()
        self.import:SetAlpha(HasChoice() and 1 or DISABLED_ALPHA)
    end
    return window
end

local function ShowParts()
    local isRead = content ~= nil
    dialog.box.scroll:SetShown(not isRead)
    dialog.list:SetShown(isRead)
    dialog.options:SetShown(isRead and content.settings ~= nil)
    dialog:RefreshButton()
end

--- Shows what is in a text, or why it cannot be read.
function ImportDialog:Read(text)
    if text == "" then
        dialog.lead:SetText(L["TRANSFER_PASTE"])
        return
    end
    local problem
    content, problem = ns.Transfer:Read(text)
    if not content then
        dialog.lead:SetText(Theme.Hex(Theme.colors.worse) .. L["TRANSFER_PROBLEM_" .. problem] .. "|r")
        return
    end
    dialog.box:SetText("")
    dialog.box:ClearFocus()
    for _, character in ipairs(content.isSameGame and content.characters or {}) do
        chosen[character.key] = not character.mine or nil
    end
    hasSettings = content.settings ~= nil and #content.characters == 0 -- there is nothing else to choose
    dialog.lead:SetText(DescribeOrigin())
    dialog.list:ShowFrom(0)
    ShowParts()
    dialog.options:Refresh()
end

--- Opens the window with nothing in it.
function ImportDialog:Open()
    dialog = dialog or CreateImportDialog()
    content, chosen, hasSettings = nil, {}, false
    dialog.box:SetText("")
    dialog.lead:SetText(L["TRANSFER_PASTE"])
    ShowParts()
    dialog:Show()
    dialog.box:SetFocus()
end
