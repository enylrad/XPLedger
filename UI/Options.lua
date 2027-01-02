--[[----------------------------------------------------------------------------
    XPLedger - Options
    In Options > AddOns of the game, which draws the main page with its own
    controls and gives it its search and its button for the defaults. A client
    without them has no page, only the commands.

    What is in each page is a list, in a file of UI\Options that loads after this
    one: MainPage for the one of the addon, and PetPage and DataPage for the ones
    under it.
------------------------------------------------------------------------------]]

local _, ns = ...

local Options = ns:NewModule("Options")
local L = ns.L

local PREFIX = "XPLedger_" -- the game wants a name for each setting that no other addon has
local RELOAD = "XPLEDGER_RELOAD"
local PERCENT = 100
local HELP_SEPARATOR = "\n\n"

--------------------------------------------------------------------------------
-- The lines of a page of the game
--
-- A section has its `title`, perhaps a `help`, and its lines, which are of four
-- kinds. The texts are keys of Locales\.
--   A preference, by its `path`. What it takes, in Core\Preferences.lua, says
--   which control it has: a list, a slider, whose value says `describe`, or a box
--   to check.
--     prefix     makes it a list, where the text of each choice is this and its
--                value. Without it, a slider goes over the choices
--     others     the choices with another text, by their value
--     isPercent  a part of 1, which the player sees as a percentage
--     change     saves it, when that is more than to save it
--   A list whose choice is not saved, by its `name`: the `choices`, the first one
--   by default, their `prefix`, and what reads it and takes it, `get` and `change`.
--   A `button`, with what it does in `click`. With `count`, the text of the line
--   takes that number.
--   One that the addon draws, in the frame of a `template`, which has its height.
--   `draw` gets it each time it comes into view.
-- All but the last can have:
--     fullText      what does not fit in the line, which cuts a long text
--     help          the explanation, after it
--     describeMore  returns one more text for the end, or nil, each time it is read
--     parent        the path of the preference that has to be on
--     condition     what is asked of that preference, when it is not to be on. The
--                   line is then not drawn as a part of it
--------------------------------------------------------------------------------

local told = {} -- the value of each preference as the game shows it, by its path
local preferenceLines = {} -- in the order of the pages
local linesByPath = {} -- the same ones
local rows = {} -- what the game calls an initializer, by the path of its preference
local countRows = {} -- the ones whose text has a number

--- The choices that a slider goes over, if it is not over numbers.
local function GetSteps(line)
    return not line.prefix and ns.Preferences:GetChoices(line.path) or nil
end

--- The sliders of the game go over whole percents, which have no rounding errors, or over the position of each choice.
local function ToShown(line, value)
    for position, choice in ipairs(GetSteps(line) or {}) do
        if choice == value then
            return position
        end
    end
    return line.isPercent and ns.Percent(value) or value
end

local function ToSaved(line, shown)
    local steps = GetSteps(line)
    if steps then
        return steps[ns.Round(shown)]
    end
    return line.isPercent and ns.Round(shown) / PERCENT or shown
end

local function GetShown(line)
    return ToShown(line, ns.Preferences:Get(line.path))
end

--- Returns true if the preference that a line depends on lets it work.
local function IsAllowed(line)
    if line.condition then
        return line.condition()
    end
    local parent = linesByPath[line.parent]
    return not parent or ns.Preferences:Get(line.parent) and IsAllowed(parent)
end

