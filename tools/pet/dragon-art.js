'use strict';
/*
    Levelkin - the sand dragon (pixel art), what the kitten turns into when it has had enough.

    A dragon of time, made of sand: it rises from a heap, roars, breathes fire twice and falls apart. It is still the
    kitten, with its stripes, its collar and its bell, green eyes, white paws and the tip of its tail. Its pixels are as
    big as the ones of the kitten, so each drawing is larger than a cell. They are the whole scene, one after another.

    Its wings and its head are in tools/pet/dragon-parts.js, and the shapes of all of it in tools/pet/dragon-shapes.js.
    Positions are in pixels from the top left corner of its figure, which `ASIDE` and `LIFT` put in its cell.
*/

const { PAD, Canvas } = require('./murloc-art');
const { clamp, blend, poseIn } = require('./rage-art');
const {
    PALETTE, grain, oval, tube, join, polygon, paint, skinOf, farSkin, cream,
} = require('./dragon-shapes');
const { drawWing, drawHead } = require('./dragon-parts');

const WIDTH = 85;
const HEIGHT = 85;
const FRAMES = 70;
const FPS = 15;
const MIDDLE = 44; // column of the heap
const FLOOR = 73; // row of its feet
// How far its figure is moved inside its cell, so that its wings fit.
const ASIDE = 5;
const LIFT = 8;

//------------------------------------------------------------------------------
// The scene. The header of tools/pet/dragon-parts.js says what a pose has, and `rise` is how high its chest is.
//------------------------------------------------------------------------------

const POSES = {
    curled: { headX: 50, headY: 46, bendX: 60, bendY: 52, look: 0.5, jaw: 0, wing: -0.7, open: 0.25, rise: -7, lid: 1 },
    proud: {
        headX: 55, headY: 19, bendX: 66, bendY: 38, look: -0.06, jaw: 0.05, wing: 0.28, open: 1, rise: 0, lid: 0.15,
    },
    calm: { headX: 57, headY: 23, bendX: 65, bendY: 40, look: 0.12, jaw: 0, wing: 0, open: 0.86, rise: -1, lid: 0.3 },
    breathe: {
        headX: 47, headY: 17, bendX: 66, bendY: 34, look: -0.28, jaw: 0.1, wing: 0.55, open: 1, rise: 2.5, lid: 0.6,
    },
    fire: {
        headX: 60, headY: 33, bendX: 60, bendY: 27, look: 0.2, jaw: 0.9, wing: -0.18, open: 0.95, rise: -1.5, lid: 0.35,
    },
    sweep: {
        headX: 60, headY: 24, bendX: 64, bendY: 36, look: -0.26, jaw: 0.95, wing: 0.18, open: 1, rise: 0, lid: 0.3,
    },
    puffed: {
        headX: 56, headY: 24, bendX: 65, bendY: 40, look: 0.1, jaw: 0, wing: -0.1, open: 0.8, rise: -1, lid: 0.95,
    },
};

// When it gets to each pose, in seconds from the burst, how, and what it does meanwhile.
const SCORE = [
    [0, 'curled'], [0.16, 'curled', 'soft', 'form'], [0.58, 'proud', 'over', 'form'], [1, 'proud', 'soft', 'show'],
    [1.34, 'breathe', 'out', 'inhale'], [1.46, 'breathe', 'soft', 'inhale'], [1.56, 'fire', 'fast', 'lunge'],
    [2.3, 'fire', 'soft', 'fire'], [2.56, 'calm', 'soft', 'loom'],
    [2.84, 'breathe', 'out', 'inhale'], [2.92, 'breathe', 'soft', 'inhale'], [3.02, 'fire', 'fast', 'lunge'],
    [3.66, 'sweep', 'soft', 'fire'], [3.86, 'puffed', 'soft', 'loom'], [4.1, 'puffed', 'soft', 'loom'],
    [4.8, 'curled', 'fast', 'fall'],
];
const poseAt = (time) => poseIn(POSES, SCORE, time);

// Seconds that it takes to form, and when it begins to fall.
const FORMED = 0.62;
const FALLS = 4.1;
const LASTS = FRAMES / FPS;

//------------------------------------------------------------------------------
// Body
//------------------------------------------------------------------------------

const NECK = { base: 9, middle: 6.2, top: 5 }; // half of how wide it is
const CREST = [0.3, 0.46, 0.62, 0.78, 0.92]; // where its plates are, along the neck

function drawPaw(figure, x, isFar) {
    paint(figure, oval(x, FLOOR - 2.4, 4.6, 2.7), isFar ? () => '5' : cream);
    for (let i = -1; i < 2; i++) {
        figure.set(Math.round(x + 1 + i * 2.6), FLOOR - 1, 'C');
        figure.set(Math.round(x + 2 + i * 2.6), FLOOR, 'C');
    }
}

function drawLeg(figure, x, top, foot, isFar, skin) {
    const leg = tube([x, top], [x + 1.5, (top + FLOOR) / 2], [foot, FLOOR - 4], [4.8, 3.6, 2.8]);
    paint(figure, leg, isFar ? farSkin : skin, { joint: [x, top, 6.5] });
    drawPaw(figure, foot + 1, isFar);
}

