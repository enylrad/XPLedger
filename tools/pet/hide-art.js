'use strict';
/*
    Levelkin - How each pet hides with a player in stealth (pixel art).

    The murloc carries a bush, Nihil sinks into a rift of the Void and the kitten goes under a box. There are two rows
    for each one, as the sheets of the species have no room left: how it goes, and how it waits. They are made of eight
    drawings of their own, with nothing between them.
*/

const murloc = require('./murloc-art');
const voidling = require('./void-art');
const kitten = require('./kitten-art');

const { PAD, Canvas, ellipse } = murloc;

const DRAWINGS = 8;
const drawEach = (draw) => Array.from({ length: DRAWINGS }, (_, i) => draw(i));

//------------------------------------------------------------------------------
// The murloc, inside a bush. Its eyes look out between the leaves, and its crest as if it were a flower.
//------------------------------------------------------------------------------

const BUSH_PALETTE = Object.assign({}, murloc.PALETTE, {
    1: [42, 104, 88, 255],  // leaves
    2: [26, 72, 66, 255],   // leaves, shade
    3: [86, 158, 112, 255], // leaves, highlight
});

const FLOOR = 30; // last row of the bush when it is on the ground
// Each one is the center and the radius of a round part.
const BUSH = [
    [9, 22, 4.6], [23, 22, 4.6], [11, 17, 4.4], [21, 17, 4.4], [16, 14.6, 4.6], [16, 24, 6.5],
    [8, 27, 4], [24, 27, 4], [12.5, 27, 4], [19.5, 27, 4],
];
const LEAVES = [
    [7, 22], [14, 12], [18, 13], [24, 22], [10, 24], [15, 21], [21, 25], [14, 27], [6, 27], [25, 27], [18, 28],
    [9, 19], [15, 16],
];
const BERRIES = [[9, 23], [21, 21], [15, 26], [25, 28]];

/** `rise` is how far the bush is from the ground, and `rustle` how much its leaves move. */
function drawBush(rise, rustle) {
    const bush = new Canvas(PAD);
    BUSH.forEach(([x, y, radius], i) => {
        ellipse(bush, x + (i % 2 ? rustle : -rustle) * 0.5, y - rise, radius, radius * 0.92, '1');
    });
    bush.each((x, y, color) => {
        if (color !== '.' && y > FLOOR - rise) {
            bush.set(x, y, '.');
        }
    });
    bush.autoshade('1', '2', '3');
    LEAVES.forEach(([x, y], i) => {
        const left = x + (i % 2 ? rustle : 0);
        bush.set(left, y - rise, '3');
        bush.set(left + 1, y - rise, '3');
        bush.set(left + 1, y - rise + 1, '2');
    });
    BERRIES.forEach(([x, y]) => bush.set(x, y - rise, 'R'));
    return bush.outline();
}

const isCrest = (x, y) => y < 11 && x > 9 && x < 22;
const isFoot = (y) => y > 24;
const isEye = (x, y) => y > 11 && y < 20 && ((x > 7 && x < 14) || (x > 17 && x < 24));

function composeBush({ pose, rise = 0, rustle = 0 }) {
    const out = new Canvas();
    const figure = murloc.compose({ arms: ['down', 'down'], ...pose });
    const low = pose.dy; // how far it is from where it stands
    const show = (isShown, up = 0) => figure.each((x, y, color) => {
        if (color !== '.' && isShown(x, y, color)) {
            out.set(x, y - up, color);
        }
    });
    show((x, y) => isCrest(x, y - low), 2 + (rise ? 1 : low));
    if (rise) {
        show((x, y) => isFoot(y));
    }
    out.draw(drawBush(rise, rustle));
    show((x, y, color) => 'WPK'.includes(color) && isEye(x, y - low));
    return out;
}

