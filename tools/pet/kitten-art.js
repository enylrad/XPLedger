'use strict';
/*
    XPLedger - the kitten (pixel art): its gestures.

    A real cat: it goes on its four legs, sits and lies down, and never stands up. Each gesture has eight drawings of
    its own instead of four with one between each two, as its body changes too much from one to the next. They are made
    with the parts of tools/pet/kitten-parts.js, in cells as large as the ones of the other pets.
*/

const { PALETTE, Kitten } = require('./kitten-parts');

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
};

/** One drawing of a gesture, with the room around its cell. */
function draw(gesture, i) {
    const kitten = new Kitten();
    GESTURES[gesture](kitten, i);
    return kitten.figure;
}

module.exports = { PALETTE, DRAWINGS, GESTURES: Object.keys(GESTURES), draw };
