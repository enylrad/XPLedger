--[[----------------------------------------------------------------------------
    XPLedger - Preferences
    What the player can choose: which values each preference takes, the one it
    has until somebody changes it, and the only way to change it.

    They are saved in XPLedgerDB.settings. A path names each one: "style", or
    "pet.scale" for the ones that belong to a part of the addon. To read one,
    ns.settings.pet.scale is enough, and makes no garbage.

    The same table holds what the addon remembers by itself, such as positions,
    goals and the open tab: that is in Core\Database.lua, and not a preference.
------------------------------------------------------------------------------]]

local _, ns = ...

local Preferences = ns:NewModule("Preferences")
Preferences.isEssential = true -- every other module reads them

-- The sliders save a multiple of their step, which is not exact: 24 steps of 0.05 are a bit more than 1.2.
local ROUNDING_ERROR = 1e-6

-- A preference with `min`, `max` and `step` is a number, one with `choices` is one of them, in the order the player
-- sees them, and any other one is yes or no.
local PREFERENCES = {
    ["locale"] = { default = "auto", choices = ns.AVAILABLE_LOCALES },
    ["style"] = { default = "blizzard", choices = { "blizzard", "minimal" } }, -- the skins, see UI\Theme.lua
    ["rateWindow"] = { default = 15, min = 5, max = 60, step = 5 }, -- minutes used by the rolling XP/hour rate
    ["afkThreshold"] = { default = 5, min = 1, max = 30, step = 1 }, -- minutes without XP until time stops counting
    ["dingSummary"] = { default = true },
    ["silentPlayed"] = { default = true },
    ["sessionSummary"] = { default = true },
    ["debugLog"] = { default = false }, -- see Core\Trace.lua

    -- The level up summary in the middle of the screen (Forever).
    ["levelUpSplash"] = { default = true },
    ["levelUpScale"] = { default = 1, min = 0.6, max = 1.2, step = 0.05 },
    ["levelUpParts.portrait"] = { default = true },
    ["levelUpParts.stats"] = { default = true },
    ["levelUpParts.spells"] = { default = true },
    ["levelUpParts.zones"] = { default = true },

    ["alerts.rested"] = { default = true }, -- the rested pool ran out
    ["alerts.goals"] = { default = true }, -- level or session goal reached
    ["alerts.milestones"] = { default = true }, -- every 10 levels
    ["alerts.sound"] = { default = true },

    ["bar.shown"] = { default = true },
    ["bar.locked"] = { default = false }, -- this and the next one are also for the pet, which stands on it
    ["bar.perCharacter"] = { default = false }, -- each character has its own position
    ["bar.scale"] = { default = 1, min = 0.6, max = 2, step = 0.05 },
    ["bar.alpha"] = { default = 1, min = 0.2, max = 1, step = 0.05 },

    ["pet.enabled"] = { default = false },
    ["pet.scale"] = { default = 2, min = 1, max = 4, step = 0.5 }, -- screen pixels per sprite pixel
    ["pet.showAtMaxLevel"] = { default = true }, -- keep the pet at the level cap (the bar hides)
    ["pet.species"] = { default = "murloc", choices = { "murloc", "void", "kitten" } }, -- as in UI\Pet\Sprite.lua
    ["pet.cheer"] = { default = false }, -- says a cheering line now and then
    ["pet.cheerSeconds"] = { -- time between cheers
        default = 300,
        choices = { 20, 30, 45, 60, 120, 180, 300, 600, 900, 1200, 1800 },
    },
    ["pet.locale"] = { default = "auto", choices = ns.AVAILABLE_LOCALES }, -- "auto" is the one of the addon
    ["pet.harsh"] = { default = false }, -- "unfiltered" voice of the species that have one (Nihil): harsher lines
    ["pet.deathCount"] = { default = true }, -- says how many times the character has died, on each death

    ["ranking.enabled"] = { -- share progress with Battle.net friends; shows the Friends tab
        default = false,
        isConsent = true, -- only the player says yes to it: it is not copied
    },
    ["ranking.notifyDeaths"] = { default = true }, -- tell when a friend who shares dies
    ["ranking.notifyLevels"] = { default = true }, -- tell when a friend who shares levels up
}

for path, preference in pairs(PREFERENCES) do
    local section, key = path:match("^(%w+)%.(%w+)$")
    preference.section, preference.key = section, key or path
end

--- The preference of a path. Asking for one that is not there is an error: nobody would read it.
local function Find(path)
    return PREFERENCES[path] or error("unknown preference: " .. tostring(path), 3)
end

--- The saved table that holds a preference, which is created if it is missing or damaged.
local function GetSavedTable(preference)
    local section = preference.section
    if not section then
        return ns.settings
    end
    if type(ns.settings[section]) ~= "table" then
        ns.settings[section] = {}
    end
    return ns.settings[section]
end

local function IsChoice(choices, value)
    for _, choice in ipairs(choices) do
        if choice == value then
            return true
        end
    end
    return false
end

local function IsValid(preference, value)
    if preference.choices then
        return IsChoice(preference.choices, value)
    elseif preference.step then
        return type(value) == "number"
            and value >= preference.min - ROUNDING_ERROR
            and value <= preference.max + ROUNDING_ERROR
    end
    return type(value) == "boolean"
end

--------------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------------

--- What the player chose, or the default.
--- @param path string such as "pet.scale"
function Preferences:Get(path)
    local preference = Find(path)
    return GetSavedTable(preference)[preference.key]
end

function Preferences:GetDefault(path)
    return Find(path).default
end

--- The lowest and the highest value of a number, and the step between two of them.
--- @return number min, number max, number step
function Preferences:GetRange(path)
    local preference = Find(path)
    return preference.min, preference.max, preference.step
end

--- The values to choose from, in the order the player sees them. The list is not a copy: it is only read.
function Preferences:GetChoices(path)
    return Find(path).choices
end

--- Saves what the player chose and tells it, unless it is what was there or a value the preference does not take.
function Preferences:Set(path, value)
    local preference = Find(path)
    local saved = GetSavedTable(preference)
    if saved[preference.key] ~= value and IsValid(preference, value) then
        saved[preference.key] = value
        ns:SendMessage(ns.MESSAGES.SETTINGS_CHANGED)
    end
end

--- A copy of everything the player chose, in the shape of XPLedgerDB.settings, except what is a consent.
function Preferences:Copy()
    local copy = {}
    for path, preference in pairs(PREFERENCES) do
        if not preference.isConsent then
            local section = copy
            if preference.section then
                copy[preference.section] = copy[preference.section] or {}
                section = copy[preference.section]
            end
            section[preference.key] = self:Get(path)
        end
    end
    return copy
end

--- Saves the values of a copy that the preferences take, and tells it once.
function Preferences:Replace(copy)
    for _, preference in pairs(PREFERENCES) do
        local section = copy
        if preference.section then
            section = type(copy[preference.section]) == "table" and copy[preference.section] or {}
        end
        local value = section[preference.key]
        if not preference.isConsent and IsValid(preference, value) then
            GetSavedTable(preference)[preference.key] = value
        end
    end
    ns:SendMessage(ns.MESSAGES.SETTINGS_CHANGED)
end

--------------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------------

--- Gives its default to every preference that is not saved yet, or whose value is damaged.
function Preferences:OnInitialize()
    for _, preference in pairs(PREFERENCES) do
        local saved = GetSavedTable(preference)
        if not IsValid(preference, saved[preference.key]) then
            saved[preference.key] = preference.default
        end
    end
    ns:SetLocale(ns.settings.locale)
end
