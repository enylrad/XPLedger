local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local KILL_WAIT = 1 -- seconds a fight waits for the experience of its last kill

--- Loads the addon with a player who is alive and doing nothing. Returns the state of the pet.
local function NewPetState()
    local state = suite.load().PetState
    state:Start()
    state:UpdateLife()
    return state
end

local function Die(state)
    game.player.dead = true
    return state:UpdateLife()
end

test("the most important thing that happens to the player wins", function()
    local state = NewPetState()
    equal((state:Resolve()), "idle")
    -- From the least to the most important: each one wins over all the ones before it.
    state.excited = true
    equal((state:Resolve()), "excited")
    state.resting = true
    equal((state:Resolve()), "rest")
    state.afk = true
    equal((state:Resolve()), "sleep")
    state.moving = true
    equal((state:Resolve()), "walk")
    state.riding = true
    equal((state:Resolve()), "ride")
    state.swimming = true
    equal((state:Resolve()), "swim")
    state.fishing = true
    equal((state:Resolve()), "fish")
    state:StartCombat()
    equal((state:Resolve()), "fight")
    state.breathless = true
    equal((state:Resolve()), "gasp")
    state.breathless = false
    state:React("wave")
    equal((state:Resolve()), "wave")
    equal((state:Resolve(true)), "fight", "under the reaction")
    Die(state)
    equal((state:Resolve()), "dead")
    state.demo = "party"
    equal((state:Resolve()), "party")
end)

test("it rides on whatever carries the player, and walks on foot", function()
    local state = NewPetState()
    for _, carrier in ipairs({ "mounted", "onTaxi", "flying" }) do
        game.player.moving, game.player[carrier] = true, true
        state:UpdateMovement()
        equal((state:Resolve()), "ride", carrier)
        game.player.moving = false
        state:UpdateMovement()
        equal((state:Resolve()), "ride", carrier .. " without moving")
        game.player.moving, game.player[carrier] = true, false
        state:UpdateMovement()
        equal((state:Resolve()), "walk", "after " .. carrier)
    end
    game.player.moving = false
    state:UpdateMovement()
    equal((state:Resolve()), "idle")
end)

test("it swims on the water and under it", function()
    local state = NewPetState()
    for _, place in ipairs({ "swimming", "submerged" }) do
        game.player[place] = true
        state:UpdateMovement()
        equal((state:Resolve()), "swim", place)
        game.player[place] = false
    end
    state:UpdateMovement()
    equal((state:Resolve()), "idle")
end)

test("it only gasps while the last seconds of air run out", function()
    local state = NewPetState()
    game.player.submerged = true
    for _, case in ipairs({
        { nil, "swim", "without a bar" },
        { { left = 60 }, "swim", "with plenty of air" },
        { { left = 20 }, "gasp", "with little air" },
        { { left = 0 }, "gasp", "without air" },
        { { left = 5, scale = 10 }, "swim", "while the air comes back" },
        { { left = 5, paused = 1 }, "swim", "while the bar stands still" },
    }) do
        game.player.breath = case[1]
        state:UpdateMovement()
        equal((state:Resolve()), case[2], case[3])
    end
end)

test("a game that does not tell how the player goes leaves it idle", function()
    _G.IsPlayerMoving, _G.IsMounted, _G.IsFlying, _G.UnitOnTaxi = nil, nil, nil, nil
    _G.IsSwimming, _G.IsSubmerged, _G.GetMirrorTimerInfo, _G.GetMirrorTimerProgress = nil, nil, nil, nil
    equal((NewPetState():Resolve()), "idle")
end)

test("a login in the middle of a fight starts fighting", function()
    game.player.inCombat = true
    equal((NewPetState():Resolve()), "fight")
end)

test("a reaction ends by itself", function()
    local state = NewPetState()
    equal(state:React("poke"), true)
    game.advance(1.1)
    equal(state:IsReacting("poke"), true)
    equal(state:IsReacting("wave"), false)
    game.advance(0.1)
    equal(state:IsReacting(), false)
    equal((state:Resolve()), "idle")
end)

