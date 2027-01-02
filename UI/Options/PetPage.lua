--[[----------------------------------------------------------------------------
    XPLedger - Options: the page of the pet
    What is in it, one table for each section. What a line can say is in
    UI\Options.lua, which makes the page. The preview is the only line that the
    addon draws.
------------------------------------------------------------------------------]]

local _, ns = ...

local Options = ns.Options
local Theme = ns.Theme
local L = ns.L

--------------------------------------------------------------------------------
-- The preview: the pet going through its states
--------------------------------------------------------------------------------

local SPRITE_SCALE = 4
local STATE_TIME = 3 -- seconds
local BOX_PADDING = 4
local CAPTION_GAP = 8
-- The name is where the game writes the ones of the other lines, and the box over the middle of its lists.
local NAME_X, NAME_Y = 37, -4
local BOX_X = 62

local function CreatePreview(frame)
    local name = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    name:SetPoint("TOPLEFT", NAME_X, NAME_Y)
    name:SetText(L["OPT_PET_PREVIEW"])

    local size = ns.PetSprite.SIZE * SPRITE_SCALE
    local box = Theme:CreatePanel(frame, "tile")
    box:SetSize(size + 2 * BOX_PADDING, size + 2 * BOX_PADDING)
    box:SetPoint("TOP", BOX_X, 0)
    local stage = CreateFrame("Frame", nil, box)
    stage:SetSize(size, size)
    stage:SetPoint("CENTER")
    local sprite = ns.PetSprite.Create(stage)

    local caption = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    caption:SetPoint("TOP", box, "BOTTOM", 0, -CAPTION_GAP)

    local index, elapsed = 1, 0
    function frame:ShowState()
        local states = ns.Pet:GetStates()
        index = (index - 1) % #states + 1 -- another species may have fewer
        local state = states[index]
        elapsed = 0
        sprite:SetSpecies(ns.Pet:GetSpecies())
        sprite:SetAnimation(state)
        caption:SetText(L["PET_STATE_" .. state])
    end
    frame:SetScript("OnUpdate", function(_, delta)
        sprite:Update(delta)
        elapsed = elapsed + delta
        if elapsed >= STATE_TIME then
            index = index + 1
            frame:ShowState()
        end
    end)
    ns:RegisterMessage(ns.MESSAGES.SETTINGS_CHANGED, function()
        sprite:SetSpecies(ns.Pet:GetSpecies())
    end)
end

--- The game uses the same frame again each time the line comes into view.
local function DrawPreview(frame)
    if not frame.ShowState then
        CreatePreview(frame)
    end
    frame:ShowState()
end

--------------------------------------------------------------------------------
-- The page
--------------------------------------------------------------------------------

local DEDICATION_COLOR = { 1, 0.62, 0.82 }
local HEART_SIZE = 12

local function HasWords()
    return ns.PetTalk:HasWords(ns.Pet:GetSpecies())
end

local function HasHarshVoice()
    return ns.PetTalk:HasHarshVoice(ns.Pet:GetSpecies())
end

--- Who the voice without a filter was made for, while the pet that has it is the chosen one.
local function GetDedication()
    local key = ns.Pet.DEDICATIONS[ns.Pet:GetSpecies()]
    if key and HasHarshVoice() then
        return ("%s%s|r %s"):format(Theme.Hex(DEDICATION_COLOR), L[key], ns.Pet.HeartIcon(HEART_SIZE))
    end
end

local function FormatScale(scale)
    return ("%gx"):format(scale)
end

local function FormatInterval(seconds)
    if seconds < ns.MINUTE then
        return L["OPT_PET_CHEER_SECONDS"]:format(seconds)
    end
    return L["OPT_PET_CHEER_MINUTES"]:format(seconds / ns.MINUTE)
end

Options.PET_SECTIONS = {
    {
        title = "OPT_SECTION_PET_LOOK",
        help = "OPT_PET_SUBTITLE",
        {
            path = "pet.enabled",
            text = "OPT_PET_SHOW",
            help = "OPT_PET_DESC",
            change = function(isEnabled)
                ns.Pet:SetEnabled(isEnabled)
            end,
        },
        {
            path = "pet.species",
            text = "OPT_PET_SPECIES",
            prefix = "PET_SPECIES_",
            change = function(species)
                ns.Pet:SetSpecies(species)
            end,
        },
        { template = "XPLedgerPetPreviewTemplate", text = "OPT_PET_PREVIEW", draw = DrawPreview },
        { path = "pet.scale", text = "OPT_PET_SCALE", describe = FormatScale },
        {
            path = "pet.locked",
            text = "OPT_LAUNCHER_LOCK",
            change = function(isLocked)
                ns.Pet:SetLocked(isLocked)
            end,
        },
        { path = "pet.showAtMaxLevel", text = "OPT_PET_MAX_LEVEL" },
        {
            text = "OPT_RESET_POSITION",
            button = "OPT_RESET_POSITION_BUTTON",
            click = function()
                ns.Pet:ResetPosition()
            end,
        },
        {
            text = "OPT_PET_DEMO",
            button = "OPT_PET_DEMO_BUTTON",
            click = function()
                ns.Pet:Demo()
            end,
        },
    },
    {
        title = "OPT_SECTION_PET_XP",
        { path = "pet.bar", text = "OPT_PET_BAR" },
        { path = "pet.badge", text = "OPT_PET_BADGE" },
        {
            path = "pet.textMode",
            text = "OPT_PET_TEXT",
            prefix = "TEXT_MODE_",
            others = { none = "PET_TEXT_none" },
        },
        { path = "pet.clickAction", text = "OPT_PET_CLICK", prefix = "PET_CLICK_", help = "OPT_PET_REPLACE_DESC" },
        {
            path = "pet.summaryTooltip",
            text = "OPT_PET_SUMMARY",
            fullText = "OPT_PET_SUMMARY_FULL",
            help = "OPT_PET_REPLACE_DESC",
        },
    },
    {
        title = "OPT_SECTION_PET_TALK",
        {
            path = "pet.locale",
            text = "OPT_PET_LANGUAGE",
            prefix = "LANGUAGE_",
            others = { auto = "OPT_PET_LANGUAGE_AUTO" },
            parent = "pet.species",
            condition = HasWords,
        },
        {
            path = "pet.harsh",
            text = "OPT_PET_HARSH",
            help = "OPT_PET_HARSH_DESC",
            describeMore = GetDedication,
            parent = "pet.species",
            condition = HasHarshVoice,
        },
        { path = "pet.deathCount", text = "OPT_PET_DEATH_COUNT", parent = "pet.species", condition = HasWords },
        {
            path = "pet.cheer",
            text = "OPT_PET_CHEER",
            help = "OPT_PET_CHEER_DESC",
            parent = "pet.species",
            condition = HasWords,
        },
        {
            path = "pet.cheerSeconds",
            text = "OPT_PET_CHEER_INTERVAL",
            describe = FormatInterval,
            parent = "pet.cheer",
            change = function(seconds)
                ns.Preferences:Set("pet.cheerSeconds", seconds)
                ns.PetTalk:Reschedule()
            end,
        },
        {
            text = "OPT_PET_CHEER_TEST",
            button = "OPT_PET_CHEER_TEST_BUTTON",
            parent = "pet.species",
            condition = HasWords,
            click = function()
                if not ns.PetTalk:Cheer() then
                    ns:Print(L["OPT_PET_CHEER_HIDDEN"])
                end
            end,
        },
    },
}
