--[[----------------------------------------------------------------------------
    XPLedger - Notices
    Small boxes at the top of the screen with what Core/ tells with
    MESSAGES.ALERT and MESSAGES.FRIEND_NOTICE: an icon, what happened and its
    figure. What happens to a friend is told by the pet while it is shown.

    Several ones stand one under another, and the ones that do not fit wait.
    While the summary of a level is shown there is room for one, over it.
    Each one goes away on its own, waits while the mouse is over it and closes
    on click. /xpl notices shows some of them, with made-up data.
------------------------------------------------------------------------------]]

local _, ns = ...

local Notices = ns:NewModule("Notices")
local Easing, Motion, Theme = ns.Easing, ns.Motion, ns.Theme

local WIDTH, HEIGHT, GAP = 290, 50, 10 -- it is wider when its texts need it
local TOP = -60 -- over the errors and the warnings of the game
local MAX_SHOWN, MAX_WAITING = 3, 10
local MAX_OVER_SUMMARY = 1
local PADDING = 4 -- between the lines of the box and the icon
local ICON_SIZE, TEXT_GAP = 36, 9
local ICON_CUT = 0.08 -- of each side of an icon of the game, which has a border of its own
local TITLE_GROWTH = 2 -- the title is this much bigger than the rest
local LINE_OFFSET = 9 -- from the middle of the box to the one of each line
local HALO_SIZE = 62 -- of the light of a button of the game, for an icon of that size

-- Seconds.
local SHOW_TIME = 6
local OPEN_TIME, CLOSE_TIME = 0.18, 0.17
local TURN_TIME = 0.12 -- between two that come together
local HALO_START, HALO_TIME = 0.14, 0.7
local CLIMB_EASE = 0.05 -- what one takes to cover most of its way to the place of the one that left

local HALO_PEAK = 0.3 -- the part of its time at which the light is the strongest
local OPEN_STEP, CLOSE_STEP = 10, 6 -- pixels that a notice comes down when it appears, and when it goes away
local CLOSE_ENOUGH = 0.5 -- pixels

local HALO = "Interface\\Buttons\\UI-ActionButton-Border"
local ICONS = {
    goal = "Interface\\Icons\\Ability_Hunter_MasterMarksman",
    session = "Interface\\Icons\\INV_Misc_PocketWatch_01",
    record = "Interface\\Icons\\INV_Crown_01",
    rested = "Interface\\Icons\\Spell_Nature_Sleep",
    friendlevel = "Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend",
    frienddeath = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01",
}

local LIGHTS = { rested = "rested", frienddeath = "worse" } -- the color of the light, for who has not the accent one

local boxes = {} -- every one that was created, to use them again
local shown = {} -- from the top down
local waiting = {} -- notices without a place yet, the oldest first

--------------------------------------------------------------------------------
-- The box
--------------------------------------------------------------------------------

local function CreateLine(box, role, offset)
    local line = Theme:CreateText(box, role)
    line:SetPoint("LEFT", box.cell, "RIGHT", TEXT_GAP, offset)
    line:SetWordWrap(false)
    return line
end

