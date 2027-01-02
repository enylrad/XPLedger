--[[----------------------------------------------------------------------------
    XPLedger - Main panel
    Movable window opened from the launcher, the pet, the broker displays, the
    addon compartment or /xpl. It is a shell that hosts views registered by the
    files in UI\Views. Each tab is a section (see SECTIONS) with one view, or
    with several and a button for each at the top of the page.

    View contract:
      view.id          unique id, which SECTIONS names
      view.label       locale key of its button, if its section has several
      view:Build(content)   called once, the first time the view is shown. What
                            goes beside the buttons is anchored to content.header
      view:Refresh()        redraws the view with fresh data
      view:OnTick()         optional, called every second while visible
      view:IsAvailable()    optional, false hides its button
      view.followsSelection true when the view inspects the character picked
                            at the top of the window instead of the logged one
      view.hasAccount       true when it can also show the whole account

    The panel is created lazily the first time it is opened.
------------------------------------------------------------------------------]]

local _, ns = ...

local MainPanel = ns:NewModule("MainPanel")
local Theme = ns.Theme

-- Size of the area handed to the views; the skin builds the window around it.
local CONTENT_WIDTH, CONTENT_HEIGHT = 700, 394
-- The views were laid out for 612 px: the rest goes to a text column of
-- each table (see MainPanel.Widen).
local BASE_WIDTH = 612
local REFRESH_THROTTLE = 0.5
local BUTTONS_HEIGHT, BUTTONS_GAP = 22, 8 -- the row of buttons of a section with several views
local TILES, TILE_GAP = 4, 8 -- in a row of a view
local HEADER_WIDTH = 380 -- what is left beside those buttons
local SELECTOR_WIDTH = 170
local DEFAULT_Y = 40 -- a bit over the center of the screen
local ICON_FOLDER = "Interface\\Icons\\"
local ACCOUNT = "account" -- instead of the key of a character, which always has a hyphen

-- The tabs, in order, and the views of each one. The first view of a section is always available. The icons are of the
-- game, and only show where the tabs are at the side of the window.
local SECTIONS = {
    { id = "overview", label = "TAB_OVERVIEW", icon = "INV_Misc_Map_01", views = { "overview" } },
    { id = "levels", label = "TAB_LEVELS", icon = "Achievement_Level_60", views = { "levels" } },
    { id = "origin", label = "TAB_ORIGIN", icon = "Ability_Tracking", views = { "sources", "zones", "prey", "runs" } },
    { id = "stats", label = "TAB_STATS", icon = "INV_Misc_Book_09", views = { "figures", "when", "records" } },
    {
        id = "characters",
        label = "TAB_CHARACTERS",
        icon = "Achievement_GuildPerk_EverybodysFriend",
        views = { "characters", "friends" },
    },
}
local sectionOfView = {}
for _, section in ipairs(SECTIONS) do
    for _, id in ipairs(section.views) do
        sectionOfView[id] = section
    end
end

MainPanel.views = {}
MainPanel.CONTENT_WIDTH = CONTENT_WIDTH
MainPanel.EXTRA_WIDTH = CONTENT_WIDTH - BASE_WIDTH

--- Gives the extra width (EXTRA_WIDTH, or `extra`) to column `index` of a
--- column layout and moves the columns after it.
function MainPanel.Widen(columns, index, extra)
    extra = extra or MainPanel.EXTRA_WIDTH
    for i = index, #columns do
        local column = columns[i]
        if i == index then
            column.width = column.width + extra
        elseif column.x then
            column.x = column.x + extra
        end
    end
    return columns
end

--- Creates a row of tiles across the page of a view, `top` pixels under its top. `keys` has the label of each one.
function MainPanel.CreateTiles(content, keys, top)
    local tiles, width = {}, (CONTENT_WIDTH - TILE_GAP * (TILES - 1)) / TILES
    for index, key in ipairs(keys) do
        local tile = Theme:CreateStat(content, key)
        tile:SetWidth(width)
        tile:SetPoint("TOPLEFT", (index - 1) * (width + TILE_GAP), top or 0)
        tiles[index] = tile
    end
    return tiles
end

--------------------------------------------------------------------------------
-- View registry and shared state
--------------------------------------------------------------------------------

--- Registers a view, which has its place in SECTIONS.
function MainPanel:RegisterView(view)
    self.views[view.id] = view
end

--- Returns the key of the character inspected by the views (default: self).
function MainPanel:GetViewedKey()
    if self.viewedKey and ns.db.characters[self.viewedKey] then
        return self.viewedKey
    end
    return ns.charKey
end

