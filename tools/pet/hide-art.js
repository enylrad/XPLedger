'use strict';
/*
    Levelkin - How each pet hides with a player in stealth (pixel art).

    The murloc carries a bush, Nihil sinks into a rift of the Void and the kitten goes under a box. They are in sheets
    of their own, as the ones of the species have no room left: one with how it goes and how it waits, another with
    how it goes when the player is fast, and another with how it jumps. Each row is made of eight drawings, with nothing between them.
*/

const murloc = require('./murloc-art');
const voidling = require('./void-art');
const kitten = require('./kitten-art');

const { PAD, SIZE, Canvas, ellipse } = murloc;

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

// In a hurry the bush leans, and its feet are a wheel.
const LEAN = 0.13; // columns for each row above the floor
const WHEEL_FEET = 3;
const WHEELS = [[12, 0], [20, 0.5]]; // where each one is, and the part of the turn in which it is
const isWideEye = (x, y) => y > 8 && y < 17 && ((x > 7 && x < 14) || (x > 17 && x < 24));

function drawWheel(out, middle, turn) {
    for (let i = 0; i < WHEEL_FEET; i++) {
        const angle = (turn + i / WHEEL_FEET) * Math.PI * 2;
        const foot = new Canvas(PAD);
        ellipse(foot, middle + Math.cos(angle) * 2.6, 27.4 + Math.sin(angle) * 1.9, 1.9, 1.5, i ? 'g' : 'G');
        out.draw(foot.outline());
    }
}

function dashInBush(i) {
    const out = new Canvas();
    const figure = murloc.compose({ arms: ['down', 'down'], eyes: 'wide', dy: -3 });
    const isUp = i % 2 === 1;
    const put = (x, y, color) => out.set(x + Math.round((FLOOR - y) * LEAN), y, color);
    WHEELS.forEach(([middle, late]) => drawWheel(out, middle, i / DRAWINGS + late));
    figure.each((x, y, color) => {
        if (color !== '.' && isCrest(x, y + 3)) {
            out.set(x - 1 + Math.round((FLOOR + 2 - y) * LEAN), y - 2, color);
        }
    });
    drawBush(isUp ? 5 : 4, isUp ? 1 : -1).each((x, y, color) => {
        if (color !== '.') {
            put(x, y, color);
        }
    });
    figure.each((x, y, color) => {
        if ('WPK'.includes(color) && isWideEye(x, y)) {
            put(x, y, color);
        }
    });
    return out;
}

// A jump: it gets ready in the first drawing, goes up in the second one, and the last two are of the landing. The ones
// between them last as long as the player is in the air.
const LAST_IN_AIR = 5;
const isInAir = (i) => i > 0 && i <= LAST_IN_AIR;

// In the air its belly and its legs are seen under the bush.
function leapInBush(i) {
    const isLast = i === DRAWINGS - 1;
    if (!isInAir(i)) {
        return composeBush({ pose: { eyes: isLast ? 'open' : 'closed', dy: 4 }, rustle: isLast ? 1 : -1 });
    }
    const out = new Canvas();
    const isGoingUp = i === 1;
    const legs = murloc.compose({ arms: ['down', 'down'], legs: i % 2 ? 'kick1' : 'kick2', dy: -1 });
    const face = murloc.compose({ arms: ['down', 'down'], eyes: 'wide', dy: -4 });
    face.each((x, y, color) => {
        if (color !== '.' && isCrest(x, y + 4)) {
            out.set(x, y - (isGoingUp ? 3 : 4), color);
        }
    });
    legs.each((x, y, color) => {
        if (color !== '.' && y > 21) {
            out.set(x, y, color);
        }
    });
    out.draw(drawBush(isGoingUp ? 6 : 7, i % 2 ? 1 : -1));
    face.each((x, y, color) => {
        if ('WPK'.includes(color) && isWideEye(x, y + 1)) {
            out.set(x, y, color);
        }
    });
    return out;
}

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

// In a hurry it is flat against the ground, its horns back, with the rift stretched behind it.
const LONG_RIFT = { x: 16.5, y: 28, rx: 15, ry: 2.5 };

