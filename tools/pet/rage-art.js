'use strict';
/*
    Levelkin - the rage form of Nihil (pixel art), and how it gets there.

    The same little Void, more than twice as large and as dark as the night: gold rings on its horns and arms, and eyes
    that are two holes to the Void. Its pixels are as big as the ones of the small one, so each drawing is larger than
    a cell and they have a sheet of their own, Media/Pet/VoidRage.tga. They are the whole scene, one after another.

    Its parts are shapes that move. Each drawing is made from them pixel by pixel, with a contour and nothing blurred.
*/

const voidling = require('./void-art');
const { PAD, Canvas, ellipse, stamp } = require('./murloc-art');

// The cell of a drawing. UI/Pet/Giant.lua has the same numbers.
const WIDTH = 84;
const HEIGHT = 74;
const FRAMES = 72;
const FPS = 15;
const MIDDLE = 42; // column of its axis
const FLOOR = 71; // row of the ground

// The tones of the small one, much darker. Only the edge that faces the light keeps its violet.
const PALETTE = Object.assign({}, voidling.PALETTE, {
    K: [13, 7, 28, 255],     // outline
    l: [146, 108, 240, 255], // rim of light
    h: [66, 43, 128, 255],   // body highlight
    G: [42, 26, 90, 255],    // body
    i: [31, 18, 68, 255],    // body, where it turns away
    g: [22, 12, 48, 255],    // body shade
    q: [176, 74, 168, 255],  // cheeks and violet stars
    O: [252, 230, 168, 255], // gold highlight
    o: [222, 178, 96, 255],  // gold
    n: [150, 104, 58, 255],  // gold shade
    N: [92, 58, 48, 255],    // edge of a ring
});

const clamp = (value, low = 0, high = 1) => Math.max(low, Math.min(high, value));
const blend = (from, to, part) => from + (to - from) * part;
const NEIGHBOURS = [[-1, 0], [1, 0], [0, -1], [0, 1]];
const SIDES = [-1, 1];

//------------------------------------------------------------------------------
// Shapes: functions that say how far a point is from the edge, below zero inside
//------------------------------------------------------------------------------

function oval(cx, cy, rx, ry) {
    return (x, y) => {
        const dx = (x - cx) / rx;
        const dy = (y - cy) / ry;
        const distance = Math.hypot(dx, dy);
        return distance < 1e-6 ? -Math.min(rx, ry) : (distance - 1) * distance / Math.hypot(dx / rx, dy / ry);
    };
}

/** A curve that leaves `from` towards `through` and ends in `to`, as thick as it says at each of them. */
function curve(from, through, to, thickness) {
    const STEPS = 16;
    const points = Array.from({ length: STEPS + 1 }, (_, i) => {
        const t = i / STEPS;
        const at = (first, second, third) => (1 - t) ** 2 * first + 2 * t * (1 - t) * second + t * t * third;
        return [at(from[0], through[0], to[0]), at(from[1], through[1], to[1]), at(...thickness)];
    });
    return (x, y) => {
        let nearest = Infinity;
        for (let i = 0; i < STEPS; i++) {
            const [x1, y1, radius1] = points[i];
            const [x2, y2, radius2] = points[i + 1];
            const lx = x2 - x1;
            const ly = y2 - y1;
            const along = clamp(((x - x1) * lx + (y - y1) * ly) / (lx * lx + ly * ly || 1));
            const distance = Math.hypot(x - x1 - lx * along, y - y1 - ly * along);
            nearest = Math.min(nearest, distance - blend(radius1, radius2, along));
        }
        return nearest;
    };
}

/** Two shapes that melt into each other. */
function join(softness, one, other) {
    return (x, y) => {
        const first = one(x, y);
        const second = other(x, y);
        const part = clamp(0.5 + 0.5 * (second - first) / softness);
        return blend(second, first, part) - softness * part * (1 - part);
    };
}

//------------------------------------------------------------------------------
// Parts: a shape and its tone at a point, from its place in the part (x, y), how deep it is and where it faces (nx,
// ny). The light comes from above on the left.
//------------------------------------------------------------------------------

