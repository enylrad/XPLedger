--[[----------------------------------------------------------------------------
    XPLedger - What the tooltips are made of
    A tooltip has a head, a bar if there is a part of something to show, and
    its lines, in groups under a title when they are of more than one thing.
    It tells what is not already beside the pointer. Theme.AddPair adds the
    lines with a value.
------------------------------------------------------------------------------]]

local _, ns = ...

local TooltipParts = {}
ns.TooltipParts = TooltipParts

local Theme = ns.Theme

local BAR_HEIGHT, BAR_MARGIN = 10, 3
local TOOLTIP_PADDING = 10 -- from the side of a tooltip of the game to its texts
local XP_BAR_WIDTH = 246 -- the least one: a bar is as wide as its tooltip

--------------------------------------------------------------------------------
-- Lines
--------------------------------------------------------------------------------

--- Adds what the tooltip is about and, at its right, the figure that places it.
function TooltipParts.AddHead(tooltip, title, right)
    local accent = Theme.colors.accent
    if right then
        tooltip:AddDoubleLine(title, right, accent[1], accent[2], accent[3], 1, 1, 1)
    else
        tooltip:AddLine(title, accent[1], accent[2], accent[3], true)
    end
end

--- Starts a group of lines.
function TooltipParts.AddTitle(tooltip, title)
    local accent = Theme.colors.accent
    tooltip:AddLine(" ")
    tooltip:AddLine(title, accent[1], accent[2], accent[3])
end

function TooltipParts.AddNote(tooltip, text, color)
    color = color or Theme.colors.muted
    tooltip:AddLine(text, color[1], color[2], color[3], true)
end

--------------------------------------------------------------------------------
-- Bars
--------------------------------------------------------------------------------

--- What another addon gives may not be a tooltip of the game, and then it has no bar.
local function HasBars(tooltip)
    return GameTooltip_InsertFrame and tooltip.GetCustomLineSpacing and tooltip:GetName()
end

--- Gives a new bar what it needs to be a line of a tooltip. Draw(bar) fits it to its width.
local function PrepareBar(bar, Draw)
    bar:SetHeight(BAR_HEIGHT)
    -- The game sets the width of a tooltip after its last line.
    bar:SetScript("OnSizeChanged", Draw)
    -- The next thing that the tooltip shows is not ours.
    bar:SetScript("OnHide", bar.ClearAllPoints)
    return bar
end

local function InsertBar(tooltip, bar, width)
    bar:SetWidth(width)
    GameTooltip_InsertFrame(tooltip, bar, BAR_MARGIN)
    bar:SetPoint("RIGHT", tooltip, -TOOLTIP_PADDING, 0)
end

local xpBar

local function DrawXPBar()
    xpBar:SetProgress(xpBar.progress, xpBar.restedEnd, xpBar.questEnd)
end

--- Adds the experience bar of a level, with the values of Launcher.GetBarValues. The last two may be missing.
function TooltipParts.AddXPBar(tooltip, progress, restedEnd, questEnd)
    if not HasBars(tooltip) then
        return
    end
    xpBar = xpBar or PrepareBar(Theme:CreateXPBar(tooltip, true), DrawXPBar)
    xpBar.progress, xpBar.restedEnd, xpBar.questEnd = progress, restedEnd or progress, questEnd or progress
    InsertBar(tooltip, xpBar, XP_BAR_WIDTH)
    DrawXPBar()
end

--- Adds how far a level is: the bar, with the rested part if it is known, and the figure.
function TooltipParts.AddLevelProgress(tooltip, fraction, restedFraction)
    TooltipParts.AddXPBar(tooltip, fraction, math.min(1, fraction + (restedFraction or 0)))
    -- Not rounded up: a level almost done is not a whole one.
    Theme.AddPair(tooltip, ns.L["TOOLTIP_PROGRESS"], ("%d%%"):format(math.floor(fraction * 100)))
end
