--[[----------------------------------------------------------------------------
    XPLedger - Options: the main page
    General, the launcher, goals and alerts, the saved data and the friends
    ranking, one function for each section.
------------------------------------------------------------------------------]]

local _, ns = ...

local Options = ns.Options
local Theme = ns.Theme
local L = ns.L

local COLUMN_X, COLUMN_WIDTH = Options.COLUMN_X, Options.COLUMN_WIDTH
local SectionTitle, Caption = Options.SectionTitle, Options.Caption
local Getter, Setter = Options.Getter, Options.Setter
local CreateCheckbox, CreateSlider = Options.CreateCheckbox, Options.CreateSlider

local function FormatMinutes(value)
    return L["MINUTES_VALUE"]:format(value)
end

local function ApplyLanguage(value)
    ns:SetLocale(value)
end

local function ChangeStyle(value)
    if value == ns.settings.style then
        return
    end
    ns.Preferences:Set("style", value)
    -- Template based frames cannot be reskinned live: offer a reload.
    Theme:Confirm(L["OPT_STYLE_RELOAD"], ReloadUI)
end

function Options:BuildPanel(panel)
    self.widgets = {}

    local title = Theme:CreateText(panel, "title")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(Theme:BrandTitle())

    local version = Theme:CreateText(panel, "muted")
    version:SetPoint("LEFT", title, "RIGHT", 8, -2)
    version:SetText("v" .. (ns.Compat.GetAddOnMetadata("Version") or "?"))

    local subtitle = Theme:CreateText(panel, "muted")
    subtitle:SetPoint("TOPLEFT", 16, -42)
    Theme:SetLocalizedText(subtitle, "OPTIONS_SUBTITLE")

    self:BuildGeneral(panel, COLUMN_X[1], -76)
    self:BuildLauncher(panel, COLUMN_X[2], -76)
    self:BuildAlerts(panel, COLUMN_X[2], -440)
    self:BuildData(panel, COLUMN_X[1], -440)
    self:BuildRanking(panel, COLUMN_X[1], -590)
end

--- Language, style and how the experience is measured.
function Options:BuildGeneral(panel, x, y)
    local widgets = self.widgets
    SectionTitle(panel, "OPT_SECTION_GENERAL", x, y)

    Caption(panel, "OPT_LANGUAGE", x, y - 30)
    local languages = Options.Choices("locale", "LANGUAGE_")
    widgets.language = Theme:CreateDropdown(panel, 220, languages, Getter("locale"), Setter("locale", ApplyLanguage))
    widgets.language:SetPoint("TOPLEFT", x, y - 46)

    Caption(panel, "OPT_STYLE", x, y - 80)
    local styles = Options.Choices("style", "STYLE_")
    widgets.style = Theme:CreateDropdown(panel, 220, styles, Getter("style"), ChangeStyle)
    widgets.style:SetPoint("TOPLEFT", x, y - 96)

    widgets.rateWindow = CreateSlider(panel, "OPT_RATE_WINDOW", "rateWindow", FormatMinutes)
    widgets.rateWindow:SetPoint("TOPLEFT", x, y - 132)
    widgets.rateWindow:SetWidth(COLUMN_WIDTH)
    local rateHelp = Caption(panel, "OPT_RATE_WINDOW_DESC", x, y - 180, "small")
    rateHelp:SetWidth(COLUMN_WIDTH)
    rateHelp:SetWordWrap(true)

    widgets.afk = CreateSlider(panel, "OPT_AFK", "afkThreshold", FormatMinutes)
    widgets.afk:SetPoint("TOPLEFT", x, y - 212)
    widgets.afk:SetWidth(COLUMN_WIDTH)
    local afkHelp = Caption(panel, "OPT_AFK_DESC", x, y - 260, "small")
    afkHelp:SetWidth(COLUMN_WIDTH)
    afkHelp:SetWordWrap(true)

    widgets.ding = CreateCheckbox(panel, "OPT_DING_SUMMARY", "dingSummary")
    widgets.ding:SetPoint("TOPLEFT", x, y - 296)

    widgets.played = CreateCheckbox(panel, "OPT_PLAYED_SILENT", "silentPlayed")
    widgets.played:SetPoint("TOPLEFT", x, y - 322)
end

