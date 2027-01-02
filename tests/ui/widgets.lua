--[[----------------------------------------------------------------------------
    The interface of the game, made up: widgets that draw nothing, but write down
    what the addon asks of them, one line for each call. tests/ui/walk.lua uses
    them as a player would.

    A method that is not here is nil, as in the game: to call it is an error, and
    to ask if it exists says no. When UI/ starts using another one, it is added
    after reading in the source of the client that it exists. How anything looks
    is only seen in the game.
------------------------------------------------------------------------------]]

local game, hasTemplates = ...

local FRAME_TIME = 0.1 -- seconds between two OnUpdate
local LETTER_WIDTH = 6
local SCREEN_WIDTH, SCREEN_HEIGHT = 1920, 1080
local RANDOM_SEED, RANDOM_FACTOR, RANDOM_RANGE = 7, 16807, 2147483647

local interface = { calls = {}, templates = {} } -- the templates are the ones that the files of the addon make
local widgets = {} -- in the order they were created
local states = {} -- what the game knows of each widget, apart from what the addon hangs on it

-- What each template of the game brings with it: methods, and parts as { name, its own methods..., parts = its parts }.
local BACKDROP_METHODS = { "SetBackdrop", "SetBackdropColor", "SetBackdropBorderColor", "OnBackdropSizeChanged" }
local TEMPLATES = {
    BackdropTemplate = { methods = BACKDROP_METHODS },
    ButtonFrameTemplate = {
        methods = { "SetTitle" },
        parts = {
            { "Bg" },
            { "CloseButton" },
            { "Inset", parts = { { "Bg" }, { "NineSlice" } } },
            { "TitleContainer" },
            { "TopTileStreaks" },
        },
    },
    LargeSideTabButtonTemplate = {
        methods = { "SetCustomOnMouseUpHandler", "SetFillToInterior" },
        parts = { { "Icon" } },
    },
    UICheckButtonTemplate = { parts = { { "Text" } } },
    TooltipBackdropTemplate = {
        methods = { "SetBackdropColor", "SetBackdropBorderColor" },
        parts = { { "NineSlice", "SetBorderColor" } },
    },
    WowStyle1DropdownTemplate = { methods = { "SetupMenu", "GenerateMenu" } },
}

-- The art of the game that the addon uses in Forever. See docs/KNOWLEDGE.md.
local FOREVER_ATLASES = {
    ["UI-Character-Info-General-BG"] = true,
    ["UI-Character-Info-Line-Bounce"] = true,
    ["UI-Character-Info-Title"] = true,
}

--------------------------------------------------------------------------------
-- Writing down
--------------------------------------------------------------------------------

