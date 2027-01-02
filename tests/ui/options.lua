--[[----------------------------------------------------------------------------
    The options of the game, made up: a page is a list of lines, which are written
    down when it opens, and changed as a player would. As tests/ui/widgets.lua, it
    has only what the source of the client has in every family of the game, and
    refuses what the game refuses (Blizzard_Settings_Shared).
------------------------------------------------------------------------------]]

local interface, Record = ...

local lines = {} -- of the pages of the addon, in their order
local settings = {} -- by the name that the addon gives to each one
local isOpen = false

--------------------------------------------------------------------------------
-- What the addon asks for
--------------------------------------------------------------------------------

local Line = {}
Line.__index = Line

local function NewLine(kind, line)
    line.kind = kind
    return setmetatable(line, Line)
end

function Line:GetName()
    return self.setting and self.setting.name or self.name
end

function Line:AddSearchTags(...)
    for _, tag in ipairs({ ... }) do
        assert(type(tag) == "string", "the search looks for texts")
    end
end

function Line:SetParentInitializer(parent, isOn)
    self.parent, self.isOn = assert(parent, "a line needs its parent"), isOn
end

--- Returns true if the line is drawn as a part of its parent, with less room.
function Line:IsParentInitializerInLayout()
    return self.parent ~= nil
end

function Line:IsEnabled()
    return not self.isOn or self.isOn()
end

