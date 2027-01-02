'use strict';
/*
    Levelkin - the sand around the dragon (pixel art): how the kitten gets to it, and how it comes back.

    It is crushed into a ball of sand, which opens into an hourglass with its ears, its collar and its bell. The glass
    runs out, opens its eyes and breaks, and there is the dragon (tools/pet/dragon-art.js). The dragon leaves a heap,
    and out of it grows the kitten, first of sand and then of its own colors.

    They are as large as the ones of the kitten, with the floor in the same row.
*/

const { Canvas, stamp } = require('./murloc-art');
const { clamp } = require('./rage-art');
const kitten = require('./kitten-art');
const shapes = require('./dragon-shapes');
const { drawHeap } = require('./dragon-art');

const { grain } = shapes;

// The colors of the kitten are here too, with OWN before each one, for when it gets them back.
const OWN = 'own ';
const PALETTE = {
    ...shapes.PALETTE,
    K: [44, 24, 20, 255],    // outline of the hourglass
    a: [206, 232, 226, 255], // glass, where the light falls
    c: [140, 176, 176, 255], // glass
    E: [82, 58, 58, 255],    // what is behind it
    ...Object.fromEntries(Object.entries(kitten.PALETTE).map(([color, value]) => [OWN + color, value])),
};

const MIDDLE = 16;
const FLOOR = 30;

//------------------------------------------------------------------------------
// The ball
//------------------------------------------------------------------------------

// It grows, and then it turns: `turn` is how far, in turns.
const BALLS = [
    { radius: 5, turn: 0 }, { radius: 8, turn: 0.25 }, { radius: 10.5, turn: 0.5 }, { radius: 10.5, turn: 0.5625 },
    { radius: 10.5, turn: 0.625 }, { radius: 10.5, turn: 0.6875 },
];
const BALL_ROW = 17; // where its middle is

/** The tones of a wave, from the light one to the dark one, for how much light it takes. */
function waveTones(light) {
    if (light > 0.45) {
        return 'lhG';
    }
    return light > -0.1 ? 'hG1' : light > -0.55 ? 'G1g' : '1gs';
}

function composeBall(step) {
    const { radius, turn } = BALLS[step];
    const canvas = new Canvas();
    canvas.each((column, row) => {
        const ox = column - MIDDLE;
        const oy = row - BALL_ROW;
        const x = ox + 0.5;
        const y = oy + 0.5;
        const distance = Math.hypot(x, y);
        if (distance > radius + (grain(ox + step * 3, oy) - 0.5) * 1.3) {
            if (distance < radius + 1.6 && grain(ox, oy + step * 5) > 0.8) {
                canvas.set(column, row, 'h'); // a loose grain
            }
            return;
        }
        // Waves of sand that go round it, as on a ball that turns.
        const high = y / radius;
        const halfWidth = Math.sqrt(Math.max(0.01, radius * radius - y * y));
        const side = Math.asin(clamp(x / halfWidth, -1, 1)) / Math.PI;
        const wave = ((side + turn + high * 0.35 + Math.sin(high * 5) * 0.06) * 4 % 1 + 1) % 1;
        const light = -(x * 0.55 + y * 0.84) / radius;
        const isEdge = distance > radius - 0.9 && light < 0.2;
        canvas.set(column, row, isEdge ? 'g' : waveTones(light)[wave < 0.3 ? 2 : wave < 0.62 ? 1 : 0]);
    });
    return canvas;
}

//------------------------------------------------------------------------------
// The hourglass
//------------------------------------------------------------------------------

const SAND_LEFT = [1, 0.84, 0.66, 0.48, 0.3, 0.14, 0, 0]; // part of it above, in each drawing
const GLASS = { top: 8, waist: 17, bottom: 26 };
const FIRST_CRACK = 5; // the drawing where its eyes open and it cracks
const CRACKS = [
    [9, 21], [10, 22], [10, 23], [11, 24], [21, 20], [20, 21],
    [21, 22], [21, 23], [10, 9], [11, 10], [22, 9], [21, 10],
    [13, 22], [14, 23], [18, 22], [18, 24], [9, 13], [22, 13],
];
const CRACKS_PER_DRAWING = 6;
const EAR = ['.K....', 'KGK...', 'KpGK..', 'KppGK.'];
const BELL = ['.KK.', 'KYYK', 'KYyK', '.KK.'];

function drawRow(canvas, y, from, to, color) {
    for (let x = from; x <= to; x++) {
        canvas.set(x, y, color);
    }
}

/** The glass with its sand, which falls from above the waist and piles up below. */
function drawGlass(canvas, step) {
    const { top, waist, bottom } = GLASS;
    const left = SAND_LEFT[step];
    for (let y = top; y < bottom; y++) {
        const isAbove = y < waist;
        const half = Math.round(1.2 + 6.8 * Math.min(1, Math.abs(y + 0.5 - waist) / 8.5 * 1.25) ** 0.8);
        for (let x = MIDDLE - half; x < MIDDLE + half; x++) {
            const fromMiddle = Math.abs(x - MIDDLE + 0.5);
            const dip = fromMiddle < 2 && left > 0 ? 1 : 0;
            const piled = Math.round((1 - left) * 8 * (1 - (fromMiddle / 9) ** 2 * 0.6) + 0.4);
            const isSand = isAbove ? y >= waist - Math.round(left * 8.4) + dip : y >= bottom - piled;
            if (isSand) {
                const isShade = x > MIDDLE + half * 0.5;
                const color = grain(x, y - step) > 0.8 ? '1' : isShade ? 'G' : 'h';
                canvas.set(x, y, x < MIDDLE - half * 0.4 ? 'l' : color);
            } else if (left > 0 && fromMiddle < 1 && !isAbove) {
                canvas.set(x, y, y % 3 === step % 3 ? 'S' : 'l'); // what is falling
            } else {
                canvas.set(x, y, 'E');
            }
        }
        canvas.set(MIDDLE - 1 - half, y, 'K');
        canvas.set(MIDDLE + half, y, 'K');
        canvas.set(MIDDLE - half, y, 'a');
        if (half > 4) {
            canvas.set(MIDDLE - 1 + half, y, 'c');
        }
    }
}

