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
local Notify, SectionTitle, Caption = Options.Notify, Options.SectionTitle, Options.Caption

local function LauncherGetter(key)
    return function()
        return ns.settings.launcher[key]
    end
end

local function LauncherSetter(key)
    return function(value)
        ns.settings.launcher[key] = value
        Notify()
    end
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
    widgets.language = Theme:CreateDropdown(panel, 220, function()
        local options = {}
        for _, code in ipairs(ns.AVAILABLE_LOCALES) do
            options[#options + 1] = { value = code, label = L["LANGUAGE_" .. code] }
        end
        return options
    end, function()
        return ns.settings.locale
    end, function(value)
        ns.settings.locale = value
        ns:SetLocale(value)
    end)
    widgets.language:SetPoint("TOPLEFT", x, y - 46)

    Caption(panel, "OPT_STYLE", x, y - 80)
    widgets.style = Theme:CreateDropdown(panel, 220, function()
        local options = {}
        for _, style in ipairs(Theme.STYLES) do
            options[#options + 1] = { value = style, label = L["STYLE_" .. style] }
        end
        return options
    end, function()
        return ns.settings.style
    end, function(value)
        if value == ns.settings.style then
            return
        end
        ns.settings.style = value
        -- Template based frames cannot be reskinned live: offer a reload.
        Theme:Confirm(L["OPT_STYLE_RELOAD"], ReloadUI)
    end)
    widgets.style:SetPoint("TOPLEFT", x, y - 96)

    widgets.rateWindow = Theme:CreateSlider(panel, "OPT_RATE_WINDOW", 5, 60, 5, function(value)
        return L["MINUTES_VALUE"]:format(value)
    end, function()
        return ns.settings.rateWindow
    end, function(value)
        ns.settings.rateWindow = value
        Notify()
    end)
    widgets.rateWindow:SetPoint("TOPLEFT", x, y - 132)
    widgets.rateWindow:SetWidth(COLUMN_WIDTH)
    local rateHelp = Caption(panel, "OPT_RATE_WINDOW_DESC", x, y - 180, "small")
    rateHelp:SetWidth(COLUMN_WIDTH)
    rateHelp:SetWordWrap(true)

    widgets.afk = Theme:CreateSlider(panel, "OPT_AFK", 1, 30, 1, function(value)
        return L["MINUTES_VALUE"]:format(value)
    end, function()
        return ns.settings.afkThreshold
    end, function(value)
        ns.settings.afkThreshold = value
        Notify()
    end)
    widgets.afk:SetPoint("TOPLEFT", x, y - 212)
    widgets.afk:SetWidth(COLUMN_WIDTH)
    local afkHelp = Caption(panel, "OPT_AFK_DESC", x, y - 260, "small")
    afkHelp:SetWidth(COLUMN_WIDTH)
    afkHelp:SetWordWrap(true)

    widgets.ding = Theme:CreateCheckbox(panel, "OPT_DING_SUMMARY", function()
        return ns.settings.dingSummary
    end, function(value)
        ns.settings.dingSummary = value
    end)
    widgets.ding:SetPoint("TOPLEFT", x, y - 296)

    widgets.played = Theme:CreateCheckbox(panel, "OPT_PLAYED_SILENT", function()
        return ns.settings.silentPlayed
    end, function(value)
        ns.settings.silentPlayed = value
    end)
    widgets.played:SetPoint("TOPLEFT", x, y - 322)
end

--- The shortcut on the screen.
function Options:BuildLauncher(panel, x, y)
    local widgets = self.widgets
    SectionTitle(panel, "OPT_SECTION_LAUNCHER", x, y)

    widgets.show = Theme:CreateCheckbox(panel, "OPT_LAUNCHER_SHOW", LauncherGetter("shown"), function(value)
        ns.Launcher:SetShown(value)
    end)
    widgets.show:SetPoint("TOPLEFT", x, y - 28)

    widgets.lock = Theme:CreateCheckbox(panel, "OPT_LAUNCHER_LOCK", LauncherGetter("locked"), function(value)
        ns.Launcher:SetLocked(value)
    end)
    widgets.lock:SetPoint("TOPLEFT", x, y - 54)

    widgets.perCharacter = Theme:CreateCheckbox(
        panel,
        "OPT_LAUNCHER_PER_CHAR",
        LauncherGetter("perCharacter"),
        LauncherSetter("perCharacter")
    )
    widgets.perCharacter:SetPoint("TOPLEFT", x, y - 80)

    Caption(panel, "OPT_LAUNCHER_TEXT", x, y - 114)
    widgets.textMode = Theme:CreateDropdown(panel, 220, function()
        local options = {}
        for _, mode in ipairs({ "eta", "percent", "rate", "remaining" }) do
            options[#options + 1] = { value = mode, label = L["TEXT_MODE_" .. mode] }
        end
        return options
    end, LauncherGetter("textMode"), LauncherSetter("textMode"))
    widgets.textMode:SetPoint("TOPLEFT", x, y - 130)

    widgets.scale = Theme:CreateSlider(
        panel,
        "OPT_LAUNCHER_SCALE",
        0.6,
        2,
        0.05,
        ns.FormatPercent,
        LauncherGetter("scale"),
        LauncherSetter("scale")
    )
    widgets.scale:SetPoint("TOPLEFT", x, y - 170)
    widgets.scale:SetWidth(COLUMN_WIDTH)

    widgets.alpha = Theme:CreateSlider(
        panel,
        "OPT_LAUNCHER_ALPHA",
        0.2,
        1,
        0.05,
        ns.FormatPercent,
        LauncherGetter("alpha"),
        LauncherSetter("alpha")
    )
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
        local check = Theme:CreateCheckbox(panel, entry[2], function()
            return ns.settings.alerts[kind]
        end, function(value)
            ns.settings.alerts[kind] = value
        end)
        check:SetPoint("TOPLEFT", x, alertY)
        widgets["alert_" .. kind] = check
        alertY = alertY - 24
    end

    widgets.sessionSummary = Theme:CreateCheckbox(panel, "OPT_SESSION_SUMMARY", function()
        return ns.settings.sessionSummary
    end, function(value)
        ns.settings.sessionSummary = value
    end)
    widgets.sessionSummary:SetPoint("TOPLEFT", x, alertY)

    -- Level up summary. It only pops up on its own in WoW Forever, but it is
    -- configurable everywhere (and /xpl levelup demo works in every client).
    do
        alertY = alertY - 24
        local parts = {}
        local function UpdateParts()
            local enabled = ns.settings.levelUpSplash and true or false
            for _, check in ipairs(parts) do
                check:SetEnabled(enabled)
                -- The label is .label in the Blizzard skin and .text in Minimal.
                local label = check.label or check.text
                if label then
                    Options.SetDimmed(label, not enabled)
                end
            end
        end
        widgets.levelUpSplash = Theme:CreateCheckbox(panel, "OPT_LEVELUP_SPLASH", function()
            return ns.settings.levelUpSplash
        end, function(value)
            ns.settings.levelUpSplash = value
            UpdateParts()
        end)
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
            local check = Theme:CreateCheckbox(panel, entry[2], function()
                return ns.settings.levelUpParts[key]
            end, function(value)
                ns.settings.levelUpParts[key] = value
            end)
            check:SetPoint("TOPLEFT", x + 20, alertY)
            widgets["levelUp_" .. key] = check
            parts[#parts + 1] = check
        end

        widgets.levelUpScale = Theme:CreateSlider(
            panel,
            "OPT_LEVELUP_SCALE",
            0.6,
            1.2,
            0.05,
            ns.FormatPercent,
            function()
                return ns.settings.levelUpScale
            end,
            function(value)
                ns.settings.levelUpScale = value
                -- Resize a summary on screen right away, to see the result.
                local shown = _G.XPLedgerLevelUpFrame
                if shown and shown:IsShown() then
                    shown:SetScale(value)
                end
            end
        )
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
        local enabled = ns.settings.ranking.enabled and true or false
        for _, widget in ipairs(dependents) do
            if widget.SetEnabled then
                widget:SetEnabled(enabled)
            end
            Options.SetDimmed(widget, not enabled)
        end
    end

    widgets.rankShare = Theme:CreateCheckbox(panel, "OPT_RANK_SHARE", function()
        return ns.settings.ranking.enabled
    end, function(value)
        Ranking:SetEnabled(value)
        UpdateEnabled()
        Options:Refresh()
    end)
    widgets.rankShare:SetPoint("TOPLEFT", x, y - 28)

    widgets.rankNotify = Theme:CreateCheckbox(panel, "OPT_RANK_NOTIFY", function()
        return ns.settings.ranking.notifyDeaths
    end, function(value)
        ns.settings.ranking.notifyDeaths = value
    end)
    widgets.rankNotify:SetPoint("TOPLEFT", x + 20, y - 54)
    dependents[#dependents + 1] = widgets.rankNotify

    widgets.rankNotifyLevels = Theme:CreateCheckbox(panel, "OPT_RANK_NOTIFY_LEVELS", function()
        return ns.settings.ranking.notifyLevels
    end, function(value)
        ns.settings.ranking.notifyLevels = value
    end)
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

    self.updateRanking = UpdateEnabled
    UpdateEnabled()
    status:Refresh()
end
