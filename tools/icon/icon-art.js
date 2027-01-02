'use strict';
/*
    The icon of the addon: the kitten looks over its bar of experience, with its
    paws on it. It is drawn in 32x32, so that it is still read in the 16 pixels
    of the addon list.
*/

const SIZE = 32;
const CENTER = SIZE / 2;

const GROUND = ['#1b1140', '#2a1a5e', '#3f2a86', '#5a3fb0']; // from the corners to behind the head
const GROUND_LIGHT = { x: CENTER, y: 14, reach: 19 };
const GOLD = { light: '#ffe9a0', mid: '#f0b545', dark: '#a8692a', deep: '#5d3517' };
const SHINE = 12; // how far the light of the frame comes from its first corner
const FUR = {
    edge: '#2e1410',
    light: '#ffc06a',
    mid: '#f79a3c',
    dark: '#d8702a',
    stripe: '#a8481e',
    white: '#fff6e6',
    shade: '#ecd3b6',
    pink: '#f59a9a',
};
const BAR = { left: 2, top: 24, width: 28, full: 20, edge: '#0d0718', empty: '#2b2442', tip: '#fffbe0' };
const BAR_ROWS = ['#fff0ac', '#ffd257', '#ffd257', '#f0a53a', '#f0a53a', '#c5742a'];

const EYE = ['.KKKK.', 'KPPPPK', 'KWWPPK', 'KWWPPK', 'KPPPgK', 'KGggGK', '.GGGG.'];
const EYE_COLORS = { K: FUR.edge, P: '#14201c', W: '#ffffff', G: '#4fd06a', g: '#b9ff9a' };
const EYES = [
    [7, 13],
    [19, 13],
];

/** In which order the pixels of a 4x4 square take the next color, so that two colors mix without a line. */
const DITHER = [
    [0, 8, 2, 10],
    [12, 4, 14, 6],
    [3, 11, 1, 9],
    [15, 7, 13, 5],
];
const DITHER_SIZE = DITHER.length;

/** A drawing: a color for each pixel, or null where it is clear. */
class Drawing {
    constructor() {
        this.rows = Array.from({ length: SIZE }, () => new Array(SIZE).fill(null));
    }

    get(x, y) {
        return this.rows[y]?.[x] ?? null;
    }

    set(x, y, color) {
        if (x >= 0 && y >= 0 && x < SIZE && y < SIZE) {
            this.rows[y][x] = color;
        }
    }

    rect(left, top, width, height, color) {
        for (let y = top; y < top + height; y++) {
            for (let x = left; x < left + width; x++) {
                this.set(x, y, color);
            }
        }
    }

    /** Paints the pixels whose center is in a shape. */
    fill(isInside, getColor) {
        for (let y = 0; y < SIZE; y++) {
            for (let x = 0; x < SIZE; x++) {
                if (isInside(x + 0.5, y + 0.5)) {
                    this.set(x, y, getColor(x, y));
                }
            }
        }
    }

    /** Puts another drawing on top, with a contour around it. */
    add(other, edge) {
        for (let y = 0; y < SIZE; y++) {
            for (let x = 0; x < SIZE; x++) {
                const touches =
                    other.get(x - 1, y) || other.get(x + 1, y) || other.get(x, y - 1) || other.get(x, y + 1);
                const color = other.get(x, y) ?? (touches ? edge : null);
                if (color) {
                    this.set(x, y, color);
                }
            }
        }
    }
}

/** power: 2 is an ellipse, and more than that is squarer. */
const ellipse = (centerX, centerY, radiusX, radiusY, power = 2) => (x, y) =>
    Math.abs((x - centerX) / radiusX) ** power + Math.abs((y - centerY) / radiusY) ** power <= 1;

function triangle(first, second, third) {
    const side = (x, y, from, to) => (x - to[0]) * (from[1] - to[1]) - (from[0] - to[0]) * (y - to[1]);
    return (x, y) => {
        const sides = [side(x, y, first, second), side(x, y, second, third), side(x, y, third, first)];
        return sides.every((value) => value >= 0) || sides.every((value) => value <= 0);
    };
}

function drawGround(drawing) {
    const last = GROUND.length - 1;
    drawing.fill(
        () => true,
        (x, y) => {
            const distance = Math.hypot(x + 0.5 - GROUND_LIGHT.x, y + 0.5 - GROUND_LIGHT.y);
            const light = Math.max(0, 1 - distance / GROUND_LIGHT.reach) * last;
            const step = (DITHER[y % DITHER_SIZE][x % DITHER_SIZE] + 0.5) / DITHER_SIZE ** 2;
            return GROUND[Math.min(last, Math.floor(light + step))];
        },
    );
}