const BUSH_STEPS = ['step1', 'step1', 'stand', 'stand', 'step2', 'step2', 'stand', 'stand'];
const BUSH_LOOKS = ['look', 'look', 'open', 'closed', 'lookRight', 'lookRight', 'open', 'open'];

const goInBush = (i) => {
    const isStep = i % 4 < 2;
    return composeBush({
        pose: { eyes: i < DRAWINGS / 2 ? 'look' : 'lookRight', legs: BUSH_STEPS[i], dy: isStep ? -2 : -1 },
        rise: isStep ? 4 : 3,
        rustle: isStep ? 1 : 0,
    });
};
const waitInBush = (i) => {
    const isLast = i === DRAWINGS - 1;
    return composeBush({ pose: { eyes: BUSH_LOOKS[i], dy: isLast ? 4 : 3 }, rustle: isLast ? 1 : 0 });
};

//------------------------------------------------------------------------------
// Nihil, sunk into a rift on the ground, with its horns and its eyes out
//------------------------------------------------------------------------------

const RIFT = { x: 16, y: 27.6, rx: 12, ry: 3 };
const RIFT_EDGE = 1.6; // rows of the rift that are in front of it

function riftColor(nx, ny, moment) {
    const distance = Math.hypot(nx, ny);
    if (distance > 0.66) {
        return distance > 0.84 ? 'e' : 'X';
    }
    const arm = (Math.atan2(ny, nx) * 2 + distance * 5 + moment * Math.PI / 2 + 20) % Math.PI;
    return arm < 0.8 ? 'x' : 'P';
}

/** `wider` is how much wider the rift is, and `moment` turns it. */
function composeRift({ pose, wider = 0, moment }) {
    const out = new Canvas();
    const rift = new Canvas(PAD);
    const rx = RIFT.rx + wider;
    ellipse(rift, RIFT.x, RIFT.y, rx, RIFT.ry, (nx, ny) => riftColor(nx, ny, moment));
    out.draw(rift);
    voidling.compose({ arms: ['down', 'down'], twinkle: moment % 4 < 2, ...pose }).each((x, y, color) => {
        const nx = (x + 0.5 - RIFT.x) / rx;
        const isOut = Math.abs(nx) < 1 && y < RIFT.y + Math.sqrt(1 - nx * nx) * RIFT.ry - RIFT_EDGE;
        if (color !== '.' && isOut) {
            out.set(x, y, color);
        }
    });
    return out;
}

const RIFT_WIDER = [0, 1, 1.5, 1, 0, 1, 1.5, 1];
const RIFT_LOOKS = ['look', 'look', 'open', 'closed', 'open', 'open', 'open', 'open'];

const goInRift = (i) => composeRift({
    pose: { eyes: 'look', shear: -0.1, dy: [9, 9, 8, 8, 9, 9, 10, 10][i], horns: [[1.5, 1.5], [1.5, 1.5]] },
    wider: RIFT_WIDER[i],
    moment: i,
});
const waitInRift = (i) => composeRift({
    pose: { eyes: RIFT_LOOKS[i], side: i === 4 || i === 5, dy: [10, 10, 11, 13, 10, 10, 12, 15][i] },
    wider: i === DRAWINGS - 1 ? -2 : 0,
    moment: i,
});

//------------------------------------------------------------------------------
// The sheets: the rows of `sneak` and of `hide`, as in UI/Pet/Sprite.lua
//------------------------------------------------------------------------------

const SHEETS = [
    { file: 'MurlocHide', palette: BUSH_PALETTE, drawRows: () => [drawEach(goInBush), drawEach(waitInBush)] },
    { file: 'VoidHide', palette: voidling.PALETTE, drawRows: () => [drawEach(goInRift), drawEach(waitInRift)] },
    {
        file: 'KittenHide',
        palette: kitten.PALETTE,
        drawRows: () => [kitten.drawGesture('sneak'), kitten.drawGesture('hide')],
    },
];

module.exports = { SHEETS };