--- The shortcut on the screen.
function Options:BuildLauncher(panel, x, y)
    local widgets = self.widgets
    SectionTitle(panel, "OPT_SECTION_LAUNCHER", x, y)

    widgets.show = Theme:CreateCheckbox(panel, "OPT_LAUNCHER_SHOW", Getter("launcher.shown"), function(value)
        ns.Launcher:SetShown(value)
    end)
    widgets.show:SetPoint("TOPLEFT", x, y - 28)

    widgets.lock = Theme:CreateCheckbox(panel, "OPT_LAUNCHER_LOCK", Getter("launcher.locked"), function(value)
        ns.Launcher:SetLocked(value)
    end)
    widgets.lock:SetPoint("TOPLEFT", x, y - 54)

    widgets.perCharacter = CreateCheckbox(panel, "OPT_LAUNCHER_PER_CHAR", "launcher.perCharacter")
    widgets.perCharacter:SetPoint("TOPLEFT", x, y - 80)

    Caption(panel, "OPT_LAUNCHER_TEXT", x, y - 114)
    local textModes = Options.Choices("launcher.textMode", "TEXT_MODE_")
    widgets.textMode =
        Theme:CreateDropdown(panel, 220, textModes, Getter("launcher.textMode"), Setter("launcher.textMode"))
    widgets.textMode:SetPoint("TOPLEFT", x, y - 130)

    widgets.scale = CreateSlider(panel, "OPT_LAUNCHER_SCALE", "launcher.scale", ns.FormatPercent)
    widgets.scale:SetPoint("TOPLEFT", x, y - 170)
    widgets.scale:SetWidth(COLUMN_WIDTH)

    widgets.alpha = CreateSlider(panel, "OPT_LAUNCHER_ALPHA", "launcher.alpha", ns.FormatPercent)
    widgets.alpha:SetPoint("TOPLEFT", x, y - 218)
    widgets.alpha:SetWidth(COLUMN_WIDTH)

    local resetPosition = Theme:CreateButton(panel, "OPT_RESET_POSITION", 160, 22, function()
        ns.Launcher:ResetPosition()
    end)
    resetPosition:SetPoint("TOPLEFT", x, y - 270)
end

