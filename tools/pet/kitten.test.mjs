// Nothing of the kitten is cut by the edge of its cell: in the game it would be seen without an ear, or with its tail
// ending in a straight line.
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { test } from 'node:test';

const require = createRequire(import.meta.url);
const { SIZE } = require('./murloc-art.js');
const { PALETTE, DRAWINGS, GESTURES, draw } = require('./kitten-art.js');

// What is under the water goes on under the cell, and is not seen.
const IN_WATER = ['swim', 'fish'];

for (const gesture of GESTURES) {
    test(`every drawing of ${gesture} fits in its cell`, () => {
        const bottom = IN_WATER.includes(gesture) ? Infinity : SIZE;
        for (let i = 0; i < DRAWINGS; i++) {
            const cut = [];
            let drawn = 0;
            draw(gesture, i).each((x, y, color) => {
                if (color === '.') {
                    return;
                }
                assert.ok(PALETTE[color], `unknown color '${color}'`);
                drawn++;
                if (x < 0 || y < 0 || x >= SIZE || y >= bottom) {
                    cut.push([x, y]);
                }
            });
            assert.ok(drawn > 0, `drawing ${i + 1} is empty`);
            assert.deepEqual(cut, [], `drawing ${i + 1}`);
        }
    });
}
