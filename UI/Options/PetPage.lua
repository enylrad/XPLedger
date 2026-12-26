--[[----------------------------------------------------------------------------
    XPLedger - Options: the page of the pet
    Which pet, what it says, a preview of its states and what it shows of the
    experience, one function for each section.
------------------------------------------------------------------------------]]

local _, ns = ...

local Options = ns.Options
local Theme = ns.Theme
local L = ns.L

local COLUMN_X, COLUMN_WIDTH = Options.COLUMN_X, Options.COLUMN_WIDTH
local Notify, SectionTitle, Caption = Options.Notify, Options.SectionTitle, Options.Caption

local PREVIEW_SCALE = 4
local PREVIEW_STEP = 3 -- seconds per state in the preview

local function PetGetter(key)
    return function()
        return ns.settings.pet[key]
    end
end

local function PetSetter(key)
    return function(value)
        ns.settings.pet[key] = value
        Notify()
    end
end

function Options:BuildPetPanel(panel)
    self.petWidgets = {}

    local title = Theme:CreateText(panel, "title")
    title:SetPoint("TOPLEFT", 16, -16)
    Theme:SetLocalizedText(title, "OPT_SECTION_PET")

    local subtitle = Theme:CreateText(panel, "muted")
    subtitle:SetPoint("TOPLEFT", 16, -42)
    Theme:SetLocalizedText(subtitle, "OPT_PET_SUBTITLE")

    local help = self:BuildPetSettings(panel, COLUMN_X[1], -76)
    self:BuildPetTalk(panel, help)
    self:BuildPetPreview(panel, COLUMN_X[2], -76)
    self:BuildPetExperience(panel, COLUMN_X[2], -290)
end