function skinTone({ deep, nx, ny }) {
    const light = -(nx * 0.55 + ny * 0.84);
    if (deep < 1.1 && light > 0.5) {
        return 'l';
    }
    if (deep < 2.6 && light > 0.25) {
        return 'h';
    }
    return deep < 2.4 && light < -0.3 ? 'g' : 'G';
}

function goldTone({ deep, nx, ny }) {
    const light = -(nx * 0.7 + ny * 0.71);
    if (light > 0.35) {
        return deep < 1.1 ? 'O' : 'o';
    }
    return light >= -0.35 && (deep > 1.6 || light > 0) ? 'o' : 'n';
}

function bodyTone({ x, y, deep }) {
    const shade = (x / 22) * 0.44 + ((y + 1) / 21) * 0.84;
    if (shade < -0.36) {
        return deep < 1 && shade < -0.45 ? 'l' : 'h';
    }
    return shade < 0.3 ? 'G' : shade < 0.68 ? 'i' : 'g';
}

/** A horn has its point of gold, and a ring. */
function hornTone(at) {
    const along = at.y - at.x * 0.3;
    const isRing = along > -9 && along < -5.4;
    if (isRing && (along > -6.2 || along < -8.2)) {
        return 'N';
    }
    return isRing || along < -15.2 ? goldTone(at) : skinTone(at);
}

/** An arm has a bracelet with a light. */
function armTone(at) {
    if (at.y <= 9 || at.y >= 12.6) {
        return skinTone(at);
    }
    if (at.y > 11.7) {
        return 'N';
    }
    return Math.abs(at.x - 1) < 1.1 ? 'e' : goldTone(at);
}

const PARTS = {
    body: { shape: join(5, oval(0, -3, 20.5, 19), oval(0, 8, 22, 13)), tone: bodyTone, reach: 29 },
    horn: { shape: curve([0, 3], [0.5, -8], [8, -17.5], [5.2, 4, 0.5]), tone: hornTone, reach: 25 },
    arm: { shape: curve([0, 0], [2.4, 9], [0, 17], [5.2, 5, 3]), tone: armTone, reach: 25 },
    foot: { shape: curve([0, 0], [-0.4, 7], [1.6, 13.4], [5.4, 4.3, 1.8]), tone: skinTone, reach: 25 },
};

const TURN_STEP = Math.PI / 36; // a part turns in steps, so that its edge does not tremble
const SLOPE_REACH = 0.4; // how far it looks to each side to know where the edge faces

/** Draws a part with its contour: where it is, how much it is turned and its size (a negative width mirrors it). */
function drawPart(sheet, { shape, tone, reach }, { x, y, turn = 0, wide = 1, tall = 1 }) {
    const angle = Math.round(turn / TURN_STEP) * TURN_STEP;
    const cos = Math.cos(angle);
    const sin = Math.sin(angle);
    const left = Math.round(x);
    const top = Math.round(y);
    const toPart = (px, py) => [(px * cos + py * sin) / wide, (-px * sin + py * cos) / tall];
    const distance = (px, py) => shape(...toPart(px, py));
    const inside = new Map();
    for (let row = -reach; row <= reach; row++) {
        for (let column = -reach; column <= reach; column++) {
            const px = column + 0.5;
            const py = row + 0.5;
            const edge = distance(px, py);
            if (edge < 0) {
                const nx = distance(px + SLOPE_REACH, py) - distance(px - SLOPE_REACH, py);
                const ny = distance(px, py + SLOPE_REACH) - distance(px, py - SLOPE_REACH);
                const length = Math.hypot(nx, ny) || 1;
                const [partX, partY] = toPart(px, py);
                const color = tone({ x: partX, y: partY, deep: -edge, nx: nx / length, ny: ny / length });
                inside.set(`${column},${row}`, { column, row, color });
            }
        }
    }
    for (const { column, row } of inside.values()) {
        NEIGHBOURS.forEach(([ox, oy]) => {
            if (!inside.has(`${column + ox},${row + oy}`)) {
                sheet.set(left + column + ox, top + row + oy, 'K');
            }
        });
    }
    for (const { column, row, color } of inside.values()) {
        sheet.set(left + column, top + row, color);
    }
}