--- Returns the record of the character inspected by the views.
function MainPanel:GetViewedRecord()
    return ns.db.characters[self:GetViewedKey()]
end

--- Changes the inspected character and refreshes the visible view.
function MainPanel:SetViewedKey(key)
    self.viewedKey = key
    ns.settings.panel.statsScope = "character"
    self:UpdateHeader()
    self:Refresh()
end

--- True when the visible view shows the whole account, and not one character.
function MainPanel:IsAccountViewed()
    local view = self.activeView
    return view ~= nil and view.hasAccount == true and ns.settings.panel.statsScope == "account"
end

--- First name plus the surname on Forever.
local function BaseName(record)
    local name = record and record.name or "?"
    if record and record.surname then
        name = name .. ns.Compat.GetSurnameSeparator() .. record.surname
    end
    return name
end

--- True when another tracked character shows the same name.
local function IsAmbiguous(record)
    local name = BaseName(record)
    for _, other in pairs(ns.db.characters) do
        if other ~= record and BaseName(other) == name then
            return true
        end
    end
    return false
end

--- Plain display name of a character record. `withRealm`: true always adds
--- the realm, false never, nil only when two tracked characters would
--- otherwise look the same (two "Anthis" on different realms).
function MainPanel.GetDisplayName(record, withRealm)
    if not record then
        return "?"
    end
    local name = BaseName(record)
    if withRealm == nil then
        withRealm = IsAmbiguous(record)
    end
    if withRealm and record.realm then
        name = name .. "-" .. ns.ShortRealm(record.realm)
    end
    return name
end

--- Returns the class colored display name of a character record.
function MainPanel.FormatCharacterName(record, withRealm)
    if not record then
        return "?"
    end
    return ns.ColorizeByClass(MainPanel.GetDisplayName(record, withRealm), record.class)
end

--- Opens the copy dialog with the levels ("levels") or runs ("runs") of a
--- character key (the logged character by default) as CSV.
function MainPanel:ShowExport(kind, key)
    local record = ns.db.characters[key or ns.charKey]
    if not record then
        return
    end
    local isRuns = kind == "runs"
    local text = isRuns and ns.Export:RunsCSV(record) or ns.Export:LevelsCSV(record)
    local title = ns.L[isRuns and "EXPORT_RUNS_TITLE" or "EXPORT_LEVELS_TITLE"]
    Theme:ShowTextDialog(title:format(MainPanel.GetDisplayName(record)), text)
end

--------------------------------------------------------------------------------
-- Frame construction
--------------------------------------------------------------------------------

local function PlayWindowSound(kit)
    if PlaySound and SOUNDKIT and SOUNDKIT[kit] then
        PlaySound(SOUNDKIT[kit])
    end
end

local function FindSection(id)
    for _, section in ipairs(SECTIONS) do
        if section.id == id then
            return section
        end
    end
    return SECTIONS[1]
end

local function NameWithLevel(record)
    return MainPanel.FormatCharacterName(record) .. "  " .. ns.L["LEVEL_SHORT"]:format(record and record.level or 0)
end

