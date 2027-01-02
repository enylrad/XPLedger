'use strict';
/*
    Levelkin - the kitten (pixel art): its gestures.

    A real cat: it goes on its four legs, sits and lies down, and never stands up. Each gesture has eight drawings of
    its own instead of four with one between each two, as its body changes too much from one to the next. They are made
    with the parts of tools/pet/kitten-parts.js, in cells as large as the ones of the other pets.
*/

const { Canvas, ellipse, capsule, roundShade } = require('./murloc-art');
const { PALETTE, Kitten, SHADED } = require('./kitten-parts');
const things = require('./kitten-things');

const DRAWINGS = 8; // of each gesture

/** From -1 to 1 and back, once in a gesture. */
const sway = (i) => Math.sin(i / DRAWINGS * Math.PI * 2);

//------------------------------------------------------------------------------
// Postures. `x`, `y` move all of it, and `hx`, `hy` the head.
//------------------------------------------------------------------------------

const STANDING_LEGS = [270, 270, 270, 270];

/**
 * On its four legs, to the right. `legs` is where each one points: the ones of behind and the ones of the front, each
 * time the near one first. `hip` and `chest` lower its ends, and `hold(x, y)` draws what the head has.
 */
function standing(kitten, pose) {
    const { legs = STANDING_LEGS, tail = [115, -4, -14], head, hold, middle, isSpiky, puffed } = pose;
    const { x = 0, y = 0, hx = 0, hy = 0, chest = 0, hip = 0 } = pose;
    const headX = 21 + x + hx;
    const headY = 14.5 + y + chest + hy;
    const hipY = 26 + y + hip * 0.4;
    const shoulderY = 26 + y + chest * 0.4;
    kitten.tail(5.5 + x, 22.5 + y + hip, ...tail, puffed);
    kitten.leg(8.8 + x, hipY, legs[1], true);
    kitten.leg(19.5 + x, shoulderY, legs[3], true);
    kitten.trunk([8 + x, 23.4 + y + hip], [18.5 + x, 23.4 + y + chest], { isSpiky, middle });
    kitten.leg(6.6 + x, hipY, legs[0]);
    kitten.leg(17 + x, shoulderY, legs[2]);
    kitten.collar(20.5 + x + hx * 0.5, 21 + y + chest + hy * 0.5);
    kitten.head(headX, headY, { turn: 2, ...head });
    if (hold) {
        hold(headX, headY);
    }
}

/** Its back arched and its hairs on end, trembling. */
function bristled(kitten, { shake, i = 0 }) {
    standing(kitten, {
        x: shake,
        middle: [13.5, 19.6],
        isSpiky: true,
        puffed: 0.9,
        legs: i % 4 < 2 ? [262, 278, 262, 278] : [278, 262, 278, 262],
        tail: [96 + shake * 6, 0, -4],
        hx: -1,
        hy: 1,
        head: { eyes: 'wide', ears: 'back', mouth: 'small' },
    });
}

/** Sitting and looking at you. `left` and `right` are where its front legs point. */
function sitting(kitten, { x = 16, tail = [20, 14, 14], left = 270, right = 270, head, hx = 0, hy = 0, neck = 4 }) {
    const isDown = (degrees) => degrees === 270;
    kitten.tail(x + 4.5, 28.4, ...tail);
    kitten.seat(x, 25, { legs: [...(isDown(left) ? [-2] : []), ...(isDown(right) ? [1.5] : [])] });
    kitten.collar(x + hx * 0.5, 21 + hy * 0.5, neck);
    kitten.head(x + hx, 15 + hy, head);
    [[-3.4, left], [3.4, right]].forEach(([ox, degrees]) => {
        if (!isDown(degrees)) {
            kitten.leg(x + ox, 24, degrees);
        }
    });
}

/** Sitting with its back to you, and its tail in front of it. */
function sittingBehind(kitten, { tail, head, hx = 0 }) {
    kitten.seat(16, 25, { behind: true });
    kitten.head(16 + hx, 15, { ...head, behind: true });
    kitten.tail(16, 28.6, ...tail);
}

/** Lying like a loaf of bread, with its front paws under it. */
function loaf(kitten, { y, hy, tail, head }) {
    kitten.layer((canvas) => {
        ellipse(canvas, 16, 26 + y, 9, 4.6, roundShade('G', 'g', 'h'));
        kitten.stripes(canvas, 22, 27, () => 23 + y);
    });
    kitten.layer((canvas) => [12, 17].forEach((x) => ellipse(canvas, x, 29.3 + y, 2.1, 1.3, 'B')), { lineAt: SHADED });
    kitten.tail(25, 29 + y, ...tail);
    kitten.collar(14, 23.5 + y + hy * 0.5);
    kitten.head(14, 17.5 + y + hy, head);
}

/** The trace of three claws in the air. `pointOf(gap, step)` is where each pixel of one is. */
function claws(kitten, from, to, pointOf) {
    [0, 3, 6].forEach((gap) => {
        for (let step = from; step < to; step++) {
            kitten.light(pointOf(gap, step), gap === 3 ? 'W' : 'L');
        }
    });
}

//------------------------------------------------------------------------------
// Gestures: what each one draws, from 0 to 7
//------------------------------------------------------------------------------

const STRIDE = [
    [300, 240, 245, 295], [290, 250, 255, 285], STANDING_LEGS, [250, 290, 285, 255],
    [240, 300, 295, 245], [250, 290, 285, 255], STANDING_LEGS, [290, 250, 255, 285],
];

const IDLE = [
    { tail: [120, -4, -16] },
    { tail: [112, -2, -10], hy: 1 },
    { tail: [104, 0, 0], hy: 1 },
    { tail: [100, 1, 2] },
    { tail: [112, -2, -10], head: { eyes: 'half' } },
    { tail: [112, -2, -10], head: { eyes: 'closed' } },
    { tail: [104, 0, 0], head: { turn: 4, ears: ['up', 'twitch'] } },
    { tail: [104, 0, 0], head: { turn: -1, ears: ['twitch', 'up'] } },
];