--- What the player is told, and the summary of a level up.
function Options:BuildAlerts(panel, x, y)
    local widgets = self.widgets
    SectionTitle(panel, "OPT_SECTION_ALERTS", x, y)

    local alertY = y - 28
    for _, entry in ipairs({
        { "rested", "OPT_ALERT_RESTED" },
        { "goals", "OPT_ALERT_GOALS" },
        { "records", "OPT_ALERT_RECORDS" },
        { "milestones", "OPT_ALERT_MILESTONES" },
        { "sound", "OPT_ALERT_SOUND" },
    }) do
        local kind = entry[1]
        local check = CreateCheckbox(panel, entry[2], "alerts." .. kind)
        check:SetPoint("TOPLEFT", x, alertY)
        widgets["alert_" .. kind] = check
        alertY = alertY - 24
    end

    widgets.sessionSummary = CreateCheckbox(panel, "OPT_SESSION_SUMMARY", "sessionSummary")
    widgets.sessionSummary:SetPoint("TOPLEFT", x, alertY)

    -- Level up summary. It only pops up on its own in WoW Forever, but it is
    -- configurable everywhere (and /xpl levelup demo works in every client).
    do
        alertY = alertY - 24
        local parts = {}
        local function UpdateParts()
            local enabled = ns.settings.levelUpSplash
            for _, check in ipairs(parts) do
                check:SetEnabled(enabled)
                -- The label is .label in the Blizzard skin and .text in Minimal.
                local label = check.label or check.text
                if label then
                    Options.SetDimmed(label, not enabled)
                end
            end
        end
        widgets.levelUpSplash = CreateCheckbox(panel, "OPT_LEVELUP_SPLASH", "levelUpSplash", UpdateParts)
        widgets.levelUpSplash:SetPoint("TOPLEFT", x, alertY)

        -- What the summary shows, indented under it.
        for _, entry in ipairs({
            { "portrait", "OPT_LEVELUP_PORTRAIT" },
            { "stats", "OPT_LEVELUP_STATS" },
            { "spells", "OPT_LEVELUP_SPELLS" },
            { "zones", "OPT_LEVELUP_ZONES" },
        }) do
            local key = entry[1]
            alertY = alertY - 24
            local check = CreateCheckbox(panel, entry[2], "levelUpParts." .. key)
            check:SetPoint("TOPLEFT", x + 20, alertY)
            widgets["levelUp_" .. key] = check
            parts[#parts + 1] = check
        end

        local function ResizeShown(value)
            -- Resize a summary on screen right away, to see the result.
            local shown = _G.XPLedgerLevelUpFrame
            if shown and shown:IsShown() then
                shown:SetScale(value)
            end
        end
        widgets.levelUpScale = CreateSlider(panel, "OPT_LEVELUP_SCALE", "levelUpScale", ns.FormatPercent, ResizeShown)
        widgets.levelUpScale:SetPoint("TOPLEFT", x + 20, alertY - 30)
        widgets.levelUpScale:SetWidth(260)
        alertY = alertY - 54
        UpdateParts()

        if ns.Compat.flavor ~= "forever" then
            local note = Caption(panel, "OPT_LEVELUP_FOREVER_ONLY", x + 20, alertY - 28, "small")
            note:SetWidth(260)
            note:SetWordWrap(true)
            alertY = alertY - 28 - note:GetStringHeight()
        end
    end

    local goalHelp = Caption(panel, "OPT_GOALS_DESC", x, alertY - 30, "small")
    goalHelp:SetWidth(COLUMN_WIDTH)
    goalHelp:SetWordWrap(true)
end

--- What is saved, and how to delete it.
function Options:BuildData(panel, x, y)
    local widgets = self.widgets
    SectionTitle(panel, "OPT_SECTION_DATA", x, y)

    widgets.dataInfo = Theme:CreateText(panel, "muted")
    widgets.dataInfo:SetPoint("TOPLEFT", x, y - 30)

    local resetCharacter = Theme:CreateButton(panel, "OPT_RESET_CHAR", 180, 22, function()
        Theme:Confirm(L["OPT_RESET_CHAR_CONFIRM"], function()
            ns.Database:ResetCharacter(ns.charKey)
            self:Refresh()
        end)
    end)
    resetCharacter:SetPoint("TOPLEFT", x, y - 54)

    local resetAll = Theme:CreateButton(panel, "OPT_RESET_ALL", 180, 22, function()
        Theme:Confirm(L["OPT_RESET_ALL_CONFIRM"], function()
            ns.Database:ResetAll()
            self:Refresh()
        end)
    end)
    -- Stacked: side by side they overflow into the right column.
    resetAll:SetPoint("TOPLEFT", resetCharacter, "BOTTOMLEFT", 0, -6)
end

--- Optional friends ranking over Battle.net (see Ranking): sharing, death
--- notices and level up notices.
function Options:BuildRanking(panel, x, y)
    local widgets = self.widgets
    local Ranking = ns.Ranking
    SectionTitle(panel, "OPT_SECTION_RANKING", x, y)

    local dependents = {}
    local function UpdateEnabled()
        local enabled = ns.settings.ranking.enabled
        for _, widget in ipairs(dependents) do
            if widget.SetEnabled then
                widget:SetEnabled(enabled)
            end
            Options.SetDimmed(widget, not enabled)
        end
    end

    widgets.rankShare = Theme:CreateCheckbox(panel, "OPT_RANK_SHARE", Getter("ranking.enabled"), function(value)
        Ranking:SetEnabled(value)
        UpdateEnabled()
        Options:Refresh()
    end)
    widgets.rankShare:SetPoint("TOPLEFT", x, y - 28)

    widgets.rankNotify = CreateCheckbox(panel, "OPT_RANK_NOTIFY", "ranking.notifyDeaths")
    widgets.rankNotify:SetPoint("TOPLEFT", x + 20, y - 54)
    dependents[#dependents + 1] = widgets.rankNotify

    widgets.rankNotifyLevels = CreateCheckbox(panel, "OPT_RANK_NOTIFY_LEVELS", "ranking.notifyLevels")
    widgets.rankNotifyLevels:SetPoint("TOPLEFT", x + 20, y - 80)
    dependents[#dependents + 1] = widgets.rankNotifyLevels

    widgets.rankOpen = Theme:CreateButton(panel, "OPT_RANK_OPEN", 140, 22, function()
        ns.MainPanel:Show("friends")
    end)
    widgets.rankOpen:SetPoint("TOPLEFT", x + 20, y - 110)
    dependents[#dependents + 1] = widgets.rankOpen

    -- How many friends answered this login, kept current while shown.
    local status = Theme:CreateText(panel, "muted")
    status:SetPoint("TOPLEFT", x + 20, y - 140)
    status:SetWidth(260)
    status:SetJustifyH("LEFT")
    status:SetWordWrap(true)
    status.Refresh = function(text)
        text:SetText(ns.settings.ranking.enabled and L["OPT_RANK_STATUS"]:format(Ranking:CountPeers()) or "")
    end
    widgets.rankStatus = status
    ns:RegisterMessage(ns.MESSAGES.RANKING_CHANGED, function()
        status:Refresh()
    end)

    local help = Caption(panel, "OPT_RANK_DESC", x, y - 166, "small")
    help:SetWidth(COLUMN_WIDTH)
    help:SetWordWrap(true)

    UpdateEnabled()
    status:Refresh()
end
