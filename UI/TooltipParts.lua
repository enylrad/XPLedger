--[[----------------------------------------------------------------------------
    Levelkin - What the tooltips are made of
    A tooltip has a head, a bar if there is a part of something to show, and
    its lines, in groups under a title when they are of more than one thing.
    It tells what is not already beside the pointer. Theme.AddPair adds the
    lines with a value.

    AddHead comes first: it is what makes the bars free for the new tooltip.
------------------------------------------------------------------------------]]

local _, ns = ...

local TooltipParts = {}
ns.TooltipParts = TooltipParts

local Theme = ns.Theme

local BAR_HEIGHT, BAR_MARGIN = 10, 3
local TOOLTIP_PADDING = 10 -- from the side of a tooltip of the game to its texts
local XP_BAR_WIDTH, SHARE_BAR_WIDTH = 246, 180 -- the least ones: a bar is as wide as its tooltip

--------------------------------------------------------------------------------
-- Lines
--------------------------------------------------------------------------------

local usedShareBars = 0

--- Adds what the tooltip is about and, at its right, the figure that places it.
function TooltipParts.AddHead(tooltip, title, right)
    usedShareBars = 0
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

local xpBars = {} -- one for each style

local function DrawXPBar(bar)
    bar:SetProgress(bar.progress, bar.restedEnd, bar.questEnd)
end

--- Adds the experience bar of a level, with the values of Bar.GetValues. The last two may be missing.
function TooltipParts.AddXPBar(tooltip, progress, restedEnd, questEnd)
    if not HasBars(tooltip) then
        return
    end
    local bar = xpBars[Theme.style] or PrepareBar(Theme:CreateXPBar(tooltip, true), DrawXPBar)
    xpBars[Theme.style] = bar
    bar.progress, bar.restedEnd, bar.questEnd = progress, restedEnd or progress, questEnd or progress
    InsertBar(tooltip, bar, XP_BAR_WIDTH)
    DrawXPBar(bar)
end

-- Two levels that are compared have one each. Only the main window has them, so they have one style.
local shareBars = {}

local function DrawShares(bar)
    local width, left = bar:GetWidth(), 0
    for index, texture in ipairs(bar.textures) do
        local part = bar.parts[index]
        texture:SetShown(part ~= nil)
        if part then
            texture:SetPoint("LEFT", left, 0)
            texture:SetWidth(math.max(1, width * part.share))
            left = left + width * part.share
        end
    end
end

local function CreateShareBar(tooltip)
    local bar = CreateFrame("Frame", nil, tooltip)
    Theme:CreateTexture(bar, Theme.colors.track, "BACKGROUND"):SetAllPoints()
    Theme:AddRim(bar)
    bar.textures = {}
    return PrepareBar(bar, DrawShares)
end

--- Adds a bar with a part for each { share = 0 to 1, color }, one after another.
function TooltipParts.AddShareBar(tooltip, parts)
    if not HasBars(tooltip) then
        return
    end
    usedShareBars = usedShareBars + 1
    local bar = shareBars[usedShareBars] or CreateShareBar(tooltip)
    shareBars[usedShareBars] = bar
    for index, part in ipairs(parts) do
        local texture = bar.textures[index]
        if not texture then
            texture = Theme:CreateTexture(bar, part.color)
            texture:SetPoint("TOP")
            texture:SetPoint("BOTTOM")
            bar.textures[index] = texture
        end
        texture:SetVertexColor(part.color[1], part.color[2], part.color[3])
    end
    bar.parts = parts
    InsertBar(tooltip, bar, SHARE_BAR_WIDTH)
    DrawShares(bar)
end

--- Adds a head whose figure is the share that something has of all the experience, and its bar. Without a share, only
--- the title.
function TooltipParts.AddShareHead(tooltip, title, share, color)
    TooltipParts.AddHead(tooltip, title, share and ns.L["TOOLTIP_SHARE"]:format(ns.FormatPercent(share)))
    if share then
        TooltipParts.AddShareBar(tooltip, { { share = math.min(1, share), color = color } })
    end
end

--- Adds how far a level is: the bar, with the rested part if it is known, and the figure.
function TooltipParts.AddLevelProgress(tooltip, fraction, restedFraction)
    TooltipParts.AddXPBar(tooltip, fraction, math.min(1, fraction + (restedFraction or 0)))
    -- Not rounded up: a level almost done is not a whole one.
    Theme.AddPair(tooltip, ns.L["TOOLTIP_PROGRESS"], ("%d%%"):format(math.floor(fraction * 100)))
end