//------------------------------------------------------------------------------
// The scene
//
//   rise         how high its middle is over the ground
//   wide         squashed (above 1) or stretched
//   arm          where the arms point: 0 down, 1.6 to the sides, 2.8 up
//   lid, glare   how angry its eyes are, and how lit
//   foot, horn   how far they open
//------------------------------------------------------------------------------

const POSES = {
    curled: { rise: 19, wide: 1.07, arm: -0.35, lid: 1, glare: 0, foot: 0.5, horn: 0.3 },
    proud: { rise: 30, wide: 0.96, arm: 1.75, lid: 0.55, glare: 1, foot: 0.25, horn: -0.12 },
    loom: { rise: 27, wide: 1, arm: 0.5, lid: 0.45, glare: 0.45, foot: 0.1, horn: 0 },
    raised: { rise: 32, wide: 0.92, arm: 2.3, lid: 0.3, glare: 0.8, foot: 0, horn: -0.2 },
    struck: { rise: 20.5, wide: 1.13, arm: 0.12, lid: 0.9, glare: 1, foot: 0.75, horn: 0.25 },
    pulling: { rise: 27.5, wide: 1.03, arm: 1.25, lid: 0.7, glare: 0.9, foot: 0.35, horn: 0.1 },
};

const EASE = {
    soft: (t) => t * t * (3 - 2 * t),
    fast: (t) => t ** 3,
    out: (t) => 1 - (1 - t) ** 3,
    over: (t) => 1 + 2.2 * (t - 1) ** 3 + 1.2 * (t - 1) ** 2, // goes a bit too far, and comes back
};

// When it gets to each pose, in seconds from the burst, and how. UI/Pet/VoidRage.lua shakes it at the same moments.
const SCORE = [
    [0, 'curled'], [0.12, 'curled', 'soft'], [0.5, 'proud', 'over'], [0.8, 'proud', 'soft'], [1.15, 'loom', 'soft'],
    [1.5, 'raised', 'out', 'cross'], [1.66, 'raised', 'soft', 'cross'], [1.76, 'struck', 'fast', 'cross'],
    [2.05, 'struck', 'soft', 'cross'], [2.4, 'pulling', 'soft', 'cross'], [3.2, 'pulling', 'soft', 'cross'],
    [3.34, 'proud', 'over'], [3.5, 'proud', 'soft'],
    [3.74, 'raised', 'out', 'cross'], [3.82, 'raised', 'soft', 'cross'], [3.91, 'struck', 'fast', 'cross'],
    [4.2, 'struck', 'soft', 'cross'], [4.55, 'loom', 'soft'],
];

/** The pose of a moment, between two of `poses`, and the `mood` that `score` gives it. */
function poseIn(poses, score, time) {
    const found = score.findIndex(([when]) => when > time);
    const index = found < 0 ? score.length - 1 : Math.max(1, found);
    const [start, fromName] = score[index - 1];
    const [end, toName, ease, mood] = score[index];
    const along = EASE[ease](clamp((time - start) / (end - start)));
    const from = poses[fromName];
    const to = poses[toName];
    const pose = Object.fromEntries(Object.keys(from).map((key) => [key, blend(from[key], to[key], along)]));
    return { ...pose, mood };
}

function poseAt(time) {
    const pose = poseIn(POSES, SCORE, time);
    return { ...pose, isCross: pose.mood === 'cross' || pose.lid > 0.8 };
}