--- Creates the list at the top of the window with every character and, where the view can show it, the whole account.
function MainPanel:CreateSelector(frame)
    return Theme:CreateDropdown(frame, SELECTOR_WIDTH, function()
        local options = {}
        if self.activeView and self.activeView.hasAccount then
            options[1] = { value = ACCOUNT, label = ns.L["VIEW_ACCOUNT"] }
        end
        for _, entry in ipairs(ns.Database:GetCharacterList()) do
            options[#options + 1] = { value = entry.key, label = NameWithLevel(entry.record) }
        end
        return options
    end, function()
        return self:IsAccountViewed() and ACCOUNT or self:GetViewedKey()
    end, function(value)
        if value == ACCOUNT then
            ns.settings.panel.statsScope = "account"
            self:UpdateHeader()
            self:Refresh()
        else
            self:SetViewedKey(value)
        end
    end)
end

--- Creates the buttons of a section with several views.
function MainPanel:CreateViewButtons(frame, section)
    local options = {}
    for index, id in ipairs(section.views) do
        options[index] = { value = id, label = self.views[id].label }
    end
    local buttons = Theme:CreateSegmented(frame.contentArea, options, function()
        return self.activeView and self.activeView.id
    end, function(id)
        self:SelectView(id)
    end)
    buttons:SetPoint("TOPLEFT")
    return buttons
end

function MainPanel:Build()
    local frame = Theme:CreateWindow("XPLedgerMainPanel", CONTENT_WIDTH, CONTENT_HEIGHT, function()
        self:Close()
    end)
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    if frame.SetDontSavePosition then
        frame:SetDontSavePosition(true)
    end
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(selfFrame)
        self.motion:Finish()
        selfFrame:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(selfFrame)
        selfFrame:StopMovingOrSizing()
        local point, _, relativePoint, x, y = selfFrame:GetPoint(1)
        ns.settings.panel.position = { point, relativePoint, ns.Round(x, 1), ns.Round(y, 1) }
    end)
    frame:Hide()

    -- Escape hides at once the frames of this list, and the window takes its time to go away: this empty one is there
    -- for it. It is still shown for the game when the whole interface is hidden, which closes nothing.
    self.escape = CreateFrame("Frame", "XPLedgerMainPanelEscape", UIParent)
    self.escape:Hide()
    self.escape:SetScript("OnHide", function(escape)
        if not escape:IsShown() then
            self:Close()
        end
    end)
    tinsert(UISpecialFrames, self.escape:GetName())

    -- Tabs.
    frame.tabs = {}
    local previous
    frame.viewButtons = {}
    for _, section in ipairs(SECTIONS) do
        local tab
        tab = Theme:CreateTab(frame, section.label, function()
            if not tab.hasSound then
                PlayWindowSound("IG_CHARACTER_INFO_TAB")
            end
            self:SelectSection(section)
        end, ICON_FOLDER .. section.icon)
        Theme:PlaceTab(frame, tab, previous)
        frame.tabs[section.id] = tab
        previous = tab
        if #section.views > 1 then
            frame.viewButtons[section.id] = self:CreateViewButtons(frame, section)
        end
    end
    self.tabMark = ns.TabMark.New(frame, previous)
    frame.selector = self:CreateSelector(frame)
    Theme:PlaceSelector(frame, frame.selector)

    -- One content frame per view, created when the view is first shown.
    frame.contents = {}

    self.frame = frame
    self.motion = ns.WindowMotion.New(frame, function(drop)
        self:ApplyPosition(drop)
    end)
end

--- Puts the window in its place, `drop` pixels lower.
function MainPanel:ApplyPosition(drop)
    local position = ns.settings.panel.position
    self.frame:ClearAllPoints()
    if position then
        self.frame:SetPoint(position[1], UIParent, position[2], position[3], position[4] - drop)
    else
        self.frame:SetPoint("CENTER", 0, DEFAULT_Y - drop)
    end
end

--- Shows who the visible view is about: the list to choose, or the name of the logged character if there is no choice.
function MainPanel:UpdateHeader()
    local frame = self.frame
    if not frame or not self.activeView then
        return
    end
    self:FitTabs()
    local canChoose = self.activeView.followsSelection == true
    frame.selector:SetShown(canChoose)
    frame.subtitle:SetShown(not canChoose)
    if canChoose then
        frame.selector:Refresh()
    else
        frame.subtitle:SetText(NameWithLevel(ns.char))
    end
end

local TAB_PADDINGS = { 12, 8, 4, 0 }

--- Sizes the tabs to their labels, with less padding when the row would reach
--- the list of characters (long labels in some languages).
function MainPanel:FitTabs()
    local frame = self.frame
    local available = frame:GetWidth() - 20 - SELECTOR_WIDTH
    for _, padding in ipairs(TAB_PADDINGS) do
        local total = 0
        for _, tab in pairs(frame.tabs) do
            tab:UpdateWidth(padding)
            total = total + tab:GetWidth() + 4
        end
        if total <= available then
            return
        end
    end
end

--------------------------------------------------------------------------------
-- Navigation
--------------------------------------------------------------------------------

--- True when a view can be opened now (views may define IsAvailable, as
--- Friends does while sharing is off).
local function IsAvailable(view)
    return not view.IsAvailable or view:IsAvailable() and true or false
end

--- Shows the buttons of the section of the visible view, if there is something to choose, and the view under them.
function MainPanel:LayoutViews()
    local frame, view = self.frame, self.activeView
    local section = sectionOfView[view.id]
    local available = 0
    for _, id in ipairs(section.views) do
        if IsAvailable(self.views[id]) then
            available = available + 1
        end
    end
    for sectionId, buttons in pairs(frame.viewButtons) do
        buttons:SetShown(sectionId == section.id and available > 1)
        buttons:Refresh()
    end
    local content = frame.contents[view.id]
    content:SetPoint("TOPLEFT", 0, available > 1 and -(BUTTONS_HEIGHT + BUTTONS_GAP) or 0)
    content:SetPoint("BOTTOMRIGHT")
end

