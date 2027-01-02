// The sand dragon is made of sand, and not of the black lines of the others. Its eyes and its mouth say what it does.
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { test } from 'node:test';

const require = createRequire(import.meta.url);
const { PAD, Canvas } = require('./murloc-art.js');
const { PALETTE } = require('./dragon-shapes.js');
const { drawWing, drawHead } = require('./dragon-parts.js');
const { WIDTH, HEIGHT, FRAMES, draw } = require('./dragon-art.js');

const LOOSE_GRAINS = 1; // what may fly out of a cell
const POSE = { headX: 45, headY: 40, look: 0, jaw: 0, wing: 0, open: 1, lid: 0.2, mood: 'loom' };

/** How many pixels of each color `draw(figure)` leaves. */
function countColors(draw) {
    const figure = new Canvas(PAD, WIDTH);
    draw(figure);
    const counts = {};
    figure.each((x, y, color) => {
        if (color !== '.') {
            assert.ok(PALETTE[color], `unknown color '${color}'`);
            counts[color] = (counts[color] || 0) + 1;
        }
    });
    return counts;
}

const headOf = (changes) => countColors((figure) => drawHead(figure, { ...POSE, ...changes }, 0, () => 'G'));

test('there is fire in its mouth only when it opens', () => {
    assert.equal(headOf({ jaw: 0 }).O, undefined);
    assert.ok(headOf({ jaw: 0.9 }).O > 0);
});

test('its eyes are green, brighter when it breathes fire, and not seen when they are closed', () => {
    const { I: iris, i: lit } = headOf({});
    const firing = headOf({ mood: 'fire' });
    assert.ok(iris > 0);
    assert.ok(firing.i > lit, 'they are not brighter');
    assert.equal(headOf({ lid: 1 }).I, undefined);
});

test('the far wing is darker than the near one, and both come apart in grains', () => {
    const wing = (side, flow) => countColors((figure) => drawWing(figure, [45, 45], side, POSE, flow));
    const near = wing(-1, 0);
    const far = wing(1, 0);
    assert.ok(near.w > 0 && !near.N, 'the near one');
    assert.ok(far.N > 0 && !far.w, 'the far one');
    assert.notDeepEqual(wing(-1, 1), near, 'its sand does not run');
});

test('it rises from a heap of sand, nothing of it is cut by its cell, and a heap is left', () => {
    const drawn = Array.from({ length: FRAMES }, (_, frame) => {
        let count = 0;
        let cut = 0;
        draw(frame).each((x, y, color) => {
            if (color !== '.') {
                count++;
                cut += x < 0 || y < 0 || x >= WIDTH || y >= HEIGHT ? 1 : 0;
            }
        });
        assert.ok(cut <= LOOSE_GRAINS, `drawing ${frame}: ${cut} pixels`);
        return count;
    });
    const largest = Math.max(...drawn);
    assert.ok(drawn[0] > 0 && drawn[0] < largest / 3, 'the first one is not a heap');
    assert.ok(drawn.at(-1) > 0 && drawn.at(-1) < largest / 3, 'the last one is not a heap');
});