function drawTail(figure, time, skin) {
    const wag = Math.sin(time * 3.4) * 3;
    const [tipX, tipY] = [9 + wag * 0.5, 50 + wag * 0.6];
    paint(figure, tube([27, 65], [-wag * 0.4, 76], [tipX, tipY], [6, 3.6, 1.6]), (spot) => {
        if (spot.along > 0.86) {
            return cream(spot);
        }
        return Math.floor(spot.along * 15) % 3 === 1 && spot.side > -0.2 ? 's' : skin(spot);
    });
    const tuft = [[tipX - 4.2, tipY + 1.5], [tipX + 0.6, tipY - 8], [tipX + 4.4, tipY + 2], [tipX, tipY + 0.6]];
    paint(figure, polygon(tuft), cream, { joint: [tipX, tipY + 2, 2.6] });
}

/** Its belly in front, the stripes of its back, and the rest is skin. */
function trunkTone(skin) {
    return (spot) => {
        const { x, y, deep } = spot;
        if (x > 48.5 + (y - 50) * 0.12 && deep > 0.9) {
            return Math.round(y) % 4 === 0 ? '5' : cream(spot);
        }
        const isStripe = x < 42 && y < 58 && deep < 6 && ((x - 18) % 7 + 7) % 7 < 2.6 - deep * 0.35;
        return isStripe ? 's' : skin(spot);
    };
}

/** The neck: plates in front, stripes and a crest behind, and its collar with its bell. */
function drawNeck(figure, from, { bendX, bendY, headX, headY }, skin) {
    /** A point of its middle, where its back is from there (backX, backY), and how wide it is. */
    const spineAt = (t) => {
        const [first, second, third] = [(1 - t) ** 2, 2 * t * (1 - t), t * t];
        const dx = 2 * (1 - t) * (bendX - from[0]) + 2 * t * (headX - bendX);
        const dy = 2 * (1 - t) * (bendY - from[1]) + 2 * t * (headY - bendY);
        const length = Math.hypot(dx, dy) || 1;
        return {
            x: first * from[0] + second * bendX + third * headX,
            y: first * from[1] + second * bendY + third * headY,
            backX: dy / length,
            backY: -dx / length,
            wide: first * NECK.base + second * NECK.middle + third * NECK.top,
        };
    };
    CREST.forEach((t) => {
        const { x, y, backX, backY, wide } = spineAt(t);
        /** `out` from the middle, and `along` the neck. */
        const at = (out, along) => [x + backX * out - backY * along, y + backY * out + backX * along];
        paint(figure, polygon([at(wide - 2, 2.4), at(wide + 4.2, 1.5), at(wide - 2, -2.4)]), cream);
    });
    const neck = tube(from, [bendX, bendY], [headX, headY], [NECK.base, NECK.middle, NECK.top]);
    paint(figure, neck, (spot) => {
        const { along, side, deep, x } = spot;
        if (side > 0.12 && deep > 0.7 && (along > 0.16 || x > 48.5)) {
            return Math.floor(along * 16) % 2 ? '8' : side > 0.3 ? '4' : '5';
        }
        return Math.floor(along * 18) % 3 === 1 && side < -0.3 ? 's' : skin(spot);
    }, { joint: [from[0], from[1] + 2, 12] });

    const { x, y, backX, backY, wide } = spineAt(0.2);
    const half = wide + 0.4;
    paint(figure, tube(
        [x + backX * half, y + backY * half],
        [x - backY * 2, y + backX * 2 + 2.5],
        [x - backX * half, y - backY * half],
        [1.1, 1.2, 1.1],
    ), () => 'v');
    const [bellX, bellY] = [x - backX * (wide - 1.5), y - backY * (wide - 1.5) + 4];
    paint(figure, oval(bellX, bellY, 3, 3), (spot) => {
        const isSlot = Math.round(spot.y - bellY) === 1 && Math.abs(spot.x - bellX) < 2.4;
        return isSlot ? 's' : spot.light > 0.2 ? 'Y' : 'y';
    });
}

function drawDragon(figure, time, flow) {
    const skin = skinOf(flow);
    const pose = poseAt(time);
    const late = poseAt(Math.max(0, time - 0.08)); // its wings follow the body
    const rise = pose.rise + Math.sin(time * 4) * 0.7; // it breathes
    const back = [34, 45 - rise * 0.6];
    const chest = [45, 48 - rise];

    const flap = (phase) => ({ ...pose, wing: late.wing + Math.sin(time * 5 + phase) * 0.03 });
    drawWing(figure, [back[0] + 9, back[1] - 1], 1, flap(0), flow);
    drawWing(figure, back, -1, flap(0.6), flow);
    drawTail(figure, time, skin);
    drawLeg(figure, 50, 54 - rise * 0.6, 55, true, skin);
    paint(figure, join(6, oval(33, 58, 13.5, 13), oval(...chest, 10.5, 12.5)), trunkTone(skin));
    drawLeg(figure, 44, 55 - rise * 0.6, 46, false, skin);
    // The leg that it sits on.
    paint(figure, oval(28.5, 62.5, 9.6, 8.6), (spot) => {
        const isStripe = Math.floor(spot.y / 2) % 3 === 0 && spot.x < 26 && spot.deep > 1;
        return isStripe ? 's' : skin(spot);
    }, { joint: [32, 54, 7] });
    drawPaw(figure, 35, false);
    paint(figure, tube([26, 69.5], [30, 70], [34, 70], [2.8, 2.5, 2.2]), skin, { joint: [27, 66, 6] });
    drawNeck(figure, [chest[0] + 1, chest[1] - 5], pose, skin);
    drawHead(figure, pose, time, skin);
}