--- Opens a section on the view it had the last time.
function MainPanel:SelectSection(section)
    local view = self.views[ns.settings.panel.pages[section.id]]
    local isItsOwn = view and sectionOfView[view.id] == section and IsAvailable(view)
    self:SelectView(isItsOwn and view.id or section.views[1])
end

--- Opens a view, or the first one of the window if there is no such view now.
function MainPanel:SelectView(id)
    local view = self.views[id]
    if not view or not IsAvailable(view) then
        view = self.views[SECTIONS[1].views[1]]
    end
    local section = sectionOfView[view.id]
    local frame = self.frame
    Theme:CloseMenus()
    local isOpening = self.activeView ~= view or not self.motion.isOpen
    self.activeView = view

    local content = frame.contents[view.id]
    if not content then
        content = CreateFrame("Frame", nil, frame.contentArea)
        content.header = CreateFrame("Frame", nil, content)
        content.header:SetSize(HEADER_WIDTH, BUTTONS_HEIGHT)
        content.header:SetPoint("BOTTOMRIGHT", content, "TOPRIGHT", 0, BUTTONS_GAP)
        frame.contents[view.id] = content
        self:LayoutViews() -- so that the view has its size when it is built
        view:Build(content)
    end
    for viewId, other in pairs(frame.contents) do
        other:SetShown(viewId == view.id)
    end
    for sectionId, tab in pairs(frame.tabs) do
        tab:SetSelected(sectionId == section.id)
    end
    self.tabMark:Go(frame.tabs[section.id], self.motion.isOpen)
    frame:SetPageTitle(section.label)

    ns.settings.panel.tab = section.id
    ns.settings.panel.pages[section.id] = view.id
    self:LayoutViews()
    self:UpdateHeader()
    if isOpening then
        ns.PageMotion:Start(content)
    end
    view:Refresh()
end

--- Redraws the visible view (throttled).
function MainPanel:Refresh()
    if not self.frame or not self.frame:IsShown() or not self.activeView then
        return
    end
    local now = GetTime()
    if self.lastRefresh and now - self.lastRefresh < REFRESH_THROTTLE then
        if not self.refreshQueued then
            self.refreshQueued = true
            C_Timer.After(REFRESH_THROTTLE, function()
                self.refreshQueued = false
                self:Refresh()
            end)
        end
        return
    end
    self.lastRefresh = now
    self.activeView:Refresh()
end

function MainPanel:IsOpen()
    return self.motion ~= nil and self.motion.isOpen
end

function MainPanel:Toggle()
    if self:IsOpen() then
        self:Close()
    else
        self:Show()
    end
end

--- Opens the window on a view, or on the one it had the last time.
function MainPanel:Show(viewId)
    if not self.frame then
        self:Build()
    end
    if viewId then
        self:SelectView(viewId)
    elseif not self.motion.isOpen then
        self:SelectSection(FindSection(ns.settings.panel.tab))
    end
    if not self.motion.isOpen then
        PlayWindowSound("IG_CHARACTER_INFO_OPEN")
        self.motion:Open()
        self.escape:Show()
    end
end

function MainPanel:Close()
    if not self:IsOpen() then
        return
    end
    PlayWindowSound("IG_CHARACTER_INFO_CLOSE")
    Theme:CloseMenus()
    self.motion:Close()
    self.escape:Hide()
end

--------------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------------

function MainPanel:OnLogin()
    ns:RegisterMessage(ns.MESSAGES.XP_GAINED, function()
        self:Refresh()
    end)
    ns:RegisterMessage(ns.MESSAGES.STATE_CHANGED, function()
        self:Refresh()
    end)
    ns:RegisterMessage(ns.MESSAGES.RUN_FINISHED, function()
        self:Refresh()
    end)
    ns:RegisterMessage(ns.MESSAGES.RANKING_CHANGED, function()
        if not self.activeView then
            return
        end
        if IsAvailable(self.activeView) then
            self:LayoutViews()
        else
            self:SelectSection(sectionOfView[self.activeView.id])
        end
    end)
    ns:RegisterMessage(ns.MESSAGES.DATA_RESET, function(_, key)
        if key == self.viewedKey and not ns.db.characters[key] then
            self.viewedKey = nil
        end
        self:UpdateHeader()
        self:Refresh()
    end)
    ns:RegisterMessage(ns.MESSAGES.LOCALE_CHANGED, function()
        self:UpdateHeader()
        self:Refresh()
    end)
    ns:RegisterMessage(ns.MESSAGES.TICK, function()
        local view = self.activeView
        if view and view.OnTick and self.frame and self.frame:IsShown() then
            view:OnTick()
        end
    end)
end