function dashInRift(i) {
    const out = new Canvas();
    const rift = new Canvas(PAD);
    ellipse(rift, LONG_RIFT.x, LONG_RIFT.y, LONG_RIFT.rx, LONG_RIFT.ry, (nx, ny) => riftColor(nx * 0.95, ny, i * 2));
    out.draw(rift);
    const figure = voidling.compose({
        arms: ['down', 'down'],
        eyes: 'sleepy',
        mouth: 'smile',
        shear: -0.26,
        flat: 1.6,
        dx: 1,
        dy: 7 + [0, 0, 1, 1, 0, 0, -1, -1][i],
        horns: [[4.5, 3.5], [5, 3.5]],
        twinkle: i % 4 < 2,
    });
    const ripple = (x) => Math.sin((x - i * 4) / SIZE * Math.PI * 4) * (x > 12 ? 0.9 : 0.3);
    figure.each((x, y, color) => {
        const nx = (x + 0.5 - LONG_RIFT.x) / LONG_RIFT.rx;
        if (color !== '.' && Math.abs(nx) < 1 && y < 27.4 + Math.sqrt(1 - nx * nx) + ripple(x)) {
            out.set(x, y, color);
        }
    });
    // The wave that it opens, at its front.
    [[3, 26], [2, 27], [1, 26 + i % 2], [4, 25 + i % 2]].forEach(([x, y]) => out.set(x, y, 'E'));
    return out;
}

// It jumps out of the rift, which stays on the ground, and dives into it again.
function leapFromRift(i) {
    if (!isInAir(i)) {
        const isLast = i === DRAWINGS - 1;
        const low = i === 0 ? 14 : 15;
        return composeRift({
            pose: { eyes: isLast ? 'open' : 'closed', dy: isLast ? 11 : low },
            wider: isLast ? 0 : 2,
            moment: i,
        });
    }
    const out = new Canvas();
    const rift = new Canvas(PAD);
    const isGoingUp = i === 1;
    ellipse(rift, RIFT.x, 28.4, isGoingUp ? 12 : 9, 2.2, (nx, ny) => riftColor(nx, ny, i));
    out.draw(rift);
    const figure = voidling.compose({
        eyes: 'happy',
        mouth: 'open',
        arms: ['up', 'up'],
        flat: isGoingUp ? -1 : 0.5,
        dy: [0, -1, -4, -5, -4, -5][i],
        sway: i % 2 ? [-3, 0, 3] : [3, 0, -3],
        horns: [[-1, 2], [1, 2]],
        twinkle: i % 2 === 0,
    });
    figure.each((x, y, color) => {
        if (color !== '.' && (!isGoingUp || y < 27)) {
            out.set(x, y, color);
        }
    });
    return out;
}

//------------------------------------------------------------------------------
// The sheets: the rows of `sneak` and of `hide`, the one of `dash`, and the one of `leap` and `duck`, as in
// UI/Pet/Sprite.lua
//------------------------------------------------------------------------------

const SHEETS = [
    { file: 'MurlocHide', palette: BUSH_PALETTE, drawRows: () => [drawEach(goInBush), drawEach(waitInBush)] },
    { file: 'VoidHide', palette: voidling.PALETTE, drawRows: () => [drawEach(goInRift), drawEach(waitInRift)] },
    {
        file: 'KittenHide',
        palette: kitten.PALETTE,
        drawRows: () => [kitten.drawGesture('sneak'), kitten.drawGesture('hide')],
    },
    { file: 'MurlocDash', palette: BUSH_PALETTE, drawRows: () => [drawEach(dashInBush)] },
    { file: 'VoidDash', palette: voidling.PALETTE, drawRows: () => [drawEach(dashInRift)] },
    { file: 'KittenDash', palette: kitten.PALETTE, drawRows: () => [kitten.drawGesture('dash')] },
    { file: 'MurlocLeap', palette: BUSH_PALETTE, drawRows: () => [drawEach(leapInBush)] },
    { file: 'VoidLeap', palette: voidling.PALETTE, drawRows: () => [drawEach(leapFromRift)] },
    { file: 'KittenLeap', palette: kitten.PALETTE, drawRows: () => [kitten.drawGesture('leap')] },
];

module.exports = { SHEETS };