/** Gold above and below, a post at each side, and its feet. */
function drawFrame(canvas) {
    for (const x of [5, 25]) {
        for (let y = GLASS.top; y < GLASS.bottom; y++) {
            canvas.set(x - 1, y, 'K');
            canvas.set(x, y, 'Y');
            canvas.set(x + 1, y, 'y');
            if (canvas.get(x + 2, y) === '.') {
                canvas.set(x + 2, y, 'K');
            }
        }
    }
    for (const y of [5, 26]) {
        ['K', 'Y', 'y', 'K'].forEach((color, row) => drawRow(canvas, y - 1 + row, 4, 27, color));
        for (const x of [3, 28]) {
            canvas.set(x, y, 'K');
            canvas.set(x, y + 1, 'K');
        }
        [8, 15, 16, 23].forEach((x) => canvas.set(x, y, 'l'));
    }
    for (const x of [5, 22]) {
        drawRow(canvas, FLOOR - 1, x, x + 4, 'y');
        drawRow(canvas, FLOOR, x, x + 4, 'K');
    }
}

/** What it has of the kitten: its ears, its collar and its bell. */
function drawOwn(canvas) {
    const { waist } = GLASS;
    for (const [from, side] of [[5, 1], [26, -1]]) {
        EAR.forEach((cells, row) => [...cells].forEach((color, column) => {
            if (color !== '.') {
                canvas.set(from + side * column, 1 + row, color);
            }
        }));
    }
    drawRow(canvas, waist - 1, 13, 18, 'v');
    drawRow(canvas, waist, 13, 18, 'v');
    canvas.set(12, waist, 'K');
    canvas.set(19, waist, 'K');
    stamp(canvas, BELL, 14, waist);
}

function composeGlass(step) {
    const canvas = new Canvas();
    drawGlass(canvas, step);
    drawFrame(canvas);
    drawOwn(canvas);
    if (step >= FIRST_CRACK) {
        const eye = step > FIRST_CRACK ? ['IPI', 'IPI', 'IPI'] : ['IPI'];
        [11, 18].forEach((x) => stamp(canvas, eye, x, 11));
        const count = CRACKS_PER_DRAWING * (step - FIRST_CRACK + 1);
        CRACKS.slice(0, count).forEach(([x, y]) => canvas.set(x, y, 'T'));
    }
    return canvas;
}

//------------------------------------------------------------------------------
// The heap, and the kitten that grows out of it
//------------------------------------------------------------------------------

// What is left of the dragon, smaller each time.
const HEAPS = [{ half: 15, tall: 13 }, { half: 15, tall: 8 }, { half: 13, tall: 4 }];

function composeHeap(step) {
    const canvas = new Canvas();
    drawHeap(canvas, MIDDLE, FLOOR, HEAPS[step], step);
    return canvas;
}

const GROWS = 6; // drawings until it is whole
const COLORS = 5; // and until it has its colors

/** The sand of a color of the kitten: the lighter it is, the lighter its sand. */
function sandOf(color, loose) {
    const [red, green, blue] = kitten.PALETTE[color];
    const light = (red * 0.5 + green * 0.4 + blue * 0.1) / 255;
    if (light < 0.25) {
        return 'g';
    }
    if (light < 0.5) {
        return '1';
    }
    if (light < 0.68) {
        return loose > 0.8 ? 'h' : 'G';
    }
    return light < 0.85 && loose <= 0.85 ? 'h' : 'l';
}

/** It grows from the ground up, and so do its colors. It is about to wash itself, as if nothing had happened. */
function composeMould(step) {
    const grown = Math.min(1, (step + 1) / GROWS);
    const colored = Math.max(0, step + 1 - GROWS) / (COLORS + 1);
    const canvas = new Canvas();
    kitten.draw('groom', 0).each((x, y, color) => {
        if (color === '.') {
            return;
        }
        const high = (FLOOR - y) / 28;
        const loose = grain(x, y);
        if (grown < 1 && grown * 1.35 - high - loose * 0.3 <= 0) {
            return;
        }
        const hasColor = colored > 0 && colored * 1.4 - high - loose * 0.3 > 0;
        canvas.set(x, y, hasColor ? OWN + color : sandOf(color, loose));
    });
    return canvas;
}

const drawEach = (count, compose) => Array.from({ length: count }, (_, step) => compose(step));
const balls = () => drawEach(BALLS.length, composeBall);
const glasses = () => drawEach(SAND_LEFT.length, composeGlass);
const heaps = () => drawEach(HEAPS.length, composeHeap);
const moulds = () => drawEach(GROWS + COLORS, composeMould);

// Where each kind goes in the two cells that the dragon leaves free in its sheet: the corner of the first drawing, from
// the first of those cells, and how many there are in a row. Only a part of each one is there: `width` by `height`,
// from `column` and `row`.
const BLOCKS = {
    ball: { left: 0, top: 0, perRow: 3, column: 4, row: 5, width: 24, height: 24, draw: balls },
    heap: { left: 0, top: 48, perRow: 2, column: 0, row: 16, width: 32, height: 16, draw: heaps },
    mould: { left: 85, top: 0, perRow: 4, column: 6, row: 5, width: 20, height: 27, draw: moulds },
};

module.exports = { PALETTE, BLOCKS, glasses };
