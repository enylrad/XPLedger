--[[----------------------------------------------------------------------------
    XPLedger - Options
    In Options > AddOns of the game, which draws the main page with its own
    controls and gives it its search and its button for the defaults. A client
    without them has no page, only the commands.

    Each page is a file of UI\Options, which loads after this one:
      MainPage  what is in the page of the addon, as a list
      PetPage   the page of the pet, under it, still with the widgets of the addon
------------------------------------------------------------------------------]]

local _, ns = ...

local Options = ns:NewModule("Options")
local Theme = ns.Theme
local L = ns.L

Options.COLUMN_X = { 16, 330 }
Options.COLUMN_WIDTH = 280

local DISABLED_ALPHA = 0.4
local PREFIX = "XPLedger_" -- the game wants a name for each setting that no other addon has
local RELOAD = "XPLEDGER_RELOAD"
local PERCENT = 100
local HELP_SEPARATOR = "\n\n"

--------------------------------------------------------------------------------
-- The lines of a page of the game
--
-- A section has its `title`, perhaps a `help`, and its lines, which are of two
-- kinds. The texts are keys of Locales\.
--   A preference, by its `path`. What it takes, in Core\Preferences.lua, says
--   which control it has: a list, where the text of each choice is `prefix` and
--   its value, a slider, whose number says `describe`, or a box to check.
--     isPercent  a part of 1, which the player sees as a percentage
--     change     saves it, when that is more than to save it
--   A `button`, with what it does in `click`. With `count`, the text of the line
--   takes that number.
-- Both can have:
--     fullText   what does not fit in the line, which cuts a long text
--     help       the explanation, after it
--     parent     the path of the preference that has to be on
--------------------------------------------------------------------------------

local told = {} -- the value of each preference as the game shows it, by its path
local preferenceLines = {} -- in the order of the page
local rows = {} -- what the game calls an initializer, by the path of its preference
local countRows = {} -- the ones whose text has a number

--- The sliders of the game go over whole percents, which have no rounding errors.
local function ToShown(line, value)
    return line.isPercent and ns.Percent(value) or value
end

local function ToSaved(line, shown)
    return line.isPercent and ns.Round(shown) / PERCENT or shown
end

local function GetShown(line)
    return ToShown(line, ns.Preferences:Get(line.path))
end