const JUMP = [
    { legs: [300, 290, 250, 260], tail: [125, -6, -8], hy: 2, head: { eyes: 'wide' } },
    { legs: [225, 235, 320, 330], hip: 2, chest: -2, tail: [135, -6, -12], head: { ears: 'back' } },
    {
        x: 1, y: -2, legs: [205, 215, 340, 350], chest: -1, hx: -1, tail: [130, -4, -14],
        head: { ears: 'back', eyes: 'happy' },
    },
    { y: -3, legs: [220, 235, 315, 330], tail: [125, -4, -14], head: { eyes: 'happy' } },
    { y: -3, legs: [235, 250, 300, 315], tail: [118, -4, -10], head: { eyes: 'down' } },
    { y: -2, legs: [225, 240, 290, 300], hip: -2, chest: 1, tail: [104, 0, -4], head: { eyes: 'down' } },
    { legs: [290, 300, 250, 260], tail: [95, 0, -8], hx: -1, hy: 3, head: { eyes: 'closed', ears: 'low' } },
    { tail: [110, 0, -10], head: { eyes: 'happy' } },
];

// The same with its box, which covers it in the first drawing and in the last one. `box` is where it is in the air.
const LEAP = [
    null,
    {
        y: -1, hy: 4, legs: [225, 235, 300, 310], tail: [135, -6, -12], head: { eyes: 'focus' },
        box: { bottom: 21, tilt: -0.1 },
    },
    {
        y: -1, hy: 5, legs: [205, 215, 340, 350], tail: [128, -4, -14], head: { eyes: 'wide' },
        box: { bottom: 13, tilt: -0.12 },
    },
    {
        y: -1, hy: 5, legs: [215, 230, 325, 335], tail: [118, -4, -12], head: { eyes: 'wide' },
        box: { bottom: 12, tilt: -0.05 },
    },
    {
        y: -1, hy: 5, legs: [205, 215, 340, 350], tail: [128, -4, -14], head: { eyes: 'wide' },
        box: { bottom: 13, tilt: 0.06 },
    },
    {
        y: -1, hy: 5, legs: [215, 230, 325, 335], tail: [118, -4, -12], head: { eyes: 'wide' },
        box: { bottom: 14, tilt: -0.05 },
    },
    {
        hy: 8, legs: [300, 310, 240, 250], tail: [104, 0, -10], head: { eyes: 'closed' },
        box: { bottom: 17, tilt: 0.08 },
    },
    null,
];

// It licks a paw and washes its face with it.
const LICKING = { left: 72, hy: 3, head: { eyes: 'closed', mouth: 'lick' } };
const RUBBING = { left: 98, hy: 4, head: { eyes: 'closed', tilt: -0.1, ears: ['low', 'up'] } };
const GROOM = [
    { left: 80, hy: 2, head: { eyes: 'half' } },
    LICKING,
    { left: 76, hy: 2, head: { eyes: 'closed' } },
    LICKING,
    RUBBING,
    { left: 84, hy: 5, hx: 1, head: { eyes: 'closed', tilt: -0.16, ears: ['low', 'up'] } },
    RUBBING,
    { left: 90, hy: 3, head: { eyes: 'happy', ears: ['twitch', 'up'] } },
];

// It crouches, and strikes with a front paw.
const FURIOUS = { eyes: 'angry', ears: 'back', turn: 3 };
const CROUCHED = { hip: -2, chest: 2, legs: [300, 290, 290, 300], hy: 2, head: { ...FURIOUS, mouth: 'flat' } };
const FIGHT = [
    { ...CROUCHED, x: -1 },
    { ...CROUCHED, x: 0 },
    { ...CROUCHED, x: -1 },
    {
        x: -2, hip: 1, chest: -1, legs: [235, 250, 330, 350], tail: [112, -4, -12],
        head: { eyes: 'wide', turn: 3, mouth: 'small' },
    },
    {
        x: -1, hip: 1, chest: -1, legs: [230, 245, 300, 280], tail: [124, -6, -16],
        head: { ...FURIOUS, mouth: 'open' }, paw: { down: 6, degrees: 30, from: 0 },
    },
    {
        x: -1, legs: [250, 260, 280, 280], tail: [116, -4, -14],
        head: { ...FURIOUS, mouth: 'open' }, paw: { down: 8, degrees: -25, from: 3 },
    },
    { x: -2, legs: [270, 270, 280, 280], tail: [104, -2, -10], head: { ...FURIOUS, mouth: 'flat' } },
    { ...CROUCHED, x: -2 },
];

// First the front, as all cats do: its chest low and its hips high.
const STRETCHED = { hip: -3, chest: 4, legs: [275, 265, 355, 355] };
const YAWN = [
    { head: { eyes: 'half' } },
    {
        hip: -1, chest: 2, legs: [270, 270, 310, 320], tail: [110, 0, -12],
        head: { eyes: 'half', mouth: 'small' },
    },
    {
        hip: -2, chest: 4, legs: [275, 265, 345, 350], tail: [95, 0, -10],
        head: { eyes: 'closed', mouth: 'small', ears: 'back' },
    },
    { ...STRETCHED, tail: [88, 4, -16], head: { eyes: 'closed', mouth: 'open', ears: 'back', nod: -1 } },
    { ...STRETCHED, tail: [84, 8, -24], head: { eyes: 'closed', mouth: 'open', ears: 'back', nod: -2 } },
    {
        hip: -2, chest: 3, legs: [275, 265, 330, 335], hx: -1, tail: [100, 0, -10],
        head: { eyes: 'closed', mouth: 'small', ears: 'low' },
    },
    { head: { eyes: 'closed', mouth: 'lick' }, hy: 1 },
    { head: { eyes: 'half' }, tail: [112, -2, -10] },
];

