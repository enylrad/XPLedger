--[[----------------------------------------------------------------------------
    Levelkin - Theme
    Facade over the interface skins. The rest of the UI only talks to `Theme`;
    the active skin provides the actual widgets.

    Skins (UI\Skins):
      blizzard  native look built from the client's own templates, fonts and
                art, so every flavor (Retail, Forever, Classic) looks like itself
      minimal   flat self-drawn look

    Skin contract (every function is called with `self` = Theme):
      palette                              colors
      CreateText(parent, role, justify)    roles: level, title, heading, normal,
                                           value, label, muted, small, accent
      CreateHeading(parent, key)           the title of a part of a page: a frame
                                           that takes its width from the caller
      CreatePanel(parent, variant, frameType, name)
                                           variants: tile, menu
      SetHighlight(panel, enabled)         hover feedback of a panel
      AddStripe(row)                       what is behind every other row of a table,
                                           which it returns
      AddRowLight(frame)                   the light over the row that is pointed at,
                                           see RowLight in UI\ListMotion.lua
      CreateWindow(name, contentWidth, contentHeight, onClose)
                                           returns a frame with .contentArea,
                                           .subtitle, SetWindowTitle(text) and
                                           SetPageTitle(key), for the tabs that
                                           only show an icon
      CreateTab(window, label, onClick, icon), PlaceTab(window, tab, previous)
                                           tab.hasSound: it plays its own
      AddTabMark(frame, tab)               what goes from tab to tab, over them.
                                           Returns true if it stays on the chosen one
      PlaceSelector(window, selector)      where the list of characters goes
      CreateButton, CreateDropdown, CreateSegmented, CreateStat, BrandTitle
      CreateCard(parent)                   an empty box that looks like a stat
      AddRim(frame)                        the lines around a large bar
      CreateXPBar(parent, isLarge)         a large one has a frame, and keeps its
                                           color while the character is rested.
                                           bar:SetStopped(isStopped) turns it gray
      CreateBox(parent, frameType, name)   the box of what is loose on the screen.
                                           Returns it and the width of its lines
      AddLevelBoxArt(frame)                the small box of a level, inside that one

    What is drawn keeps its skin, and the game cannot erase a frame. So the style
    changes at once (Theme:ChangeStyle) only while all that is drawn can be drawn
    again: the bar, the pet and the welcome, which keep what they have for each
    style. What cannot calls Theme:FixStyle, and from then on it takes a /reload.
------------------------------------------------------------------------------]]

local _, ns = ...

local Theme = ns:NewModule("Theme")
Theme.skins = {}

Theme.WHITE = "Interface\\Buttons\\WHITE8X8"
Theme.FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
Theme.HEADING_HEIGHT = 30

-- Shared data colors (identical in every skin so charts read the same).
Theme.sourceColors = {
    mob = { 0.91, 0.37, 0.34 },
    quest = { 0.98, 0.77, 0.27 },
    exploration = { 0.37, 0.80, 0.48 },
    petbattle = { 0.71, 0.51, 0.96 },
    other = { 0.55, 0.58, 0.64 },
}

Theme.compareColor = { 0.66, 0.63, 0.29 } -- the other character, when two are compared

Theme.contextColors = {
    world = { 0.37, 0.80, 0.48 },
    dungeon = { 0.31, 0.60, 0.97 },
    raid = { 0.96, 0.56, 0.26 },
    battleground = { 0.91, 0.37, 0.34 },
    scenario = { 0.40, 0.85, 0.85 },
}

--------------------------------------------------------------------------------
-- Skin registry
--------------------------------------------------------------------------------

--- Registers a skin table. Called by the files in UI\Skins.
function Theme:RegisterSkin(id, skin)
    self.skins[id] = skin
end

--- Activates a skin: copies its widget functions onto Theme and adopts its
--- palette. Unknown ids fall back to the Blizzard skin (or to the Minimal one
--- if, for any reason, the Blizzard skin is not loaded).
function Theme:Init(style)
    local id = self.skins[style] and style or (self.skins.blizzard and "blizzard" or "minimal")
    local skin = self.skins[id]
    for key, value in pairs(skin) do
        if type(value) == "function" then
            self[key] = value
        end
    end
    self.style = id
    self.colors = skin.palette
    ns.Sessions.changeColors = { better = self.Hex(self.colors.better), worse = self.Hex(self.colors.worse) }
end

