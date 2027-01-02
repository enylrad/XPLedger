--[[----------------------------------------------------------------------------
    XPLedger - Options: the main page
    What is in it, one table for each section. What a line can say is in
    UI\Options.lua, which makes the page.
------------------------------------------------------------------------------]]

local _, ns = ...

local Options = ns.Options
local Theme = ns.Theme
local L = ns.L

local function FormatMinutes(minutes)
    return L["MINUTES_VALUE"]:format(minutes)
end

local function ChangeLanguage(locale)
    ns.Preferences:Set("locale", locale)
    ns:SetLocale(locale)
    Options:OfferReload()
end

local function ChangeStyle(style)
    ns.Preferences:Set("style", style)
    -- Template based frames cannot be reskinned live: offer a reload.
    Theme:Confirm(L["OPT_STYLE_RELOAD"], ReloadUI)
end

--- A summary on the screen changes its size right away, to see the result.
local function ResizeSummary(scale)
    ns.Preferences:Set("levelUpScale", scale)
    local summary = _G.XPLedgerLevelUpFrame
    if summary and summary:IsShown() then
        summary:SetScale(scale)
    end
end

Options.MAIN_SECTIONS = {
    {
        title = "OPT_SECTION_GENERAL",
        hasVersion = true,
        help = "OPTIONS_SUBTITLE",
        { path = "locale", text = "OPT_LANGUAGE", prefix = "LANGUAGE_", change = ChangeLanguage },
        { path = "style", text = "OPT_STYLE", prefix = "STYLE_", change = ChangeStyle },
        { path = "rateWindow", text = "OPT_RATE_WINDOW", help = "OPT_RATE_WINDOW_DESC", describe = FormatMinutes },
        { path = "afkThreshold", text = "OPT_AFK", help = "OPT_AFK_DESC", describe = FormatMinutes },
        { path = "silentPlayed", text = "OPT_PLAYED_SILENT", fullText = "OPT_PLAYED_SILENT_FULL" },
    },
    {
        title = "OPT_SECTION_LAUNCHER",
        {
            path = "launcher.shown",
            text = "OPT_LAUNCHER_SHOW",
            change = function(isShown)
                ns.Launcher:SetShown(isShown)
            end,
        },
        {
            path = "launcher.locked",
            text = "OPT_LAUNCHER_LOCK",
            change = function(isLocked)
                ns.Launcher:SetLocked(isLocked)
            end,
        },
        { path = "launcher.perCharacter", text = "OPT_LAUNCHER_PER_CHAR" },
        { path = "launcher.textMode", text = "OPT_LAUNCHER_TEXT", prefix = "TEXT_MODE_" },
        { path = "launcher.scale", text = "OPT_LAUNCHER_SCALE", isPercent = true },
        { path = "launcher.alpha", text = "OPT_LAUNCHER_ALPHA", isPercent = true },
        {
            text = "OPT_RESET_POSITION",
            button = "OPT_RESET_POSITION_BUTTON",
            click = function()
                ns.Launcher:ResetPosition()
            end,
        },
    },
    {
        title = "OPT_SECTION_LEVELUP",
        { path = "dingSummary", text = "OPT_DING_SUMMARY", fullText = "OPT_DING_SUMMARY_FULL" },
        {
            -- It only pops up on its own in WoW Forever, but /xpl levelup demo shows it in every client.
            path = "levelUpSplash",
            text = "OPT_LEVELUP_SPLASH",
            fullText = "OPT_LEVELUP_SPLASH_FULL",
            help = ns.Compat.flavor ~= "forever" and "OPT_LEVELUP_FOREVER_ONLY" or nil,
        },
        { path = "levelUpParts.portrait", text = "OPT_LEVELUP_PORTRAIT", parent = "levelUpSplash" },
        { path = "levelUpParts.stats", text = "OPT_LEVELUP_STATS", parent = "levelUpSplash" },
        { path = "levelUpParts.spells", text = "OPT_LEVELUP_SPELLS", parent = "levelUpSplash" },
        { path = "levelUpParts.zones", text = "OPT_LEVELUP_ZONES", parent = "levelUpSplash" },
        {
            path = "levelUpScale",
            text = "OPT_LEVELUP_SCALE",
            isPercent = true,
            parent = "levelUpSplash",
            change = ResizeSummary,
        },
    },
    {
        title = "OPT_SECTION_ALERTS",
        { path = "alerts.rested", text = "OPT_ALERT_RESTED", fullText = "OPT_ALERT_RESTED_FULL" },
        { path = "alerts.goals", text = "OPT_ALERT_GOALS", help = "OPT_GOALS_DESC" },
        { path = "alerts.records", text = "OPT_ALERT_RECORDS" },
        { path = "alerts.milestones", text = "OPT_ALERT_MILESTONES" },
        { path = "alerts.sound", text = "OPT_ALERT_SOUND", fullText = "OPT_ALERT_SOUND_FULL" },
        { path = "sessionSummary", text = "OPT_SESSION_SUMMARY", fullText = "OPT_SESSION_SUMMARY_FULL" },
    },
    {
        title = "OPT_SECTION_RANKING",
        {
            path = "ranking.enabled",
            text = "OPT_RANK_SHARE",
            fullText = "OPT_RANK_SHARE_FULL",
            help = "OPT_RANK_DESC",
            change = function(isEnabled)
                ns.Ranking:SetEnabled(isEnabled)
            end,
        },
        { path = "ranking.notifyDeaths", text = "OPT_RANK_NOTIFY", parent = "ranking.enabled" },
        {
            path = "ranking.notifyLevels",
            text = "OPT_RANK_NOTIFY_LEVELS",
            fullText = "OPT_RANK_NOTIFY_LEVELS_FULL",
            parent = "ranking.enabled",
        },
        {
            text = "OPT_RANK_STATUS",
            count = function()
                return ns.Ranking:CountPeers()
            end,
            button = "OPT_RANK_OPEN",
            parent = "ranking.enabled",
            click = function()
                ns.MainPanel:Show("friends")
            end,
        },
    },
    {
        title = "OPT_SECTION_DATA",
        {
            text = "OPT_RESET_CHAR",
            button = "OPT_RESET_CHAR_BUTTON",
            click = function()
                Theme:Confirm(L["OPT_RESET_CHAR_CONFIRM"], function()
                    ns.Database:ResetCharacter(ns.charKey)
                end)
            end,
        },
        {
            text = "OPT_DATA_INFO",
            count = function()
                return ns.Database:CountCharacters()
            end,
            button = "OPT_RESET_ALL",
            click = function()
                Theme:Confirm(L["OPT_RESET_ALL_CONFIRM"], function()
                    ns.Database:ResetAll()
                end)
            end,
        },
    },
}
