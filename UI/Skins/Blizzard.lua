--[[----------------------------------------------------------------------------
    XPLedger - Blizzard skin (default)
    Native look: frames are built from the client's own templates, font
    objects and art, so the addon automatically matches the game it runs in
    (Retail's modern frames, Forever's art, Classic's dialogs).

    Every template is probed with Theme.HasTemplate before use. When a client
    lacks one, the widget falls back to classic Blizzard textures or, as a last
    resort, to the Minimal skin implementation (which then picks up this
    skin's palette and fonts).
------------------------------------------------------------------------------]]

local _, ns = ...

local Theme = ns.Theme
local Skin = {}

Skin.palette = {
    background = { 0, 0, 0, 0.85 },
    window = { 0.05, 0.05, 0.05, 0.95 },
    surface = { 0.08, 0.08, 0.08, 0.85 },
    surfaceHover = { 0.16, 0.16, 0.16, 0.9 },
    border = { 1, 0.82, 0, 0.22 },
    accent = { 1, 0.82, 0, 1 },
    xp = { 0.58, 0.0, 0.55, 1 }, -- Blizzard experience bar, normal state
    rested = { 0.0, 0.39, 0.88, 1 }, -- Blizzard experience bar, rested state
    levelBox = { 0, 0, 0, 0.35 },
    text = { 1, 1, 1, 1 },
    muted = { 0.62, 0.62, 0.62, 1 },
    grid = { 1, 1, 1, 0.07 },
    track = { 0, 0, 0, 0.55 },
    plot = { 0.88, 0.69, 0.13, 1 },
    thumb = { 0.55, 0.56, 0.60, 1 },
    soft = { 1, 1, 1, 0.05 },
    rowLight = { 1, 0.82, 0 },
    tabLight = { 1, 0.84, 0.24, 0.55 },
    selection = { 1, 0.82, 0, 0.12 },
    stripe = { 1, 1, 1, 0.035 },
    tileEdge = { 0.24, 0.25, 0.29, 1 },
    tileTop = { 0.12, 0.13, 0.15, 1 },
    tileBottom = { 0.07, 0.08, 0.09, 1 },
    warning = { 1, 0.5, 0.25, 1 },
    better = { 0.25, 1, 0.25, 1 }, -- GREEN_FONT_COLOR-like
    worse = { 1, 0.25, 0.25, 1 }, -- RED_FONT_COLOR-like
    stopped = { 0.40, 0.42, 0.44, 1 }, -- the bar while the experience is turned off
    levelEdge = { 0.36, 0.38, 0.42, 1 },
}

-- The leather and the stripes of the character window of Forever. Only that game has the leather, so a client that has
-- it gets its look, and the others get the stone of Retail.
local LEATHER, LEATHER_STRIPE = "UI-Character-Info-General-BG", "UI-Character-Info-Line-Bounce"
local PLAQUE, PLAQUE_WIDTH, PLAQUE_HEIGHT = "UI-Character-Info-Title", 206, 31
local hasLeather = ns.Compat.HasAtlas(LEATHER)

-- The lines around a box that is loose on the screen, from the outside in. With the leather, a board of wood between
-- two dark lines. In the others it is the border of a tooltip, and this is how far its line gets.
local BOARD = {
    { color = { 0.11, 0.06, 0.02 }, width = 1 },
    { color = { 0.52, 0.38, 0.23 }, width = 2 },
    { color = { 0, 0, 0 }, width = 1 },
}
local TOOLTIP_LINE = 3

-- The tabs at the side of that window, each with an icon.
local SIDE_TAB = "LargeSideTabButtonTemplate"
local SIDE_TABS_TOP, SIDE_TABS_GAP = 40, 2
local hasSideTabs = hasLeather and Theme.HasTemplate(SIDE_TAB)

if hasLeather then
    local palette = Skin.palette
    palette.border = { 0.42, 0.31, 0.16, 1 }
    palette.muted = { 0.70, 0.65, 0.56, 1 }
    palette.grid = { 1, 0.88, 0.67, 0.10 }
    palette.plot = { 0.81, 0.60, 0.17, 1 }
    palette.thumb = { 0.55, 0.42, 0.25, 1 }
    palette.soft = { 0.47, 0.31, 0.18, 0.28 }
    palette.selection = { 1, 0.78, 0.16, 0.16 }
    palette.rowLight = { 1, 0.78, 0.16 }
    palette.tileEdge = { 0.31, 0.23, 0.13, 1 }
    palette.tileTop = { 0.15, 0.10, 0.06, 1 }
    palette.tileBottom = { 0.05, 0.03, 0.02, 1 }
    palette.levelEdge = { 0.42, 0.30, 0.15, 1 }
end

Skin.metrics = {
    launcher = { width = 184, height = 46, inset = 5, barHeight = 5 },
}

-- Font object of every text role. These exist in every client and carry each
-- flavor's own typeface, size and color.
local FONT_ROLES = {
    level = "GameFontNormalHuge",
    title = "GameFontNormalLarge",
    heading = "GameFontNormal",
    normal = "GameFontHighlight",
    value = "GameFontHighlightLarge",
    label = "GameFontNormalSmall",
    muted = "GameFontDisable",
    small = "GameFontDisableSmall",
    accent = "GameFontNormal",
}

local TOOLTIP_BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local DIALOG_BACKDROP = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true,
    tileSize = 32,
    edgeSize = 32,
    insets = { left = 11, right = 12, top = 12, bottom = 11 },
}

local SLIDER_BACKDROP = {
    bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
    edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
    tile = true,
    tileSize = 8,
    edgeSize = 8,
    insets = { left = 3, right = 3, top = 6, bottom = 6 },
}

local STATUSBAR_TEXTURE = "Interface\\TargetingFrame\\UI-StatusBar"

local function Minimal()
    return Theme.skins.minimal
end

local function BackdropTemplate()
    return BackdropTemplateMixin and "BackdropTemplate" or nil
end

--------------------------------------------------------------------------------
-- Text and panels
--------------------------------------------------------------------------------

function Skin:CreateText(parent, role, justify, layer)
    local fontObject = FONT_ROLES[role] or FONT_ROLES.normal
    if not _G[fontObject] then
        fontObject = "GameFontNormal"
    end
    local text = parent:CreateFontString(nil, layer or "OVERLAY", fontObject)
    text:SetJustifyH(justify or "LEFT")
    text:SetWordWrap(false)
    return text
end

--- Fills a frame behind what it has, `inset` pixels from its sides. A later layer, of a higher level, goes over it.
local function AddLayer(frame, color, sublevel, inset)
    local layer = Theme:CreateTexture(frame, color, "BACKGROUND", sublevel)
    layer:SetPoint("TOPLEFT", inset, -inset)
    layer:SetPoint("BOTTOMRIGHT", -inset, inset)
    return layer
end

--- The same with two colors, one at the top and another at the bottom.
local function AddGradientLayer(frame, top, bottom, sublevel, inset)
    local layer = AddLayer(frame, { 1, 1, 1 }, sublevel, inset)
    layer:SetGradient("VERTICAL", CreateColor(unpack(bottom)), CreateColor(unpack(top)))
end

local TILE_EDGES = 2 -- pixels that the two lines around a tile take

--- Fills a frame, inside a black line and a thin one of its own color, darker at the bottom. The lines are `outset`
--- pixels out of the frame, or inside it.
local function AddTileArt(frame, outset)
    local palette = Skin.palette
    local outer = -(outset or 0)
    AddLayer(frame, { 0, 0, 0 }, -3, outer)
    AddLayer(frame, palette.tileEdge, -2, outer + 1)
    AddGradientLayer(frame, palette.tileTop, palette.tileBottom, -1, outer + TILE_EDGES)
end

function Skin:CreateBox(parent)
    if not hasLeather then
        return self:CreatePanel(parent, "launcher"), TOOLTIP_LINE
    end
    local frame, inset = CreateFrame("Frame", nil, parent), 0
    for i, line in ipairs(BOARD) do
        AddLayer(frame, line.color, i - #BOARD - 1, inset)
        inset = inset + line.width
    end
    AddGradientLayer(frame, Skin.palette.tileTop, Skin.palette.tileBottom, 0, inset)
    return frame, inset
end

function Skin:AddLevelBoxArt(frame)
    AddLayer(frame, Skin.palette.levelEdge, -2, -1)
    AddLayer(frame, { 0, 0, 0 }, -1, 0)
end

function Skin:AddStripe(row)
    local stripe
    if hasLeather then
        stripe = row:CreateTexture(nil, "BACKGROUND", nil, -1)
        stripe:SetAtlas(LEATHER_STRIPE)
    else
        stripe = Theme:CreateTexture(row, Skin.palette.stripe, "BACKGROUND", -1)
    end
    stripe:SetAllPoints()
    return stripe
end

--- Lights a row up from one side to the other, with the strength of the light at each end.
local function AddGradient(frame, from, to, startGlow, endGlow)
    local red, green, blue = unpack(Skin.palette.rowLight)
    local light = Theme:CreateTexture(frame, { 1, 1, 1 })
    light:SetPoint("TOPLEFT", frame, from)
    light:SetPoint("BOTTOMRIGHT", frame, to)
    light:SetGradient("HORIZONTAL", CreateColor(red, green, blue, startGlow), CreateColor(red, green, blue, endGlow))
end

--- In Forever the light is strongest in the middle of the row, and in the others at its left.
function Skin:AddRowLight(frame)
    if hasLeather then
        AddGradient(frame, "TOPLEFT", "BOTTOM", 0.06, 0.26)
        AddGradient(frame, "TOP", "BOTTOMRIGHT", 0.26, 0.06)
    else
        AddGradient(frame, "TOPLEFT", "BOTTOMRIGHT", 0.22, 0.05)
    end
end

--- Creates a frame with the game's tooltip frame (border and background).
function Skin:CreatePanel(parent, variant, frameType, name)
    if Theme.HasTemplate("TooltipBackdropTemplate") then
        local frame = CreateFrame(frameType or "Frame", name, parent, "TooltipBackdropTemplate")
        frame.nativeBackdrop = true
        return frame
    end
    local frame = CreateFrame(frameType or "Frame", name, parent, BackdropTemplate())
    if Theme.ApplyBackdrop(frame, TOOLTIP_BACKDROP) then
        frame:SetBackdropColor(0, 0, 0, variant == "menu" and 0.95 or 0.85)
        frame:SetBackdropBorderColor(0.8, 0.8, 0.8, 1)
    end
    return frame
end

function Skin:SetHighlight(panel, enabled)
    local red, green, blue = 0.8, 0.8, 0.8
    if enabled then
        red, green, blue = 1, 0.82, 0
    elseif panel.nativeBackdrop and TOOLTIP_DEFAULT_COLOR then
        red, green, blue = TOOLTIP_DEFAULT_COLOR.r, TOOLTIP_DEFAULT_COLOR.g, TOOLTIP_DEFAULT_COLOR.b
    end
    if panel.NineSlice and panel.NineSlice.SetBorderColor then
        panel.NineSlice:SetBorderColor(red, green, blue, 1)
    elseif panel.SetBackdropBorderColor then
        panel:SetBackdropBorderColor(red, green, blue, 1)
    end
end

local HEADING_LINE = { 0.54, 0.45, 0.19 }

--- On a plaque of the character window in Forever, and over a line that fades away in the others.
function Skin:CreateHeading(parent, key)
    local heading = Minimal().CreateHeading(self, parent, key)
    if hasLeather then
        local plaque = heading:CreateTexture(nil, "BACKGROUND")
        plaque:SetAtlas(PLAQUE)
        plaque:SetSize(PLAQUE_WIDTH, PLAQUE_HEIGHT)
        plaque:SetPoint("LEFT")
        heading.text:ClearAllPoints()
        heading.text:SetPoint("CENTER", plaque, 0, 1)
    else
        local red, green, blue = unpack(HEADING_LINE)
        local line = Theme:CreateTexture(heading, { 1, 1, 1 })
        line:SetPoint("BOTTOMLEFT")
        line:SetPoint("BOTTOMRIGHT")
        line:SetHeight(1)
        line:SetGradient("HORIZONTAL", CreateColor(red, green, blue, 1), CreateColor(red, green, blue, 0))
    end
    return heading
end

function Skin:BrandTitle()
    return "XPLedger"
end

--------------------------------------------------------------------------------
-- Window and tabs
--------------------------------------------------------------------------------

-- Layout of the window around the content area.
local INSET_TOP, INSET_SIDE, INSET_BOTTOM, CONTENT_PADDING = 60, 6, 6, 10

local INSET_SHADE = { 0, 0, 0, 0.55 } -- over the marble of the game, which is too light for so many figures

--- Draws what the window has behind: the leather of Forever from side to side, or the stone of Retail around a page
--- that is darker.
local function AddWindowArt(frame)
    local inset = frame.Inset
    if not hasLeather then
        local shade = Theme:CreateTexture(inset, INSET_SHADE, "BACKGROUND", -4)
        shade:SetAllPoints()
        return
    end
    for _, art in ipairs({ frame.Bg, frame.TopTileStreaks, inset.Bg, inset.NineSlice }) do
        art:Hide()
    end
    local leather = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
    leather:SetAtlas(LEATHER)
    leather:SetAllPoints(frame.Bg)
end

local function SetTemplateTitle(frame, text)
    if frame.SetTitle then
        frame:SetTitle(text)
    elseif frame.TitleContainer and frame.TitleContainer.TitleText then
        frame.TitleContainer.TitleText:SetText(text)
    elseif frame.TitleText then
        frame.TitleText:SetText(text)
    elseif frame:GetName() and _G[frame:GetName() .. "TitleText"] then
        _G[frame:GetName() .. "TitleText"]:SetText(text)
    end
end

--- Classic gold dialog window, used when ButtonFrameTemplate is missing.
local function CreateDialogWindow(self, name)
    local frame = CreateFrame("Frame", name, UIParent, BackdropTemplate())
    Theme.ApplyBackdrop(frame, DIALOG_BACKDROP)

    local title = self:CreateText(frame, "title", "CENTER")
    title:SetPoint("TOP", 0, -16)
    frame.dialogTitle = title

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
    frame.CloseButton = close

    local inset = CreateFrame("Frame", nil, frame)
    local insetBackground = Theme:CreateTexture(inset, { 0, 0, 0, 0.45 }, "BACKGROUND")
    insetBackground:SetAllPoints()
    frame.Inset = inset

    function frame:SetWindowTitle(text)
        self.dialogTitle:SetText(text)
    end
    return frame, 14, 4
end

function Skin:CreateWindow(name, contentWidth, contentHeight, onClose)
    local frame, sideExtra, topExtra
    if Theme.HasTemplate("ButtonFrameTemplate") then
        frame = CreateFrame("Frame", name, UIParent, "ButtonFrameTemplate")
        if ButtonFrameTemplate_HidePortrait then
            ButtonFrameTemplate_HidePortrait(frame)
        end
        if ButtonFrameTemplate_HideButtonBar then
            ButtonFrameTemplate_HideButtonBar(frame)
        end
        AddWindowArt(frame)
        function frame:SetWindowTitle(text)
            SetTemplateTitle(self, text)
        end
        sideExtra, topExtra = 0, 0
    else
        frame, sideExtra, topExtra = CreateDialogWindow(self, name)
    end

    local side = INSET_SIDE + sideExtra
    local top = INSET_TOP + topExtra
    local bottom = INSET_BOTTOM + sideExtra
    frame:SetSize(contentWidth + (side + CONTENT_PADDING) * 2, contentHeight + top + bottom + CONTENT_PADDING * 2)

    local inset = frame.Inset
    inset:ClearAllPoints()
    inset:SetPoint("TOPLEFT", side, -top)
    inset:SetPoint("BOTTOMRIGHT", -side, bottom)
    frame.inset = inset

    if frame.CloseButton then
        frame.CloseButton:SetScript("OnClick", onClose)
    end

    frame.subtitle = self:CreateText(frame, "label", "RIGHT")
    frame.subtitle:SetPoint("BOTTOMRIGHT", inset, "TOPRIGHT", -6, 8)

    if hasSideTabs then
        frame.pageTitle = self:CreateText(frame, "title")
        frame.pageTitle:SetPoint("BOTTOMLEFT", inset, "TOPLEFT", CONTENT_PADDING, 8)
    end
    function frame:SetPageTitle(key)
        if self.pageTitle then
            Theme:SetLocalizedText(self.pageTitle, key)
        end
    end

    frame.contentArea = CreateFrame("Frame", nil, inset)
    frame.contentArea:SetPoint("TOPLEFT", CONTENT_PADDING, -CONTENT_PADDING)
    frame.contentArea:SetSize(contentWidth, contentHeight)

    frame:SetWindowTitle(self:BrandTitle())
    return frame
end

local function TabTemplate()
    if Theme.HasTemplate("PanelTopTabButtonTemplate") then
        return "PanelTopTabButtonTemplate"
    elseif Theme.HasTemplate("TabButtonTemplate") then
        return "TabButtonTemplate"
    end
end

--- Creates a tab that shows only its icon, and its name when the player points at it.
local function CreateSideTab(window, label, onClick, icon)
    local tab = CreateFrame("Frame", nil, window, SIDE_TAB)
    tab.hasSound = true
    tab.Icon:SetTexture(icon)
    tab:SetFillToInterior(true)
    tab:SetScript("OnEnter", function()
        GameTooltip:SetOwner(tab, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.L[label], 1, 1, 1)
        GameTooltip:Show()
    end)
    tab:SetScript("OnLeave", Theme.HideTooltip)
    tab:SetCustomOnMouseUpHandler(function(_, button, isInside)
        if button == "LeftButton" and isInside then
            onClick()
        end
    end)
    tab.SetSelected = tab.SetChecked
    function tab:UpdateWidth() end -- its art has one size
    return tab
end

function Skin:CreateTab(window, label, onClick, icon)
    if hasSideTabs then
        return CreateSideTab(window, label, onClick, icon)
    end
    local template = TabTemplate()
    if not template or not PanelTemplates_SelectTab or not PanelTemplates_TabResize then
        return Minimal().CreateTab(self, window, label, onClick)
    end

    -- Named because some clients resolve tab textures through the global name.
    window.tabCount = (window.tabCount or 0) + 1
    local tab = CreateFrame("Button", window:GetName() .. "Tab" .. window.tabCount, window, template)
    tab:SetText(" ")
    tab.text = tab:GetFontString()
    self:SetLocalizedText(tab.text, label)
    tab:SetScript("OnClick", onClick)

    function tab:SetSelected(selected)
        self.selected = selected
        if selected then
            PanelTemplates_SelectTab(self)
        else
            PanelTemplates_DeselectTab(self)
        end
    end

    --- `padding` (default 12) shrinks when the tabs do not fit the window.
    function tab:UpdateWidth(padding)
        PanelTemplates_TabResize(self, padding or 12)
    end

    tab:UpdateWidth()
    return tab
end

function Skin:AddTabMark(frame, tab)
    if tab.isFlat then
        return Minimal().AddTabMark(self, frame)
    end
    -- The tabs of the game show which one is chosen: this light only goes from one to the other.
    local light = Theme:CreateTexture(frame, Skin.palette.tabLight)
    light:SetTexture("Interface\\Buttons\\UI-Common-MouseHilight")
    light:SetBlendMode("ADD")
    light:SetAllPoints()
    return false
end

function Skin:PlaceTab(window, tab, previous)
    if hasSideTabs and previous then
        tab:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -SIDE_TABS_GAP)
    elseif hasSideTabs then
        tab:SetPoint("TOPLEFT", window, "TOPRIGHT", 0, -SIDE_TABS_TOP)
        window:SetClampRectInsets(0, tab:GetWidth(), 0, 0) -- the tabs do not leave the screen either
    elseif previous then
        tab:SetPoint("LEFT", previous, "RIGHT", 2, 0)
    elseif window.inset then
        tab:SetPoint("BOTTOMLEFT", window.inset, "TOPLEFT", 4, 0)
    else
        Minimal().PlaceTab(self, window, tab, previous)
    end
end

function Skin:PlaceSelector(window, selector)
    selector:SetPoint("BOTTOMRIGHT", window.inset, "TOPRIGHT", -4, 4)
end

--------------------------------------------------------------------------------
-- Buttons
--------------------------------------------------------------------------------

function Skin:CreateButton(parent, label, width, height, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width or 100, height or 22)
    button:SetText(" ")
    button.text = button:GetFontString()
    if label then
        self:SetLocalizedText(button.text, label)
    end
    if onClick then
        button:SetScript("OnClick", onClick)
    end
    return button
end

--- Row of panel buttons where the selected one stays highlighted.
function Skin:CreateSegmented(parent, options, getter, setter)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetHeight(22)
    holder.buttons = {}

    function holder:Refresh()
        local current = getter()
        local width = 0
        for _, button in ipairs(self.buttons) do
            if button.value == current then
                button:LockHighlight()
            else
                button:UnlockHighlight()
            end
            button:SetWidth(button.text:GetStringWidth() + 24)
            width = width + button:GetWidth()
        end
        self:SetWidth(math.max(1, width))
    end

    local previous
    for _, option in ipairs(options) do
        local button = Skin.CreateButton(Theme, holder, option.label, 60, 22, function()
            setter(option.value)
            holder:Refresh()
        end)
        button.value = option.value
        if previous then
            button:SetPoint("LEFT", previous, "RIGHT", 0, 0)
        else
            button:SetPoint("LEFT")
        end
        holder.buttons[#holder.buttons + 1] = button
        previous = button
    end

    ns:RegisterMessage(ns.MESSAGES.LOCALE_CHANGED, function()
        holder:Refresh()
    end)
    holder:Refresh()
    return holder
end

function Skin:CreateStat(parent, label)
    local tile = CreateFrame("Frame", nil, parent)
    tile:SetHeight(48)
    AddTileArt(tile)

    tile.label = self:CreateText(tile, "label")
    tile.label:SetPoint("TOPLEFT", 10, -9)
    self:SetLocalizedText(tile.label, label)

    tile.value = self:CreateText(tile, "value")
    tile.value:SetPoint("BOTTOMLEFT", 10, 9)
    tile.value:SetPoint("RIGHT", -8, 0)
    tile.label:SetPoint("RIGHT", -8, 0)
    self:AttachTileTooltip(tile)
    return tile
end

--------------------------------------------------------------------------------
-- Experience bar
--------------------------------------------------------------------------------

function Skin:AddRim(frame)
    AddTileArt(frame, TILE_EDGES)
end

--- Status bar textured and colored like the game's experience bar: purple in
--- the normal state, blue while rested, with a translucent rested overlay.
--- A large one stays purple: it has a legend, which says what the blue is.
function Skin:CreateXPBar(parent, isLarge)
    local palette = Skin.palette
    local bar = CreateFrame("StatusBar", nil, parent) -- rested overlay
    bar:SetHeight(Theme.metrics.launcher.barHeight)
    bar:SetStatusBarTexture(STATUSBAR_TEXTURE)
    bar:SetStatusBarColor(palette.rested[1], palette.rested[2], palette.rested[3], 0.35)
    bar:SetMinMaxValues(0, 1)
    if isLarge then
        self:AddRim(bar)
    end

    local background = bar:CreateTexture(nil, "BACKGROUND")
    background:SetTexture(Theme.WHITE)
    background:SetVertexColor(palette.track[1], palette.track[2], palette.track[3], palette.track[4])
    background:SetAllPoints()

    -- Experience waiting in completed quests, between the rested overlay and the fill.
    local quest = CreateFrame("StatusBar", nil, bar)
    quest:SetAllPoints()
    quest:SetStatusBarTexture(STATUSBAR_TEXTURE)
    local questColor = Theme.sourceColors.quest
    quest:SetStatusBarColor(questColor[1], questColor[2], questColor[3], 0.55)
    quest:SetMinMaxValues(0, 1)

    local fill = CreateFrame("StatusBar", nil, bar)
    fill:SetAllPoints()
    fill:SetStatusBarTexture(STATUSBAR_TEXTURE)
    fill:SetMinMaxValues(0, 1)
    fill:SetFrameLevel(quest:GetFrameLevel() + 1)

    local stoppedColor
    function bar:SetStopped(isStopped)
        stoppedColor = isStopped and palette.stopped or nil
    end

    function bar:SetProgress(progress, restedEnd, questEnd)
        local color = stoppedColor or not isLarge and restedEnd > progress and palette.rested or palette.xp
        fill:SetStatusBarColor(color[1], color[2], color[3], 1)
        fill:SetValue(progress)
        quest:SetValue(questEnd or 0)
        self:SetValue(restedEnd)
    end
    return bar
end

--------------------------------------------------------------------------------
-- Checkbox
--------------------------------------------------------------------------------

function Skin:CreateCheckbox(parent, label, getter, setter)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check:SetSize(26, 26)
    -- Template labels differ between clients; use our own and blank theirs.
    for _, key in ipairs({ "Text", "text" }) do
        if check[key] and check[key].SetText then
            check[key]:SetText("")
        end
    end
    check.label = self:CreateText(check, "normal")
    check.label:SetPoint("LEFT", check, "RIGHT", 2, 1)
    self:SetLocalizedText(check.label, label)
    check:SetHitRectInsets(0, -200, 0, 0)

    function check:Refresh()
        self:SetChecked(getter() and true or false)
    end

    check:SetScript("OnClick", function(self)
        setter(self:GetChecked() and true or false)
        self:Refresh()
    end)
    check:Refresh()
    return check
end

--------------------------------------------------------------------------------
-- Slider
--------------------------------------------------------------------------------

--- Modern settings slider with stepper arrows (mainline-API clients).
local function CreateModernSlider(self, parent, label, minValue, maxValue, step, formatter, getter, setter)
    local mixin = MinimalSliderWithSteppersMixin
    local hasTemplate = Theme.HasTemplate("MinimalSliderWithSteppersTemplate")
    if not mixin or not mixin.Event or not mixin.Label or not hasTemplate then
        return nil
    end

    local holder = self:CreateSliderHolder(parent, label, 280, 44)

    local slider = CreateFrame("Frame", nil, holder, "MinimalSliderWithSteppersTemplate")
    slider:SetPoint("BOTTOMLEFT", 0, 0)
    slider:SetPoint("BOTTOMRIGHT", -44, 0)
    slider:SetHeight(20)

    local steps = math.max(1, ns.Round((maxValue - minValue) / step))
    local formatters = {
        [mixin.Label.Right] = function(value)
            return formatter(value)
        end,
    }
    local ok = pcall(slider.Init, slider, getter(), minValue, maxValue, steps, formatters)
    if not ok then
        holder:Hide()
        return nil
    end

    local updating = false
    slider:RegisterCallback(mixin.Event.OnValueChanged, function(_, value)
        if not updating then
            setter(ns.Round(value / step) * step)
        end
    end, holder)

    function holder:Refresh()
        updating = true
        slider:SetValue(getter())
        updating = false
    end

    return holder
end

--- Slider with the classic Blizzard options slider art.
local function CreateClassicSlider(self, parent, label, minValue, maxValue, step, formatter, getter, setter)
    local holder = self:CreateSliderHolder(parent, label, 280, 44)
    holder.value = self:CreateText(holder, "accent", "RIGHT")
    holder.value:SetPoint("TOPRIGHT")

    local slider = CreateFrame("Slider", nil, holder, BackdropTemplate())
    slider:SetOrientation("HORIZONTAL")
    slider:SetHeight(17)
    slider:SetPoint("BOTTOMLEFT", 0, 2)
    slider:SetPoint("BOTTOMRIGHT", 0, 2)
    Theme.ApplyBackdrop(slider, SLIDER_BACKDROP)
    slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    slider:SetMinMaxValues(minValue, maxValue)
    slider:SetValueStep(step)
    if slider.SetObeyStepOnDrag then
        slider:SetObeyStepOnDrag(true)
    end

    Theme.BindSlider(holder, slider, minValue, maxValue, step, formatter, getter, setter)
    return holder
end

function Skin:CreateSlider(parent, ...)
    return CreateModernSlider(self, parent, ...) or CreateClassicSlider(self, parent, ...)
end

--------------------------------------------------------------------------------
-- Dropdown
--------------------------------------------------------------------------------

--- Uses the client's dropdown button and menu system when available (Retail,
--- Forever and clients with the new Menu API); otherwise the self-drawn
--- dropdown built from native buttons and tooltip frames.
function Skin:CreateDropdown(parent, width, options, getter, setter)
    if Theme.HasTemplate("WowStyle1DropdownTemplate") then
        local ok, dropdown = pcall(CreateFrame, "DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
        if ok and dropdown and dropdown.SetupMenu then
            dropdown:SetWidth(width)
            dropdown:SetupMenu(function(_, root)
                for _, option in ipairs(options()) do
                    local text = option.color and (Theme.Hex(option.color) .. option.label .. "|r") or option.label
                    root:CreateRadio(text, function()
                        return getter() == option.value
                    end, function()
                        setter(option.value)
                    end)
                end
            end)
            function dropdown:Refresh()
                if self.GenerateMenu then
                    self:GenerateMenu()
                end
            end
            ns:RegisterMessage(ns.MESSAGES.LOCALE_CHANGED, function()
                dropdown:Refresh()
            end)
            return dropdown
        end
    end
    return Minimal().CreateDropdown(self, parent, width, options, getter, setter)
end

Theme:RegisterSkin("blizzard", Skin)
