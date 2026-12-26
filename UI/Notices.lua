--[[----------------------------------------------------------------------------
    XPLedger - Notices
    Shows in the middle of the screen, or through the pet, what Core/ tells:

      XPL_ALERT          message                a goal, a record, the rested pool
      XPL_FRIEND_NOTICE  event, name, value     a friend of the ranking died
                                                ("frienddeath", deaths) or leveled
                                                up ("friendlevel", level)
------------------------------------------------------------------------------]]

local _, ns = ...

local Notices = ns:NewModule("Notices")

local FALLBACK_COLOR = { 1, 0.82, 0 } -- the gold of the texts of the game

local FRIEND_TEXTS = {
    frienddeath = "RANK_FRIEND_DIED",
    friendlevel = "RANK_FRIEND_LEVEL",
}

local function ShowOnScreen(message)
    if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo and ChatTypeInfo.RAID_WARNING then
        RaidNotice_AddMessage(RaidWarningFrame, message, ChatTypeInfo.RAID_WARNING)
    elseif UIErrorsFrame then
        UIErrorsFrame:AddMessage(message, unpack(FALLBACK_COLOR))
    end
end

local function PlayAlertSound()
    if ns.settings.alerts.sound and PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then
        PlaySound(SOUNDKIT.RAID_WARNING)
    end
end

function Notices:OnInitialize()
    ns:RegisterMessage("XPL_ALERT", function(_, message)
        ShowOnScreen(message)
        PlayAlertSound()
    end)
    -- The pet tells it when it is shown. It is never written in the chat.
    ns:RegisterMessage("XPL_FRIEND_NOTICE", function(_, event, name, value)
        if not ns.Pet:SayFriend(event, name, value) then
            ShowOnScreen(ns.L[FRIEND_TEXTS[event]]:format(name, value))
        end
        PlayAlertSound()
    end)
end
