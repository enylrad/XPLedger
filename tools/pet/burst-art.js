'use strict';
/*
    Levelkin - the burst of Void that the rage form of Nihil comes out of (pixel art).

    A ball of night with stars opens behind it, with rays and waves, and its edge breaks in pieces as it goes away. Its
    pixels are as big as the ones of the pet. They mix with what is behind, so a drawing is an image and not letters of
    a palette, and the sheet is Media/Pet/VoidBurst.tga.
*/

// The cell of a drawing. UI/Pet/Giant.lua has the same numbers, and the same times.
const WIDTH = 204;
const HEIGHT = 128;
const FRAMES = 20;
const MIDDLE = WIDTH / 2;
const UNDERGROUND = 3; // rows under the ground
const GROUND = HEIGHT - UNDERGROUND; // the first of them

// It opens in many drawings, and goes away in a few.
const OPENING = { frames: 12, fps: 30 };
const CLOSING_FPS = 32 / 3;
const LASTING = OPENING.frames / OPENING.fps + (FRAMES - OPENING.frames) / CLOSING_FPS; // seconds

const CENTER = 30; // how high the middle of the ball is over the ground
const REACH = 62; // radius of the ball
const TURN = Math.PI * 2;

const LIGHT = [214, 250, 255];
const CYAN = [126, 236, 255];
const VIOLET = [138, 92, 240];
const PINK = [183, 106, 224];
const WAVE = [184, 244, 255];

const clamp = (value, low = 0, high = 1) => Math.max(low, Math.min(high, value));

/** Always the same numbers, so that the image does not change each time it is built. */
function createRandom(seed) {
    let state = seed;
    return (low = 0, high = 1) => {
        state = (state * 1664525 + 1013904223) % 2 ** 32;
        return low + state / 2 ** 32 * (high - low);
    };
}

const SEED = 7;
const RAY_COUNT = 18;
const STAR_COUNT = 70;
const random = createRandom(SEED);
const RAYS = Array.from({ length: RAY_COUNT }, (_, i) => ({
    turn: (i + random(0, 0.7)) / RAY_COUNT * TURN, length: random(22, 62), width: random() < 0.4 ? 3 : 2,
}));
// The square root spreads them evenly over the ball.
const STARS = Array.from({ length: STAR_COUNT }, () => ({
    turn: random(0, TURN), distance: Math.sqrt(random()), phase: random(0, 7),
}));

/** A cell that is painted in the coordinates of the ground: x from its axis, and y up from the ground. */
class Painting {
    constructor() {
        this.rgba = Buffer.alloc(WIDTH * HEIGHT * 4);
    }

    /** A rectangle over what is there. (x, y) is its upper left corner. */
    fill(x, y, width, height, color, alpha) {
        const left = MIDDLE + Math.round(x);
        const top = GROUND - Math.round(y);
        for (let row = Math.max(0, top); row < Math.min(HEIGHT, top + height); row++) {
            for (let column = Math.max(0, left); column < Math.min(WIDTH, left + width); column++) {
                this.mix((row * WIDTH + column) * 4, color, alpha);
            }
        }
    }

    mix(offset, color, alpha) {
        const under = this.rgba[offset + 3] / 255 * (1 - alpha);
        const total = alpha + under;
        if (total > 0) {
            color.forEach((value, i) => {
                this.rgba[offset + i] = Math.round((value * alpha + this.rgba[offset + i] * under) / total);
            });
            this.rgba[offset + 3] = Math.round(total * 255);
        }
    }
}

const RAYS_LAST = 0.42;

function drawRays(painting, age, reach) {
    if (age >= RAYS_LAST) {
        return;
    }
    RAYS.forEach(({ turn, length, width }) => {
        const end = reach + length * Math.min(1, age / 0.14) * (1 - age / RAYS_LAST);
        for (let distance = reach * 0.8; distance < end; distance++) {
            const along = (distance - reach) / length;
            const color = along < 0.25 ? LIGHT : along < 0.5 ? CYAN : VIOLET;
            const size = along < 0.3 ? width : 1;
            painting.fill(Math.cos(turn) * distance, CENTER + Math.sin(turn) * distance, size, size, color, 1);
        }
    });
}

// From the outside in: its size, its color and how much it covers.
const LAYERS = [[1, [74, 47, 160], 0.5], [0.9, [36, 18, 76], 0.8], [0.76, [13, 7, 28], 0.95]];