// It jumps, catches the star and keeps it. `star` is the height of the star.
const HUGGING = { left: 300, right: 240 };
const LEVEL = [
    { star: 4, hy: 2, tail: [10, 8, 8], head: { eyes: 'wide', nod: -2 } },
    { star: 4, hy: 3, tail: [14, 8, 8], head: { eyes: 'wide', nod: -2, ears: 'back' } },
    { star: 4, rise: 2, left: 120, right: 60, head: { eyes: 'wide', nod: -2 } },
    { star: 18, rise: 4, left: 105, right: 75, head: { eyes: 'happy', nod: -1, mouth: 'open' } },
    { star: 20, rise: 2, left: 100, right: 80, head: { eyes: 'happy', mouth: 'open' } },
    { star: 26, ...HUGGING, hy: 2, head: { eyes: 'closed', ears: 'low' } },
    { star: 25, ...HUGGING, head: { eyes: 'happy', blush: true }, sparks: [[6, 20], [26, 22], [25, 8]] },
    {
        star: 25, ...HUGGING, hy: 1, head: { eyes: 'happy', blush: true, tilt: 0.1 },
        sparks: [[5, 22], [27, 20], [7, 7]],
    },
];

// It dives into the gold and comes out with a coin on its head. `deep` is how far down it is, `coin` the height of the
// one on it, and `flying` the ones in the air.
const BOSS = [
    { flying: [] },
    { deep: 9, head: { eyes: 'wide', ears: 'back' }, flying: [[9, 17], [23, 16]] },
    { deep: 4, head: { eyes: 'wide', ears: 'back' }, flying: [[6, 13], [26, 11], [11, 9]] },
    { deep: 2, coin: 7, head: { eyes: 'closed', ears: 'back' }, flying: [[3, 18], [29, 16]] },
    { deep: 1, coin: 3, head: { eyes: 'happy', mouth: 'open' }, flying: [] },
    { deep: 1, coin: 5, head: { eyes: 'happy', turn: 2, blush: true }, flying: [[4, 27]] },
    { deep: 1, coin: 6, head: { eyes: 'happy', mouth: 'open', blush: true }, flying: [] },
    { deep: 1, coin: 6, head: { eyes: 'happy', turn: -2, blush: true }, flying: [] },
];

// By the water, and then a paw goes in.
const FISH = [
    { fish: 32, tail: [112, -2, -22] },
    { fish: 31, tail: [106, -2, -12] },
    { deep: 1, fish: 31, tail: [100, -2, 2], paw: 20 },
    {
        deep: 2, fish: 31, tail: [117, -2, 0], paw: -40, head: { eyes: 'closed', ears: 'back' },
        drops: [[23, 26], [26, 25], [29, 27], [25, 23]],
    },
    {
        deep: 1, fish: 24, tail: [115, -2, -10], paw: 35, head: { eyes: 'wide', ears: 'back', mouth: 'small' },
        drops: [[22, 24], [24, 21], [31, 22], [30, 19]],
    },
    { fish: 27, tail: [108, -2, -20], head: { eyes: 'wide' } },
    { fish: 31, tail: [102, -2, -10], head: { ears: ['up', 'twitch'] } },
    { fish: 33, tail: [106, -2, 2] },
];

const EAT = [
    { food: 'dinner', dip: 0, head: { eyes: 'down' } },
    { food: 'dinner', dip: 3, head: { eyes: 'closed', mouth: 'none' } },
    { food: 'bitten', dip: 1, head: { eyes: 'happy', mouth: 'small' } },
    { food: 'bitten', dip: 3, head: { eyes: 'closed', mouth: 'none' } },
    { food: 'half', dip: 1, head: { eyes: 'happy', mouth: 'small' } },
    { food: 'half', dip: 3, head: { eyes: 'closed', mouth: 'none' } },
    { food: 'bones', dip: 0, head: { eyes: 'happy', mouth: 'lick' } },
    { food: 'bones', dip: 0, head: { eyes: 'happy', blush: true } },
];

// A sneeze as any other. With fire.
const SNEEZING = { hx: 2, hy: 3 };
const SNEEZE = [
    { head: { turn: 2, eyes: 'down', mouth: 'flat' } },
    { hx: -1, head: { turn: 2, nod: -1, eyes: 'half', mouth: 'small', ears: ['back', 'twitch'] } },
    { hx: -1, hy: -1, head: { turn: 2, nod: -2, eyes: 'closed', mouth: 'open', ears: 'back' } },
    { ...SNEEZING, head: { turn: 3, nod: 1, eyes: 'closed', mouth: 'small', ears: 'back' } },
    { ...SNEEZING, head: { turn: 3, nod: 1, eyes: 'closed', mouth: 'small', ears: 'low' } },
    { hx: 1, hy: 1, head: { turn: 3, eyes: 'wide', mouth: 'flat' } },
    { left: 72, right: 108, hy: 2, head: { eyes: 'wide', ears: 'back', mouth: 'none' } },
    { hy: 1, head: { turn: -3, nod: -1, eyes: 'half', ears: ['up', 'twitch'], blush: true } },
];

const STROKES = [
    [215, 320, 335, 235], [240, 300, 310, 260], [265, 280, 285, 285], [295, 255, 255, 310],
    [320, 220, 235, 335], [300, 240, 260, 310], [280, 265, 285, 285], [250, 295, 310, 255],
];

/** Where the legs are at a moment of that turn, from 0 to 1, which may be between two of them. */
function strokeAt(moment) {
    const place = moment * STROKES.length;
    const from = STROKES[Math.floor(place)];
    const to = STROKES[(Math.floor(place) + 1) % STROKES.length];
    return from.map((degrees, leg) => degrees + (to[leg] - degrees) * (place % 1));
}

const DIVES = 6; // its drawings, the ones that are left in the sheet. The last two are the first ones again

