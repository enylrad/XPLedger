'use strict';
/*
    Levelkin - what is around the kitten (pixel art): where it rides and hides, the gold of a boss, water, fire, and
    the shadows that it casts when it sleeps.

    Each one is drawn on the kitten that it gets, over what it has already.
*/

const { SIZE, PAD, Canvas, ellipse, capsule, stamp } = require('./murloc-art');

const NEIGHBOURS = [[1, 0], [-1, 0], [0, 1], [0, -1]];

/** Fills columns and rows, both ends included. `color` may depend on the place. */
function fill(canvas, [left, right], [top, bottom], color) {
    for (let y = top; y <= bottom; y++) {
        for (let x = left; x <= right; x++) {
            canvas.set(x, y, typeof color === 'function' ? color(x, y) : color);
        }
    }
}

/** A filled shape, from its corners. */
function polygon(canvas, points, color) {
    fill(canvas, [-PAD, SIZE + PAD - 1], [-PAD, SIZE + PAD - 1], (x, y) => {
        const middleY = y + 0.5;
        const crossed = points.filter(([ax, ay], i) => {
            const [bx, by] = points[(i + 1) % points.length];
            return (ay > middleY) !== (by > middleY) && x + 0.5 < (bx - ax) * (middleY - ay) / (by - ay) + ax;
        });
        return crossed.length % 2 ? color : canvas.get(x, y);
    });
}

//------------------------------------------------------------------------------
// What it gets into
//------------------------------------------------------------------------------

/** The bag of the saddle, where it travels. Its clasp is of gold. */
function bag(kitten, y) {
    kitten.layer((canvas) => {
        for (let row = 0; row < 10; row++) {
            const half = row === 0 || row === 9 ? 9 : 10;
            fill(canvas, [15 - half, 14 + half], [21 + y + row, 21 + y + row], (x) => {
                if (row < 1) {
                    return 'e';
                }
                return x > 12 + half || row > 7 ? 'd' : 'w';
            });
        }
    });
    for (let x = 7; x < 24; x += 2) {
        kitten.light([[x, 28 + y]], 'e');
    }
    kitten.layer((canvas) => fill(canvas, [13, 16], [23 + y, 28 + y], 'd'));
    stamp(kitten.figure, ['YYYY', 'Y..Y', 'YYYY'], 13, 27 + y);
}

/** The barrel where it floats. */
function barrel(kitten, y) {
    kitten.layer((canvas) => [10, 10, 11, 11, 11, 11, 11, 10, 9, 8].forEach((half, row) => {
        const isHoop = row === 2 || row === 6;
        fill(canvas, [15 - half, 14 + half], [22 + y + row, 22 + y + row], (x) => {
            const isShade = x > 20;
            if (isHoop) {
                return isShade ? 's' : 'S';
            }
            return isShade || (x + 1) % 5 === 0 ? 'd' : 'w';
        });
    }));
}

/** One that it wears upside down, with a slot for its eyes. Its edges are `left`, `right`, and the floor. */
const WORN = { left: 7, right: 28, height: 15, floor: 30, tape: [17, 19], slot: [11, 25], eyes: [13, 20] };
// Where each paw is, and the part of the step in which it is.
const WORN_PAWS = [[12, 0], [16, 0.5], [20, 0.5], [24, 0]];

const WIDE_EYE = ['.II.', 'IPPI', 'IPPI', '.II.'];

/**
 * The kitten under its box. `rise` is how far the box is from the ground, `step` the moment of its paws from 0 to 1, or
 * nothing when it is still, `look` where its eyes look and `wag` how much its tail turns.
 */
function wornBox(kitten, { rise = 0, step, look = 0, isShut = false, wag = 0 }) {
    const top = WORN.floor - WORN.height - rise;
    const bottom = WORN.floor - rise;
    kitten.tail(8, bottom - 2, 150 + wag, -6, -16);
    if (step !== undefined) {
        WORN_PAWS.forEach(([x, late]) => {
            const moment = (step + late) * Math.PI * 2;
            kitten.paw(x + Math.cos(moment) * 1.6, 29.3 - Math.max(0, Math.sin(moment)) * 1.4, 1.9, 1.6);
        });
    }
    kitten.layer((canvas) => {
        fill(canvas, [WORN.left, WORN.right], [top, bottom], (x, y) => {
            if (y === top || x === WORN.left) {
                return 'e';
            }
            return y === bottom || x === WORN.right ? 'd' : 'w';
        });
        fill(canvas, WORN.tape, [top, top + 3], 'e');
        fill(canvas, WORN.slot, [top + 5, top + 9], 'P');
    });
    const eye = isShut ? ['....', '....', 'IIII'] : WIDE_EYE;
    WORN.eyes.forEach((x) => stamp(kitten.figure, eye, x + look, top + 5));
}