//------------------------------------------------------------------------------
// Sand
//------------------------------------------------------------------------------

const HEAP = { half: 15, tall: 13 }; // what it comes from, and what it leaves
const SPREAD = { half: 33, tall: 4 }; // while it stands on it

/**
 * A heap of sand on the floor, with its waves. `half` is half of its width, and `flow` how far its grains have moved.
 * What is there already is buried up to `over` rows from the floor.
 */
function drawHeap(figure, middle, floor, { half, tall }, flow, over = Infinity) {
    const edge = Math.round(half);
    for (let x = -edge; x <= edge; x++) {
        const along = Math.abs(x) / half;
        const top = Math.round(tall * (1 - along * along) ** 1.3 + grain(x, 7) * 0.9);
        for (let y = 0; y <= Math.min(top, over); y++) {
            figure.set(middle + x, floor - y, heapTone(x, y, { half, top, flow }));
        }
        if (along < 0.97) {
            figure.set(middle + x, floor + 1, 'g');
        }
    }
}

function heapTone(x, y, { half, top, flow }) {
    if (y === top) {
        return x < half * 0.2 ? 'l' : 'h';
    }
    if ((x + y * 2 + Math.round(Math.sin(y * 1.7) * 2) + 60) % 9 < 2) {
        return '1';
    }
    if (grain(x, y + flow) > 0.9) {
        return 'l';
    }
    return x > half * 0.45 || y === 0 ? 'G' : 'h';
}

/** Turns to sand what is not formed yet, from the ground up, or what has fallen, from the top down. */
function crumble(figure, time) {
    const coming = clamp(time / FORMED);
    const going = clamp((time - FALLS) / (LASTS - FALLS - 0.05));
    if (coming === 1 && going === 0) {
        return;
    }
    figure.each((x, y, color) => {
        if (color === '.') {
            return;
        }
        const high = (FLOOR - y) / FLOOR;
        const loose = grain(x + ASIDE, y + LIFT);
        const solid = coming < 1
            ? coming * 2.1 - high * 0.8 - loose * 0.35
            : 1.25 - going * 2.1 + (1 - high) * 0.9 - loose * 0.45;
        if (solid <= 0) {
            figure.set(x, y, '.');
        } else if (solid < 0.42) {
            figure.set(x, y, loose > 0.6 ? 'S' : loose > 0.25 ? 'h' : 'G');
        }
    });
}

/** Grains that come off its wings and its back all the time. */
function drawGrains(figure, time) {
    const GRAINS = 44;
    for (let i = 0; i < GRAINS; i++) {
        const from = 20 + grain(i, 3) * 26;
        const reach = FLOOR - from;
        const fallen = (time * (26 + grain(i, 5) * 22) + grain(i, 9) * reach) % reach;
        const x = Math.round(3 + grain(i, 1) * 36 + Math.sin(fallen * 0.2 + i) * 1.4);
        const y = Math.round(from + fallen);
        if (figure.get(x, y) !== '.') {
            continue;
        }
        figure.set(x, y, i % 3 ? 'S' : 'h');
        if (i % 4 === 0 && figure.get(x, y - 1) === '.') {
            figure.set(x, y - 1, 'y');
        }
    }
}

/** The figure of a moment, from 0 to FRAMES - 1, with the room around its cell. */
function draw(frame) {
    const time = frame / FPS;
    const figure = new Canvas(PAD, WIDTH);
    const falling = clamp((time - FALLS) / (LASTS - FALLS - 0.12));
    const sizeOf = (key, spreads) => blend(blend(HEAP[key], SPREAD[key], clamp(time / spreads)), HEAP[key], falling);
    const size = { half: sizeOf('half', 0.3), tall: sizeOf('tall', 0.5) };
    drawHeap(figure, MIDDLE, FLOOR + 2, size, frame);
    drawDragon(figure, time, frame);
    crumble(figure, time);
    if (time >= FORMED && falling <= 0.6) {
        drawGrains(figure, time);
    }
    // Its feet are in the sand, and at the end all of it.
    drawHeap(figure, MIDDLE, FLOOR + 2, size, frame, falling > 0 ? Infinity : 1);
    return new Canvas(PAD, WIDTH).draw(figure, ASIDE, LIFT);
}

const compose = (frame) => new Canvas(0, WIDTH).draw(draw(frame));

module.exports = { WIDTH, HEIGHT, FRAMES, PALETTE, draw, compose, drawHeap };