const CONFETTI = [
    [[4, 12], [28, 8]], [[5, 14], [27, 11]], [[5, 17], [28, 14]], [[3, 20], [26, 16]],
    [[6, 8], [27, 13]], [[4, 10], [28, 15]], [[6, 13], [28, 17]], [[3, 16], [29, 6]],
];

// A gallop: it gathers its legs under it, pushes with the ones of behind, flies stretched and lands on the ones of the
// front. Its head is low and hardly moves: what goes up and down is the body.
const GALLOP = [
    { y: 0, hip: -1, chest: 1, legs: [325, 335, 225, 215], tail: [122, -6, -4] },
    { y: 0, hip: 0, chest: 0, legs: [270, 285, 270, 255], tail: [128, -7, -6] },
    { y: -1, hip: 1, chest: -1, legs: [225, 240, 320, 305], tail: [130, -7, -9] },
    { y: -2, hip: 1, chest: -1, legs: [200, 210, 345, 335], tail: [132, -7, -12] },
    { y: -2, hip: 0, chest: 0, legs: [195, 205, 340, 350], tail: [131, -7, -10] },
    { y: -1, hip: -1, chest: 1, legs: [215, 205, 300, 315], tail: [127, -6, -6] },
    { y: 0, hip: -2, chest: 1, legs: [250, 235, 265, 280], tail: [121, -6, -3] },
    { y: 0, hip: -2, chest: 1, legs: [300, 290, 240, 250], tail: [118, -6, 0] },
];

