--[[----------------------------------------------------------------------------
    Levelkin - Pet: the rage of the kitten
    It hisses, is crushed into a ball of sand, and the ball opens into an
    hourglass. When its sand runs out it breaks, and a dragon of sand breathes
    fire twice and falls apart. A whirlwind takes the sand away and leaves the
    kitten, which shakes itself and goes on as if nothing had happened.
    UI\Pet\Rage.lua says when, and what a rage has to have.
------------------------------------------------------------------------------]]

local _, ns = ...

local PetSandRage = {}
ns.PetSandRage = PetSandRage

local PetGiant = ns.PetGiant
local PetSprite = ns.PetSprite
local Shake = PetSprite.Shake

-- When each part ends, in seconds from the beginning.
local HISS_ENDS = 1.1
local PULL_ENDS = 1.6
local BALL_ENDS = 2.45
local GLASS_ENDS = 4.45
local DRAGON_ENDS = GLASS_ENDS + PetGiant.DRAGON.frames / PetGiant.FORM_FPS
local HEAP_ENDS = DRAGON_ENDS + 0.35
local WIND_ENDS = DRAGON_ENDS + 1.6
local COLORS_END = DRAGON_ENDS + 2.15
local LASTS = DRAGON_ENDS + 2.7

-- Positions and sizes are in pixels of the pet, and the parts of a moment from 0 to 1.
local CORE = 14 -- how high the middle of the ball is
local RISING = 40 -- grains each second that the ground has lost at the end of the hiss
local HOP, HOP_LASTS = 4, 0.2
local HISS_SHAKES_FROM = 0.6
local PULL_LOSES, PULL_EASE, PULL_WIDENS, PULL_SHAKE = 0.85, 2.2, 0.15, 1.4

-- The ball grows in its first drawings, and then turns faster and faster until it is pressed down.
local BALL_GROWS = { 0.07, 0.14 } -- until when its first drawings are seen
local BALL_TURNS = 4 -- drawings of a turn
local BALL_FPS, BALL_SPEEDS_UP = 15, 1.5
local BALL_BEAT, BALL_BEAT_SPEED = 0.04, 22
local BALL_SHAKES_FROM = 0.45
local BALL_PRESSED_FROM, BALL_PRESS = 0.8, 1.3

-- The hourglass opens, and it swells before it breaks.
local GLASS_OPENS = 0.16 -- seconds
local GLASS_SWELLS_FROM, GLASS_SWELL = 0.9, 1.6
local GLASS_SHAKES = { 0.4, 0.66 } -- from when it shakes, and from when it shakes more

local FIRE_SHAKE = 1.2
local HEAP_SHAKES_FROM = 0.15 -- seconds

-- In the whirlwind, which is whole and begins to leave at these parts of its time.
local WIND_WHOLE, WIND_LEAVES = 0.3, 0.72
local KITTEN_GROWS_FROM, KITTEN_GROWS = 0.15, 0.6
local GROWING = 6 -- drawings of the kitten of sand until it is whole. The others get its colors
local HEAP_LOWERS = 3.4 -- how soon the heap goes away

local DRAGON_TALL = 76 / PetSprite.SIZE -- up to the tips of its wings

local function Blend(from, to, part)
    return from + (to - from) * part
end

--- How much of the way from `start` to the end of a moment has gone.
local function GetPartFrom(start, part)
    return math.max(0, part - start) / (1 - start)
end

--------------------------------------------------------------------------------
-- How each moment is drawn: `since` are its seconds, and `part` how much of it has gone. They return what Play does.
--------------------------------------------------------------------------------

local function DrawHiss(rage, since, part)
    rage.specks:SetStream("rise", RISING * part)
    local hop = math.sin(math.min(1, since / HOP_LASTS) * math.pi) * HOP
    return 1, part > HISS_SHAKES_FROM and Shake(1) or 0, 1, hop
end

local function DrawPull(_, _, part)
    local size = 1 - PULL_LOSES * part ^ PULL_EASE
    return size, Shake(PULL_SHAKE), 1, CORE * (1 - size), math.sin(part * math.pi) * PULL_WIDENS
end