/** The same one on its back. `tilt` is how many rows its front goes down for each column. */
function tiltedBox(kitten, { bottom, tilt }) {
    const height = WORN.height - 1;
    const top = bottom - height;
    const lowAt = (x) => Math.round((x - 17.5) * tilt);
    kitten.layer((canvas) => {
        fill(canvas, [WORN.left, WORN.right], [top - 4, bottom + 4], (x, y) => {
            const row = y - lowAt(x) - top;
            if (row < 0 || row > height) {
                return '.';
            }
            if (row >= 5 && row <= 9 && x >= 12 && x <= 26) {
                return 'P';
            }
            if (row === 0 || x === WORN.left || (row < 4 && x >= WORN.tape[0] && x <= WORN.tape[1])) {
                return 'e';
            }
            return row === height || x === WORN.right ? 'd' : 'w';
        });
    });
    [15, 22].forEach((x) => stamp(kitten.figure, WIDE_EYE, x, top + 5 + lowAt(x + 1)));
}

/** In the air over its head, with nobody behind the slot. It is seen from lower, so it is not as high. */
function hatBox(kitten, { bottom, tilt }) {
    const height = 11;
    const left = WORN.left + 1;
    const top = bottom - height;
    const lowAt = (x) => Math.round((x - 18.5) * tilt);
    kitten.layer((canvas) => {
        fill(canvas, [left, WORN.right], [top - 4, bottom + 4], (x, y) => {
            const row = y - lowAt(x) - top;
            if (row < 0 || row > height) {
                return '.';
            }
            if (row >= 4 && row <= 7 && x >= 12 && x <= 25) {
                return 'P';
            }
            if (row === 0 || x === left || (row < 3 && x >= WORN.tape[0] && x <= WORN.tape[1])) {
                return 'e';
            }
            return row === height || x === WORN.right ? 'd' : 'w';
        });
    });
}

/** The box where it hides, with its corners of steel. */
function crate(kitten) {
    kitten.layer((canvas) => {
        fill(canvas, [5, 26], [20, 30], (x, y) => {
            if (y >= 22 && y <= 28 && x >= 7 && x <= 24) {
                return y === 25 ? 'd' : 'w';
            }
            return y === 21 || y === 30 || x === 26 ? 'd' : 'e';
        });
        for (let i = 0; i < 7; i++) {
            fill(canvas, [9 + i * 2, 10 + i * 2], [28 - i, 28 - i], 'e');
        }
    });
    stamp(kitten.figure, ['SS', 'S.'], 5, 20);
    stamp(kitten.figure, ['SS', '.S'], 25, 20);
    stamp(kitten.figure, ['S.', 'SS'], 5, 29);
    stamp(kitten.figure, ['.S', 'SS'], 25, 29);
}

//------------------------------------------------------------------------------
// The chest of a boss. The kitten is drawn between its lid, its gold and its front.
//------------------------------------------------------------------------------

function chestLid(kitten) {
    kitten.layer((canvas) => {
        fill(canvas, [7, 24], [10, 11], 'y');
        fill(canvas, [5, 26], [12, 18], (x) => (x < 7 || x > 24 ? 'y' : 'd'));
    });
}

/** `moment` moves its surface. */
function chestGold(kitten, moment) {
    kitten.layer((canvas) => {
        for (let x = 6; x < 26; x++) {
            const top = 20 + Math.round(Math.sin(x * 1.3 + moment) * 0.9) + (Math.abs(x - 16) > 7 ? 1 : 0);
            fill(canvas, [x, x], [top, 23], (_, y) => (y === top || (x * 2 + y) % 5 ? 'Y' : 'y'));
        }
    });
}

function chestFront(kitten) {
    kitten.layer((canvas) => {
        fill(canvas, [5, 26], [23, 30], (x, y) => {
            if (y === 23 || y === 30 || x < 7 || x > 24) {
                return y === 30 || x === 26 ? 'y' : 'Y';
            }
            return y === 26 ? 'd' : 'w';
        });
        fill(canvas, [14, 17], [23, 27], (x, y) => (y > 26 ? 'y' : 'Y'));
    });
    stamp(kitten.figure, ['KK', 'KK'], 15, 25);
}

//------------------------------------------------------------------------------
// Water, fire and shadows
//------------------------------------------------------------------------------