/** A hole that opens to the Void: black, with its edge lit and something that turns far inside. */
function drawEye(sheet, x, y, side, pose, time) {
    const lidY = -6 + pose.lid * 4.6;
    const slope = 0.34 + pose.lid * 0.3;
    const isLit = pose.glare > 0.72;
    const glow = isLit ? 'E' : 'e';
    const isOpen = (ox, oy) => (ox / 5.3) ** 2 + (oy / 6.3) ** 2 <= 1 && oy >= lidY - ox * side * slope;
    const colorAt = (ox, oy) => {
        const near = NEIGHBOURS.map(([dx, dy]) => isOpen(ox + dx, oy + dy));
        if (!isOpen(ox, oy)) {
            return near.includes(true) ? 'K' : undefined;
        }
        if (near.includes(false)) {
            return !isOpen(ox, oy - 1) ? glow : oy > 2 ? 'x' : isLit ? 'e' : 'X';
        }
        const distance = Math.hypot(ox, oy - 1);
        const turn = Math.atan2(oy - 1, ox) * side / Math.PI + distance * 0.3 - time * 0.9;
        if (distance < 0.8) {
            return glow;
        }
        return distance < 2.2 || (turn % 1 + 1) % 1 > 0.26 ? 'P' : distance > 3.4 ? 'x' : 'X';
    };
    for (let oy = -7; oy <= 7; oy++) {
        for (let ox = -6; ox <= 6; ox++) {
            const color = colorAt(ox, oy);
            if (color) {
                sheet.set(x + ox, y + oy, color);
            }
        }
    }
    // The Void leaks from the outer corner, more the angrier it is.
    const length = Math.round(2 + pose.glare * 4);
    for (let i = 0; i < length; i++) {
        const sway = Math.round(Math.sin(time * 9 + i * 0.9 + side) * 0.8);
        const color = i < length * 0.4 ? 'e' : i < length * 0.75 ? 'X' : 'x';
        sheet.set(x + side * (6 + Math.floor(i / 2)) + sway, y - 3 - i, color);
    }
}

// The mouth of the small Nihil made larger: its smile, and the same line upside down when it is cross.
const SMILE = ['ll......ll', 'lll....lll', '.llllllll.', '...llll...'];
const CROSS = SMILE.slice().reverse();

// Inside its body, from its middle.
const STARS = [
    [-15, -8], [-11, 15], [16, 0], [13, 14], [3, -18], [-7, -15], [-18, 7], [18, 9], [8, -14], [-14, 11], [0, -12],
];

/** Stars that turn on and off, and shine in a cross when they are the brightest. */
function drawStars(sheet, toX, toY, time) {
    STARS.forEach(([starX, starY], i) => {
        const x = Math.round(toX(starX));
        const y = Math.round(toY(starY));
        const shine = Math.sin(time * 3 + i * 2.1);
        if (shine > -0.55 && 'hGgi'.includes(sheet.get(x, y))) {
            sheet.set(x, y, i % 3 === 2 ? 'q' : 'e');
            if (shine > 0.8) {
                NEIGHBOURS.forEach(([ox, oy]) => sheet.set(x + ox, y + oy, 'X'));
            }
        }
    });
}

/** Lights the contour of the skin that faces the light, as in the small one. */
function addRim(sheet) {
    const before = new Canvas(sheet.pad, sheet.size).draw(sheet);
    before.each((x, y, color) => {
        const right = before.get(x + 1, y);
        const below = before.get(x, y + 1);
        const isLit = before.get(x - 1, y) === '.' || before.get(x, y - 1) === '.';
        const isOnSkin = right !== '.' && below !== '.' && 'KlhGig'.includes(below === 'K' ? right : below);
        if (color === 'K' && isLit && isOnSkin) {
            sheet.set(x, y, 'l');
        }
    });
}