--- Which pet, where and how big. Returns the help text that ends the section.
function Options:BuildPetSettings(panel, x, y)
    local widgets = self.petWidgets
    SectionTitle(panel, "OPT_SECTION_GENERAL", x, y)

    widgets.show = Theme:CreateCheckbox(panel, "OPT_PET_SHOW", PetGetter("enabled"), function(value)
        ns.Pet:SetEnabled(value)
    end)
    widgets.show:SetPoint("TOPLEFT", x, y - 28)

    widgets.lock = Theme:CreateCheckbox(panel, "OPT_LAUNCHER_LOCK", PetGetter("locked"), function(value)
        ns.Pet:SetLocked(value)
    end)
    widgets.lock:SetPoint("TOPLEFT", x, y - 54)

    widgets.maxLevel =
        Theme:CreateCheckbox(panel, "OPT_PET_MAX_LEVEL", PetGetter("showAtMaxLevel"), PetSetter("showAtMaxLevel"))
    widgets.maxLevel:SetPoint("TOPLEFT", x, y - 80)

    Caption(panel, "OPT_PET_SPECIES", x, y - 114)
    widgets.species = Theme:CreateDropdown(panel, 220, function()
        local options = {}
        for _, species in ipairs(ns.PetSprite.SPECIES) do
            options[#options + 1] = { value = species, label = L["PET_SPECIES_" .. species] }
        end
        return options
    end, function()
        return ns.Pet:GetSpecies()
    end, function(value)
        ns.Pet:SetSpecies(value)
        if self.refreshPetPreview then
            self.refreshPetPreview()
        end
        if self.updatePetHarsh then
            self.updatePetHarsh()
        end
    end)
    widgets.species:SetPoint("TOPLEFT", x, y - 130)

    widgets.scale = Theme:CreateSlider(panel, "OPT_PET_SCALE", 1, 4, 0.5, function(value)
        return ("%gx"):format(value)
    end, PetGetter("scale"), PetSetter("scale"))
    widgets.scale:SetPoint("TOPLEFT", x, y - 180)
    widgets.scale:SetWidth(COLUMN_WIDTH)

    local resetPosition = Theme:CreateButton(panel, "OPT_RESET_POSITION", 160, 22, function()
        ns.Pet:ResetPosition()
    end)
    resetPosition:SetPoint("TOPLEFT", x, y - 232)

    local demo = Theme:CreateButton(panel, "OPT_PET_DEMO", 160, 22, function()
        ns.Pet:Demo()
    end)
    demo:SetPoint("TOPLEFT", resetPosition, "BOTTOMLEFT", 0, -6)

    local help = Caption(panel, "OPT_PET_DESC", x, y - 298, "small")
    help:SetWidth(COLUMN_WIDTH)
    help:SetWordWrap(true)
    return help
end

--- What it says, below `help`, whatever the height of that text in each language.
function Options:BuildPetTalk(panel, help)
    local widgets = self.petWidgets
    local talk = CreateFrame("Frame", nil, panel)
    talk:SetPoint("TOPLEFT", help, "BOTTOMLEFT", 0, -24)
    talk:SetSize(300, 352)
    SectionTitle(talk, "OPT_SECTION_PET_TALK", 0, 0)

    Caption(talk, "OPT_PET_LANGUAGE", 0, -30)
    widgets.petLocale = Theme:CreateDropdown(talk, 220, function()
        local options = { { value = "auto", label = L["OPT_PET_LANGUAGE_AUTO"] } }
        for _, code in ipairs(ns.AVAILABLE_LOCALES) do
            if code ~= "auto" then
                options[#options + 1] = { value = code, label = L["LANGUAGE_" .. code] }
            end
        end
        return options
    end, PetGetter("locale"), PetSetter("locale"))
    widgets.petLocale:SetPoint("TOPLEFT", 0, -46)

    -- Unfiltered voice: only the species that have one (Nihil) can use it.
    widgets.harsh = Theme:CreateCheckbox(talk, "OPT_PET_HARSH", PetGetter("harsh"), PetSetter("harsh"))
    widgets.harsh:SetPoint("TOPLEFT", 0, -82)
    local harshHelp = Caption(talk, "OPT_PET_HARSH_DESC", 26, -106, "small")
    harshHelp:SetWidth(254)
    harshHelp:SetWordWrap(true)
    -- Who the unfiltered voice was made for (Pet.DEDICATIONS).
    local dedication = Theme:CreateText(talk, "small")
    dedication:SetPoint("TOPLEFT", harshHelp, "BOTTOMLEFT", 0, -4)
    dedication:SetTextColor(1, 0.62, 0.82)
    local function UpdateHarsh()
        local species = ns.Pet:GetSpecies()
        local available = ns.PetTalk:HasHarshVoice(species)
        widgets.harsh:SetEnabled(available)
        Options.SetDimmed(widgets.harsh, not available)
        Options.SetDimmed(harshHelp, not available)
        local key = ns.Pet.DEDICATIONS[species]
        dedication:SetText(available and key and (L[key] .. " " .. ns.Pet.HeartIcon(12)) or "")
    end
    self.updatePetHarsh = UpdateHarsh
    UpdateHarsh()

    widgets.deathCount =
        Theme:CreateCheckbox(talk, "OPT_PET_DEATH_COUNT", PetGetter("deathCount"), PetSetter("deathCount"))
    widgets.deathCount:SetPoint("TOPLEFT", 0, -158)

    local function UpdateCheer()
        Options.SetDimmed(widgets.cheerInterval, not ns.settings.pet.cheer)
    end
    widgets.cheer = Theme:CreateCheckbox(talk, "OPT_PET_CHEER", PetGetter("cheer"), function(value)
        ns.settings.pet.cheer = value
        UpdateCheer()
    end)
    widgets.cheer:SetPoint("TOPLEFT", 0, -184)

    -- The slider moves over the steps of PetTalk.INTERVALS (20 s to 30 min).
    local intervals = ns.PetTalk.INTERVALS
    local function IntervalText(step)
        local seconds = intervals[step] or intervals[#intervals]
        if seconds < ns.MINUTE then
            return L["OPT_PET_CHEER_SECONDS"]:format(seconds)
        end
        return L["OPT_PET_CHEER_MINUTES"]:format(seconds / ns.MINUTE)
    end
    widgets.cheerInterval = Theme:CreateSlider(talk, "OPT_PET_CHEER_INTERVAL", 1, #intervals, 1, function(step)
        return IntervalText(ns.Round(step))
    end, function()
        -- The step closest to the saved number of seconds.
        local seconds, best = ns.PetTalk:GetInterval(), 1
        for step, value in ipairs(intervals) do
            if math.abs(value - seconds) < math.abs(intervals[best] - seconds) then
                best = step
            end
        end
        return best
    end, function(step)
        ns.settings.pet.cheerSeconds = intervals[ns.Round(step)] or intervals[#intervals]
        ns.PetTalk:Reschedule()
    end)
    widgets.cheerInterval:SetPoint("TOPLEFT", 20, -218)
    widgets.cheerInterval:SetWidth(260)
    UpdateCheer()

    local testCheer = Theme:CreateButton(talk, "OPT_PET_CHEER_TEST", 160, 22, function()
        if not ns.PetTalk:Cheer() then
            ns:Print(L["OPT_PET_CHEER_HIDDEN"])
        end
    end)
    testCheer:SetPoint("TOPLEFT", 0, -264)

    local talkHelp = Caption(talk, "OPT_PET_CHEER_DESC", 0, -296, "small")
    talkHelp:SetWidth(COLUMN_WIDTH)
    talkHelp:SetWordWrap(true)
end

--- The pet going through its states.
function Options:BuildPetPreview(panel, x, y)
    SectionTitle(panel, "OPT_PET_PREVIEW", x, y)

    local size = 32 * PREVIEW_SCALE
    local preview = CreateFrame("Frame", nil, panel)
    preview:SetPoint("TOPLEFT", x + (COLUMN_WIDTH - size) / 2, y - 32)
    preview:SetSize(size, size)
    local background = Theme:CreateTexture(preview, Theme.colors.levelBox, "BACKGROUND")
    background:SetAllPoints()
    local sprite = ns.PetSprite.Create(preview)

    local caption = Theme:CreateText(panel, "normal", "CENTER")
    caption:SetPoint("TOP", preview, "BOTTOM", 0, -8)
    caption:SetWidth(COLUMN_WIDTH)

    local states = ns.Pet.STATES
    local index, elapsed = 1, 0
    local function ShowState()
        local state = states[index]
        sprite:SetSpecies(ns.Pet:GetSpecies())
        sprite:SetAnimation(state)
        if state == "ghost" then
            sprite:SetTint(unpack(ns.Pet.GHOST_TINT))
        else
            sprite:SetTint()
        end
        caption:SetText(L["PET_STATE_" .. state])
    end
    self.refreshPetPreview = ShowState
    preview:SetScript("OnShow", function()
        elapsed = 0
        ShowState()
    end)
    preview:SetScript("OnUpdate", function(_, delta)
        sprite:Update(delta)
        elapsed = elapsed + delta
        if elapsed >= PREVIEW_STEP then
            elapsed = 0
            index = index % #states + 1
            ShowState()
        end
    end)
    ns:RegisterMessage(ns.MESSAGES.LOCALE_CHANGED, ShowState)
    ShowState()
end

--- What it shows of the experience, and what a click does.
function Options:BuildPetExperience(panel, x, y)
    local widgets = self.petWidgets
    SectionTitle(panel, "OPT_SECTION_PET_XP", x, y)

    widgets.bar = Theme:CreateCheckbox(panel, "OPT_PET_BAR", PetGetter("bar"), PetSetter("bar"))
    widgets.bar:SetPoint("TOPLEFT", x, y - 28)

    widgets.badge = Theme:CreateCheckbox(panel, "OPT_PET_BADGE", PetGetter("badge"), PetSetter("badge"))
    widgets.badge:SetPoint("TOPLEFT", x, y - 54)

    Caption(panel, "OPT_PET_TEXT", x, y - 88)
    widgets.textMode = Theme:CreateDropdown(panel, 220, function()
        local options = { { value = "none", label = L["PET_TEXT_none"] } }
        for _, mode in ipairs({ "eta", "percent", "rate", "remaining" }) do
            options[#options + 1] = { value = mode, label = L["TEXT_MODE_" .. mode] }
        end
        return options
    end, PetGetter("textMode"), PetSetter("textMode"))
    widgets.textMode:SetPoint("TOPLEFT", x, y - 104)

    Caption(panel, "OPT_PET_CLICK", x, y - 138)
    widgets.clickAction = Theme:CreateDropdown(panel, 220, function()
        return {
            { value = "poke", label = L["PET_CLICK_poke"] },
            { value = "panel", label = L["PET_CLICK_panel"] },
        }
    end, PetGetter("clickAction"), PetSetter("clickAction"))
    widgets.clickAction:SetPoint("TOPLEFT", x, y - 154)

    widgets.summaryTooltip =
        Theme:CreateCheckbox(panel, "OPT_PET_SUMMARY", PetGetter("summaryTooltip"), PetSetter("summaryTooltip"))
    widgets.summaryTooltip:SetPoint("TOPLEFT", x, y - 188)

    local replaceHelp = Caption(panel, "OPT_PET_REPLACE_DESC", x, y - 218, "small")
    replaceHelp:SetWidth(COLUMN_WIDTH)
    replaceHelp:SetWordWrap(true)
end