/** Water from a row down and from a column to the right. `moment` moves its waves. */
function water(kitten, y, moment, left = 0) {
    for (let x = left; x < SIZE; x++) {
        const top = y + (Math.sin((x + moment) * 0.8) > 0.3 ? 0 : 1);
        fill(kitten.figure, [x, x], [top, SIZE - 1], (_, row) => {
            return row === top || (x * 3 + row * 5 + moment) % 11 === 0 ? 'a' : 'A';
        });
    }
}

/** A flame to the right, from a point. */
function flame(kitten, x, y, { long, wide }) {
    const at = (points) => points.map(([along, across]) => [x + along, y + across]);
    kitten.layer((canvas) => polygon(canvas, at([
        [0, 0], [long * 0.45, -wide], [long * 0.6, -wide * 0.5], [long, -wide * 1.1], [long * 0.8, 0],
        [long, wide * 0.9], [long * 0.5, wide],
    ]), 'R'));
    polygon(kitten.figure, at([
        [1, 0], [long * 0.45, 1 - wide], [long * 0.75, -0.5], [long * 0.8, wide * 0.5], [long * 0.45, wide - 1],
    ]), 'Y');
    polygon(kitten.figure, at([[1, 0], [long * 0.35, -1], [long * 0.55, 0], [long * 0.35, 1.2]]), 'W');
}

function smoke(kitten, x, y, size) {
    kitten.layer((canvas) => {
        ellipse(canvas, x, y, size, size * 0.8, 'X');
        ellipse(canvas, x + size, y - size * 0.7, size * 0.7, size * 0.6, 'L');
    });
}

/** A shadow has no black line: its edge is only darker. */
function shadow(kitten, drawShape) {
    const canvas = new Canvas(PAD);
    drawShape(canvas);
    canvas.each((x, y, color) => {
        if (color !== '.') {
            const isEdge = NEIGHBOURS.some(([ox, oy]) => canvas.get(x + ox, y + oy) === '.');
            kitten.figure.set(x, y, isEdge ? 'z' : 'Z');
        }
    });
}

function catShadow(kitten) {
    shadow(kitten, (canvas) => {
        ellipse(canvas, 17, 15, 6.6, 5.4, 'Z');
        polygon(canvas, [[11, 13], [11, 5], [16, 10]], 'Z');
        polygon(canvas, [[18, 10], [23, 5], [23, 13]], 'Z');
        ellipse(canvas, 19, 21, 8, 5, 'Z');
    });
}

// The shadow that is not the one of a cat: it grows, opens its wings and flaps them. `down` is how much lower its head
// is, and `nearWing` the same for the wing of this side, so that the head is seen. `lights` are its eye and its fire.
const DRAGON_SHADOWS = [
    { wing: [[18, 20], [21, 13], [24, 10], [25, 14], [27, 18], [24, 20]], down: 5, nearWing: 1, lights: [] },
    {
        wing: [[18, 17], [22, 9], [27, 6], [27, 11], [30, 14], [27, 15], [26, 19], [22, 18]],
        down: 2, nearWing: 4, lights: [],
    },
    {
        wing: [[18, 16], [22, 6], [30, 1], [29.5, 6], [32, 10], [28.5, 11], [28.5, 15], [24.5, 14.5], [22, 19]],
        down: 0, nearWing: 2, lights: [[14, 6], [15, 6]],
    },
    {
        wing: [[18, 15], [23, 8], [31, 6], [30, 10.5], [32, 15], [28, 15], [27, 19], [23.5, 17.5], [21, 20]],
        down: 0, nearWing: 4, lights: [[14, 6], [15, 6], [7, 7], [5, 6], [6, 9]],
    },
];

/** `moment` is one of DRAGON_SHADOWS, from 0. */
function dragonShadow(kitten, moment) {
    const { wing, down, nearWing, lights } = DRAGON_SHADOWS[moment];
    shadow(kitten, (canvas) => {
        polygon(canvas, wing, 'Z');
        polygon(canvas, wing.map(([x, y]) => [Math.max(1, 30.5 - x), y + nearWing]), 'Z');
        capsule(canvas, 17, 24, 17.5, 10 + down, 2.5, 'Z'); // neck
        ellipse(canvas, 16, 7 + down, 3.4, 2.7, 'Z');
        capsule(canvas, 14, 7.6 + down, 10.5, 8 + down, 1.6, 'Z'); // muzzle
        polygon(canvas, [[15, 6 + down], [18.5, 0.5 + down], [17.5, 6.5 + down]], 'Z'); // horns
        polygon(canvas, [[17, 7 + down], [22, 2.5 + down], [19, 8.5 + down]], 'Z');
    });
    kitten.light(lights, 'Y');
}

module.exports = {
    bag, barrel, crate, wornBox, tiltedBox, hatBox, chestLid, chestGold, chestFront, water, flame, smoke, catShadow,
    dragonShadow,
};