const GESTURES = {
    idle: (kitten, i) => standing(kitten, IDLE[i]),

    walk(kitten, i) {
        standing(kitten, {
            legs: STRIDE[i],
            y: i % 4 === 2 ? -1 : 0,
            hy: i % 4 === 0 ? 1 : 0,
            tail: [102 + sway(i) * 7, 0, -12 + sway(i) * 8],
            head: { eyes: i === 6 ? 'half' : 'open' },
        });
    },

    run(kitten, i) {
        const { y, chest } = GALLOP[i];
        standing(kitten, {
            ...GALLOP[i],
            hy: 3.5 - chest - y * 0.5,
            head: { turn: 3, ears: 'back', eyes: 'focus', mouth: 'smirk' },
        });
    },

    /** Under a box, with the player in stealth. */
    sneak: (kitten, i) => things.wornBox(kitten, { rise: [2, 3, 3, 2, 2, 3, 3, 2][i], step: i / DRAWINGS, look: 1 }),

    hide(kitten, i) {
        things.wornBox(kitten, { look: [0, -2, -2, 0, 0, 2, 2, 0][i], isShut: i === 4, wag: sway(i) * 6 });
    },

    /** In a hurry it gallops, with the box on its back. */
    dash(kitten, i) {
        const { y, legs, chest } = GALLOP[i];
        const up = Math.round(-y * 1.3);
        const hip = 26.4 - up * 0.5;
        kitten.tail(8.5, 22 - up, 138 + sway(i) * 6, -12, 4);
        kitten.leg(11, hip, legs[1], true);
        kitten.leg(22.5, hip, legs[3], true);
        kitten.leg(9.5, hip, legs[0]);
        kitten.leg(21, hip, legs[2]);
        things.tiltedBox(kitten, { bottom: 26 - up, tilt: chest * 0.09 });
    },

    /** It jumps and its box goes after it, to fall on it when it has landed. */
    leap(kitten, i) {
        if (!LEAP[i]) {
            things.wornBox(kitten, { isShut: true, wag: i ? 4 : -6 });
            return;
        }
        const { box, head, ...pose } = LEAP[i];
        standing(kitten, { hx: -2, ...pose, head: { ears: 'low', ...head } });
        things.hatBox(kitten, box);
    },

    jump: (kitten, i) => standing(kitten, JUMP[i]),

    /** It rubs itself against the edge of the screen and kneads the ground. */
    happy(kitten, i) {
        const isLeftDown = i % 4 < 2;
        standing(kitten, {
            legs: [270, 270, isLeftDown ? 300 : 270, isLeftDown ? 270 : 300],
            hx: [0, 0, 1, 1, 1, 1, 0, 0][i],
            hy: [0, 1, 1, 2, 2, 1, 1, 0][i],
            tail: [98 + sway(i) * 6, 2, -24],
            head: { eyes: 'happy', tilt: [0, 0.06, 0.14, 0.18, 0.18, 0.14, 0.06, 0][i], blush: true },
        });
    },

    wave(kitten, i) {
        const isHigh = i > 1 && i < 6;
        sitting(kitten, {
            right: [80, 62, 42, 24, 24, 42, 62, 80][i],
            hx: -1,
            tail: [160, -14 + sway(i) * 4, -14],
            head: { eyes: isHigh ? 'happy' : 'open', tilt: -0.08, mouth: isHigh ? 'open' : 'smile' },
        });
    },

    groom: (kitten, i) => sitting(kitten, { tail: [20, 14, 10 + sway(i) * 8], ...GROOM[i] }),

    sleep(kitten, i) {
        const breath = [0, 0.3, 0.6, 0.9, 0.9, 0.6, 0.3, 0][i];
        kitten.layer((canvas) => {
            ellipse(canvas, 18, 25.2 - breath, 9.4, 4.8 + breath, roundShade('G', 'g', 'h'));
            kitten.stripes(canvas, 15, 27, (x) => 21 - Math.round(breath) + Math.round(Math.abs(x - 18) / 5));
        });
        kitten.head(10, 23.4, { eyes: 'closed', ears: i === 5 ? ['twitch', 'up'] : 'up', turn: 1, tilt: 0.06 });
        kitten.tail(26.5, 26.6, 235, -11, -2);
    },

    rest(kitten, i) {
        kitten.layer((canvas) => {
            ellipse(canvas, 16, 29, 13.4, 2.4, (nx, ny) => (ny > 0.3 ? 'r' : 'R'));
            [2, 29].forEach((x) => {
                canvas.set(x, 28, 'Y');
                canvas.set(x, 29, 'y');
            });
        });
        loaf(kitten, {
            y: -3,
            hy: [0, 0, 1, 1, 1, 1, 0, 0][i],
            tail: [185, 0, [-4, -4, -6, -10, -16, -10, -6, -4][i]],
            head: {
                eyes: ['half', 'closed', 'closed', 'happy', 'happy', 'closed', 'half', 'open'][i],
                ears: i === 4 ? ['up', 'twitch'] : 'up',
            },
        });
    },

    yawn: (kitten, i) => standing(kitten, YAWN[i]),

    fight(kitten, i) {
        const { paw, ...pose } = FIGHT[i];
        standing(kitten, {
            tail: [98 + (i % 2) * 12, -4, -10],
            ...pose,
            hold: paw && ((x, y) => {
                kitten.leg(x + 4.5, y + paw.down, paw.degrees);
                claws(kitten, paw.from, paw.from + 6, (gap, step) => {
                    const clawX = x + 5 + gap * 0.5 + Math.sin(step * 0.45) * 2.6;
                    const clawY = y - 6 + gap + step * 1.6;
                    return [[clawX, clawY], [clawX, clawY + 1]];
                });
            }),
        });
    },

    /** It goes round after its own tail. */
    dance(kitten, i) {
        const step = i % 4;
        const y = i % 2 ? -1 : 0;
        if (step === 0) {
            standing(kitten, {
                y, hx: -2, legs: [300, 285, 250, 285], tail: [110, -14, -30], head: { turn: -4, eyes: 'wide' },
            });
        } else if (step === 1) {
            kitten.tail(19, 26, 60, 30, 30);
            standing(kitten, {
                x: 1, y, hx: -4, hy: 2, legs: [250, 290, 300, 250], tail: [140, -20, -28],
                head: { turn: -4, eyes: 'happy', mouth: 'open' },
            });
        } else if (step === 2) {
            sitting(kitten, { tail: [25, 26, 26], hx: 1, hy: 1, head: { turn: 4, eyes: 'down', tilt: 0.1 } });
        } else {
            sittingBehind(kitten, { tail: [350, 14, 20], hx: 1 });
        }
        if (i > 3) {
            kitten.mirror();
        }
    },

    /** Little paws after the confetti. */
    party(kitten, i) {
        const isHappy = i % 4 === 2;
        sitting(kitten, {
            left: [270, 130, 110, 140, 270, 270, 270, 270][i],
            right: [270, 270, 270, 270, 270, 50, 70, 40][i],
            hx: [0, -1, -1, -1, 0, 1, 1, 1][i],
            hy: [1, -1, -1, -1, 0, 0, -1, -1][i],
            tail: [20 + sway(i) * 24, 14, 14],
            head: {
                hat: true,
                eyes: isHappy ? 'happy' : 'wide',
                mouth: isHappy ? 'open' : 'smile',
                turn: [0, -2, -2, -2, 0, 2, 2, 2][i],
                nod: -1,
            },
        });
        kitten.light(CONFETTI[i], ['C', 'Y', 'Q', 'F'][i % 4]);
    },

    /** It walks with its prey. */
    victory(kitten, i) {
        standing(kitten, {
            legs: STRIDE[i],
            y: i % 4 === 2 ? -1 : 0,
            hx: -1,
            hy: -1,
            tail: [92 + sway(i) * 6, 0, -8 + sway(i) * 10],
            head: { eyes: 'happy', turn: 3, nod: -1, mouth: 'none' },
            hold(x, y) {
                kitten.thing('mouse', x + 2, y + 7);
                kitten.light([[x + 7, y + 9 + (i % 4 < 2 ? 1 : 0)], [x + 7, y + 10]], 'n');
            },
        });
    },

    /** Its hairs go down, and it washes as if nothing had happened. */
    relief(kitten, i) {
        if (i < 2) {
            bristled(kitten, { shake: i });
        } else if (i === 2) {
            standing(kitten, {
                hy: 1, tail: [120, -4, -10], head: { eyes: 'half', mouth: 'small', ears: ['up', 'twitch'] },
            });
        } else {
            GESTURES.groom(kitten, [0, 1, 2, 3, 2][i - 3]);
        }
    },

    panic: (kitten, i) => bristled(kitten, { shake: i % 2, i }),

    /** Angry, not afraid: its back as high as it goes, its tail as a brush and its head low. Four drawings, twice. */
    hiss(kitten, i) {
        const shake = i % 2;
        const isFirstHalf = i % 4 < 2;
        standing(kitten, {
            x: shake - 0.5,
            middle: [12.5, isFirstHalf ? 15.6 : 15],
            isSpiky: true,
            puffed: 1.25,
            legs: isFirstHalf ? [262, 280, 268, 284] : [266, 276, 272, 280],
            tail: [93 + shake * 5, 0, 4 - shake * 6],
            hx: -1,
            hy: 4,
            head: { ...FURIOUS, mouth: isFirstHalf ? 'open' : 'small' },
        });
    },

    /** It staggers, and then lies on its side with its legs to you. At the end it opens an eye. */
    dead(kitten, i) {
        if (i < 2) {
            standing(kitten, {
                x: -i,
                hx: i - 1,
                hy: i * 2,
                legs: i ? [310, 230, 310, 230] : [280, 260, 280, 260],
                tail: [120, -4, -8],
                head: { eyes: i ? 'x' : 'spiral', ears: 'low', mouth: 'sad', tilt: i ? 0.16 : 0.06 },
            });
            return;
        }
        const isPeeking = i === 7;
        const breath = i === 4 || i === 5 ? 0.4 : 0;
        kitten.tail(24.4, 26.4, 0, i === 6 ? 24 : 16, i === 6 ? 4 : 24);
        kitten.layer((canvas) => {
            capsule(canvas, 14, 25.6 - breath, 23, 25.9 - breath, 3.9 + breath * 0.4, 'G');
            kitten.stripes(canvas, 16, 26, () => 22);
        }, { isShaded: true, lineAt: SHADED });
        kitten.leg(17, 26.6, 320);
        kitten.leg(22.5, 27, isPeeking ? 0 : 320);
        kitten.head(12, 22.5, {
            eyes: isPeeking ? 'half' : 'x',
            ears: isPeeking ? ['twitch', 'low'] : 'low',
            mouth: isPeeking ? 'smile' : 'lick',
            tilt: 0.12,
        });
    },

    /** Its legs hang, and instead of the ones of behind it has a hem that ripples. */
    ghost(kitten, i) {
        const drift = Math.round(sway(i));
        kitten.tail(21, 25, 25 + sway(i) * 18, 12, 16);
        kitten.layer((canvas) => {
            ellipse(canvas, 16, 24, 5.6, 5, roundShade('G', 'g', 'h'));
            ellipse(canvas, 16, 23, 2.7, 3.4, 'B');
            for (let x = 10; x < 22; x++) {
                const bottom = 27 + Math.round(1.5 * Math.sin((x + i) * Math.PI / 2));
                for (let y = 24; y <= bottom; y++) {
                    if (canvas.get(x, y) === '.') {
                        canvas.set(x, y, 'g');
                    }
                }
            }
        }, { lineAt: SHADED });
        kitten.leg(12.6, 24, 250 + drift * 10);
        kitten.leg(19.4, 24, 290 + drift * 10);
        kitten.head(16, i > 3 ? 14 : 15, { eyes: i === 5 ? 'closed' : 'sad', ears: 'low', turn: drift });
    },

    /** Its head goes round. */
    revive(kitten, i) {
        const across = sway(i);
        sitting(kitten, {
            hx: Math.round(across),
            hy: Math.round(sway(i + 2)) + 1,
            neck: 2,
            tail: [10 + across * 16, 12, 12],
            head: { eyes: 'spiral', ears: ['low', 'up'], mouth: i % 4 < 2 ? 'lick' : 'sad', tilt: across * 0.14 },
        });
    },

    /** With a leg of behind, and then it shakes its head. */
    scratch(kitten, i) {
        if (i > 5) {
            const isLeft = i === 6;
            sitting(kitten, {
                hx: isLeft ? -1 : 1,
                head: {
                    eyes: 'happy',
                    ears: isLeft ? ['twitch', 'low'] : ['low', 'twitch'],
                    tilt: isLeft ? 0.12 : -0.12,
                },
            });
            return;
        }
        kitten.tail(11, 28.4, 170, -10, -14);
        kitten.seat(15, 25, { legs: [-2, 1.5] });
        kitten.collar(16, 21.5);
        kitten.head(16.5, 16.5 + (i % 2), {
            eyes: 'happy', tilt: 0.2, ears: ['up', i % 2 ? 'low' : 'twitch'], mouth: i % 4 < 2 ? 'smile' : 'open',
        });
        kitten.leg(23, 26, [74, 96, 78, 100, 74, 96][i]);
    },

    /** In the bag of the saddle, looking at the way. */
    ride(kitten, i) {
        const y = [-1, -2, -2, -1, 0, -1, -2, -1][i];
        kitten.tail(23, 21 + y, 70 + sway(i) * 14, 6, -12);
        kitten.head(15, 14 + y, {
            turn: [0, 0, 2, 3, 3, 0, -2, -2][i],
            ears: [i % 4 === 1 ? 'back' : 'up', i % 4 === 3 ? 'back' : 'up'],
            eyes: i < 2 ? 'happy' : 'open',
        });
        things.bag(kitten, y);
        [11, 19].forEach((x) => kitten.paw(x, 21 + y));
    },

    /** In a barrel: it does not like water. Once it shakes a paw. */
    swim(kitten, i) {
        const isShaking = i === 1 || i === 2;
        const y = i > 1 && i < 5 ? 1 : 0;
        kitten.tail(23.5, 22 + y, 75 + sway(i) * 16, 4, -16);
        kitten.head(15, 15 + y, {
            eyes: isShaking ? 'down' : i === 5 ? 'half' : 'sad',
            ears: i % 4 === 3 ? ['back', 'low'] : 'back',
            mouth: 'flat',
            turn: i > 2 && i < 6 ? 2 : 0,
        });
        things.barrel(kitten, y);
        if (isShaking) {
            kitten.leg(7, 22 + y, 250);
        } else {
            kitten.paw(11, 21.5 + y, 1.9, 1.4);
        }
        kitten.paw(19, 21.5 + y, 1.9, 1.4);
        things.water(kitten, 28, i * 2);
        if (i === 2) {
            kitten.light([[4, 25], [2, 26], [6, 23]], 'a');
        }
    },

    /** Under the water, full of air. The addon puts the blue and the bubbles. */
    gasp(kitten, i) {
        standing(kitten, {
            x: 0.5,
            y: [0, -1, -1, 0, 1, 1, 1, 0][i] - 3,
            hx: -1,
            hy: 1,
            hip: 2,
            chest: -1,
            legs: STROKES[i],
            tail: [124 + sway(i) * 8, -6, -12 + sway(i) * 12],
            head: { eyes: i === 6 ? 'closed' : 'wide', ears: 'back', mouth: 'puff', puffed: true, nod: -1 },
        });
    },

    /** Under the water with its cheeks full and air to spare, paddling as a dog does. */
    dive(kitten, i) {
        const step = i % DIVES;
        const swing = Math.sin(step / DIVES * Math.PI * 2);
        standing(kitten, {
            y: [0, 0, 1, 1, 1, 0][step] - 4,
            hx: -0.5,
            hy: 2,
            chest: 1,
            legs: strokeAt(step / DIVES),
            tail: [110 + swing * 8, -3, -10 + swing * 6],
            head: {
                eyes: step === 4 ? 'closed' : 'open',
                ears: step === 2 ? ['twitch', 'up'] : 'up',
                mouth: 'puff',
                puffed: true,
            },
        });
    },

    boss(kitten, i) {
        const { deep, coin, head, flying } = BOSS[i];
        things.chestLid(kitten);
        if (head) {
            kitten.head(16, 13 + deep, head);
        }
        if (coin) {
            kitten.layer((canvas) => ellipse(canvas, 16, coin, 2.9, 1.5, 'Y'));
            kitten.light([[15, coin - 1]], 'W');
        }
        things.chestGold(kitten, i < 3 ? i : 0);
        [[8, 21], [22, 20], [18, 22], [13, 22]].forEach((point, j) => kitten.light([point], (i + j) % 3 ? 'Y' : 'W'));
        if (i > 3) {
            const isLeftUp = i % 2 === 0;
            kitten.paw(10.8, isLeftUp ? 19.4 : 20.4);
            kitten.paw(21.2, isLeftUp ? 20.4 : 19.4);
        }
        things.chestFront(kitten);
        flying.forEach(([x, y]) => kitten.light([[x, y], [x + 1, y], [x, y + 1], [x + 1, y + 1]], 'Y'));
    },

    level(kitten, i) {
        const { star, rise, sparks = [], ...pose } = LEVEL[i];
        sitting(kitten, pose);
        if (rise) {
            kitten.lift(rise);
        }
        kitten.thing('star', 16, star);
        if (i > 4) {
            [11.6, 20.4].forEach((x) => kitten.paw(x, 25.6, 1.7, 1.5));
        }
        kitten.light(sparks, 'Y');
    },

    fish(kitten, i) {
        const { deep = 0, fish, tail, paw, head, drops = [] } = FISH[i];
        kitten.thing('fish', 26, fish, i < 4);
        things.water(kitten, 29, i * 2, 21);
        kitten.tail(6.4, 26.5, ...tail);
        kitten.layer((canvas) => {
            capsule(canvas, 9.5, 26, 13.5, 23.5, 4.6, 'G');
            kitten.stripes(canvas, 7, 12, () => 22);
        }, { isShaded: true, lineAt: SHADED });
        kitten.leg(9, 27.3, 330);
        kitten.leg(16, 25.6);
        kitten.collar(15 + deep, 20.5 + deep);
        kitten.head(15 + deep, 14 + deep, { turn: 4, eyes: 'down', nod: deep ? 1 : 0, ...head });
        if (paw) {
            kitten.leg(18.5 + deep, 24.5, paw);
        } else {
            kitten.leg(18.2, 25.6);
        }
        kitten.light(drops, 'a');
    },

    eat(kitten, i) {
        const { food, dip, head } = EAT[i];
        kitten.tail(22, 22, 60 + sway(i) * 12, 4, -14);
        kitten.layer((canvas) => ellipse(canvas, 16.3, 23.4, 7.4, 4.8, roundShade('G', 'g', 'h')), { lineAt: SHADED });
        kitten.leg(9.8, 26, 265);
        kitten.leg(22.8, 26, 275);
        kitten.head(16, 14 + dip, head);
        kitten.thing(food, 16, 28);
    },

    /** A ball of wool from one paw to the other. */
    juggle(kitten, i) {
        const ball = [7, 10, 15, 21, 25, 22, 16, 10][i];
        const side = ball < 12 ? -1 : ball > 20 ? 1 : 0;
        const isFar = i % 4 === 0;
        kitten.tail(21, 24, 60 + sway(i) * 20, 6, -18);
        kitten.layer((canvas) => ellipse(canvas, 16, 24.5, 6.6, 4.8, roundShade('G', 'g', 'h')), { lineAt: SHADED });
        kitten.leg(13, 26, side < 0 ? 225 : 270);
        kitten.leg(19, 26, side > 0 ? 315 : 270);
        kitten.head(16 + side, 17, {
            turn: side * 3,
            tilt: side * 0.08,
            eyes: 'down',
            mouth: isFar ? 'open' : 'smile',
            ears: isFar ? 'twitch' : 'up',
        });
        kitten.thing(i % 2 ? 'yarnTurned' : 'yarn', ball, 27.5);
    },

    /** It watches the bar under it fill up, and gives it little taps. */
    excited(kitten, i) {
        const isLooking = i === 5;
        const tap = [285, 285, 345, 300, 345, 285, 345, 300][i];
        standing(kitten, {
            x: i === 1 || isLooking ? 1 : 0,
            y: -1,
            hip: -1,
            chest: 2,
            hy: 2,
            legs: [275, 265, 275, tap],
            tail: [98 + (i % 2) * 14, -4, 6],
            head: {
                eyes: isLooking ? 'wide' : 'down',
                turn: 3,
                nod: isLooking ? 0 : 1,
                ears: i % 2 && !isLooking ? ['up', 'twitch'] : 'up',
            },
        });
        if (tap === 300) {
            kitten.light([[28, 29], [30, 27]], 'Y');
        }
    },

    /** It sleeps, and its shadow is not the one of a cat. When it opens an eye, there is nothing to see. */
    shadow(kitten, i) {
        if (i === 1 || i === 6) {
            things.catShadow(kitten);
        } else if (i > 1 && i < 6) {
            things.dragonShadow(kitten, i - 2);
        }
        GESTURES.sleep(kitten, [0, 1, 2, 3, 3, 2, 0, 0][i]);
        if (i > 5) {
            const isWaking = i === 6;
            kitten.head(10, 23.4, {
                turn: 1,
                eyes: isWaking ? ['dragon', 'closed'] : 'open',
                ears: isWaking ? 'up' : ['up', 'twitch'],
                tilt: isWaking ? 0.06 : 0,
            });
            kitten.tail(26.5, 26.6, 235, -11, -2);
        }
    },

    sneeze(kitten, i) {
        sitting(kitten, { x: 11, tail: [175, -14, -12 + sway(i) * 8], ...SNEEZE[i] });
        if (i === 3) {
            things.flame(kitten, 19, 23, { long: 7, wide: 2.6 });
        } else if (i === 4) {
            things.flame(kitten, 20, 23, { long: 11, wide: 3.8 });
        } else if (i === 5) {
            kitten.light([[24, 22], [27, 19], [29, 24]], 'Y');
            kitten.light([[22, 20], [30, 20]], 'R');
            things.smoke(kitten, 26, 16, 2.2);
        } else if (i === 6) {
            things.smoke(kitten, 25, 12, 1.8);
        } else if (i === 7) {
            things.smoke(kitten, 23, 17, 1.1);
        }
    },

    /** Enough: its tail hits the ground, its ears go back and there comes the paw. */
    swat(kitten, i) {
        const isStriking = i > 2 && i < 6;
        const thump = [10, 50, 10, 30, 20, 20, 50, 10][i];
        sitting(kitten, {
            x: 15,
            right: [270, 270, 270, 60, -20, -35, 270, 270][i],
            tail: [thump, thump > 30 ? 10 : 6, 8],
            hx: i === 4 || i === 5 ? 1 : 0,
            hy: i === 3 ? 0 : 1,
            head: {
                eyes: i === 2 ? 'half' : 'angry',
                ears: 'back',
                mouth: isStriking ? 'small' : 'flat',
                turn: isStriking ? 2 : 0,
            },
        });
        if (i === 4 || i === 5) {
            claws(kitten, i === 4 ? 0 : 3, i === 4 ? 7 : 8, (gap, step) => {
                return [[25 + gap * 0.5 + Math.sin(step * 0.4) * 2.5, 13 + gap + step * 1.3]];
            });
        }
    },

    /** It gives you its back, and looks at you over its shoulder at the end. */
    turn(kitten, i) {
        const upset = { eyes: 'half', ears: 'back', mouth: 'flat' };
        if (i === 0) {
            sitting(kitten, { hy: 1, tail: [10, 6, 6], head: upset });
        } else if (i === 1) {
            sitting(kitten, { hx: -1, hy: 1, tail: [10, 6, 6], head: { ...upset, eyes: 'closed', turn: -3, nod: -1 } });
        } else if (i === 7) {
            sitting(kitten, { hx: 1, tail: [10, 8, 8], head: { ...upset, ears: ['back', 'up'], turn: 3 } });
        } else {
            sittingBehind(kitten, {
                tail: [[345, 10, 8], [345, 16, 18], [345, 20, 28], [345, 16, 10], [345, 6, 0]][i - 2],
                head: { ears: [i === 3 ? 'back' : 'up', i === 5 ? 'back' : 'up'] },
            });
        }
    },

    /** It gets into a box, and only its eyes are seen. */
    box(kitten, i) {
        if (i === 0) {
            kitten.tail(21, 17, 60, 8, -14);
        }
        kitten.head(16, 13 + [-1, 3, 7, 11, 7, 6, 6, 7][i], {
            eyes: ['open', 'happy', 'half', 'closed', 'angry', 'open', 'open', 'half'][i],
            ears: i === 3 || i === 4 ? 'back' : 'up',
            turn: i === 5 ? 3 : i === 6 ? -3 : 0,
            nod: -1,
        });
        things.crate(kitten);
        if (i === 7) {
            kitten.paw(21, 20);
        }
    },
};

