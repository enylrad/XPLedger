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
    state.running = true
    equal((state:Resolve()), "run")
    state.stealthed = true
    equal((state:Resolve()), "dash")
    state.riding = true
    equal((state:Resolve()), "ride")
    state.swimming = true
    equal((state:Resolve()), "swim")
    state.diving = true
    equal((state:Resolve()), "dive")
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

test("it runs when something makes the player faster on foot, and the more the faster", function()
    local state = NewPetState()
    game.player.moving = true
    for _, case in ipairs({
        { 2.5, "walk", 0, "walking on purpose" },
        { 7, "walk", 0, "on foot" },
        { 8, "walk", 0, "with a little help" },
        { 9.1, "run", 0.125, "as a cheetah" },
        { 11.2, "run", 0.5, "as fast as a mount" },
        { 14, "run", 1, "twice as fast" },
        { 30, "run", 1, "faster than anything" },
    }) do
        game.player.speed = case[1]
        state:UpdateMovement()
        equal((state:Resolve()), case[2], case[4])
        equal(math.floor(state.rush * 1000 + 0.5) / 1000, case[3], case[4])
    end
    game.player.mounted = true
    state:UpdateMovement()
    equal((state:Resolve()), "ride")
    game.player.mounted, game.player.moving = false, false
    state:UpdateMovement()
    equal((state:Resolve()), "idle")
end)

test("it walks when the game does not tell the speed", function()
    game.player.moving, game.player.speed = true, 14
    _G.issecretvalue = function(value)
        return value == game.player.speed
    end
    local state = NewPetState()
    state:UpdateMovement()
    equal((state:Resolve()), "walk", "hidden")
    _G.issecretvalue, _G.GetUnitSpeed = nil, nil
    state:UpdateMovement()
    equal((state:Resolve()), "walk", "without the function")
end)

test("it hides with the player in stealth, and waits hidden when they stop", function()
    local state = NewPetState()
    local function Look(expected, what)
        state:UpdateMovement()
        equal((state:Resolve()), expected, what)
    end
    game.player.stealthed, game.player.moving = true, true
    Look("sneak", "on the way")
    game.player.speed = 14
    Look("dash", "faster than usual")
    equal(state.rush, 1)
    game.player.speed = 8
    Look("sneak", "with a little help")
    game.player.moving = false
    Look("hide", "still")
    state.afk, state.resting, state.excited = true, true, true
    Look("hide", "away, in an inn")
    state:StartCombat()
    Look("fight", "in a fight")
    state.inCombat = false
    game.player.swimming = true
    Look("swim", "in the water")
    game.player.swimming, game.player.stealthed = false, false
    Look("sleep", "out of stealth")
end)

test("it jumps without coming out when the player jumps in stealth", function()
    local state = NewPetState()
    game.player.stealthed = true
    state:UpdateMovement()
    game.player.falling = true
    state:PressJump()
    equal(state:UpdateJump(), true)
    equal((state:Resolve()), "leap")
    game.advance(20)
    equal(state:UpdateJump(), false)
    equal((state:Resolve()), "leap", "as long as it takes")
    game.player.falling = false
    state:UpdateJump()
    game.advance(0.4)
    equal((state:Resolve()), "leap", "what covers it still falls")
    game.advance(0.1)
    equal((state:Resolve()), "hide")
end)

test("it falls without coming out when the player falls in stealth", function()
    local state = NewPetState()
    game.player.stealthed, game.player.falling = true, true
    state:UpdateMovement()
    state:UpdateJump()
    equal((state:Resolve()), "hide", "a bump of the path")
    game.advance(0.5)
    state:UpdateJump()
    equal((state:Resolve()), "leap")
end)

test("it does not dance in stealth", function()
    local state = NewPetState()
    game.player.stealthed = true
    equal(state:Dance(), false)
    equal((state:Resolve()), "hide")
end)

test("the stealth ends a dance", function()
    local state = NewPetState()
    state:Dance()
    equal((state:Resolve()), "dance")
    game.player.stealthed = true
    state:UpdateMovement()
    game.player.stealthed = false
    state:UpdateMovement()
    equal((state:Resolve()), "idle")
end)