function drawHead() {
    const head = new Drawing();
    for (const side of [-1, 1]) {
        const at = (x) => CENTER + side * x;
        const fur = side < 0 ? FUR.light : FUR.mid;
        head.fill(triangle([at(11), 4], [at(3.2), 10], [at(11.4), 15]), () => fur);
        head.fill(triangle([at(9.7), 7], [at(5.8), 11], [at(9.8), 13]), () => FUR.pink);
    }
    head.fill(ellipse(CENTER, 17, 11.6, 8.6, 2.5), (x, y) => {
        const shadow = (x - CENTER) * 0.28 + (y - CENTER);
        if (shadow < -5.5) {
            return FUR.light;
        }
        return shadow < 4.6 ? FUR.mid : FUR.dark;
    });
    head.rect(15, 9, 2, 4, FUR.stripe);
    head.rect(12, 9, 1, 3, FUR.stripe);
    head.rect(19, 9, 1, 3, FUR.stripe);
    for (const y of [17, 20]) {
        head.rect(5, y, 2, 1, FUR.stripe);
        head.rect(25, y, 2, 1, FUR.stripe);
    }
    head.fill(ellipse(CENTER, 22.6, 4.6, 3.2), () => FUR.white);
    for (const [left, top] of EYES) {
        EYE.forEach((row, y) => {
            [...row].forEach((key, x) => {
                if (key !== '.') {
                    head.set(left + x, top + y, EYE_COLORS[key]);
                }
            });
        });
    }
    head.rect(15, 20, 2, 1, FUR.pink);
    head.rect(15, 21, 2, 1, FUR.edge);
    return head;
}

function drawBar(drawing) {
    drawing.rect(BAR.left, BAR.top - 1, BAR.width, 1, BAR.edge);
    drawing.rect(BAR.left, BAR.top, BAR.width, BAR_ROWS.length, BAR.empty);
    BAR_ROWS.forEach((color, y) => drawing.rect(BAR.left, BAR.top + y, BAR.full, 1, color));
    drawing.rect(BAR.left + BAR.full, BAR.top, 1, BAR_ROWS.length, BAR.tip);
}

function drawPaws(drawing) {
    for (const left of [6, 21]) {
        const paw = new Drawing();
        paw.fill(ellipse(left + 2.5, 24.4, 2.9, 2.1, 2.6), (x, y) => (y > BAR.top ? FUR.shade : FUR.white));
        drawing.add(paw, FUR.edge);
        drawing.set(left + 2, BAR.top + 1, FUR.edge);
    }
}

/** Two pixels of gold, with the light from the first corner and the other corners cut. */
function drawFrame(drawing) {
    const last = SIZE - 1;
    for (let i = 0; i < SIZE; i++) {
        drawing.set(i, 0, GOLD.mid);
        drawing.set(0, i, GOLD.mid);
        drawing.set(i, last, GOLD.dark);
        drawing.set(last, i, GOLD.dark);
    }
    for (let i = 1; i < last; i++) {
        const color = i < SHINE ? GOLD.light : GOLD.mid;
        drawing.set(i, 1, color);
        drawing.set(1, i, color);
        drawing.set(i, last - 1, GOLD.deep);
        drawing.set(last - 1, i, GOLD.deep);
    }
    for (const x of [0, last]) {
        for (const y of [0, last]) {
            drawing.set(x, y, null);
        }
    }
}

/** The icon, as rows of colors "#rrggbb", or null where it is clear. */
function drawIcon() {
    const drawing = new Drawing();
    drawGround(drawing);
    drawing.add(drawHead(), FUR.edge);
    drawBar(drawing);
    drawPaws(drawing);
    drawFrame(drawing);
    return drawing.rows;
}

/** The icon as the bytes of an image, with each pixel that many times as large. */
function renderIcon(times) {
    const OPAQUE = 255;
    const toBytes = (color) => (color ? [...Buffer.from(color.slice(1), 'hex'), OPAQUE] : [0, 0, 0, 0]);
    const lines = drawIcon().map((row) => row.flatMap((color) => new Array(times).fill(toBytes(color)).flat()));
    return Buffer.from(lines.flatMap((line) => new Array(times).fill(line).flat()));
}

module.exports = { SIZE, renderIcon };
