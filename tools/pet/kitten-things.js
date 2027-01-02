'use strict';
/*
    XPLedger - what is around the kitten (pixel art): where it rides and hides, the gold of a boss, and water.

    Each one is drawn on the kitten that it gets, over what it has already.
*/

const { SIZE, stamp } = require('./murloc-art');

/** Fills columns and rows, both ends included. `color` may depend on the place. */
function fill(canvas, [left, right], [top, bottom], color) {
    for (let y = top; y <= bottom; y++) {
        for (let x = left; x <= right; x++) {
            canvas.set(x, y, typeof color === 'function' ? color(x, y) : color);
        }
    }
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
// Water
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

module.exports = { bag, barrel, crate, chestLid, chestGold, chestFront, water };