test("it does not hide when the game does not tell the stealth", function()
    _G.IsStealthed = nil
    local state = NewPetState()
    game.player.moving = true
    state:UpdateMovement()
    equal((state:Resolve()), "walk")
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

test("it dives while the air runs out, and gasps with the last quarter, however long it lasts", function()
    for _, whole in ipairs({ 60, 180 }) do
        local state = NewPetState()
        game.player.submerged = true
        for _, case in ipairs({
            { nil, "swim", "without a bar" },
            { 1, "swim", "full" },
            { 0.99, "dive", "once it goes down" },
            { 0.3, "dive", "with enough" },
            { 0.3, "dive", "while the bar stands still, with enough" },
            { 0.25, "gasp", "the last quarter" },
            { 0.1, "gasp", "with little" },
            { 0.1, "gasp", "while the bar stands still" },
            { 0, "gasp", "at the end" },
            { 0, "gasp", "while the player drowns" },
            { 0.1, "swim", "while it comes back" },
            { 0.2, "swim", "while it still comes back" },
            { 0.15, "gasp", "down again" },
            { 0.9, "swim", "up again" },
            { 0.8, "dive", "down again, with enough" },
            { nil, "swim", "once the bar is gone" },
        }) do
            game.player.breath = case[1] and { left = case[1] * whole, whole = whole }
            state:UpdateMovement()
            equal((state:Resolve()), case[2], case[3])
        end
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
    equal(state:React("yawn"), true, "as important")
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

test("the rage lasts as long as the one of its species", function()
    local state = NewPetState()
    equal(state:React("rage", 5), true)
    game.advance(4)
    equal((state:Resolve()), "rage")
    game.advance(1)
    equal((state:Resolve()), "idle")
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

test("the kitten hides in its box while the clicks go on, and comes out as if nothing had happened", function()
    local state = NewPetState()
    equal({ state:React("box") }, { true })
    game.advance(5)
    equal({ state:React("box") }, { true, true }, "it only stays longer")
    game.advance(5)
    equal((state:Resolve()), "box")
    game.advance(1)
    equal((state:Resolve()), "hop")
    game.advance(0.67)
    equal((state:Resolve()), "groom")
    game.advance(3)
    equal((state:Resolve()), "idle")
end)

test("a fight takes the kitten out of its box at once", function()
    local state = NewPetState()
    state:React("box")
    state:StartCombat()
    equal((state:Resolve()), "fight")
    equal(state:IsReacting(), false, "nothing of it is left")
end)

test("the shadow of the kitten is only seen while it sleeps", function()
    local state = NewPetState()
    state.afk = true
    state:React("sleepShadow")
    equal((state:Resolve()), "shadow")
    state.afk = false
    equal((state:Resolve()), "idle")
end)

test("what the player asks for goes on when something happens", function()
    local state = NewPetState()
    state:React("eat")
    state.resting = true
    equal((state:Resolve()), "eat")
end)

test("it dances until the player does something else", function()
    for _, case in ipairs({
        {
            "walks",
            function()
                game.player.moving = true
            end,
        },
        {
            "rides",
            function()
                game.player.mounted = true
            end,
        },
        {
            "swims",
            function()
                game.player.swimming = true
            end,
        },
        {
            "fights",
            function(state)
                state:StartCombat()
                state:EndCombat()
                state:TakeOutcome()
            end,
        },
        {
            "fishes",
            function(state)
                state:SetFishing(true)
                state:SetFishing(false)
            end,
        },
        {
            "jumps",
            function(state)
                state:React("jump")
                state:StopReaction()
            end,
        },
        {
            "sleeps",
            function(state)
                state:React("nap")
                state:StopReaction()
            end,
        },
    }) do
        local what, happen = case[1], case[2]
        local state = NewPetState()
        equal(state:Dance(), true)
        game.advance(600)
        state:UpdateMovement()
        equal((state:Resolve()), "dance", "for as long as it takes")
        happen(state)
        state:UpdateMovement()
        game.player.moving, game.player.mounted, game.player.swimming = false, false, false
        game.advance(2)
        state:TakeOutcome()
        state:UpdateMovement()
        equal((state:Resolve()), "idle", what)
    end
end)

test("a dance goes on after a greeting, and takes its place when it comes later", function()
    local state = NewPetState()
    state:Dance()
    state:React("wave")
    equal((state:Resolve()), "wave")
    game.advance(3)
    equal((state:Resolve()), "dance")
    state:React("wave")
    state:Dance()
    equal((state:Resolve()), "dance")
    state:React("party")
    state:Dance()
    equal((state:Resolve()), "party", "more important")
end)

test("it does not dance when the player cannot", function()
    for _, field in ipairs({ "moving", "mounted", "swimming" }) do
        local state = NewPetState()
        game.player[field] = true
        equal(state:Dance(), false, field)
        game.player[field] = false
    end
    local state = NewPetState()
    state:StartCombat()
    equal(state:Dance(), false, "in a fight")
end)

test("a boss is celebrated instead of the end of its fight", function()
    for _, isFightOver in ipairs({ false, true }) do
        local state = NewPetState()
        state:StartCombat()
        if isFightOver then
            state:EndCombat()
        end
        equal(state:BeatBoss(), true)
        equal((state:Resolve()), "boss")
        if not isFightOver then
            state:EndCombat()
        end
        game.advance(1)
        local outcome = state:TakeOutcome()
        equal(outcome ~= "relief", true)
        equal(outcome ~= nil and state:React(outcome), false)
        equal((state:Resolve()), "boss")
        game.advance(3)
        equal((state:Resolve()), "idle")
    end
end)

test("a level gained with a boss is what counts", function()
    local state = NewPetState()
    state:React("happy")
    equal(state:BeatBoss(), false)
    equal((state:Resolve()), "happy")
end)

test("the dead only react to coming back to life", function()
    local state = NewPetState()
    state:Dance()
    state:React("wave")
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
