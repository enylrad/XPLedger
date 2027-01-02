--[[----------------------------------------------------------------------------
    XPLedger - Level up summary
    A banner over the character shown on every level up (WoW Forever only for
    now), drawn like the game's own announcements rather than as a box:

                          (portrait)
        ─────────────────  Level 20!  ─────────────────
              Level 19 took you 1h 42m, 12m less than ...
           Stats        New abilities     Recommended zones
        ───────────────────────────────────────────────

    The background is a dark band that fades out to both sides, so the world
    stays visible. Its lines open from the middle and its parts appear one after
    another. It goes away on its own, waits while the mouse is over it and closes
    on click. /xpl levelup shows it as a preview.
------------------------------------------------------------------------------]]

local _, ns = ...

local LevelUp = ns:NewModule("LevelUp")
local Easing, Motion, Theme = ns.Easing, ns.Motion, ns.Theme
local L = ns.L

local WIDTH = 780
local LINE_WIDTH, LINE_HEIGHT = 720, 2
local BAND_FADE = 125 -- what the band takes to get dark at each end
local BAND_ALPHA, LINE_ALPHA = 0.78, 0.9
local TOP = 112 -- from the top of the screen to the portrait: a notice fits over it
local STATS_WIDTH, SPELLS_WIDTH, ZONES_WIDTH = 140, 220, 160
local COLUMN_GAP = 30
local ROW_HEIGHT, ICON_ROW_HEIGHT = 18, 24
local MAX_SPELLS = 6
local ICON_SIZE, ICON_GAP = 20, 6
local VALUE_GAP = 12 -- between a name that is cut and its value

-- From the top down.
local PORTRAIT_SIZE, RING = 74, 3 -- the ring goes around it
local PORTRAIT_RADIUS = PORTRAIT_SIZE / 2 + RING
local PADDING_TOP, PADDING_BOTTOM = 14, 18 -- the one of the top, without the portrait
local TITLE_HEIGHT, TIME_HEIGHT, HEADING_HEIGHT = 41, 18, 22
local COLUMNS_GAP = 14

-- Seconds.
local SHOW_TIME = 12
local LINE_TIME, BAND_TIME, POP_TIME, RISE_TIME = 0.34, 0.2, 0.24, 0.18
local PORTRAIT_START, TITLE_START, TIME_START, COLUMNS_START = 0.08, 0.16, 0.3, 0.38
local COLUMN_TURN = 0.07 -- between one column and the next
local CLOSE_TIME = 0.17
local PULSE_TIME = 1.4

local PORTRAIT_SCALE, TITLE_SCALE = 0.7, 1.35 -- what they measure when they appear
local RISE_STEP, CLOSE_STEP = 8, 6 -- pixels that a part goes up when it appears, and the banner down when it goes away
local PULSE_ALPHA = 0.45 -- lowest light of the halo

local WHITE = { 1, 1, 1 }
local BLACK = { 0, 0, 0 }
local CIRCLE_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local HALO_ALPHAS = { 0.35, 0.18, 0.08 } -- innermost first
local HALO_STEP = 6 -- extra radius per halo circle

local COLOR_OWN_ZONE = "|cff8fd16f"
local COLOR_CONTESTED = "|cffffd100"

local frame

--------------------------------------------------------------------------------
-- Text builders
--------------------------------------------------------------------------------

local function StatName(index)
    return _G["SPELL_STAT" .. index .. "_NAME"] or ("Stat " .. index)
end

-- Every section is a list of rows: { icon?, left, right? }. The left column
-- holds the name, the right one the number (gain, price, level range), so
-- the values line up whatever the length of the names.

local function GainRow(amount, label)
    return { left = label, right = ("%s+%d|r"):format(Theme.Hex(Theme.colors.better), amount) }
end