--- Lets the time go by a frame at a time, as the game does.
local function Follow(state, seconds)
    for _ = 1, seconds * 20 do
        game.advance(0.05)
        state:UpdateJump()
    end
end

test("it jumps when the game says that the player is in the air, and lands with them", function()
    local state = NewPetState()
    state:PressJump()
    Follow(state, 0.1)
    equal((state:Resolve()), "idle", "not yet in the air")
    game.player.falling = true
    Follow(state, 3)
    equal((state:Resolve()), "jump", "as long as it takes")
    equal(state:IsInAir(), true)
    game.player.falling = false
    Follow(state, 0.1)
    equal(state:IsInAir(), false)
    equal((state:Resolve()), "jump", "on its feet")
    Follow(state, 0.5)
    equal((state:Resolve()), "idle")
end)

test("the key does nothing when the player does not jump", function()
    local state = NewPetState()
    state:PressJump()
    Follow(state, 1)
    equal((state:Resolve()), "idle", "stunned")
    game.player.falling = true
    Follow(state, 0.2)
    equal((state:Resolve()), "idle", "a bump, long after the key")
    state:PressJump()
    Follow(state, 0.1)
    equal((state:Resolve()), "idle", "already in the air")
end)

test("it falls without the key when the fall is long", function()
    local state = NewPetState()
    state:React("idleJuggle")
    game.player.falling = true
    Follow(state, 0.3)
    equal((state:Resolve()), "juggle")
    Follow(state, 0.3)
    equal((state:Resolve()), "jump")
end)

test("a fall waits for what the pet is doing", function()
    local state = NewPetState()
    state:React("poke")
    game.player.falling = true
    Follow(state, 1)
    equal((state:Resolve()), "happy")
    Follow(state, 0.5)
    equal((state:Resolve()), "jump")
end)

test("it does not jump on a mount or in the water, and falls into it without landing", function()
    for _, place in ipairs({ "mounted", "flying", "onTaxi", "swimming", "submerged" }) do
        local state = NewPetState()
        game.player[place], game.player.falling = true, true
        state:PressJump()
        Follow(state, 1)
        equal(state:IsReacting(), false, place)
        game.player[place] = false
        Follow(state, 0.1)
        equal(state:IsInAir(), true, place)
        game.player[place], game.player.falling = true, false
        Follow(state, 0.1)
        equal(state:IsReacting(), false, place)
        game.player[place] = false
    end
end)

test("a death in the air ends the jump", function()
    local state = NewPetState()
    game.player.falling = true
    Follow(state, 1)
    game.player.dead = true
    state:UpdateLife()
    Follow(state, 1)
    equal((state:Resolve()), "dead")
end)

test("a game that does not tell the fall jumps with the key for a while", function()
    _G.IsFalling = nil
    local state = NewPetState()
    Follow(state, 1)
    equal((state:Resolve()), "idle")
    state:PressJump()
    Follow(state, 0.7)
    equal(state:IsInAir(), true)
    Follow(state, 0.2)
    equal(state:IsInAir(), false)
    Follow(state, 0.4)
    equal((state:Resolve()), "idle")
end)

test("a reaction only gives way to one as important", function()
    local state = NewPetState()
    state:React("wave")
    equal(state:React("jump"), false)
    equal((state:Resolve()), "wave")
    equal(state:React("dance"), true, "as important")
    equal(state:React("party"), true, "more important")
    equal((state:Resolve()), "party")
    game.advance(6)
    equal(state:React("jump"), true, "once it is over")
end)

test("an idle gesture stops as soon as something happens", function()
    local state = NewPetState()
    state:React("idleJuggle")
    equal((state:Resolve()), "juggle")
    state:StartCombat()
    equal((state:Resolve()), "fight")
    equal(state:IsReacting(), false, "it does not go on after the fight")
end)

test("the apology after the rage goes on in an inn, and a fight ends it", function()
    local state = NewPetState()
    state:React("sorry")
    state.resting = true
    equal((state:Resolve()), "sorry")
    state:StartCombat()
    equal((state:Resolve()), "fight")
    equal(state:IsReacting(), false, "it does not go on after the fight")
end)