local function DrawBall(rage, since, part)
    local drawing = #BALL_GROWS + math.floor((since + since * since * BALL_SPEEDS_UP) * BALL_FPS) % BALL_TURNS
    for i, untilTime in ipairs(BALL_GROWS) do
        if since < untilTime then
            drawing = i - 1
            break
        end
    end
    local size = 1 + math.sin(since * BALL_BEAT_SPEED) * BALL_BEAT
    if part > BALL_PRESSED_FROM then
        size = 1 - (part - BALL_PRESSED_FROM) * BALL_PRESS
    end
    local shake = part > BALL_SHAKES_FROM and Shake(1) or 0
    rage:ShowGiant("ball", drawing, size, shake, (1 - size) * CORE)
    return 1, 0, 1
end

local function DrawGlass(_, since, part)
    local born = math.min(1, since / GLASS_OPENS)
    local swollen = math.max(0, part - GLASS_SWELLS_FROM) * GLASS_SWELL
    local width = Blend(0.5, 1, born) + math.sin(born * math.pi) * 0.2 + swollen
    local height = Blend(1.1, 1, born) + swollen
    local shake = part > GLASS_SHAKES[2] and 2 or part > GLASS_SHAKES[1] and 1 or 0
    return height, Shake(shake), height, 0, width / height - 1
end

local function DrawDragon(rage, _, part, moment)
    local shake = moment.shake and Shake(moment.shake) or 0
    rage:ShowGiant("dragon", rage.time - GLASS_ENDS, 1, shake, 0)
    local from, to = moment.mouth, moment.mouthEnds or moment.mouth
    if from then
        rage.specks:SetMouth(Blend(from[1], to[1], part), Blend(from[2], to[2], part), Blend(from[3], to[3], part))
    end
    return 1, 0, DRAGON_TALL
end

local function DrawHeap(rage, since)
    rage:ShowGiant("heap", 0, 1, since > HEAP_SHAKES_FROM and Shake(1) or 0, 0)
    return 1, 0, 1
end

local function DrawWind(rage, _, part)
    rage.wind:Show(rage.time, math.min(1, part / WIND_WHOLE), GetPartFrom(WIND_LEAVES, part))
    local grown = math.max(0, part - KITTEN_GROWS_FROM) / KITTEN_GROWS
    local heap = math.floor(grown * HEAP_LOWERS)
    if heap < PetGiant.HEAP.frames then
        rage:ShowGiant("heap", heap, 1, 0, 0)
    else
        rage.giants.heap:Hide()
    end
    if grown > 0 then
        rage:ShowGiant("mould", math.min(GROWING - 1, math.floor(grown * GROWING)), 1, Shake(1), 0)
    end
    return 1, 0, 1
end

local function DrawColors(rage, _, part)
    local colored = PetGiant.MOULD.frames - GROWING
    rage:ShowGiant("mould", GROWING - 1 + math.min(colored, math.floor(part * (colored + 1))), 1, 0, 0)
    return 1, 0, 1
end

local function DrawKitten()
    return 1, 0, 1
end

-- What happens until each moment. The ones of the dragon follow its drawings: see SCORE in tools/pet/dragon-art.js.
-- `animation` is the one of the kitten, which is not seen without it. `stream` and `burst` are the specks that come all
-- the time and at the beginning (UI\Pet\SandSpecks.lua). `mouth` is where the one of the dragon is and where it looks,
-- in pixels from its feet and in radians, and `mouthEnds` where it goes. It `says` a sound for some seconds.
local BREATH_MOUTH = { 18, 54, -0.25 }
local FIRE_MOUTH, SWEEP_MOUTH = { 25, 27, 0.53 }, { 30, 41, 0.05 }
local SCENE = {
    { untilTime = HISS_ENDS, draw = DrawHiss, animation = "hiss", stream = "rise", says = "hiss", saysFor = HISS_ENDS },
    { untilTime = PULL_ENDS, draw = DrawPull, animation = "hiss", stream = "pull", burst = "pull" },
    { untilTime = BALL_ENDS, draw = DrawBall, stream = "feed", burst = "ball" },
    { untilTime = GLASS_ENDS, draw = DrawGlass, animation = "rage", stream = "drift", burst = "glass" },
    { untilTime = GLASS_ENDS + 0.58, draw = DrawDragon, stream = "storm", burst = "blast" },
    { untilTime = GLASS_ENDS + 1, draw = DrawDragon, stream = "haze", burst = "roar", says = "roar", saysFor = 0.9 },
    { untilTime = GLASS_ENDS + 1.46, draw = DrawDragon, stream = "inhale", mouth = BREATH_MOUTH },
    { untilTime = GLASS_ENDS + 1.56, draw = DrawDragon },
    {
        untilTime = GLASS_ENDS + 2.3,
        draw = DrawDragon,
        stream = "fire",
        burst = "fire",
        shake = FIRE_SHAKE,
        mouth = FIRE_MOUTH,
    },
    { untilTime = GLASS_ENDS + 2.56, draw = DrawDragon, stream = "haze" },
    { untilTime = GLASS_ENDS + 2.92, draw = DrawDragon, stream = "inhale", mouth = BREATH_MOUTH },
    { untilTime = GLASS_ENDS + 3.02, draw = DrawDragon },
    {
        untilTime = GLASS_ENDS + 3.66,
        draw = DrawDragon,
        stream = "fire",
        burst = "fire",
        shake = FIRE_SHAKE,
        mouth = FIRE_MOUTH,
        mouthEnds = SWEEP_MOUTH,
    },
    { untilTime = GLASS_ENDS + 4.1, draw = DrawDragon, stream = "haze" },
    { untilTime = DRAGON_ENDS, draw = DrawDragon, stream = "crumble" },
    { untilTime = HEAP_ENDS, draw = DrawHeap, burst = "settle" },
    { untilTime = WIND_ENDS, draw = DrawWind, stream = "climb" },
    { untilTime = COLORS_END, draw = DrawColors, stream = "shed", burst = "scatter" },
    { untilTime = LASTS, draw = DrawKitten, animation = "shake", burst = "shake", says = "calm", saysFor = 2.1 },
}

