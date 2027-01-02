-- luacheck configuration: https://luacheck.readthedocs.io/en/stable/config.html
-- Run it with tools/bin/luacheck.exe (installed by tools/setup.ps1) or `npm run lint`.
std = "lua51"
max_line_length = 120

-- The vendored libraries are not ours to change, and a worktree of Claude Code is another copy of the repository.
exclude_files = { "Libs/", ".claude/worktrees/", ".release/", "node_modules/" }

ignore = {
    -- A method that does not use its object still takes it, so that it is called like the others.
    "212/self",
    -- A widget gets its methods inside the skin method that builds it, so its `self` hides the skin's on purpose.
    "432/self",
}

-- Globals the addon defines or changes: the slash command, the entry points the TOC names
-- (AddonCompartmentFunc...) and the tables of the game it adds entries to.
globals = {
    "SLASH_LEVELKIN1",
    "SLASH_LEVELKIN2",
    "SLASH_LEVELKIN3",
    "SlashCmdList",
    "StaticPopupDialogs",
    "UISpecialFrames",
    "Levelkin_OnAddonCompartmentClick",
    "Levelkin_OnAddonCompartmentEnter",
    "Levelkin_OnAddonCompartmentLeave",
}

-- What the addon reads from the game. A name that is not here is a typo or a global by accident: add an API to
-- this list in the commit that starts using it, in alphabetical order.
read_globals = {
    "BNGetInfo", "BNGetNumFriends", "BackdropTemplateMixin", "BreakUpLargeNumbers",
    "ButtonFrameTemplate_HideButtonBar", "ButtonFrameTemplate_HidePortrait", "CUSTOM_CLASS_COLORS", "C_AddOns",
    "C_BattleNet", "C_ChatInfo", "C_CurrencyInfo", "C_EncodingUtil", "C_EventUtils", "C_LFGList", "C_Map", "C_PetBattles",
    "C_PlayerInfo", "C_QuestLog", "C_Spell", "C_SpellBook", "C_Texture", "C_Timer", "C_TooltipInfo", "C_Trainer",
    "C_XMLUtil", "ChatFontNormal", "Constants", "CreateColor", "CreateFrame",
    "CreateSettingsButtonInitializer", "CreateSettingsListSectionHeaderInitializer", "DEFAULT_CHAT_FRAME", "DoEmote",
    "EditModeManagerFrame", "Enum", "EventRegistry", "GameFontHighlightSmall", "GameLimitedMode_IsActive",
    "GameTooltip", "GameTooltip_InsertFrame", "GetAddOnMemoryUsage", "GetBuildInfo", "GetCursorPosition", "GetInstanceInfo", "GetLocale",
    "GetMaxLevelForPlayerExpansion", "GetMaxPlayerLevel", "GetMirrorTimerInfo", "GetMirrorTimerProgress",
    "GetNormalizedRealmName", "GetNumQuestLogEntries",
    "GetNumTrainerServices", "GetQuestLogRewardXP", "GetQuestLogSelection", "GetQuestLogTitle", "GetRealZoneText",
    "GetRealmName", "GetRestrictedAccountData", "GetServerTime", "GetSpellInfo", "GetStatistic", "GetTime",
    "GetTrainerServiceCost", "GetTrainerServiceInfo", "GetTrainerServiceLevelReq", "GetTrainerServiceTypeFilter",
    "GetUnitSpeed", "GetXPExhaustion", "InCombatLockdown", "IsFalling", "IsFishingLoot", "IsFlying", "IsInInstance", "IsMounted",
    "IsPlayerMoving", "IsResting", "IsSpellKnown", "IsStealthed", "IsSubmerged", "IsSwimming",
    "IsTradeskillTrainer", "IsTrainerServiceLearnSpell", "IsXPUserDisabled", "JumpOrAscendStart", "MAX_PLAYER_LEVEL",
    "MinimalSliderWithSteppersMixin", "Mixin", "NO", "NUM_CHAT_WINDOWS", "PanelTemplates_DeselectTab",
    "PanelTemplates_SelectTab", "PanelTemplates_TabResize", "PlaySound", "RAID_CLASS_COLORS", "ReloadUI",
    "RequestTimePlayed", "SOUNDKIT", "STANDARD_TEXT_FONT", "SelectQuestLogEntry",
    "SetPortraitTexture", "SetTrainerServiceTypeFilter", "Settings", "SettingsPanel", "StaticPopup_Hide",
    "StaticPopup_Show", "TOOLTIP_DEFAULT_COLOR",
    "UIParent", "UnitAffectingCombat", "UnitCanAttack", "UnitCharacterPoints", "UnitClass",
    "UnitExists", "UnitFactionGroup", "UnitGUID", "UnitHealth", "UnitHealthMax", "UnitIsAFK", "UnitIsDead",
    "UnitIsGhost", "UnitLevel", "UnitName", "UnitOnTaxi", "UnitPowerMax", "UnitPowerType", "UnitRace", "UnitStat", "UnitXP",
    "UnitXPMax", "UpdateAddOnMemoryUsage", "WOW_PROJECT_CLASSIC", "WOW_PROJECT_ID", "WOW_PROJECT_MAINLINE", "WorldFrame", "YES", "date",
    "geterrorhandler", "hooksecurefunc", "strtrim", "time", "tinsert", "wipe",
}

-- Translated texts are one string per line, however long.
files["Locales/"] = { max_line_length = false }