/** One drawing of a gesture, with the room around its cell. */
function draw(gesture, i) {
    const kitten = new Kitten();
    GESTURES[gesture](kitten, i);
    return kitten.finish();
}

//------------------------------------------------------------------------------
// The sheet. Two gestures that share a drawing have it once: the 280 would not fit, and 246 are different.
//------------------------------------------------------------------------------

// The ones with eight drawings of their own come first, so each one is a row. The rest go on one after another, next to
// the ones they share something with. SPECIES_ANIMATIONS of UI/Pet/Sprite.lua counts on it.
const SHEET_ORDER = [
    'idle', 'happy', 'party', 'swim', 'victory', 'ghost', 'revive', 'rest', 'dance', 'wave', 'fish', 'eat', 'juggle',
    'jump', 'walk', 'ride', 'gasp', 'boss', 'level', 'sneeze', 'turn', 'box',
    'relief', 'panic', 'groom', 'sleep', 'hiss', 'dead', 'fight', 'yawn', 'scratch', 'excited', 'shadow', 'swat',
    'dive',
];

// The first drawings fill the rows over the hourglass. The ones after them go in the last row, past the icons.
const CELLS_BEFORE_GLASS = 240;
const CELLS_PAST_ICONS = 250;

/** The drawings of a gesture, one after another. The ones out of SHEET_ORDER have a sheet of their own. */
const drawGesture = (gesture) => Array.from({ length: DRAWINGS }, (_, i) => new Canvas().draw(draw(gesture, i)));

/** The drawings of the sheet by their cell, some of them without one, and the cells of each gesture, from 0. */
function layOut() {
    const drawings = [];
    const cells = {};
    const cellOf = new Map();
    SHEET_ORDER.forEach((gesture) => {
        cells[gesture] = Array.from({ length: DRAWINGS }, (_, i) => {
            const drawing = new Canvas().draw(draw(gesture, i));
            const key = drawing.px.join('');
            if (!cellOf.has(key)) {
                const isPast = cellOf.size >= CELLS_BEFORE_GLASS;
                const cell = isPast ? CELLS_PAST_ICONS + cellOf.size - CELLS_BEFORE_GLASS : cellOf.size;
                cellOf.set(key, cell);
                drawings[cell] = drawing;
            }
            return cellOf.get(key);
        });
    });
    return { drawings, cells };
}

module.exports = { PALETTE, DRAWINGS, GESTURES: Object.keys(GESTURES), draw, drawGesture, layOut };