local function CreateNoticeBox()
    local box, lineWidth = Theme:CreateBox(UIParent, "Button")
    box:SetHeight(HEIGHT)
    box.textLeft = lineWidth + PADDING + ICON_SIZE + TEXT_GAP
    box:SetFrameStrata("HIGH")

    box.cell = CreateFrame("Frame", nil, box)
    box.cell:SetPoint("LEFT", lineWidth + PADDING, 0)
    box.cell:SetSize(ICON_SIZE, ICON_SIZE)
    Theme:AddLevelBoxArt(box.cell)
    box.icon = box.cell:CreateTexture(nil, "ARTWORK")
    box.icon:SetAllPoints()
    box.icon:SetTexCoord(ICON_CUT, 1 - ICON_CUT, ICON_CUT, 1 - ICON_CUT)
    box.halo = box.cell:CreateTexture(nil, "OVERLAY")
    box.halo:SetTexture(HALO)
    box.halo:SetBlendMode("ADD")
    box.halo:SetPoint("CENTER")
    box.halo:SetSize(HALO_SIZE, HALO_SIZE)

    box.title = CreateLine(box, "accent", LINE_OFFSET)
    local path, size, flags = box.title:GetFont()
    box.title:SetFont(path, size + TITLE_GROWTH, flags)
    box.text = CreateLine(box, "normal", -LINE_OFFSET)

    box:SetScript("OnEnter", function(self)
        self.isPointed = true
        Theme:SetHighlight(self, true)
    end)
    box:SetScript("OnLeave", function(self)
        self.isPointed = false
        Theme:SetHighlight(self, false)
    end)
    box:SetScript("OnClick", function(self)
        self.closing = self.closing or 0
    end)
    boxes[#boxes + 1] = box
    return box
end

local function GetFreeBox()
    for _, box in ipairs(boxes) do
        if not box:IsShown() then
            return box
        end
    end
    return CreateNoticeBox()
end

--------------------------------------------------------------------------------
-- The motion
--------------------------------------------------------------------------------

--- Returns how strong the light around the icon is: it comes fast and leaves slowly.
local function GetHalo(age)
    local part = ns.Clamp((age - HALO_START) / HALO_TIME, 0, 1)
    return part < HALO_PEAK and part / HALO_PEAK or (1 - part) / (1 - HALO_PEAK)
end

--- Moves a notice for a frame. Returns true when it is gone.
local function Move(box, place, elapsed)
    box.left = box.left - elapsed
    if not box.isPointed and not box.closing and box.left <= 0 then
        box.closing = 0
    end
    elapsed = math.min(elapsed, Motion.LONGEST_FRAME)
    box.age = box.age + elapsed
    local opened, gone = Easing.Out(box.age / OPEN_TIME), 0
    if box.closing then
        box.closing = box.closing + elapsed
        gone = math.min(box.closing / CLOSE_TIME, 1)
    end

    local goal = (1 - place) * (HEIGHT + GAP)
    box.drop = box.drop + (goal - box.drop) * Easing.Approach(elapsed, CLIMB_EASE)
    if math.abs(goal - box.drop) < CLOSE_ENOUGH then
        box.drop = goal
    end
    local y = TOP + box.drop + OPEN_STEP * (1 - opened) - CLOSE_STEP * gone
    local alpha = opened * (1 - gone)
    if y ~= box.y or alpha ~= box.alpha then -- most of its time it is still
        box.y, box.alpha = y, alpha
        box:SetPoint("TOP", UIParent, "TOP", 0, y)
        box:SetAlpha(alpha)
    end
    local halo = GetHalo(box.age)
    if halo ~= box.light then
        box.light = halo
        box.halo:SetAlpha(halo)
    end
    return gone == 1
end

local function Open(notice)
    local box, last = GetFreeBox(), shown[#shown]
    shown[#shown + 1] = box
    box.icon:SetTexture(ICONS[notice.id])
    local light = Theme.colors[LIGHTS[notice.id] or "accent"]
    box.halo:SetVertexColor(light[1], light[2], light[3])
    box.title:SetText(notice.title)
    local text = notice.text or ""
    if notice.previous then
        text = ("%s %s· %s|r"):format(
            text,
            Theme.Hex(Theme.colors.muted),
            ns.L["NOTICE_PREVIOUS"]:format(notice.previous)
        )
    end
    box.text:SetText(text)
    local textWidth = math.max(box.title:GetStringWidth(), box.text:GetStringWidth())
    box:SetWidth(math.max(WIDTH, box.textLeft + textWidth + TEXT_GAP))
    box.age = last and math.min(0, last.age - TURN_TIME) or 0
    box.left = SHOW_TIME
    box.drop = (1 - #shown) * (HEIGHT + GAP)
    box.closing, box.isPointed, box.y, box.alpha, box.light = nil, false, nil, nil, nil
    Move(box, #shown, 0)
    box:Show()
end

local function HasRoom()
    return #shown < (ns.LevelUp:IsShown() and MAX_OVER_SUMMARY or MAX_SHOWN)
end

function Notices:Update(elapsed)
    for place = #shown, 1, -1 do
        if Move(shown[place], place, elapsed) then
            table.remove(shown, place):Hide()
        end
    end
    while waiting[1] and HasRoom() do
        Open(table.remove(waiting, 1))
    end
    if not shown[1] and not waiting[1] then
        self.driver:Hide()
    end
end

--------------------------------------------------------------------------------
-- What is told
--------------------------------------------------------------------------------

--- Shows a notice, as Goals:Alert describes it, or keeps it until there is room.
function Notices:Show(notice)
    if HasRoom() then
        Open(notice)
    else
        if #waiting == MAX_WAITING then
            table.remove(waiting, 1)
        end
        waiting[#waiting + 1] = notice
    end
    self.driver:Show()
end

--- What happened to a friend, as a notice.
local function FriendNotice(event, name, value)
    local L = ns.L
    if event == "frienddeath" then
        return { id = event, title = L["NOTICE_FRIEND_DIED"]:format(name), text = L["NOTICE_DEATHS"]:format(value) }
    end
    return {
        id = event,
        title = L["RANK_FRIEND_LEVEL"]:format(name, value),
        text = L["NOTICE_OWN_LEVEL"]:format(ns.char.level),
    }
end

local function PlayAlertSound()
    if ns.settings.alerts.sound and PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then
        PlaySound(SOUNDKIT.RAID_WARNING)
    end
end

-- What /xpl notices shows.
local DEMO_XP, DEMO_PREVIOUS = 48200, 41900
local DEMO_MARGIN = 2 * ns.DAY + 4 * ns.HOUR
local DEMO_LEVELS = 2 -- that the friend is ahead

--- Shows some notices with made-up data.
function Notices:Demo()
    local L = ns.L
    local level = ns.char.level
    self:Show({
        id = "record",
        title = L["NOTICE_RECORD_HOUR"],
        text = L["SESSION_XP"]:format(ns.FormatInteger(DEMO_XP)),
        previous = ns.FormatInteger(DEMO_PREVIOUS),
    })
    self:Show({
        id = "goal",
        title = L["NOTICE_LEVEL_GOAL"]:format(level),
        text = L["ALERT_GOAL_EARLY"]:format(ns.FormatDuration(DEMO_MARGIN)),
    })
    self:Show(FriendNotice("friendlevel", ns.ColorizeByClass("Brunna", "MAGE"), level + DEMO_LEVELS))
    PlayAlertSound()
end

function Notices:OnInitialize()
    self.driver = CreateFrame("Frame")
    self.driver:Hide()
    self.driver:SetScript("OnUpdate", function(_, elapsed)
        self:Update(elapsed)
    end)
    ns:RegisterMessage(ns.MESSAGES.ALERT, function(_, notice)
        self:Show(notice)
        PlayAlertSound()
    end)
    -- The pet tells it when it is shown. It is never written in the chat.
    ns:RegisterMessage(ns.MESSAGES.FRIEND_NOTICE, function(_, event, name, value)
        if not ns.Pet:SayFriend(event, name, value) then
            self:Show(FriendNotice(event, name, value))
        end
        PlayAlertSound()
    end)
end