--- The first module of the interface: the skin is active before any other one creates a frame.
function Theme:OnInitialize()
    self:Init(ns.settings.style)
end

--- Something that is only drawn once has been drawn.
function Theme:FixStyle()
    self.isFixed = true
end

--- Draws the interface in another style, without saving it. Returns false when that takes a reload.
function Theme:ChangeStyle(style)
    if style == self.style then
        return true
    elseif self.isFixed then
        return false
    end
    self:Init(style)
    ns:SendMessage(ns.MESSAGES.STYLE_CHANGED)
    return true
end

--- Returns what `draw` creates in a style, which may not be the one of the interface.
function Theme:DrawIn(style, draw)
    local current = self.style
    self:Init(style)
    local drawn = draw()
    self:Init(current)
    return drawn
end

--------------------------------------------------------------------------------
-- Template probing
--------------------------------------------------------------------------------

-- Templates present in every client since the original game.
local UNIVERSAL_TEMPLATES = {
    UIPanelButtonTemplate = true,
    UIPanelCloseButton = true,
}

--- Returns true when the running client defines an XML template.
function Theme.HasTemplate(name)
    if C_XMLUtil and C_XMLUtil.GetTemplateInfo then
        return C_XMLUtil.GetTemplateInfo(name) ~= nil
    end
    return UNIVERSAL_TEMPLATES[name] == true
end

--- Gives any frame backdrop support (mixin on modern clients, native on old
--- ones) and applies the backdrop description.
function Theme.ApplyBackdrop(frame, backdrop)
    if not frame.SetBackdrop and BackdropTemplateMixin and Mixin then
        Mixin(frame, BackdropTemplateMixin)
        frame:HookScript("OnSizeChanged", frame.OnBackdropSizeChanged)
    end
    if frame.SetBackdrop then
        frame:SetBackdrop(backdrop)
        return true
    end
    return false
end

--------------------------------------------------------------------------------
-- Color helpers
--------------------------------------------------------------------------------

--- Returns the color as a "|cffrrggbb" escape sequence.
function Theme.Hex(color)
    return ns.ColorCode(color[1], color[2], color[3])
end

--- Returns an inline color square usable inside any text ("|T...|t" escape).
function Theme.Swatch(color, size)
    size = size or 10
    return ("|TInterface\\Buttons\\WHITE8X8:%d:%d:0:0:8:8:0:8:0:8:%d:%d:%d|t"):format(
        size,
        size,
        color[1] * ns.COLOR_MAX,
        color[2] * ns.COLOR_MAX,
        color[3] * ns.COLOR_MAX
    )
end

--- Creates a solid color texture.
function Theme:CreateTexture(parent, color, layer, sublevel)
    local texture = parent:CreateTexture(nil, layer or "ARTWORK", nil, sublevel or 0)
    texture:SetTexture(self.WHITE)
    texture:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
    return texture
end

--------------------------------------------------------------------------------
-- Frames that can be dragged and locked
--------------------------------------------------------------------------------

local FLASH_ALPHA = 0.35
local FLASH_OUT, FLASH_BACK = 0.12, 0.18 -- seconds
local DRAG_CLICK = 0.2 -- seconds after a drag in which a click belongs to it

--- A quick fade out and back, which answers when the frame is locked or unlocked.
function Theme.CreateFlash(frame)
    local flash = frame:CreateAnimationGroup()
    local fade = flash:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(FLASH_ALPHA)
    fade:SetDuration(FLASH_OUT)
    fade:SetOrder(1)
    local back = flash:CreateAnimation("Alpha")
    back:SetFromAlpha(FLASH_ALPHA)
    back:SetToAlpha(1)
    back:SetDuration(FLASH_BACK)
    back:SetOrder(2)
    return flash
end

--- Returns true for the click that the game sends when a drag ends over the frame.
function Theme.IsDragClick(frame)
    return frame.dragStoppedAt ~= nil and GetTime() - frame.dragStoppedAt < DRAG_CLICK
end

--------------------------------------------------------------------------------
-- Stat tile tooltips
--------------------------------------------------------------------------------

--- Returns true when a font string does not fit in its width.
local function IsTruncated(fontString)
    if fontString.IsTruncated then
        return fontString:IsTruncated()
    end
    local width = fontString:GetWidth()
    return width > 0 and fontString:GetStringWidth() > width + 0.5
end