/** The drawing of a moment, from 0 to FRAMES - 1. */
function compose(frame) {
    const time = frame / FPS;
    const sheet = new Canvas(0, WIDTH);
    const pose = poseAt(time);
    const late = poseAt(Math.max(0, time - 0.07)); // arms and horns follow the body
    const breath = Math.sin(time * 4.2);
    const wide = pose.wide - breath * 0.012;
    const tall = 1 / pose.wide + breath * 0.016;
    const middle = FLOOR - pose.rise - breath * 0.6;
    const toX = (x) => MIDDLE - 0.5 + x * wide;
    const toY = (y) => middle + y * tall;

    const hip = Math.min(FLOOR - 5, toY(13));
    const length = clamp((FLOOR - hip) / 14.5, 0.45, 1.4);
    SIDES.forEach((side) => drawPart(sheet, PARTS.foot, {
        x: toX(side * 15), y: hip - 0.5, wide: side * 0.95, tall: length * 0.95,
        turn: -side * (0.34 + pose.foot * 0.5) + Math.sin(time * 3 + side) * 0.09,
    }));
    SIDES.forEach((side) => drawPart(sheet, PARTS.foot, {
        x: toX(side * 7), y: hip + 0.5, wide: side, tall: length,
        turn: -side * (0.1 + pose.foot * 0.22) + Math.sin(time * 3.4 + side * 2) * 0.1,
    }));
    drawPart(sheet, PARTS.foot, { x: toX(0), y: hip + 1, wide: 0.9, tall: length, turn: Math.sin(time * 3.2) * 0.1 });
    SIDES.forEach((side) => drawPart(sheet, PARTS.arm, {
        x: toX(side * 18.5), y: toY(1), wide: side,
        turn: -side * (late.arm + 0.18 + Math.sin(time * 3.1 + side) * 0.05),
    }));
    SIDES.forEach((side) => drawPart(sheet, PARTS.horn, {
        x: toX(side * 11), y: toY(-16), wide: side, turn: side * (0.1 + late.horn),
    }));
    drawPart(sheet, PARTS.body, { x: toX(0), y: middle, wide, tall });
    drawStars(sheet, toX, toY, time);

    const faceY = Math.round(toY(-4));
    SIDES.forEach((side) => {
        drawEye(sheet, Math.round(toX(side * 9)), faceY, side, pose, time);
        const cheekX = Math.round(toX(side * 15.4)) - 2;
        stamp(sheet, ['qqqq'], cheekX, faceY + 6);
        stamp(sheet, ['qqqq'], cheekX - side, faceY + 7);
    });
    stamp(sheet, pose.isCross ? CROSS : SMILE, Math.round(toX(0)) - 5, faceY + 8);
    addRim(sheet);

    const out = new Canvas(0, WIDTH);
    ellipse(out, MIDDLE, FLOOR + 0.4, 18, 1.6, 'z'); // its shadow
    return out.draw(sheet);
}

//------------------------------------------------------------------------------
// Collapse: Nihil fills with rage and is crushed into a ball of Void that cracks. They are cells of its usual sheet,
// and the addon shrinks them while they play.
//------------------------------------------------------------------------------

const BALL = { x: 16, y: 18 };
const CRACKS = [
    [
        [-4, -3], [-3, -2], [-2, -2], [-1, -1], [0, -1], [1, 0], [2, 0], [3, 1], [0, 1], [-1, 2], [-1, 3], [2, -3],
        [2, -2], [1, -1],
    ],
    [[-1, -1], [0, -1], [-1, 0], [0, 0], [1, 0], [0, 1], [-3, -2], [2, 2], [3, -2]],
];

function composeBall(radius, colorAt, cracks) {
    const ball = new Canvas(PAD);
    ellipse(ball, BALL.x, BALL.y, radius, radius, colorAt);
    ball.outline();
    cracks.forEach(([ox, oy], i) => ball.set(BALL.x + ox, BALL.y + oy, i % 3 ? 'e' : 'E'));
    voidling.addRim(ball);
    const out = new Canvas();
    ellipse(out, BALL.x, 30.8, radius * 0.8, 1.1, 'z');
    return out.draw(ball);
}

const fuming = { eyes: 'angry', mouth: 'frown' };
const COLLAPSE = [
    () => voidling.compose({ ...fuming, arms: ['fist', 'fist'], horns: [[-2, 2], [2, 2]], flat: 0.8 }),
    () => voidling.compose({
        ...fuming, cheeks: true, arms: ['out', 'out'], horns: [[0, -1], [0, -1]], puff: 1.6, twinkle: true,
    }),
    () => composeBall(7.4, (nx, ny) => (ny > 0.3 ? 'g' : 'G'), CRACKS[0]),
    () => composeBall(6, (nx, ny) => (Math.hypot(nx, ny) > 0.7 ? 'V' : 'P'), CRACKS[1]),
];

// The crystals that turn around it, a cell of its usual sheet too. UI/Pet/VoidStage.lua has its size.
const CRYSTAL = ['..K..', '.KEK.', 'KEeXK', 'KeXxK', 'KeXxK', '.KxK.', '..K..'];

module.exports = {
    WIDTH, HEIGHT, FRAMES, PALETTE, compose, COLLAPSE, CRYSTAL,
    // Shared with the sand dragon.
    clamp, blend, oval, poseIn,
};
