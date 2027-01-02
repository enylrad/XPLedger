// The ball, the heaps and the kitten of sand share two cells of the sheet of the dragon: none is cut, and none is over
// another. And the last one is the kitten, so that nothing jumps when its own sheet follows.
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { test } from 'node:test';

const require = createRequire(import.meta.url);
const { PALETTE, BLOCKS, glasses } = require('./sand-art.js');
const dragon = require('./dragon-art.js');
const kitten = require('./kitten-art.js');

const FREE_CELLS = 2;

for (const [name, { left, top, perRow, column, row, width, height, draw }] of Object.entries(BLOCKS)) {
    test(`the whole of each drawing is in the sheet: ${name}`, () => {
        draw().forEach((drawing, i) => {
            const { minX, maxX, minY, maxY } = drawing.bounds();
            assert.ok(minX >= column && maxX < column + width, `drawing ${i + 1}, columns ${minX} to ${maxX}`);
            assert.ok(minY >= row && maxY < row + height, `drawing ${i + 1}, rows ${minY} to ${maxY}`);
        });
        assert.ok(left + perRow * width <= FREE_CELLS * dragon.WIDTH, 'it is too wide');
        assert.ok(top + Math.ceil(draw().length / perRow) * height <= dragon.HEIGHT, 'it is too tall');
    });
}

test('no drawing is over another', () => {
    const taken = new Set();
    Object.entries(BLOCKS).forEach(([name, { left, top, perRow, width, height, draw }]) => draw().forEach((_, i) => {
        for (let y = 0; y < height; y++) {
            for (let x = 0; x < width; x++) {
                const place = [left + (i % perRow) * width + x, top + Math.floor(i / perRow) * height + y].join();
                assert.ok(!taken.has(place), `${name} ${i + 1}: ${place}`);
                taken.add(place);
            }
        }
    }));
});

test('the kitten of sand ends as the one that washes itself', () => {
    const last = BLOCKS.mould.draw().at(-1);
    kitten.draw('groom', 0).each((x, y, color) => {
        assert.equal(PALETTE[last.get(x, y)], kitten.PALETTE[color] && PALETTE[`own ${color}`], `${x}, ${y}`);
    });
});

test('the sand of the hourglass runs out, and then it opens its eyes', () => {
    const count = (drawing, colors, from, to) => {
        let found = 0;
        drawing.each((x, y, color) => {
            found += y >= from && y < to && x > 7 && x < 24 && colors.includes(color) ? 1 : 0;
        });
        return found;
    };
    const drawings = glasses();
    const above = drawings.map((drawing) => count(drawing, 'hlG1', 8, 16));
    assert.ok(above.every((sand, i) => i === 0 || sand <= above[i - 1]), above.join());
    assert.ok(above[0] > 0 && above.at(-1) === 0, above.join());
    const eyes = drawings.map((drawing) => count(drawing, 'I', 8, 16));
    assert.ok(eyes[0] === 0 && eyes.at(-1) > 0, eyes.join());
});