--- What the game says when the player points at a line.
local function GetHelp(line)
    local texts = {}
    if line.fullText then
        texts[#texts + 1] = L[line.fullText]
    end
    if line.help then
        texts[#texts + 1] = L[line.help]
    end
    return #texts > 0 and table.concat(texts, HELP_SEPARATOR) or nil
end

--- Returns what gives the game the choices of a list, in this order.
local function ListChoices(line)
    return function()
        local list = Settings.CreateControlTextContainer()
        for _, choice in ipairs(ns.Preferences:GetChoices(line.path)) do
            list:Add(choice, L[line.prefix .. choice])
        end
        return list:GetData()
    end
end

local function CreateSliderRange(line)
    local lowest, highest, step = ns.Preferences:GetRange(line.path)
    local range = Settings.CreateSliderOptions(ToShown(line, lowest), ToShown(line, highest), ToShown(line, step))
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

local function AddButton(layout, line)
    local function GetText()
        return line.count and L[line.text]:format(line.count()) or L[line.text]
    end
    local function Click()
        -- Classic Era leaves the button working in a line that is dimmed.
        if not line.parent or ns.Preferences:Get(line.parent) then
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

local function AddLine(category, layout, line)
    local row = line.path and AddPreference(category, line) or AddButton(layout, line)
    if line.fullText then
        row:AddSearchTags(L[line.fullText])
    end
    if line.parent then
        row:SetParentInitializer(rows[line.parent], function()
            return ns.Preferences:Get(line.parent)
        end)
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
-- Shared by the page of the pet
--------------------------------------------------------------------------------

--- Returns the function that reads a preference, for a widget.
function Options.Getter(path)
    return function()
        return ns.Preferences:Get(path)
    end
end

--- Returns the function that changes a preference, for a widget. `onChange` gets the new value.
function Options.Setter(path, onChange)
    return function(value)
        ns.Preferences:Set(path, value)
        if onChange then
            onChange(value)
        end
    end
end

--- Returns the function that lists the choices of a preference, for a dropdown. The text of each one is `prefix` and
--- its value, or the one that `others` gives for it.
function Options.Choices(path, prefix, others)
    return function()
        local entries = {}
        for i, choice in ipairs(ns.Preferences:GetChoices(path)) do
            entries[i] = { value = choice, label = L[others and others[choice] or prefix .. choice] }
        end
        return entries
    end
end

function Options.CreateCheckbox(parent, key, path, onChange)
    return Theme:CreateCheckbox(parent, key, Options.Getter(path), Options.Setter(path, onChange))
end

function Options.CreateSlider(parent, key, path, formatter, onChange)
    local lowest, highest, step = ns.Preferences:GetRange(path)
    local read, change = Options.Getter(path), Options.Setter(path, onChange)
    return Theme:CreateSlider(parent, key, lowest, highest, step, formatter, read, change)
end

--- The title of a section, with a line under it.
function Options.SectionTitle(parent, key, x, y)
    local title = Theme:CreateText(parent, "accent")
    title:SetPoint("TOPLEFT", x, y)
    Theme:SetLocalizedText(title, key)
    local line = Theme:CreateTexture(parent, Theme.colors.border)
    line:SetPoint("TOPLEFT", x, y - 18)
    line:SetSize(Options.COLUMN_WIDTH, 1)
    return title
end

--- A text of the options, in the language of the addon.
function Options.Caption(parent, key, x, y, role)
    local caption = Theme:CreateText(parent, role or "label")
    caption:SetPoint("TOPLEFT", x, y)
    Theme:SetLocalizedText(caption, key)
    return caption
end

--- Dims a widget that has no effect now.
function Options.SetDimmed(widget, dimmed)
    widget:SetAlpha(dimmed and DISABLED_ALPHA or 1)
end

--- Re-reads every setting into the widgets (the values can change elsewhere,
--- for example with a right-click on the pet).
function Options:Refresh()
    for _, widget in pairs(self.petWidgets or {}) do
        if widget.Refresh then
            widget:Refresh()
        end
    end
end

--------------------------------------------------------------------------------
-- Registration
--------------------------------------------------------------------------------

--- Gives a settings page a vertical scroll: the widgets are built inside a
--- scroll child, so a page taller than the settings window is not cut off.
local function CreateScrollPage(page)
    local scroll = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -4)
    scroll:SetPoint("BOTTOMRIGHT", -28, 4)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(_, width)
        content:SetWidth(width)
    end)
    -- Open dropdown menus would stay behind while the page moves.
    scroll:HookScript("OnVerticalScroll", function()
        Theme:CloseMenus()
    end)
    page.scroll = scroll
    return content
end

--- Sizes the scroll child to its lowest visible element.
local function FitContent(content)
    local top = content:GetTop()
    if not top then
        return
    end
    local lowest = top
    local function Check(...)
        for i = 1, select("#", ...) do
            local object = select(i, ...)
            local bottom = object:IsShown() and object:GetBottom()
            if bottom and bottom < lowest then
                lowest = bottom
            end
        end
    end
    Check(content:GetChildren())
    Check(content:GetRegions())
    content:SetHeight(math.max(1, top - lowest + 16))
end

--- Creates a settings page that builds its widgets on first show.
local function CreatePage(name, build, isBuilt)
    local page = CreateFrame("Frame")
    page.name = name
    page:Hide()
    local content = CreateScrollPage(page)
    page:SetScript("OnShow", function()
        content:SetWidth(page.scroll:GetWidth())
        if not isBuilt() then
            build(content)
        end
        Options:Refresh()
        -- Positions are only known once the frame is laid out.
        C_Timer.After(0, function()
            FitContent(content)
        end)
    end)
    page:SetScript("OnHide", function()
        Theme:CloseMenus()
    end)
    return page
end

function Options:OnLogin()
    if not ns.Compat.HasNativeOptions() then
        return
    end
    self.shownLocale = ns.activeLocale
    local category, layout = Settings.RegisterVerticalLayoutCategory(ns.title)
    AddSections(category, layout, self.MAIN_SECTIONS)

    local petName = L["OPT_SECTION_PET"]
    local petPanel = CreatePage(petName, function(content)
        self:BuildPetPanel(content)
    end, function()
        return self.petWidgets ~= nil
    end)
    Settings.RegisterCanvasLayoutSubcategory(category, petPanel, petName)
    Settings.RegisterAddOnCategory(category)
    self.category = category

    local function RefreshIfShown()
        if petPanel:IsShown() then
            self:Refresh()
        end
    end
    ns:RegisterMessage(ns.MESSAGES.SETTINGS_CHANGED, function()
        TellChanges()
        RefreshIfShown()
    end)
    ns:RegisterMessage(ns.MESSAGES.LOCALE_CHANGED, RefreshIfShown)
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
