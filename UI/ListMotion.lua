--[[----------------------------------------------------------------------------
    XPLedger - List motion
    Moves what is seen of a table made of rows of Theme:CreateRow.

      RowLight     the light that goes from row to row
      ListScroll   the rows that slide with the wheel
------------------------------------------------------------------------------]]

local _, ns = ...

local Theme, Easing, Motion = ns.Theme, ns.Easing, ns.Motion

local LIGHT_LEVEL = 2 -- frame levels over the row, so that its texts are lit too
local SCROLL_EASE = 0.06 -- seconds that a list takes to cover most (63 %) of what it has left
local NEAR = 0.02 -- rows: closer than this, the list is there

--------------------------------------------------------------------------------
-- The light
--------------------------------------------------------------------------------

local RowLight = {}
RowLight.__index = RowLight
ns.RowLight = RowLight

local function CreateLight(list, row)
    local self = setmetatable({ glow = 0, top = row.top }, RowLight)
    self.frame = CreateFrame("Frame", nil, list)
    self.frame:SetHeight(row:GetHeight())
    self.frame:SetFrameLevel(row:GetFrameLevel() + LIGHT_LEVEL)
    self.frame:Hide()
    Theme:AddRowLight(self.frame)
    self.frame:SetScript("OnUpdate", function(_, elapsed)
        self:Update(elapsed)
    end)
    return self
end

--- Lights up a row made with Theme:CreateRow while the pointer is over it. It goes after the scripts of the row, which
--- would replace it.
function RowLight.Add(row)
    local list = row:GetParent()
    list.rowLight = list.rowLight or CreateLight(list, row)
    local light = list.rowLight
    row:HookScript("OnEnter", function()
        light.row = row
        light:Update(0)
        light.frame:Show()
    end)
    row:HookScript("OnLeave", function()
        if light.row == row then
            light.row = nil
        end
    end)
end

--- Takes the light a bit nearer to the row that is pointed at, or puts it out.
function RowLight:Update(elapsed)
    elapsed = math.min(elapsed, Motion.LONGEST_FRAME)
    local row = self.row
    if row and not row:IsVisible() then
        row, self.row = nil, nil
    end
    if row then
        if self.glow < Motion.DARK then
            self.top = row.top
        end
        self.top = self.top + (row.top - self.top) * Easing.Approach(elapsed, Motion.TRAVEL_EASE)
        self.frame:SetPoint("TOPLEFT", 0, self.top)
        self.frame:SetPoint("TOPRIGHT", 0, self.top)
    end
    self.glow = self.glow + ((row and 1 or 0) - self.glow) * Easing.Approach(elapsed, Motion.LIGHT_EASE)
    self.frame:SetAlpha(self.glow)
    if not row and self.glow < Motion.DARK then
        self.glow = 0
        self.frame:Hide()
    end
end

--------------------------------------------------------------------------------
-- The wheel
--------------------------------------------------------------------------------

local ListScroll = {}
ListScroll.__index = ListScroll
ns.ListScroll = ListScroll

--- Makes the rows of `list` slide with the wheel. There is one more row than the list shows, for the two that are cut
--- in half while it moves. `draw()` writes the rows, each with the entry of ListScroll:IndexOf.
function ListScroll.New(list, rows, draw)
    local self = setmetatable({ rows = rows, draw = draw, height = rows[1]:GetHeight() }, ListScroll)
    self.visibleCount, self.count = #rows - 1, 0
    list:SetClipsChildren(true)
    self.driver = CreateFrame("Frame", nil, list)
    self.driver:SetScript("OnUpdate", function(_, elapsed)
        self:Update(elapsed)
    end)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta)
        self.goal = ns.Clamp(self.goal - delta, 0, self:GetLast())
        self.driver:SetShown(self.goal ~= self.position)
    end)
    self:Jump(0)
    return self
end

--- How many entries are above the first row when the list is at its end.
function ListScroll:GetLast()
    return math.max(0, self.count - self.visibleCount)
end

--- Says how many entries there are, before the rows are written.
function ListScroll:SetCount(count)
    self.count = count
    if math.max(self.goal, self.position) > self:GetLast() then
        self:Jump(self:GetLast())
    end
end

--- Goes to an entry at once.
function ListScroll:Jump(position)
    self.goal, self.position = position, position
    self.driver:Hide()
    self:PlaceRows()
end

--- The entry of a row, or nil for the one that is out of sight while the list is still.
function ListScroll:IndexOf(row)
    if row <= self.visibleCount or self.isBetween then
        return self.first + row
    end
end

function ListScroll:PlaceRows()
    self.first = math.floor(self.position)
    self.isBetween = self.position > self.first
    for i, row in ipairs(self.rows) do
        row.top = (self.position - self.first - i + 1) * self.height
        row:SetPoint("TOPLEFT", 0, row.top)
        row:SetPoint("TOPRIGHT", 0, row.top)
        row.stripe:SetShown((self.first + i) % 2 == 1) -- it goes with its entry
    end
end

function ListScroll:Update(elapsed)
    local first, wasBetween = self.first, self.isBetween
    local left = self.goal - self.position
    self.position = self.position + left * Easing.Approach(math.min(elapsed, Motion.LONGEST_FRAME), SCROLL_EASE)
    if math.abs(self.goal - self.position) < NEAR then
        self.position = self.goal
        self.driver:Hide()
    end
    self:PlaceRows()
    if self.first ~= first or self.isBetween ~= wasBetween then
        self.draw()
    end
end