local Rage = {}
Rage.__index = Rage

--- Creates it for a pet frame. `getPixel` returns the size of a pixel of the pet, in the ones of the screen, and
--- `say` makes one of its sounds, for some seconds.
function PetSandRage.Create(species, frame, sprite, getPixel, say)
    return setmetatable({
        lasts = LASTS,
        name = "PET_STATE_dragon",
        after = "groom",
        species = species,
        sprite = sprite,
        getPixel = getPixel,
        say = say,
        giants = {
            ball = PetGiant.Create(frame, PetGiant.BALL),
            dragon = PetGiant.Create(frame, PetGiant.DRAGON),
            heap = PetGiant.Create(frame, PetGiant.HEAP),
            mould = PetGiant.Create(frame, PetGiant.MOULD),
        },
        specks = ns.PetSpecks.Create(frame, getPixel, ns.PetSandSpecks),
        wind = ns.PetSandWind.Create(frame, getPixel),
    }, Rage)
end

function Rage:Load()
    for _, giant in pairs(self.giants) do
        giant:Load(self.species)
    end
    self.wind:Load()
end

--- Hides what the last moment showed.
function Rage:HideAll()
    for _, giant in pairs(self.giants) do
        giant:Hide()
    end
    self.wind:Hide()
end

function Rage:Stop()
    self.specks:SetStream(nil)
    self:HideAll()
end

function Rage:Land() end -- it was on its feet already

function Rage:Update(elapsed)
    self.specks:Update(elapsed)
end

function Rage:Clear()
    self.specks:Clear()
end

--- Shows one of its large drawings, moved some pixels to a side and up.
function Rage:ShowGiant(name, moment, size, x, y)
    local pixel = self.getPixel()
    self.giants[name]:Show(moment, size, x * pixel, y * pixel)
end

function Rage:Begin(moment)
    self:HideAll()
    self.sprite:SetShown(moment.animation ~= nil)
    if moment.animation then
        self.sprite:SetAnimation(moment.animation)
    end
    self.specks:SetStream(moment.stream)
    if moment.burst then
        self.specks:Burst(moment.burst)
    end
    if moment.says then
        self.say(moment.says, moment.saysFor)
    end
end

--- Plays the transformation. See UI\Pet\Rage.lua for what it returns.
function Rage:Play(reaction, now)
    self.time = now - reaction.startedAt
    local index = reaction.moment or 0
    -- One at a time, so that none is skipped however long the game stops to load the images.
    if index == 0 or index < #SCENE and self.time >= SCENE[index].untilTime then
        index = index + 1
        reaction.moment = index
        self:Begin(SCENE[index])
    end
    local moment, startedAt = SCENE[index], index > 1 and SCENE[index - 1].untilTime or 0
    local since = self.time - startedAt
    return moment.draw(self, since, math.min(1, since / (moment.untilTime - startedAt)), moment)
end
