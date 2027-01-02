--[[----------------------------------------------------------------------------
    XPLedger - What the pet hides (developer tool, never packaged)
    /xpl secret
    The kitten lets see what it really is only with luck (SECRETS in
    UI/Pet/Situation.lua), and the demo does not show it. This shows it at
    once: the sneeze while nothing happens, and the shadow while it sleeps.
------------------------------------------------------------------------------]]

local _, ns = ...

local PetState = ns.PetState

function ns.commands.secret()
    ns.Pet:React(PetState:Resolve(true) == "sleep" and "sleepShadow" or "idleSneeze")
end