local function Describe(value)
    if states[value] then
        return states[value].path
    elseif type(value) == "number" then
        return ("%.6g"):format(value)
    elseif type(value) ~= "table" then
        -- The address of a function changes from one run to the next.
        return type(value) == "function" and "function" or (tostring(value):gsub("\n", "\\n"))
    end
    local parts = {}
    for key, item in pairs(value) do
        parts[#parts + 1] = tostring(key) .. "=" .. (type(item) == "table" and "table" or Describe(item))
    end
    table.sort(parts)
    return "{" .. table.concat(parts, ",") .. "}"
end

local function Record(what, ...)
    local parts = { what }
    for i = 1, select("#", ...) do
        parts[i + 1] = Describe((select(i, ...)))
    end
    interface.calls[#interface.calls + 1] = table.concat(parts, " ")
end
interface.record = Record

--- Writes down where the walk is, to find a call by it.
function interface.step(name)
    Record("##", name)
end

--- Reads the templates of an XML of the addon. Nothing else of it is looked at.
function interface.loadTemplates(source)
    for name in source:gmatch('name="([%w_]+)" virtual="true"') do
        interface.templates[name] = true
    end
end

--------------------------------------------------------------------------------
-- Widgets
--------------------------------------------------------------------------------

local methods = {} -- of every widget, whatever its kind
local templateMethods = {} -- what the ones of a template do, if it matters here

local function DoNothing() end

--- Makes a method that is written down when it is called, unless it only asks something.
local function Written(name, method)
    local isQuestion = name:match("^Get") or name:match("^Is")
    return function(self, ...)
        if not isQuestion then
            Record(states[self].path .. ":" .. name, ...)
        end
        return method(self, ...)
    end
end

local metatable = {
    __index = function(widget, name)
        local method = methods[name]
        if method then
            rawset(widget, name, Written(name, method))
        end
        return rawget(widget, name)
    end,
}

-- What changes nothing that is looked at here. All of them are in the documentation of the client
-- (Blizzard_APIDocumentationGenerated), in Retail, Forever and the ones of Classic, but for the ones of a tooltip.
for _, name in ipairs({
    -- Any region.
    "ClearAllPoints",
    "EnableMouse",
    "EnableMouseWheel",
    "IsMouseOver",
    "SetAllPoints",
    "SetDrawLayer",
    "SetPoint",
    "SetVertexColor",
    -- Textures and lines.
    "AddMaskTexture",
    "SetBlendMode",
    "SetEndPoint",
    "SetGradient",
    "SetSnapToPixelGrid",
    "SetStartPoint",
    "SetTexCoord",
    "SetTexelSnappingBias",
    "SetTexture",
    "SetThickness",
    -- Texts, and the boxes where one is written.
    "ClearFocus",
    "HighlightText",
    "IsTruncated",
    "SetAutoFocus",
    "SetFocus",
    "SetFont",
    "SetFontObject",
    "SetJustifyH",
    "SetMaxLines",
    "SetMultiLine",
    "SetShadowColor",
    "SetShadowOffset",
    "SetTextColor",
    "SetWordWrap",
    -- Frames.
    "GetChildren",
    "GetRegions",
    "LockHighlight",
    "RegisterForDrag",
    "SetClampRectInsets",
    "SetClampedToScreen",
    "SetClipsChildren",
    "SetDontSavePosition",
    "SetHitRectInsets",
    "SetMovable",
    "SetToplevel",
    "StartMoving",
    "StopMovingOrSizing",
    "UnlockHighlight",
    -- Buttons, sliders, bars and scrolls.
    "RegisterForClicks",
    "SetEnabled",
    "SetMinMaxValues",
    "SetOrientation",
    "SetScrollChild",
    "SetStatusBarColor",
    "SetStatusBarTexture",
    "SetThumbTexture",
    -- Animations.
    "IsPlaying",
    "Play",
    "SetDuration",
    "SetFromAlpha",
    "SetLooping",
    "SetOrder",
    "SetScaleFrom",
    "SetScaleTo",
    "SetSmoothing",
    "SetToAlpha",
    "SetToFinalAlpha",
    "Stop",
    -- Tooltips.
    "AddDoubleLine",
    "AddLine",
    "ClearLines",
    "GetCustomLineSpacing",
}) do
    methods[name] = DoNothing
end

local childCounts = {}

--- Names a widget after its parent, so that one more in a window does not change the name of those of another.
local function NewWidget(kind, name, parent)
    local path = name
    if not path then
        local place = parent and states[parent].path .. "/" or ""
        childCounts[place .. kind] = (childCounts[place .. kind] or 0) + 1
        path = place .. kind .. childCounts[place .. kind]
    end
    local widget = setmetatable({}, metatable)
    states[widget] = { path = path, kind = kind, parent = parent, isShown = true, scripts = {} }
    widgets[#widgets + 1] = widget
    if name then
        _G[name] = widget
    end
    return widget
end

--- Runs a script as the game does: its error is reported, and stops nothing else.
local function RunScript(widget, script, ...)
    local handler = states[widget].scripts[script]
    if handler then
        xpcall(handler, geterrorhandler(), widget, ...)
    end
end

local function IsVisible(widget)
    while widget do
        if not states[widget].isShown then
            return false
        end
        widget = states[widget].parent
    end
    return true
end
methods.IsVisible = IsVisible

--- Makes the pair of methods that keep a value and give it back.
local function Property(name, default)
    methods["Set" .. name] = function(self, value)
        states[self][name] = value
    end
    methods["Get" .. name] = function(self)
        local value = states[self][name]
        if value == nil then
            return default
        end
        return value
    end
end
Property("FrameLevel", 1)
Property("FrameStrata", "MEDIUM")
Property("Scale", 1)
Property("Alpha", 1)
Property("Width", 100)
Property("Height", 20)
Property("Text")
Property("Checked", false)

--- Makes the method that creates a widget inside another.
local function Creator(kind)
    return function(self, name)
        return NewWidget(kind, name, self)
    end
end
for _, kind in ipairs({ "Texture", "MaskTexture", "Line", "FontString", "AnimationGroup", "Animation" }) do
    methods["Create" .. kind] = Creator(kind)
end

function methods.SetScript(self, script, handler)
    states[self].scripts[script] = handler
end

function methods.GetScript(self, script)
    return states[self].scripts[script]
end

function methods.HookScript(self, script, handler)
    local previous = states[self].scripts[script]
    states[self].scripts[script] = function(...)
        if previous then
            previous(...)
        end
        handler(...)
    end
end

function methods.SetShown(self, isShown)
    isShown = isShown and true or false
    if states[self].isShown ~= isShown then
        states[self].isShown = isShown
        RunScript(self, isShown and "OnShow" or "OnHide")
    end
end

function methods.Show(self)
    methods.SetShown(self, true)
end

function methods.Hide(self)
    methods.SetShown(self, false)
    states[self].owner = nil -- a tooltip that is hidden belongs to nobody
end

function methods.SetOwner(self, owner)
    states[self].owner = owner
end

function methods.IsOwned(self, frame)
    return states[self].owner == frame
end

function methods.IsShown(self)
    return states[self].isShown
end

function methods.GetParent(self)
    return states[self].parent
end

function methods.SetParent(self, parent)
    states[self].parent = parent
end

function methods.GetName(self)
    return states[self].path
end

--------------------------------------------------------------------------------
-- Sizes and texts. Nothing is laid out: these answer what the addon reads back
--------------------------------------------------------------------------------

function methods.SetSize(self, width, height)
    states[self].Width, states[self].Height = width, height
end

function methods.GetSize(self)
    return methods.GetWidth(self), methods.GetHeight(self)
end

function methods.GetPoint()
    return "CENTER", nil, "CENTER", 0, 0
end

local function GetScreenCenter()
    return SCREEN_WIDTH / 2, SCREEN_HEIGHT / 2
end
methods.GetCenter = GetScreenCenter

function methods.GetLeft(self)
    return states[self].left or 0
end

--- Says where the left side of a widget is, for what moves between two of them.
function interface.putAt(widget, left)
    states[widget].left = left
end

function methods.GetBottom()
    return 0
end
methods.GetRight, methods.GetTop = methods.GetWidth, methods.GetHeight
methods.GetEffectiveScale = methods.GetScale

function methods.GetFont()
    return "Fonts\\FRIZQT__.TTF", 12, ""
end

function methods.GetStringWidth(self)
    return #tostring(states[self].Text or "") * LETTER_WIDTH
end
methods.GetStringHeight = methods.GetHeight

function methods.GetFontString(self)
    states[self].fontString = states[self].fontString or NewWidget("FontString", nil, self)
    return states[self].fontString
end

--------------------------------------------------------------------------------
-- Controls
--------------------------------------------------------------------------------

function methods.SetValue(self, value)
    if states[self].Value ~= value then
        states[self].Value = value
        RunScript(self, "OnValueChanged", value)
    end
end

function methods.GetValue(self)
    return states[self].Value or 0
end

--- The modern menu is made by a function of the addon each time it opens.
--- The tab is no button: its template tells when the mouse goes up, and if it is still over the tab.
function templateMethods.SetCustomOnMouseUpHandler(self, handler)
    states[self].isIconTab = true
    states[self].scripts.OnClick = function(tab, button)
        handler(tab, button, true)
    end
end

--- A text without its colors.
local function PlainText(text)
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

function templateMethods.SetupMenu(self, generator)
    states[self].generateMenu = generator
end

function templateMethods.GenerateMenu(self)
    states[self].generateMenu(self, NewWidget("Menu", nil, self))
end

local wanted -- what interface.choose looks for

function methods.CreateRadio(_, text, isSelected, select)
    isSelected()
    if wanted and PlainText(text) == wanted then
        wanted = nil -- the choice may build the same list again
        select()
    end
end

--- Chooses what says `text` in a visible list: one of the game, or one of the addon that shows `current`.
function interface.choose(current, text)
    wanted = text
    for _, widget in ipairs(widgets) do
        if wanted and states[widget].generateMenu and IsVisible(widget) then
            templateMethods.GenerateMenu(widget)
        end
    end
    if wanted then
        wanted = nil
        interface.click(assert(interface.find(current), "no list shows " .. current))
        interface.click(assert(interface.find(text), "no list has " .. text))
    end
end

--------------------------------------------------------------------------------
-- Globals of the game
--------------------------------------------------------------------------------

local createEventFrame = _G.CreateFrame

local function AddMethods(target, names)
    for _, name in ipairs(names or {}) do
        target[name] = Written(name, templateMethods[name] or DoNothing)
    end
end

local function AddParts(widget, parts)
    for _, part in ipairs(parts or {}) do
        local partName = part[1]
        widget[partName] = NewWidget(partName, nil, widget)
        AddMethods(widget[partName], { select(2, unpack(part)) })
        AddParts(widget[partName], part.parts)
    end
end

function _G.CreateFrame(kind, name, parent, template)
    Record("CreateFrame", kind, name, parent, template)
    local frame = NewWidget(kind, name, parent)
    local eventFrame = createEventFrame()
    states[frame].eventFrame = eventFrame
    eventFrame:SetScript("OnEvent", function(_, ...)
        RunScript(frame, "OnEvent", ...)
    end)
    local brought = TEMPLATES[template] or {}
    AddMethods(frame, brought.methods)
    AddParts(frame, brought.parts)
    return frame
end

--- Every client of today has it, also the ones of Classic.
_G.BackdropTemplateMixin = {}
AddMethods(_G.BackdropTemplateMixin, BACKDROP_METHODS)

function _G.Mixin(object, ...)
    for _, mixin in ipairs({ ... }) do
        for name, value in pairs(mixin) do
            object[name] = value
        end
    end
    return object
end

function _G.CreateColor(...)
    return { ... }
end

function methods.RegisterEvent(self, event)
    states[self].eventFrame:RegisterEvent(event)
end

function methods.UnregisterAllEvents(self)
    states[self].eventFrame:UnregisterAllEvents()
end

for _, name in ipairs({ "UIParent", "WorldFrame", "GameTooltip", "GameFontNormal" }) do
    NewWidget(name, name)
end
methods.SetSize(_G.UIParent, SCREEN_WIDTH, SCREEN_HEIGHT)

--- Makes functions of the game that are only written down.
local function RecordGlobals(names)
    for _, name in ipairs(names) do
        _G[name] = function(...)
            Record(name, ...)
        end
    end
end

--- Puts a frame in a tooltip, until the tooltip has other lines.
function _G.GameTooltip_InsertFrame(tooltip, frame, padding)
    Record("GameTooltip_InsertFrame", tooltip, frame, padding)
    frame:SetParent(tooltip)
    frame:ClearAllPoints()
    frame:Show()
end

RecordGlobals({ "PlaySound", "SetPortraitTexture", "DoEmote", "JumpOrAscendStart" })

local writeInChat = _G.DEFAULT_CHAT_FRAME.AddMessage
function _G.DEFAULT_CHAT_FRAME.AddMessage(self, text)
    Record("chat", text)
    writeInChat(self, text)
end

function _G.hooksecurefunc(name, hook)
    local original = _G[name]
    _G[name] = function(...)
        original(...)
        hook(...)
    end
end

_G.GetCursorPosition = GetScreenCenter
_G.strmatch, _G.tinsert = string.match, table.insert
_G.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
_G.YES, _G.NO = "Yes", "No"
_G.UISpecialFrames, _G.StaticPopupDialogs = {}, {}
_G.RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 } }
_G.SOUNDKIT = setmetatable({}, {
    __index = function(_, name)
        return name
    end,
})
-- Without it the addon tries each event on a frame of its own, and one event more would rename the frames after it.
_G.C_EventUtils = {
    IsEventValid = function()
        return true
    end,
}

_G.C_Texture = {
    GetAtlasInfo = function(name)
        return hasTemplates and game.isForever and FOREVER_ATLASES[name] and {} or nil
    end,
}

--- The game draws nothing for an atlas that it lacks, and says nothing. Here it is an error, to notice it.
function methods.SetAtlas(_, name)
    assert(_G.C_Texture.GetAtlasInfo(name), "this game does not have the art " .. tostring(name))
end

-- What the clients with the modern interface have, and Classic lacks.
if hasTemplates then
    _G.C_XMLUtil = {
        GetTemplateInfo = function()
            return {}
        end,
    }
    _G.TOOLTIP_DEFAULT_COLOR = { r = 1, g = 1, b = 1 }
    RecordGlobals({ "PanelTemplates_SelectTab", "PanelTemplates_DeselectTab", "PanelTemplates_TabResize" })
    RecordGlobals({ "ButtonFrameTemplate_HidePortrait", "ButtonFrameTemplate_HideButtonBar" })
end

local registryCallbacks = {}
_G.EditModeManagerFrame = NewWidget("Frame", "EditModeManagerFrame")
_G.EventRegistry = {
    RegisterCallback = function(_, event, callback)
        registryCallbacks[event] = callback
    end,
}

--- Goes into the edit mode of the game, or out of it.
function interface.setEditMode(isEditing)
    registryCallbacks[isEditing and "EditMode.Enter" or "EditMode.Exit"]()
end

local popup

function _G.StaticPopup_Show(name, text, _, data)
    Record("StaticPopup_Show", name, text or _G.StaticPopupDialogs[name].text)
    popup = { name = name, dialog = _G.StaticPopupDialogs[name], data = data }
end

function _G.StaticPopup_Hide(name)
    Record("StaticPopup_Hide", name)
    if popup and popup.name == name then
        popup = nil
    end
end

function _G.ReloadUI()
    Record("ReloadUI")
end

local randomState = RANDOM_SEED
local luck

--- Calls `act` while every draw gives the same: `chance`, from 0 to 1, or the first of a list.
function interface.withLuck(chance, act)
    luck = chance
    act()
    luck = nil
end

--- The same numbers in every run.
function _G.math.random(low, high)
    if luck then
        return low and (high and low or 1) or luck
    end
    randomState = randomState * RANDOM_FACTOR % RANDOM_RANGE
    local fraction = randomState / RANDOM_RANGE
    if not low then
        return fraction
    elseif not high then
        low, high = 1, low
    end
    return low + math.floor(fraction * (high - low + 1))
end

local plainPairs = pairs

--- Lua goes through a table of widgets by their address in memory, which changes from run to run. Here, by their age.
function _G.pairs(list)
    if not states[next(list)] then
        return plainPairs(list)
    end
    local position = 0
    return function()
        repeat
            position = position + 1
        until not widgets[position] or list[widgets[position]] ~= nil
        return widgets[position], list[widgets[position]]
    end
end

--------------------------------------------------------------------------------
-- The player
--------------------------------------------------------------------------------

--- Lets time go by: the timers, and the OnUpdate of what is visible. `frameTime` is for what needs shorter frames.
function interface.wait(seconds, frameTime)
    frameTime = frameTime or FRAME_TIME
    for _ = 1, seconds / frameTime do
        game.advance(frameTime)
        interface.play("OnUpdate", frameTime)
    end
end

--- Runs a script of every widget that has it and is visible, such as OnEnter to point at all of them.
function interface.play(script, ...)
    for i = 1, #widgets do
        if states[widgets[i]].scripts[script] and IsVisible(widgets[i]) then
            RunScript(widgets[i], script, ...)
        end
    end
end

--- Presses Escape, which hides the frames that are in the list of the game.
function interface.pressEscape()
    for _, name in ipairs(_G.UISpecialFrames) do
        methods.Hide(_G[name])
    end
end

local function Click(widget, button)
    Record("click", widget)
    if states[widget].kind == "CheckButton" then
        methods.SetChecked(widget, not methods.GetChecked(widget))
    end
    RunScript(widget, "OnClick", button)
end

function interface.click(widget)
    Click(widget, "LeftButton")
end

function interface.rightClick(widget)
    Click(widget, "RightButton")
end

--- Returns the first visible thing that says `text`, whatever its color, and has that script, or nil.
local function FindWith(script, text)
    for _, widget in ipairs(widgets) do
        local holder, shown = states[widget].parent, states[widget].Text
        if shown and PlainText(tostring(shown)) == text then
            if holder and states[holder].scripts[script] and IsVisible(widget) then
                return holder
            end
        end
    end
end

--- Returns what can be clicked and says `text`, or nil.
function interface.find(text)
    return FindWith("OnClick", text)
end

local pointed

--- Takes the pointer to what says `text`, or away from everything (nil).
function interface.pointAt(text)
    if pointed then
        RunScript(pointed, "OnLeave")
    end
    pointed = text and assert(FindWith("OnEnter", text), "nothing to point at says " .. text)
    if pointed then
        RunScript(pointed, "OnEnter")
    end
end

--- Returns the visible tab with an icon that says `text` when the player points at it, or nil.
function interface.findTab(text)
    for _, widget in ipairs(widgets) do
        if states[widget].isIconTab and IsVisible(widget) then
            RunScript(widget, "OnEnter")
            local isIt = states[_G.GameTooltip].Text == text
            RunScript(widget, "OnLeave")
            if isIt then
                return widget
            end
        end
    end
end

--- Pastes a text in the box for it that is on the screen.
function interface.paste(text)
    for _, widget in ipairs(widgets) do
        if states[widget].kind == "EditBox" and IsVisible(widget) then
            methods.SetText(widget, text)
            RunScript(widget, "OnTextChanged", true)
            return
        end
    end
    error("there is no box to paste it in")
end

--- Clicks everything that is visible, the newest first, so that what holds the rest is closed the last.
function interface.clickAll()
    for i = #widgets, 1, -1 do
        if states[widgets[i]].scripts.OnClick and IsVisible(widgets[i]) then
            interface.click(widgets[i])
        end
    end
end

--- Says yes to the question on the screen.
function interface.accept()
    assert(popup, "there is no question to answer").dialog.OnAccept(nil, popup.data)
    popup = nil
end

return interface