function drawBall(painting, edgeAt, strength) {
    const cover = Math.min(1, strength * 1.4);
    for (let row = -CENTER - UNDERGROUND; row <= GROUND - CENTER; row++) {
        for (let column = -MIDDLE; column < MIDDLE; column++) {
            const edge = edgeAt(Math.atan2(row, column));
            const distance = Math.hypot(column, row);
            LAYERS.forEach(([shrink, color, alpha]) => {
                if (distance < edge * shrink) {
                    painting.fill(column, CENTER + row, 1, 1, color, alpha * cover);
                }
            });
        }
    }
}

function drawStars(painting, age, reach, alpha) {
    STARS.forEach(({ turn, distance, phase }) => {
        const x = Math.round(Math.cos(turn + age * 0.9) * distance * reach * 0.86);
        const y = Math.round(CENTER + Math.sin(turn + age * 0.9) * distance * reach * 0.86);
        if (y < 0) {
            return;
        }
        const shine = Math.sin(age * 16 + phase);
        const color = shine > 0.3 ? LIGHT : shine > -0.4 ? CYAN : PINK;
        painting.fill(x, y, 1, 1, color, alpha);
        if (shine > 0.75) {
            painting.fill(x - 1, y, 3, 1, color, alpha);
            painting.fill(x, y + 1, 1, 3, color, alpha);
        }
    });
}

const EDGE_PIECES = 300;

/** The lit edge. Each piece goes out at its own moment. */
function drawEdge(painting, age, edgeAt, alpha) {
    const size = age < 0.2 ? 2 : 1;
    for (let i = 0; i < EDGE_PIECES; i++) {
        const turn = i / EDGE_PIECES * TURN;
        const goesOut = Math.sin(i * 12.9898) * 0.5 + 0.5;
        const y = CENTER + Math.sin(turn) * edgeAt(turn);
        if (goesOut >= age / LASTING * 1.3 && y >= -2) {
            painting.fill(Math.cos(turn) * edgeAt(turn), y, size, size, i % 3 ? CYAN : LIGHT, alpha);
        }
    }
}

const WAVE_LASTS = 0.45;
const WAVE_DOTS = 72;
const WAVES = [
    { starts: 0, y: CENTER, flat: 1, reach: 95 },
    { starts: 0.07, y: 1, flat: 0.16, reach: 100 }, // along the ground
    { starts: 0.16, y: CENTER, flat: 1, reach: 80 },
];

function drawWaves(painting, age) {
    WAVES.forEach(({ starts, y, flat, reach }) => {
        const part = (age - starts) / WAVE_LASTS;
        if (part < 0 || part >= 1) {
            return;
        }
        for (let i = 0; i < WAVE_DOTS; i++) {
            const turn = i / WAVE_DOTS * TURN;
            const distance = reach * Math.sqrt(part);
            const dotY = y + Math.sin(turn) * distance * flat;
            painting.fill(Math.cos(turn) * distance, dotY, 1, 1, WAVE, (1 - part) * 0.8);
        }
    });
}

/** The seconds since the burst that a drawing shows: the middle of its time. */
function ageOf(frame) {
    const closing = frame - OPENING.frames;
    return closing < 0 ? (frame + 0.5) / OPENING.fps : OPENING.frames / OPENING.fps + (closing + 0.5) / CLOSING_FPS;
}

/** Draws the burst at a moment. */
function composeAt(age) {
    const painting = new Painting();
    const strength = clamp((LASTING - age) / 0.75);
    const grown = 1 - (1 - Math.min(1, age / 0.28)) ** 3;
    const reach = REACH * grown * (0.55 + 0.45 * strength);
    const edgeAt = (turn) => reach * (1 + 0.07 * Math.sin(turn * 7 + age * 9) + 0.05 * Math.sin(turn * 13 - age * 14));
    const alpha = Math.min(1, strength * 1.6);
    drawRays(painting, age, reach);
    drawBall(painting, edgeAt, strength);
    drawStars(painting, age, reach, alpha);
    drawEdge(painting, age, edgeAt, alpha);
    drawWaves(painting, age);
    return painting.rgba;
}

const compose = (frame) => composeAt(ageOf(frame));

module.exports = { WIDTH, HEIGHT, FRAMES, RAYS, STARS, compose, composeAt, ageOf };