local function AddControl(kind)
    return function(category, setting, options, help)
        if kind == "checkbox" then
            options, help = nil, options
        end
        assert((kind == "checkbox") == (setting.kind == "boolean"), "a box is for what is yes or no")
        lines[#lines + 1] = NewLine(kind, { page = category.name, setting = setting, options = options, help = help })
        return lines[#lines]
    end
end

--- Returns a page, and what gets the lines that are not of a setting.
local function NewPage(name)
    local category = {
        name = name,
        GetID = function()
            return name
        end,
    }
    local layout = {
        AddInitializer = function(_, line)
            line.page = name
            lines[#lines + 1] = line
        end,
    }
    return category, layout
end

function _G.CreateSettingsListSectionHeaderInitializer(name, help)
    return NewLine("title", { name = name, help = help })
end

function _G.CreateSettingsButtonInitializer(name, button, click, help, isFound)
    assert(isFound ~= nil, "the game asks if the search finds a button")
    return NewLine("button", { name = name, button = button, click = click, help = help })
end

_G.MinimalSliderWithSteppersMixin = { Event = { OnValueChanged = "OnValueChanged" }, Label = { Right = "Right" } }
_G.Settings = {
    RegisterVerticalLayoutCategory = NewPage,
    RegisterVerticalLayoutSubcategory = function(category, name)
        assert(category.GetID, "a page is under another one")
        return NewPage(name)
    end,
    CreatePanelInitializer = function(template, data)
        assert(interface.templates[template], "no file of the addon has the template " .. template)
        assert(type(data) == "table", "the game looks for the settings in it")
        return NewLine("drawing", { name = template, template = template })
    end,
    RegisterAddOnCategory = function() end,
    RegisterProxySetting = function(_, variable, kind, name, default, get, set)
        assert(not settings[variable], "two settings are called " .. variable)
        assert(type(name) == "string" and type(default) == kind and type(get()) == kind, variable .. " has other types")
        settings[variable] = { name = name, kind = kind, default = default, get = get, set = set }
        return settings[variable]
    end,
    NotifyUpdate = function(variable)
        assert(settings[variable], "no setting is called " .. variable)
        Record("Settings.NotifyUpdate", variable)
    end,
    CreateCheckbox = AddControl("checkbox"),
    CreateSlider = AddControl("slider"),
    CreateDropdown = AddControl("dropdown"),
    CreateSliderOptions = function(lowest, highest, step)
        return {
            lowest = lowest,
            highest = highest,
            step = step,
            SetLabelFormatter = function(range, _, describe)
                range.describe = describe
            end,
        }
    end,
    CreateControlTextContainer = function()
        local choices = {}
        return {
            Add = function(_, value, label)
                choices[#choices + 1] = { value = value, label = label }
            end,
            GetData = function()
                return choices
            end,
        }
    end,
}

_G.SettingsPanel = {
    IsVisible = function()
        return isOpen
    end,
    GetSettingsList = function()
        local scrollBox = {}
        function scrollBox:FindFrame(line)
            local text = {}
            function text:SetText(shown)
                Record("Settings.SetText", shown)
            end
            return line and { Text = text }
        end
        return { ScrollBox = scrollBox }
    end,
}

--------------------------------------------------------------------------------
-- What the player sees and does
--------------------------------------------------------------------------------

--- Returns the position of a value in the list of a dropdown, and the list.
local function FindChoice(line)
    local choices = line.options()
    for i, choice in ipairs(choices) do
        if choice.value == line.setting.get() then
            return i, choices
        end
    end
    error("nothing is chosen in " .. line:GetName())
end

local function DescribeValue(line)
    if line.kind == "button" then
        return "[" .. line.button .. "]"
    elseif line.kind == "drawing" then
        return "[drawing]"
    elseif line.kind == "checkbox" then
        return line.setting.get() and "yes" or "no"
    elseif line.kind == "slider" then
        return line.options.describe(line.setting.get())
    end
    local position, choices = FindChoice(line)
    return choices[position].label
end

local function DescribeLine(line)
    local name = line:GetName()
    if line.kind == "title" then
        return "# " .. name
    end
    return ("%s%s | %s%s"):format(
        line:IsParentInitializerInLayout() and "- " or "",
        name,
        DescribeValue(line),
        line:IsEnabled() and "" or " (dimmed)"
    )
end

--- Gives its frame to a line that the addon draws. The game keeps the frame for the next time.
local function Draw(line)
    line.frame = line.frame or CreateFrame("Frame", nil, UIParent, line.template)
    line:InitFrame(line.frame)
    line.frame:Show()
end

function _G.Settings.OpenToCategory(name)
    Record("OpenToCategory", name)
    isOpen = true
    for _, line in ipairs(lines) do
        Record("option", DescribeLine(line))
        if line.help then
            Record("help", type(line.help) == "function" and line.help() or line.help)
        end
        if line.kind == "drawing" then
            Draw(line)
        end
    end
end

--- Returns true if the addon has this page there, or any when it is not said which.
function interface.hasOptions(page)
    for _, line in ipairs(lines) do
        if not page or line.page == page then
            return true
        end
    end
    return false
end

--- Closes the options of the game.
function interface.closeOptions()
    isOpen = false
    for _, line in ipairs(lines) do
        if line.frame then
            line.frame:Hide()
        end
    end
end

--- The line that has this text, or whose button says it, in a page or in the first one that has it.
local function FindLine(text, page)
    for _, line in ipairs(lines) do
        if (line:GetName() == text or line.button == text) and (not page or line.page == page) then
            return line
        end
    end
    error("the options have nothing called " .. text)
end

--- The game does not save again what was there.
local function Change(setting, value)
    assert(type(value) == setting.kind, setting.name .. " takes a " .. setting.kind)
    if setting.get() ~= value then
        setting.set(value)
        assert(setting.get() == value, setting.name .. " did not change")
    end
end

local function ChangeLine(line, wanted)
    assert(line:IsEnabled(), line:GetName() .. " is dimmed")
    for _, choice in ipairs(line.kind == "dropdown" and line.options() or {}) do
        if choice.label == wanted then
            wanted = choice.value
        end
    end
    Change(line.setting, wanted)
end

--- Changes an option with its control: yes or no, a number, or the text of what is chosen in a list.
function interface.setOption(text, wanted, page)
    ChangeLine(FindLine(text, page), wanted)
end

--- Clicks a button, which works also in a line that is dimmed: in Classic Era the game does not stop it.
function interface.pressOption(text, page)
    FindLine(text, page).click()
end

--- Gives every option another value, from the last one to the first, so that none is dimmed before its turn. One that
--- was already dimmed stays as it is.
function interface.changeAllOptions()
    for i = #lines, 1, -1 do
        local line, setting = lines[i], lines[i].setting
        if not line:IsEnabled() then
            Record("dimmed", line:GetName())
        elseif line.kind == "checkbox" then
            ChangeLine(line, not setting.get())
        elseif line.kind == "slider" then
            local range = line.options
            ChangeLine(line, setting.get() == range.lowest and range.highest or range.lowest)
        elseif line.kind == "dropdown" then
            local position, choices = FindChoice(line)
            ChangeLine(line, choices[position % #choices + 1].label)
        end
    end
end

--- Presses the button of the game for the defaults of every page.
function interface.resetOptions()
    for _, line in ipairs(lines) do
        if line.setting then
            Change(line.setting, line.setting.default)
        end
    end
end
