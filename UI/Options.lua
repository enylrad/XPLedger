--[[----------------------------------------------------------------------------
    XPLedger - Options panel
    Registered in the game's AddOns settings. Uses the modern Settings API
    (retail, Forever and current classic clients) and falls back to the legacy
    Interface Options when it is not available.

    Each page is a file of UI\Options, which loads after this one and adds the
    functions that build it:
      MainPage  the settings of the addon
      PetPage   the ones of the pet, under the entry of the addon
------------------------------------------------------------------------------]]

local _, ns = ...

local Options = ns:NewModule("Options")
local Theme = ns.Theme
local L = ns.L

Options.COLUMN_X = { 16, 330 }
Options.COLUMN_WIDTH = 280

local DISABLED_ALPHA = 0.4

--------------------------------------------------------------------------------
-- Shared by the pages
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
--- for example with /xpl lock or a right-click on the launcher).
function Options:Refresh()
    for _, widgets in ipairs({ self.widgets or {}, self.petWidgets or {} }) do
        for _, widget in pairs(widgets) do
            if widget.Refresh then
                widget:Refresh()
            end
        end
    end
    if self.widgets then
        self.widgets.dataInfo:SetText(L["OPT_DATA_INFO"]:format(ns.Database:CountCharacters()))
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
    local panel = CreatePage(ns.title, function(content)
        self:BuildPanel(content)
    end, function()
        return self.widgets ~= nil
    end)
    self.panel = panel

    -- The pet has its own page under the addon's entry.
    local petPanel = CreatePage(L["OPT_SECTION_PET"], function(content)
        self:BuildPetPanel(content)
    end, function()
        return self.petWidgets ~= nil
    end)
    petPanel.parent = ns.title

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, ns.title)
        if Settings.RegisterCanvasLayoutSubcategory then
            Settings.RegisterCanvasLayoutSubcategory(category, petPanel, petPanel.name)
        end
        Settings.RegisterAddOnCategory(category)
        self.category = category
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
        InterfaceOptions_AddCategory(petPanel)
    end

    local function RefreshIfShown()
        if panel:IsShown() or petPanel:IsShown() then
            self:Refresh()
        end
    end
    ns:RegisterMessage(ns.MESSAGES.SETTINGS_CHANGED, RefreshIfShown)
    ns:RegisterMessage(ns.MESSAGES.LOCALE_CHANGED, RefreshIfShown)
end

--- Opens the game settings on this addon's page.
function Options:Open()
    if self.category and Settings and Settings.OpenToCategory then
        local id = self.category.GetID and self.category:GetID() or self.category.ID
        Settings.OpenToCategory(id)
    elseif InterfaceOptionsFrame_OpenToCategory then
        -- Called twice: the first call may only open the frame on legacy clients.
        InterfaceOptionsFrame_OpenToCategory(self.panel)
        InterfaceOptionsFrame_OpenToCategory(self.panel)
    end
end