--- Gives a stat tile a hover tooltip. It shows the full label and value when
--- either is cut off, and always shows `tile.tooltip(tooltip)` when a view
--- sets it to add details.
function Theme:AttachTileTooltip(tile)
    tile:EnableMouse(true)
    tile:SetScript("OnEnter", function(selfTile)
        local truncated = IsTruncated(selfTile.label) or IsTruncated(selfTile.value)
        if not truncated and not selfTile.tooltip then
            return
        end
        GameTooltip:SetOwner(selfTile, "ANCHOR_TOP")
        local accent = Theme.colors.accent
        GameTooltip:AddLine(selfTile.label:GetText() or "", accent[1], accent[2], accent[3])
        if selfTile.tooltip then
            selfTile.tooltip(GameTooltip)
        else
            GameTooltip:AddLine(selfTile.value:GetText() or "", 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    tile:SetScript("OnLeave", function(selfTile)
        if GameTooltip:IsOwned(selfTile) then
            GameTooltip:Hide()
        end
    end)
end

--------------------------------------------------------------------------------
-- Tables
--------------------------------------------------------------------------------
-- A column is { key, x, width, justify }: the locale key of its title, where it starts, its width and the side its
-- texts keep to. It may also have the role of its texts in the rows, or the color of a bar that it has instead of texts
-- (bar), or the size of a box around its text, as the ones of the levels (boxWidth, boxHeight). A row is made of the
-- pieces below, because each table adds its own between them.

local COLUMN_GAP = 4
local BAR_MARGIN, ROW_BAR_HEIGHT = 6, 7

--- Places the columns one after another, for a table that does not say where each one starts.
function Theme.PlaceColumns(columns)
    local x = COLUMN_GAP
    for _, column in ipairs(columns) do
        column.x = x
        x = x + column.width + COLUMN_GAP
    end
    return columns
end

--- Writes the title of every column at `top`, over a line at `lineTop`. Returns the titles.
function Theme:CreateTableHeader(parent, columns, top, lineTop)
    local titles = {}
    for i, column in ipairs(columns) do
        local title = self:CreateText(parent, "label", column.justify)
        title:SetPoint("TOPLEFT", column.x + (column.bar and BAR_MARGIN or 0), top)
        title:SetWidth(column.width)
        if column.key then
            self:SetLocalizedText(title, column.key)
        end
        titles[i] = title
    end
    local line = self:CreateTexture(parent, self.colors.border)
    line:SetPoint("TOPLEFT", 0, lineTop)
    line:SetPoint("TOPRIGHT", 0, lineTop)
    line:SetHeight(1)
    return titles
end

--- Creates the row number `index` of a table, as wide as the frame that holds it.
function Theme:CreateRow(frameType, parent, height, index)
    local top = (1 - index) * height
    local row = CreateFrame(frameType, nil, parent)
    row.top = top
    row:SetHeight(height)
    row:SetPoint("TOPLEFT", 0, top)
    row:SetPoint("TOPRIGHT", 0, top)
    row.stripe = self:AddStripe(row)
    row.stripe:SetShown(index % 2 == 1)
    return row
end

--- Creates the bar of a column in a row. It fills up to its barWidth.
local function CreateRowBar(row, column)
    local track = Theme:CreateTexture(row, Theme.colors.track, "BORDER")
    track:SetPoint("LEFT", column.x + BAR_MARGIN, 0)
    track:SetSize(column.width - 2 * BAR_MARGIN, ROW_BAR_HEIGHT)
    local bar = Theme:CreateTexture(row, column.bar)
    bar:SetPoint("LEFT", track, "LEFT")
    bar:SetHeight(ROW_BAR_HEIGHT)
    bar.barWidth = column.width - 2 * BAR_MARGIN
    return bar
end

--- Creates the text of a column in the middle of a box.
local function CreateBoxedText(row, column)
    local box = CreateFrame("Frame", nil, row)
    box:SetSize(column.boxWidth, column.boxHeight)
    box:SetPoint("LEFT", column.x + (column.width - column.boxWidth) / 2, 0)
    Theme:AddLevelBoxArt(box)
    local text = Theme:CreateText(box, column.role, "CENTER")
    text:SetPoint("CENTER")
    return text
end

--- Gives the row a text or a bar for each column, in row.cells. The first one stands out.
function Theme:AddRowCells(row, columns)
    row.cells = {}
    for i, column in ipairs(columns) do
        if column.bar then
            row.cells[i] = CreateRowBar(row, column)
        elseif column.boxWidth then
            row.cells[i] = CreateBoxedText(row, column)
        else
            local cell = self:CreateText(row, column.role or (i == 1 and "normal" or "muted"), column.justify)
            cell:SetPoint("LEFT", column.x, 0)
            cell:SetWidth(column.width)
            row.cells[i] = cell
        end
    end
end

local PART_PADDING = 6 -- at each side of the label of a part

--- Creates a bar with one part for each source of experience. SetSources({ [source] = xp }) shows their shares, and
--- with `hasLabels` it also writes them in the parts that have room.
function Theme:CreateSourceBar(parent, width, height, hasLabels)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetSize(width, height)
    self:CreateTexture(bar, self.colors.track, "BACKGROUND"):SetAllPoints()
    bar.parts = {}
    for i, source in ipairs(ns.Sources.SOURCES) do
        local part = self:CreateTexture(bar, self.sourceColors[source])
        part:SetPoint("TOP")
        part:SetPoint("BOTTOM")
        if hasLabels then
            part.label = self:CreateText(bar, "normal", "CENTER", "OVERLAY")
            part.label:SetPoint("CENTER", part)
        end
        bar.parts[i] = part
    end

    function bar:SetSources(sources)
        local total, left = 0, 0
        for _, source in ipairs(ns.Sources.SOURCES) do
            total = total + (sources[source] or 0)
        end
        for i, source in ipairs(ns.Sources.SOURCES) do
            local xp, part = sources[source] or 0, self.parts[i]
            part:SetShown(xp > 0)
            if xp > 0 then
                part:SetPoint("LEFT", left, 0)
                part:SetWidth(width * xp / total)
                left = left + width * xp / total
            end
            if part.label then
                part.label:SetText(xp > 0 and ns.L["SOURCE_" .. source] .. " " .. ns.FormatPercent(xp / total) or "")
                part.label:SetShown(xp > 0 and part.label:GetStringWidth() + 2 * PART_PADDING <= width * xp / total)
            end
        end
    end
    return bar
end

local SWATCH_SIZE, LEGEND_SPACE = 8, "   "

--- Returns what the colors of a source bar mean, for the sources that `sources` has, or nil if it has none.
function Theme.SourceLegend(sources)
    local legend = {}
    for _, source in ipairs(ns.Sources.SOURCES) do
        if (sources[source] or 0) > 0 then
            local swatch = Theme.Swatch(Theme.sourceColors[source], SWATCH_SIZE)
            legend[#legend + 1] = swatch .. " " .. ns.L["SOURCE_" .. source]
        end
    end
    return legend[1] and table.concat(legend, LEGEND_SPACE)
end

--- Adds a line to a tooltip, with what it is at the left and its value at the right.
function Theme.AddPair(tooltip, label, value)
    local muted = Theme.colors.muted
    tooltip:AddDoubleLine(label, value, muted[1], muted[2], muted[3], 1, 1, 1)
end

--- The OnLeave of a row that shows a tooltip.
function Theme.HideTooltip()
    GameTooltip:Hide()
end

--------------------------------------------------------------------------------
-- Localized texts (refreshed when the language changes at runtime)
--------------------------------------------------------------------------------

local localizedTexts = setmetatable({}, { __mode = "k" })

--- Sets a localized text and remembers the key to refresh it later.
--- `key` may also be a function returning the text.
function Theme:SetLocalizedText(fontString, key)
    localizedTexts[fontString] = key
    fontString:SetText(type(key) == "function" and key() or ns.L[key])
end

ns:RegisterMessage(ns.MESSAGES.LOCALE_CHANGED, function()
    for fontString, key in pairs(localizedTexts) do
        fontString:SetText(type(key) == "function" and key() or ns.L[key])
    end
end)

--------------------------------------------------------------------------------
-- Popup menus (shared by the self-drawn dropdowns of both skins)
--------------------------------------------------------------------------------

--- Closes the self-drawn dropdown menu that is currently open, if any.
function Theme:CloseMenus()
    if self.openMenu then
        self.openMenu:Hide()
        self.openMenu = nil
    end
end

local menuBlocker

--- Full screen catcher that closes an open menu when clicking elsewhere.
function Theme:GetMenuBlocker()
    if not menuBlocker then
        menuBlocker = CreateFrame("Button", nil, UIParent)
        menuBlocker:SetAllPoints(UIParent)
        menuBlocker:SetFrameStrata("FULLSCREEN_DIALOG")
        menuBlocker:RegisterForClicks("AnyUp")
        menuBlocker:SetScript("OnClick", function()
            Theme:CloseMenus()
        end)
        menuBlocker:Hide()
    end
    return menuBlocker
end

--------------------------------------------------------------------------------
-- Dialogs
--------------------------------------------------------------------------------

local DIALOG_PADDING = 14
local TEXT_WIDTH = 500

--- Creates a window that is dragged and closes with Escape, hidden and with its title empty, in `title`.
function Theme:CreateDialog(name, width, height)
    self:FixStyle()
    local dialog = self:CreatePanel(UIParent, "menu", "Frame", name)
    dialog:SetSize(width, height)
    dialog:SetPoint("CENTER")
    dialog:SetFrameStrata("DIALOG")
    dialog:SetToplevel(true)
    dialog:SetClampedToScreen(true)
    dialog:SetMovable(true)
    dialog:EnableMouse(true)
    dialog:RegisterForDrag("LeftButton")
    dialog:SetScript("OnDragStart", dialog.StartMoving)
    dialog:SetScript("OnDragStop", dialog.StopMovingOrSizing)
    dialog:Hide()
    tinsert(UISpecialFrames, dialog:GetName())

    dialog.title = self:CreateText(dialog, "heading")
    dialog.title:SetPoint("TOPLEFT", DIALOG_PADDING, -12)

    local close = CreateFrame("Button", nil, dialog, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    return dialog
end

--- Creates the box of a dialog for a long text, with its scroll bar.
--- @param onChange function called with the box when the player changes the text
function Theme.CreateTextBox(dialog, top, bottom, onChange)
    local scroll = CreateFrame("ScrollFrame", dialog:GetName() .. "Scroll", dialog, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", DIALOG_PADDING, top)
    scroll:SetPoint("BOTTOMRIGHT", -32, bottom)

    local editBox = CreateFrame("EditBox", nil, scroll)
    editBox:SetMultiLine(true)
    editBox:SetAutoFocus(false)
    editBox:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
    editBox:SetWidth(TEXT_WIDTH)
    editBox:SetScript("OnEscapePressed", function()
        dialog:Hide()
    end)
    editBox:SetScript("OnTextChanged", function(self, userInput)
        if userInput then
            onChange(self)
        end
    end)
    scroll:SetScrollChild(editBox)
    editBox.scroll = scroll
    return editBox
end

local textDialog

local function CreateTextDialog()
    local dialog = Theme:CreateDialog("LevelkinTextDialog", 560, 360)
    dialog.hint = Theme:CreateText(dialog, "muted")
    dialog.hint:SetPoint("BOTTOMLEFT", DIALOG_PADDING, 12)
    dialog.hint:SetPoint("RIGHT", -DIALOG_PADDING, 0)
    dialog.hint:SetWordWrap(true)
    -- Read only: any edit restores the exported text.
    dialog.editBox = Theme.CreateTextBox(dialog, -36, 48, function(editBox)
        editBox:SetText(dialog.text or "")
        editBox:HighlightText()
    end)
    return dialog
end

--- Shows a dialog with a read only text, selected so it can be copied.
--- @param hint string|nil key of what is said under it. By default, that it goes in a spreadsheet
function Theme:ShowTextDialog(title, text, hint)
    textDialog = textDialog or CreateTextDialog()
    textDialog.title:SetText(title)
    textDialog.text = text
    Theme:SetLocalizedText(textDialog.hint, hint or "EXPORT_HINT")
    textDialog.editBox:SetText(text)
    textDialog:Show()
    textDialog.editBox:SetFocus()
    textDialog.editBox:HighlightText()
end

--------------------------------------------------------------------------------
-- Confirmation dialog
--------------------------------------------------------------------------------

StaticPopupDialogs["LEVELKIN_CONFIRM"] = {
    text = "%s",
    button1 = YES,
    button2 = NO,
    OnAccept = function(_, data)
        if data and data.onAccept then
            data.onAccept()
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

--- Shows a yes/no confirmation and runs `onAccept` when confirmed.
function Theme:Confirm(message, onAccept)
    StaticPopup_Show("LEVELKIN_CONFIRM", message, nil, { onAccept = onAccept })
end