local function StatRows(result)
    local rows = {}
    if result.health then
        rows[#rows + 1] = GainRow(result.health, _G.HEALTH or L["LEVELUP_HEALTH"])
    end
    if result.power then
        local powerName = result.powerToken and _G[result.powerToken] or nil
        rows[#rows + 1] = GainRow(result.power, powerName or L["LEVELUP_POWER"])
    end
    for i = 1, 5 do
        local gain = result.stats and result.stats[i]
        if gain then
            rows[#rows + 1] = GainRow(gain, StatName(i))
        end
    end
    if result.talents then
        rows[#rows + 1] = GainRow(result.talents, L["LEVELUP_TALENT_POINTS"])
    end
    return rows
end

--- Money with coin icons. Retail moved the helper into C_CurrencyInfo.
local function CoinText(copper)
    local format = (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString) or _G.GetCoinTextureString
    return format and format(copper) or nil
end

local function SpellRows(spells)
    local rows = {}
    for i = 1, math.min(#spells, MAX_SPELLS) do
        local spell = spells[i]
        local name = spell.name
        -- Only real ranks ("Rank 2" in any language); other subtexts such
        -- as "Shapeshift" add nothing here.
        if spell.rank and spell.rank:find("%d") then
            name = ("%s %s(%s)|r"):format(name, Theme.Hex(Theme.colors.muted), spell.rank)
        end
        rows[#rows + 1] = {
            icon = spell.icon or false,
            left = name,
            right = spell.cost and spell.cost > 0 and CoinText(spell.cost) or nil,
        }
    end
    if #spells > MAX_SPELLS then
        rows[#rows + 1] =
            { left = Theme.Hex(Theme.colors.muted) .. L["LEVELUP_MORE"]:format(#spells - MAX_SPELLS) .. "|r" }
    end
    return rows
end

local function ZoneRows(zones)
    local rows = {}
    for _, zone in ipairs(zones) do
        local color = zone.faction and COLOR_OWN_ZONE or COLOR_CONTESTED
        rows[#rows + 1] = {
            left = color .. zone.name .. "|r",
            right = ("%s%d-%d|r"):format(Theme.Hex(Theme.colors.muted), zone.min, zone.max),
        }
    end
    return rows
end

--------------------------------------------------------------------------------
-- Drawing helpers
--------------------------------------------------------------------------------

--- Font string with the game font, an outline and a soft shadow, so it reads
--- over any scenery.
local function CreateFont(parent, size, color)
    local text = parent:CreateFontString(nil, "OVERLAY")
    text:SetFont(Theme.FONT, size, "OUTLINE")
    text:SetShadowOffset(1, -1)
    text:SetShadowColor(0, 0, 0, 0.8)
    text:SetJustifyH("CENTER")
    text:SetTextColor(color[1], color[2], color[3])
    return text
end

--- Horizontal gradient of one color between two alphas.
local function SetFade(texture, color, alphaLeft, alphaRight)
    local red, green, blue = color[1], color[2], color[3]
    texture:SetTexture(Theme.WHITE)
    texture:SetGradient(
        "HORIZONTAL",
        CreateColor(red, green, blue, alphaLeft),
        CreateColor(red, green, blue, alphaRight)
    )
end

--- The dark band behind everything, which fades out at both ends.
local function CreateBand(parent)
    local band = CreateFrame("Frame", nil, parent)
    band:SetAllPoints()
    local left, right = band:CreateTexture(nil, "BACKGROUND"), band:CreateTexture(nil, "BACKGROUND")
    left:SetPoint("TOPLEFT")
    left:SetPoint("BOTTOMLEFT")
    left:SetWidth(BAND_FADE)
    SetFade(left, BLACK, 0, BAND_ALPHA)
    right:SetPoint("TOPRIGHT")
    right:SetPoint("BOTTOMRIGHT")
    right:SetWidth(BAND_FADE)
    SetFade(right, BLACK, BAND_ALPHA, 0)
    local middle = Theme:CreateTexture(band, { 0, 0, 0, BAND_ALPHA }, "BACKGROUND")
    middle:SetPoint("TOPLEFT", left, "TOPRIGHT")
    middle:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
    return band
end

--- Creates the two halves of a line that is solid in the middle and fades out to both ends, on an edge of the banner.
local function AddLine(halves, parent, edge)
    local left, right = parent:CreateTexture(nil, "ARTWORK"), parent:CreateTexture(nil, "ARTWORK")
    SetFade(left, Theme.colors.accent, 0, LINE_ALPHA)
    SetFade(right, Theme.colors.accent, LINE_ALPHA, 0)
    left:SetPoint("RIGHT", parent, edge)
    right:SetPoint("LEFT", parent, edge)
    for _, half in ipairs({ left, right }) do
        half:SetHeight(LINE_HEIGHT)
        halves[#halves + 1] = half
    end
end

local function AddCircleMask(parent, texture)
    if not parent.CreateMaskTexture then
        return
    end
    local mask = parent:CreateMaskTexture()
    mask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(texture)
    texture:AddMaskTexture(mask)
end

local function CreateCircle(parent, size, color, layer, sublevel)
    local circle = parent:CreateTexture(nil, layer, nil, sublevel)
    circle:SetTexture(Theme.WHITE)
    circle:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
    circle:SetSize(size, size)
    AddCircleMask(parent, circle)
    return circle
end

--------------------------------------------------------------------------------
-- Frame
--------------------------------------------------------------------------------

--- Section: a column with a heading and rows, each one with a name on the left edge and its value on the right one. The
--- rows are created on demand and reused.
local function CreateSection(headingKey, width)
    local section = CreateFrame("Frame", nil, frame.content)
    section:SetSize(width, HEADING_HEIGHT)
    section.width, section.rows = width, {}
    section.heading = CreateFont(section, 13, Theme.colors.accent)
    section.heading:SetPoint("TOP")
    Theme:SetLocalizedText(section.heading, headingKey)
    return section
end

local function GetRow(section, index)
    local row = section.rows[index]
    if row then
        return row
    end
    row = {}
    row.icon = section:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ICON_SIZE, ICON_SIZE)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.right = CreateFont(section, 13, WHITE)
    row.right:SetJustifyH("RIGHT")
    row.left = CreateFont(section, 13, WHITE)
    row.left:SetJustifyH("LEFT")
    row.left:SetWordWrap(false)
    section.rows[index] = row
    return row
end

--- Writes the rows of a section and returns its height, or 0 without rows: it is hidden and takes no space.
local function FillSection(section, rows)
    section:SetShown(#rows > 0)
    for i = #rows + 1, #section.rows do
        local row = section.rows[i]
        row.icon:Hide()
        row.left:Hide()
        row.right:Hide()
    end
    if #rows == 0 then
        return 0
    end

    -- Rows with icons are taller; when one row has an icon slot, every row
    -- of the section keeps it so the names start in the same column.
    local withIcons = false
    for _, data in ipairs(rows) do
        if data.icon ~= nil then
            withIcons = true
        end
    end
    local height = withIcons and ICON_ROW_HEIGHT or ROW_HEIGHT
    local textLeft = withIcons and ICON_SIZE + ICON_GAP or 0

    for i, data in ipairs(rows) do
        local row = GetRow(section, i)
        local middle = -HEADING_HEIGHT - (i - 0.5) * height
        row.icon:SetPoint("LEFT", section, "TOPLEFT", 0, middle)
        row.icon:SetTexture(data.icon or nil)
        row.icon:SetShown(data.icon and true or false)

        row.right:SetText(data.right or "")
        row.right:SetShown(data.right ~= nil)
        row.right:SetPoint("RIGHT", section, "TOPRIGHT", 0, middle)

        -- A row is reused: with the width of its last text, a longer one would measure as cut.
        row.left:SetWidth(0)
        row.left:SetText(data.left)
        row.left:Show()
        row.left:SetPoint("LEFT", section, "TOPLEFT", textLeft, middle)
        -- Long names are cut before they reach the value.
        local room = section.width - textLeft - (data.right and row.right:GetStringWidth() + VALUE_GAP or 0)
        row.left:SetWidth(math.min(row.left:GetStringWidth() + 2, room))
    end
    return HEADING_HEIGHT + #rows * height
end

local function CreatePortrait(parent)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(PORTRAIT_RADIUS * 2, PORTRAIT_RADIUS * 2)
    holder:SetPoint("CENTER", parent, "TOP") -- it breaks the line of the top
    local accent = Theme.colors.accent

    -- Soft halo: stacked translucent circles, larger ones fainter,
    -- gently pulsing. Built from the circle mask only, so it looks the same
    -- in every client.
    local halo = CreateFrame("Frame", nil, holder)
    halo:SetAllPoints()
    for i, alpha in ipairs(HALO_ALPHAS) do
        local circle = CreateCircle(
            halo,
            PORTRAIT_SIZE + RING * 2 + i * HALO_STEP * 2,
            { accent[1], accent[2], accent[3], alpha },
            "BACKGROUND",
            -i
        )
        circle:SetPoint("CENTER")
        circle:SetBlendMode("ADD")
    end
    local pulse = halo:CreateAnimationGroup()
    local dim = pulse:CreateAnimation("Alpha")
    dim:SetFromAlpha(1)
    dim:SetToAlpha(PULSE_ALPHA)
    dim:SetDuration(PULSE_TIME)
    dim:SetSmoothing("IN_OUT")
    pulse:SetLooping("BOUNCE")
    holder.pulse = pulse

    -- Ring and portrait live in their own frame above the halo: the halo is
    -- additive light and must never be drawn over the face.
    local face = CreateFrame("Frame", nil, holder)
    face:SetAllPoints()
    halo:SetFrameLevel(holder:GetFrameLevel())
    face:SetFrameLevel(holder:GetFrameLevel() + 2)

    local ring = CreateCircle(face, PORTRAIT_SIZE + RING * 2, accent, "ARTWORK", 0)
    ring:SetPoint("CENTER")
    local inner = CreateCircle(face, PORTRAIT_SIZE, BLACK, "ARTWORK", 1)
    inner:SetPoint("CENTER")

    local portrait = face:CreateTexture(nil, "ARTWORK", nil, 2)
    portrait:SetSize(PORTRAIT_SIZE, PORTRAIT_SIZE)
    portrait:SetPoint("CENTER")
    AddCircleMask(face, portrait)
    holder.portrait = portrait
    return holder
end

--------------------------------------------------------------------------------
-- The motion
--------------------------------------------------------------------------------

--- Returns how much of the motion of a part is done, which starts `start` seconds after the banner.
local function GetDone(start, time)
    return Easing.Out((frame.age - start) / time)
end

--- Makes a part appear while it takes its size.
local function Pop(part, start, scale)
    local done = GetDone(start, POP_TIME)
    part:SetAlpha(done)
    part:SetScale(scale + (1 - scale) * done)
end

--- Makes a part appear while it goes up to its place, which is under `y`.
local function Rise(part, start, x, y)
    local done = GetDone(start, RISE_TIME)
    part:SetAlpha(done)
    part:SetPoint("TOP", frame, "TOP", x, y - RISE_STEP * (1 - done))
end

--- Puts every part where it is at this moment.
local function MoveParts()
    for _, half in ipairs(frame.lines) do
        half:SetWidth(math.max(LINE_WIDTH / 2 * GetDone(0, LINE_TIME), 1))
    end
    frame.band:SetAlpha(GetDone(0, BAND_TIME))
    Pop(frame.portrait, PORTRAIT_START, PORTRAIT_SCALE)
    Pop(frame.title, TITLE_START, TITLE_SCALE)
    frame.title:SetPoint("CENTER", frame, "TOP", 0, frame.titleY / frame.title:GetScale())
    Rise(frame.time, TIME_START, 0, frame.timeY)
    local turn = 0
    for _, section in ipairs(frame.sections) do
        if section:IsShown() then
            Rise(section, COLUMNS_START + turn * COLUMN_TURN, section.x, frame.columnsY)
            turn = turn + 1
        end
    end
    frame.isStill = frame.age >= COLUMNS_START + turn * COLUMN_TURN + RISE_TIME
end

--- Puts the banner `drop` pixels under its place. The portrait starts at the same height whatever its size.
local function Place(drop)
    frame:SetPoint("TOP", UIParent, "TOP", 0, -TOP / frame:GetScale() - PORTRAIT_RADIUS - drop)
end

local function OnUpdate(self, elapsed)
    self.left = self.left - elapsed
    elapsed = math.min(elapsed, Motion.LONGEST_FRAME)
    self.age = self.age + elapsed
    if not self.isStill then
        MoveParts()
    end
    if self.closing then
        self.closing = self.closing + elapsed
        local gone = math.min(self.closing / CLOSE_TIME, 1)
        self:SetAlpha(1 - gone)
        Place(CLOSE_STEP * gone)
        if gone == 1 then
            self:Hide()
        end
    elseif self.left <= 0 and not self:IsMouseOver() then
        self.closing = 0
    end
end

--------------------------------------------------------------------------------
-- The banner
--------------------------------------------------------------------------------

local function CreateFrameOnce()
    Theme:FixStyle()
    frame = CreateFrame("Frame", nil, UIParent)
    frame:SetWidth(WIDTH)
    frame:SetFrameStrata("DIALOG")
    frame:EnableMouse(true)
    frame:Hide()

    frame.band = CreateBand(frame)
    frame.content = CreateFrame("Frame", nil, frame)
    frame.content:SetAllPoints()
    frame.content:SetFrameLevel(frame.band:GetFrameLevel() + 1)
    frame.lines = {}
    AddLine(frame.lines, frame.content, "TOP")
    AddLine(frame.lines, frame.content, "BOTTOM")

    frame.portrait = CreatePortrait(frame.content)
    frame.title = CreateFrame("Frame", nil, frame.content)
    frame.title:SetSize(WIDTH, TITLE_HEIGHT)
    frame.titleText = CreateFont(frame.title, 34, Theme.colors.accent)
    frame.titleText:SetPoint("CENTER")
    frame.time = CreateFont(frame.content, 14, WHITE)
    frame.stats = CreateSection("LEVELUP_STATS", STATS_WIDTH)
    frame.spells = CreateSection("LEVELUP_SPELLS", SPELLS_WIDTH)
    frame.zones = CreateSection("LEVELUP_ZONES", ZONES_WIDTH)
    frame.sections = { frame.stats, frame.spells, frame.zones }

    frame:SetScript("OnMouseUp", function(self)
        self.closing = self.closing or 0
    end)
    frame:SetScript("OnUpdate", OnUpdate)
    frame:SetScript("OnHide", function(self)
        self.portrait.pulse:Stop()
    end)
end

--- Tells how long a level took, and if it was faster than the one before. Returns "" when it is not known.
local function TimeText(level, played, saved)
    if not played then
        return ""
    end
    local text = L["LEVELUP_TIME"]:format(level, ns.FormatDuration(played))
    if saved and saved ~= 0 then
        local difference = ns.FormatDuration(math.abs(saved))
        text = text
            .. ", "
            .. (
                saved > 0 and L["LEVELUP_FASTER"]:format(Theme.Hex(Theme.colors.better), difference, level - 1)
                or L["LEVELUP_SLOWER"]:format(difference, level - 1)
            )
    end
    return text
end

--- Writes what the banner says and works out the place of each part, from the top down.
local function Layout(level, result, demo)
    local parts = ns.settings.levelUpParts
    frame.portrait:SetShown(parts.portrait)
    if parts.portrait then
        SetPortraitTexture(frame.portrait.portrait, "player")
    end
    local y = parts.portrait and -PORTRAIT_RADIUS or -PADDING_TOP
    frame.titleText:SetText(L["LEVELUP_TITLE"]:format(level))
    frame.titleY = y - TITLE_HEIGHT / 2
    y = y - TITLE_HEIGHT

    local played, saved
    if demo then
        played, saved = demo.played, demo.saved
    else
        played, saved = ns.History:CompareLevel(level - 1)
    end
    local timeText = TimeText(level - 1, played, saved)
    frame.time:SetText(timeText)
    frame.timeY = y
    if timeText ~= "" then
        y = y - TIME_HEIGHT
    end

    -- A section turned off in the options is skipped like an empty one (its
    -- data is not even gathered).
    local rows = {
        [frame.stats] = parts.stats and StatRows(result) or {},
        [frame.spells] = parts.spells and SpellRows(demo and demo.spells or ns.Spells:GetNewForLevel(level)) or {},
        [frame.zones] = parts.zones and ZoneRows(demo and demo.zones or ns.Zones:GetRecommended(level)) or {},
    }
    local width, height = -COLUMN_GAP, 0
    for _, section in ipairs(frame.sections) do
        height = math.max(height, FillSection(section, rows[section]))
        if section:IsShown() then
            width = width + COLUMN_GAP + section.width
        end
    end
    local left = -width / 2
    for _, section in ipairs(frame.sections) do
        if section:IsShown() then
            section.x = left + section.width / 2
            left = left + section.width + COLUMN_GAP
        end
    end
    frame.columnsY = y - COLUMNS_GAP
    if height > 0 then
        y = frame.columnsY - height
    end
    frame:SetHeight(PADDING_BOTTOM - y)
end

--------------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------------

--- Shows the summary for a level. `result` is a MESSAGES.LEVEL_STATS payload and
--- may be nil (preview without a real level up).
function LevelUp:Show(level, result, demo)
    if not frame then
        CreateFrameOnce()
    end
    Layout(level, result or {}, demo)
    frame.age, frame.left, frame.closing = 0, SHOW_TIME, nil
    frame:SetAlpha(1)
    self:Resize()
    MoveParts()
    frame:Show()
    if ns.settings.levelUpParts.portrait then
        frame.portrait.pulse:Play()
    end
end

--- Gives the summary the size that the player chose.
function LevelUp:Resize()
    if frame then
        frame:SetScale(ns.settings.levelUpScale)
        Place(0)
    end
end

--- Returns true while the summary is on the screen.
function LevelUp:IsShown()
    return frame ~= nil and frame:IsShown()
end

--- Shows the summary for the current level (last real result if it matches).
function LevelUp:Preview()
    local level = UnitLevel("player")
    local last = ns.LevelUpStats:GetLast()
    self:Show(level, last and last.level == level and last or nil)
end

--------------------------------------------------------------------------------
-- Demo (/xpl levelup demo): every section filled with sample data
--------------------------------------------------------------------------------

-- A few real abilities per class. Only the ids are stored: names, ranks and
-- icons come from the client, in its own language.
local DEMO_SPELLS = {
    WARRIOR = { 6343, 772, 284, 2687 },
    PALADIN = { 635, 20271, 19740, 498 },
    HUNTER = { 1978, 3044, 1130, 13165 },
    ROGUE = { 1752, 2098, 1784, 53 },
    PRIEST = { 2061, 589, 17, 2050 },
    SHAMAN = { 403, 8042, 331, 324 },
    MAGE = { 116, 2136, 1459, 122 },
    WARLOCK = { 686, 172, 980, 688 },
    DRUID = { 5176, 8921, 774, 5487 },
}
local DEMO_COSTS = { 100, 350, 1200, 0 }
local DEMO_MIN_LEVEL = 3 -- the demo compares the two levels before
local DEMO_PLAYED, DEMO_SAVED = 102 * ns.MINUTE, 12 * ns.MINUTE
local DEMO_ZONE_LEVEL = 20 -- used when the real level has no zones (level cap)

local function DemoSpells()
    local _, classFile = UnitClass("player")
    local list = {}
    for i, spellID in ipairs(DEMO_SPELLS[classFile] or DEMO_SPELLS.MAGE) do
        local name, icon
        if C_Spell and C_Spell.GetSpellInfo then
            local info = C_Spell.GetSpellInfo(spellID)
            name, icon = info and info.name, info and info.iconID
        elseif GetSpellInfo then
            local _, _, spellIcon = GetSpellInfo(spellID)
            name, icon = GetSpellInfo(spellID), spellIcon
        end
        local getSubtext = (C_Spell and C_Spell.GetSpellSubtext) or _G.GetSpellSubtext
        local rank = getSubtext and getSubtext(spellID)
        if name then
            list[#list + 1] = { name = name, rank = rank ~= "" and rank or nil, icon = icon, cost = DEMO_COSTS[i] }
        end
    end
    return list
end

local function DemoStats(level)
    local _, powerToken = UnitPowerType("player")
    local hasPower = ns.PositiveNumber(UnitPowerMax("player")) ~= nil
    return {
        level = level,
        health = 24,
        power = hasPower and 18 or nil,
        powerToken = ns.SafeString(powerToken),
        talents = 1,
        stats = { 1, nil, 2, 1, nil },
    }
end

--- Shows the summary with sample stats, sample abilities of the player's
--- class and the real zones for the level, to see every part of it.
function LevelUp:Demo()
    local level = math.max(UnitLevel("player"), DEMO_MIN_LEVEL)
    local zones = ns.Zones:GetRecommended(level)
    if #zones == 0 then
        zones = ns.Zones:GetRecommended(DEMO_ZONE_LEVEL)
    end
    local demo = { spells = DemoSpells(), zones = zones, played = DEMO_PLAYED, saved = DEMO_SAVED }
    self:Show(level, DemoStats(level), demo)
end

--- True when the summary should appear on level up in this client.
function LevelUp:IsActive()
    return ns.Compat.flavor == "forever" and ns.settings.levelUpSplash
end

function LevelUp:OnLogin()
    ns:RegisterMessage(ns.MESSAGES.LEVEL_STATS, function(_, result)
        if self:IsActive() and result and result.level then
            self:Show(result.level, result)
        end
    end)
end