test("what the player asks for goes on when something happens", function()
    local state = NewPetState()
    state:React("eat")
    state.resting = true
    equal((state:Resolve()), "eat")
end)

test("the dead only react to coming back to life", function()
    local state = NewPetState()
    state:React("dance")
    local changed, moment = Die(state)
    equal({ changed, moment }, { true, "dead" })
    equal(state:IsReacting(), false, "the dance goes on")
    equal(state:React("wave"), false)
    equal(state:React("revive"), true)
end)

test("releasing the spirit is not another death, nor a return", function()
    local state = NewPetState()
    Die(state)
    equal(state:UpdateLife(), false, "nothing new")
    game.player.dead, game.player.ghost = false, true
    local changed, moment = state:UpdateLife()
    equal({ changed, moment }, { true, nil })
    equal((state:Resolve()), "ghost")
    game.player.ghost = false
    changed, moment = state:UpdateLife()
    equal({ changed, moment }, { true, "revive" })
    equal((state:Resolve()), "idle")
end)

test("a fight without a kill ends in relief, after a wait", function()
    local state = NewPetState()
    state:StartCombat()
    state:EndCombat()
    equal((state:Resolve()), "fight", "while it waits")
    equal(state:TakeOutcome(), nil, "before its time")
    game.advance(KILL_WAIT)
    equal(state:TakeOutcome(), "relief")
    equal(state:TakeOutcome(), nil, "told only once")
    equal((state:Resolve()), "idle")
end)

test("a fight with a kill ends in victory", function()
    local state = NewPetState()
    state:StartCombat()
    equal(state:AddKill(), nil, "the fight goes on")
    state:EndCombat()
    game.advance(KILL_WAIT)
    equal(state:TakeOutcome(), "victory")
end)

test("the kills of a fight do not count in the next one", function()
    local state = NewPetState()
    state:StartCombat()
    state:AddKill()
    state:EndCombat()
    state:StartCombat()
    state:EndCombat()
    game.advance(KILL_WAIT)
    equal(state:TakeOutcome(), "relief")
end)

test("the experience that arrives after the fight is a victory at once", function()
    local state = NewPetState()
    state:StartCombat()
    state:EndCombat()
    equal(state:AddKill(), "victory")
    equal(state:AddKill(), nil, "no fight waits for it")
    game.advance(KILL_WAIT)
    equal(state:TakeOutcome(), nil, "told only once")
end)

test("a kill that is told twice is one victory", function()
    local state = NewPetState()
    state:StartCombat()
    state:AddKill()
    state:EndCombat()
    equal(state:AddKill(), "victory", "its experience arrives after the fight")
    game.advance(KILL_WAIT)
    equal(state:TakeOutcome(), nil)
end)

test("a dead target is a victory without experience", function()
    local state = NewPetState()
    game.target = { dead = true }
    state:StartCombat()
    state:EndCombat()
    game.advance(KILL_WAIT)
    equal(state:TakeOutcome(), "victory")
end)

test("a fight that ends in death has no outcome", function()
    local state = NewPetState()
    state:StartCombat()
    state:AddKill()
    -- The end of the fight may be told before the death.
    game.player.dead = true
    state:EndCombat()
    game.advance(KILL_WAIT)
    equal(state:TakeOutcome(), nil)
end)

test("little health is panic only while the fight lasts", function()
    local state = NewPetState()
    game.player.health = 29
    state:UpdateHealth()
    equal((state:Resolve()), "idle")
    state:StartCombat()
    state:UpdateHealth()
    equal((state:Resolve()), "panic")
    game.player.health = 30
    state:UpdateHealth()
    equal((state:Resolve()), "fight")
    game.player.health = 29
    state:UpdateHealth()
    state:EndCombat()
    equal((state:Resolve()), "fight", "while it waits for its outcome")
end)

test("a health that the game hides is no panic", function()
    game.player.health = 1
    _G.issecretvalue = function(value)
        return value == game.player.health
    end
    local state = NewPetState()
    state:StartCombat()
    state:UpdateHealth()
    equal((state:Resolve()), "fight")
end)