local function WriteHelp(line)
    local texts = {}
    if line.fullText then
        texts[#texts + 1] = L[line.fullText]
    end
    if line.help then
        texts[#texts + 1] = L[line.help]
    end
    if line.describeMore then
        texts[#texts + 1] = line.describeMore()
    end
    return #texts > 0 and table.concat(texts, HELP_SEPARATOR) or nil
end

--- What the game says when the player points at a line: a text, or what it has to ask for it each time.
local function GetHelp(line)
    if line.describeMore then
        return function()
            return WriteHelp(line)
        end
    end
    return WriteHelp(line)
end

--- Returns what gives the game the choices of a list, in this order.
local function ListChoices(line)
    return function()
        local list = Settings.CreateControlTextContainer()
        for _, choice in ipairs(line.choices or ns.Preferences:GetChoices(line.path)) do
            list:Add(choice, L[line.others and line.others[choice] or line.prefix .. choice])
        end
        return list:GetData()
    end
end

--- The lowest and the highest value of a slider, and the step between two of them, as they are shown.
local function GetShownRange(line)
    local steps = GetSteps(line)
    if steps then
        return 1, #steps, 1
    end
    local lowest, highest, step = ns.Preferences:GetRange(line.path)
    return ToShown(line, lowest), ToShown(line, highest), ToShown(line, step)
end

local function CreateSliderRange(line)
    local range = Settings.CreateSliderOptions(GetShownRange(line))
    local describe = line.describe or ns.FormatPercent
    range:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(shown)
        return describe(ToSaved(line, shown))
    end)
    return range
end

local function AddPreference(category, line)
    local path = line.path
    local default = ToShown(line, ns.Preferences:GetDefault(path))
    local function Get()
        return GetShown(line)
    end
    local function Set(shown)
        told[path] = shown
        local value = ToSaved(line, shown)
        if line.change then
            line.change(value)
        else
            ns.Preferences:Set(path, value)
        end
    end
    local variable, kind = PREFIX .. path, type(default)
    local setting = Settings.RegisterProxySetting(category, variable, kind, L[line.text], default, Get, Set)
    told[path] = Get()
    preferenceLines[#preferenceLines + 1] = line
    linesByPath[path] = line

    local row
    if line.prefix then
        row = Settings.CreateDropdown(category, setting, ListChoices(line), GetHelp(line))
    elseif kind == "number" then
        row = Settings.CreateSlider(category, setting, CreateSliderRange(line), GetHelp(line))
    else
        row = Settings.CreateCheckbox(category, setting, GetHelp(line))
    end
    rows[path] = row
    return row
end

local function AddChoice(category, line)
    local variable, default = PREFIX .. line.name, line.choices[1]
    local setting =
        Settings.RegisterProxySetting(category, variable, type(default), L[line.text], default, line.get, line.change)
    return Settings.CreateDropdown(category, setting, ListChoices(line), GetHelp(line))
end

local function AddButton(layout, line)
    local function GetText()
        return line.count and L[line.text]:format(line.count()) or L[line.text]
    end
    local function Click()
        -- Classic Era leaves the button working in a line that is dimmed.
        if IsAllowed(line) then
            line.click()
        end
    end
    local isFound = true -- by the search of the options
    local row = CreateSettingsButtonInitializer(GetText(), L[line.button], Click, GetHelp(line), isFound)
    if line.count then
        row.GetName = GetText -- the game asks for it each time it draws the line
        countRows[#countRows + 1] = row
    end
    layout:AddInitializer(row)
    return row
end

local function AddDrawing(layout, line)
    local row = Settings.CreatePanelInitializer(line.template, {})
    function row:InitFrame(frame)
        line.draw(frame)
    end
    row:AddSearchTags(L[line.text])
    layout:AddInitializer(row)
end

local function IsNotInside()
    return false
end

local function AddLine(category, layout, line)
    if line.draw then
        AddDrawing(layout, line)
        return
    end
    local row
    if line.path then
        row = AddPreference(category, line)
    elseif line.choices then
        row = AddChoice(category, line)
    else
        row = AddButton(layout, line)
    end
    if line.fullText then
        row:AddSearchTags(L[line.fullText])
    end
    if line.parent then
        row:SetParentInitializer(rows[line.parent], function()
            return IsAllowed(line)
        end)
        if line.condition then
            row.IsParentInitializerInLayout = IsNotInside -- the game asks for it to indent the line
        end
    end
end

local function AddSections(category, layout, sections)
    for _, section in ipairs(sections) do
        local title = L[section.title]
        if section.hasVersion then -- to be named in a report of a fault
            title = ("%s · %s"):format(title, ns.Compat.GetAddOnMetadata("Version") or "?")
        end
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(title, GetHelp(section)))
        for _, line in ipairs(section) do
            AddLine(category, layout, line)
        end
    end
end

--- Tells the game what changed elsewhere, such as with /xpl lock, and only that: each box it is told of makes a sound.
local function TellChanges()
    for _, line in ipairs(preferenceLines) do
        local shown = GetShown(line)
        if told[line.path] ~= shown then
            told[line.path] = shown
            Settings.NotifyUpdate(PREFIX .. line.path)
        end
    end
end

--- Writes again the numbers that are on the screen.
local function UpdateCounts()
    if not SettingsPanel:IsVisible() then
        return
    end
    for _, row in ipairs(countRows) do
        local frame = SettingsPanel:GetSettingsList().ScrollBox:FindFrame(row)
        if frame then
            frame.Text:SetText(row:GetName())
        end
    end
end

--- The rest of the addon changes its language at once, but the game keeps the texts of this page as they were given.
--- To change them the interface has to load again, and a window of the game offers it.
function Options:OfferReload()
    if ns.activeLocale == self.shownLocale then
        StaticPopup_Hide(RELOAD)
        return
    end
    StaticPopupDialogs[RELOAD] = { -- each time, in the language that was just chosen
        text = L["RELOAD_TEXT"],
        button1 = L["RELOAD_NOW"],
        button2 = L["RELOAD_LATER"],
        OnAccept = function()
            ReloadUI()
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
    }
    StaticPopup_Show(RELOAD)
end

--------------------------------------------------------------------------------
-- Registration
--------------------------------------------------------------------------------

function Options:OnLogin()
    if not ns.Compat.HasNativeOptions() then
        return
    end
    self.shownLocale = ns.activeLocale
    local category, layout = Settings.RegisterVerticalLayoutCategory(ns.title)
    AddSections(category, layout, self.MAIN_SECTIONS)

    local petCategory, petLayout = Settings.RegisterVerticalLayoutSubcategory(category, L["OPT_SECTION_PET"])
    AddSections(petCategory, petLayout, self.PET_SECTIONS)
    local dataCategory, dataLayout = Settings.RegisterVerticalLayoutSubcategory(category, L["OPT_SECTION_DATA"])
    AddSections(dataCategory, dataLayout, self.DATA_SECTIONS)
    Settings.RegisterAddOnCategory(category)
    self.category = category

    ns:RegisterMessage(ns.MESSAGES.SETTINGS_CHANGED, TellChanges)
    ns:RegisterMessage(ns.MESSAGES.RANKING_CHANGED, UpdateCounts)
    ns:RegisterMessage(ns.MESSAGES.DATA_RESET, UpdateCounts)
end

--- Opens the options of the game on the page of this addon.
function Options:Open()
    if self.category then
        Settings.OpenToCategory(self.category:GetID())
    else
        ns:Print(L["OPTIONS_MISSING"])
    end
end
