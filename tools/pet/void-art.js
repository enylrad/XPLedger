'use strict';
/*
    XPLedger - Nihil, the Void hatchling companion (pixel art).

    A round, deep violet little Void creature with starry specks inside, two
    tiny horns, big shiny eyes, wispy tendril arms and three tendrils instead
    of legs. It has neither feet nor things of its own: what it does, it does with
    its tentacles, its horns and its lights. It fills the same rows of the sheet
    as the murloc (murloc-art.js).
*/

const murloc = require('./murloc-art');

const {
    SIZE, PAD, PROPS, Canvas, ellipse, stamp, stampCentered, roundShade, mouthRows,
    aim, armsOf, orbit, drawFishing, drawPool, half, halfPoint,
} = murloc;

// Colors on top of the murloc palette (same letters, so the shared stamps and
// props work unchanged).
const PALETTE = Object.assign({}, murloc.PALETTE, {
    K: [24, 12, 46, 255],    // outline
    G: [106, 70, 184, 255],  // body
    g: [68, 40, 130, 255],   // body shade
    h: [152, 118, 228, 255], // body highlight
    P: [16, 8, 30, 255],     // eyes
    q: [226, 120, 200, 255], // cheeks
    M: [52, 14, 60, 255],    // mouth
    e: [126, 236, 255, 255], // starry specks (Void glow)
    E: [214, 250, 255, 255], // heart of a light
    l: [178, 150, 255, 255], // rim of light, so it is seen on a dark ground
    y: [186, 166, 255, 255], // rod of light
    // Rage form only: the same Void, darker.
    V: [62, 36, 116, 255],   // body
    v: [40, 22, 80, 255],    // body shade
    u: [88, 58, 156, 255],   // body highlight, glint of the eyes
    s: [110, 86, 176, 255],  // faint specks
    d: [26, 12, 50, 255],    // smoke and claws, almost black
});

const VOID = {
    cx: 16,
    cy: 18,
    rx: 8.4,
    ry: 7.6,
    mouth: 6, // its width
    arm: { length: 4.2, base: 2.4, tip: 1.5 },
    rod: 9.2,
    shadow: 7,
};

// Big dark eyes with a shine (lit from the top left on both eyes).
const EYES = {
    open: ['.PP.', 'PWPP', 'PPPP', 'PPeP', '.PP.'],
    down: ['....', '.PP.', 'PWPP', 'PPPP', '.PP.'],
    wide: ['.PP.', 'PWPP', 'PWPP', 'PPPP', 'PPeP', '.PP.'],
    happy: ['....', '.KK.', 'K..K', '....'],
    closed: ['....', '....', 'K..K', '.KK.'],
    angry: ['K...', '.PPP', 'PWPP', 'PPPP', '.PP.'],
    sad: ['...K', '.PP.', 'PWPP', 'PPeP', '.PP.'],
    sleepy: ['....', 'KKKK', 'PWPP', 'PPPP', '.PP.'],
    x: ['K..K', '.KK.', '.KK.', 'K..K'],
    spiral: ['.KK.', 'KWKK', 'KKWK', '.KK.'],
};
EYES.look = EYES.open;
const UNMIRRORED_EYES = { open: true, look: true, down: true, wide: true, spiral: true };

const LIGHTS = {
    star: ['...E...', '..EWE..', 'EEWWWEe', '.EWWEe.', '.EEeEe.', '.e...e.'],
    starSmall: ['..E..', 'EEWEe', '.EWe.', '.e.e.'],
    light: ['..e..', '.eEe.', 'eEWEe', '.eEe.', '..e..'],
    spark: ['.e.', 'eWe', '.e.'],
    orb: ['..eee..', '.eEEEe.', 'eEWWWEe', 'eEWWWEe', 'eEWWWEe', '.eEEEe.', '..eee..'],
};

// Mouth wide open, to swallow a star.
const GULP = ['..KKKK..', '.KMMMMK.', 'KMMMMMMK', 'KMMMMMMK', 'KMMMMMMK', 'KMMMMMMK', '.KMMMMK.', '..KKKK..'];

// Starry specks inside the body, relative to its centre, and the ones of a pose with `twinkle`.
const SPECKS = [[-5, 3], [5, 4], [6, -2], [1, -6]];
const SPECKS_TWINKLE = [[-5, 3], [6, -2], [-2, -6], [3, 5]];

// Around the tip of a horn while it scratches: one place for each moment of `itch`.
const ITCH_SPARKS = [[[6, -11], [9, -11], [10, -9]], [[7, -11], [8, -12], [10, -8]]];

/** A capsule whose radius shrinks from r1 at (x1, y1) to r2 at (x2, y2). */
function taper(canvas, x1, y1, r1, x2, y2, r2, color) {
    const reach = Math.max(r1, r2) + 1;
    const lx = x2 - x1;
    const ly = y2 - y1;
    const length2 = lx * lx + ly * ly || 1;
    for (let y = Math.floor(Math.min(y1, y2) - reach); y <= Math.ceil(Math.max(y1, y2) + reach); y++) {
        for (let x = Math.floor(Math.min(x1, x2) - reach); x <= Math.ceil(Math.max(x1, x2) + reach); x++) {
            const px = x + 0.5;
            const py = y + 0.5;
            const along = Math.max(0, Math.min(1, ((px - x1) * lx + (py - y1) * ly) / length2));
            const dx = px - (x1 + lx * along);
            const dy = py - (y1 + ly * along);
            const radius = r1 + (r2 - r1) * along;
            if (dx * dx + dy * dy <= radius * radius) {
                canvas.set(x, y, color);
            }
        }
    }
}

/** Mouth rows: the murloc's shapes, smaller; at rest a tiny smile. */
function voidMouth(type) {
    if (type === 'closed') {
        return ['K..K', '.KK.'];
    }
    return type === 'gulp' ? GULP : mouthRows(type, VOID.mouth, false);
}

/** Sideways sway of the tip of each tendril in a pose. */
function swayOf(pose) {
    if (pose.sway || pose.tail === undefined) {
        return pose.sway || [-1, 0, 1];
    }
    const side = -1.5 * Math.cos(pose.tail * Math.PI / 2);
    return [side, -side, side];
}

/** Draws the figure (without shadow) on a padded canvas. */
function drawFigure(shape, pose) {
    const figure = new Canvas(PAD);
    const layer = (draw, shade = true) => {
        const canvas = new Canvas(PAD);
        draw(canvas);
        if (shade) {
            canvas.autoshade();
        }
        figure.draw(canvas.outline());
    };
    const flat = pose.flat || 0;
    const puff = pose.puff || 0;
    const rx = shape.rx + puff + flat;
    const ry = shape.ry + puff - flat;
    const { cx } = shape;
    const cy = shape.cy + (pose.slump || 0) + Number(pose.squash || 0) + Math.max(0, flat);
    const turned = pose.side ? 2 : 0;

    // Tendril arms. One that stays outside is part of the silhouette; one that crosses the body is thinner and gets its
    // own contour, in front.
    const reach = pose.reach || 0;
    const arms = armsOf(pose).map((name, i) => {
        const side = i ? 1 : -1;
        const lift = i ? reach : 0;
        const [x, y] = aim(name);
        const from = [cx + side * (rx - 1.5 + lift * 0.2), cy + 0.5 - lift];
        const to = [from[0] - side * x * shape.arm.length, from[1] + y * shape.arm.length];
        const crosses = lift > 0 || side * (to[0] + 0.5 - cx) < rx - 1.5;
        const base = !crosses ? shape.arm.base : reach ? 1.6 : 2;
        return { from, to, crosses, base };
    });
    const drawArm = (canvas, { from, to, base }) => taper(canvas, ...from, base, ...to, shape.arm.tip, 'G');

    // Stars that go round it: half of their turn is behind.
    const planets = pose.planets === undefined ? [] : orbit(pose.planets, 12, 3.6);
    const drawPlanet = ([ox, oy]) => layer((canvas) => {
        stampCentered(canvas, LIGHTS.starSmall, Math.max(3, Math.min(29, cx + ox)), cy + oy);
    }, false);
    planets.filter(([, oy]) => oy < 0).forEach(drawPlanet);

    // Body: round belly-head, horns, tendrils and the arms outside.
    layer((canvas) => {
        [-1, 1].forEach((side, i) => {
            const [hornX, hornY] = pose.horns ? pose.horns[i] : [0, 0];
            const root = cy - ry + 2.1;
            taper(canvas, cx + side * 4.2, root, 2, cx + side * 6.2 + hornX, root - 5.3 + hornY, 0.9, 'G');
        });
        const sway = swayOf(pose);
        [-4, 0, 4].forEach((ox, i) => {
            const shorter = i === 1 ? 0 : 0.6; // the middle one hangs a bit lower
            const bottom = (pose.sits ? 28.2 : 29) - shorter - (pose.step ? pose.step[i] : 0);
            taper(canvas, cx + ox, cy + Math.min(5, ry - 2.6), 2.5, cx + ox * 1.15 + sway[i], bottom, 1.1, 'G');
        });
        if (pose.rod === undefined) {
            arms.filter((arm) => !arm.crosses).forEach((arm) => drawArm(canvas, arm));
        }
        ellipse(canvas, cx, cy, rx, ry, roundShade('G', 'g', 'h'));
    });

    // Starry specks: the Void shining through.
    (pose.twinkle ? SPECKS_TWINKLE : SPECKS).forEach(([ox, oy]) => {
        const x = Math.round(cx + ox);
        const y = Math.round(cy + oy);
        if (figure.get(x, y) === 'G' || figure.get(x, y) === 'g') {
            figure.set(x, y, 'e');
        }
    });

    // Face.
    const eyesName = pose.eyes || 'open';
    const eyes = EYES[eyesName];
    const eyesX = cx + turned - (eyesName === 'look' ? 1 : 0);
    const eyesY = Math.round(cy - 4);
    stamp(figure, eyes, eyesX - 6, eyesY);
    stamp(figure, eyes, eyesX + 2, eyesY, !UNMIRRORED_EYES[eyesName]);
    if (pose.tear) {
        figure.set(cx + 6, eyesY + 4, 'a');
        figure.set(cx + 6, eyesY + 5, 'a');
    }
    const cheek = pose.cheeks ? ['.qq', 'qqq', '.qq'] : ['qq'];
    stamp(figure, cheek, cx - 8 + turned * 2, cy + 1);
    if (!pose.side) {
        stamp(figure, cheek, cx + 8 - cheek[0].length, cy + 1, true);
    }
    const mouth = voidMouth(pose.mouth || 'closed');
    stamp(figure, mouth, Math.round(cx - mouth[0].length / 2) + turned, Math.round(cy + 2));
    if (pose.swallowed) {
        stampCentered(figure, LIGHTS.starSmall, cx, cy + pose.swallowed);
    }

    // Things on the head and around it.
    if (pose.hat) {
        layer((canvas) => stamp(canvas, murloc.PARTY_HAT, cx - 2, cy - 13), false);
    }
    if (pose.sweat) {
        layer((canvas) => stamp(canvas, PROPS.sweat, cx + 7, cy - 7), false);
    }
    if (pose.stars !== undefined) {
        const spots = pose.stars ? [[-7, -1], [0, -4], [7, -1]] : [[-4, -3], [4, -3]];
        layer((canvas) => spots.forEach(([ox, oy]) => {
            stampCentered(canvas, PROPS.star, cx + ox, cy - shape.ry + oy);
        }), false);
    }

    // What is in front of the body.
    if (pose.rod !== undefined) {
        drawFishing(figure, layer, pose, {
            shoulder: [cx + 4.4, cy + 3], length: shape.arm.length, rod: shape.rod,
            colors: ['y', 'e'], lure: LIGHTS.light,
            drawArm: (from, to) => layer((canvas) => drawArm(canvas, { from, to, base: 2 })),
        });
    } else {
        arms.filter((arm) => arm.crosses).forEach((arm) => layer((canvas) => drawArm(canvas, arm)));
    }
    planets.filter(([, oy]) => oy >= 0).forEach(drawPlanet);
    if (pose.itch !== undefined) {
        ITCH_SPARKS[pose.itch].forEach(([ox, oy]) => figure.set(Math.round(cx + ox), Math.round(cy + oy), 'E'));
    }
    if (pose.light) {
        const [name, ox, oy] = pose.light;
        layer((canvas) => stampCentered(canvas, LIGHTS[name], cx + ox, cy + oy), false);
    }
    return figure;
}

/** Lights the contour where it looks up and to the left. */
function addRim(figure) {
    const before = new Canvas(figure.pad, figure.size).draw(figure);
    const isEmpty = (x, y) => before.get(x, y) === '.';
    before.each((x, y, color) => {
        const isLit = isEmpty(x - 1, y) || isEmpty(x, y - 1);
        if (color === 'K' && isLit && !isEmpty(x, y + 1) && !isEmpty(x + 1, y)) {
            figure.set(x, y, 'l');
        }
    });
}

/** The pose halfway between two, as the one of the murloc, with what only Nihil has. */
function between(from, to) {
    const pose = murloc.between(from, to);
    pose.flat = half(from.flat, to.flat);
    pose.puff = half(from.puff, to.puff);
    pose.sway = halfPoint(swayOf(from), swayOf(to));
    pose.sits = from.sits && to.sits;
    const still = [[0, 0], [0, 0]];
    pose.horns = (from.horns || still).map((horn, i) => halfPoint(horn, (to.horns || still)[i]));
    if (from.step && to.step) {
        pose.step = halfPoint(from.step, to.step);
    }
    if (from.light && to.light) {
        const [name, ...place] = from.light;
        pose.light = [name, ...halfPoint(place, to.light.slice(1))];
    }
    return pose;
}

function compose(pose) {
    const shape = VOID;
    const out = new Canvas();
    let figure = drawFigure(shape, pose);
    const shadow = pose.noShadow ? 0 : shape.shadow * ((pose.dy || 0) < 0 ? 0.7 : 1);
    if (pose.shear) {
        figure = figure.sheared(pose.shear);
    }
    addRim(figure);
    if (shadow > 0) {
        ellipse(out, 16 + Math.round(pose.dx || 0), 30.8, shadow, 1.2, 'z');
    }
    out.draw(figure, Math.round(pose.dx || 0), Math.round(pose.dy || 0));
    if (pose.pool !== undefined) {
        drawPool(out, pose.pool);
    }
    return out;
}

//------------------------------------------------------------------------------
// Poses. Besides the ones of the murloc (murloc-art.js):
//
//   flat, puff     wider and lower (or taller, if negative), and swollen
//   sway, step     where the tips of the tendrils go, and how much each one is lifted
//   horns          how much the tip of each one moves: [x, y]
//   sits           rests on its tendrils
//   reach          how much the right arm goes up, to reach the horn
//   itch           moment of the sparks of the horn that it scratches
//   planets        moment of the stars that go round it
//   light          a light of LIGHTS and where it is, from the centre
//   swallowed      a small star in the belly: how low it is
//   twinkle        other specks shine
//------------------------------------------------------------------------------

const HORNS_UP = [[0, -1], [0, -1]];
const HORNS_BACK = [[-2, 2], [2, 2]];
const HORNS_DROOP = [[-4.5, 8], [4.5, 8]];

const variant = (base, changes) => Object.assign({}, base, changes);
const cheer = { eyes: 'happy', mouth: 'open' };
const joy = { eyes: 'happy', mouth: 'smile' };
const partying = variant(cheer, { hat: true });
const angry = { eyes: 'angry', horns: HORNS_BACK };
const asleep = { eyes: 'closed', arms: ['rest', 'rest'], horns: HORNS_DROOP, sway: [-1.5, 0, 1.5], sits: true };
const starry = variant(cheer, { horns: HORNS_UP });
const starryLow = { arms: ['out', 'out'], sway: [-3, 0, 3], flat: 1 };
const starryHigh = { arms: ['up', 'up'], sway: [1, 0, -1], flat: -0.8 };
const fainted = { eyes: 'x', horns: HORNS_DROOP, sits: true };
const ghost = { eyes: 'sad', mouth: 'frown', horns: HORNS_DROOP, noShadow: true };
const dizzy = { eyes: 'spiral', mouth: 'o' };
const panic = { eyes: 'wide', mouth: 'open', horns: HORNS_UP };
const panicTall = { arms: ['flail2', 'flail1'], sway: [-4, 3, -4], flat: -1 };
const panicWide = { arms: ['flail1', 'flail2'], sway: [4, -3, 4], flat: 1, twinkle: true };
const resting = { eyes: 'closed', mouth: 'smile', arms: ['lean', 'lean'], sway: [1.5, 0, -1.5], flat: 0.5 };
const swimming = { mouth: 'smile', dy: -3, noShadow: true };
const fishing = { mouth: 'smile', side: true, dx: -5 };
const juggling = { eyes: 'look', mouth: 'smile' };
const scratching = { eyes: 'closed', mouth: 'smile', reach: 4 };
const hornTouched = { arms: ['down', 'itch1'], itch: 0, horns: [[0, 0], [-2.5, 0]], shear: 0.05 };
const hornBent = { arms: ['down', 'itch2'], itch: 1, horns: [[0, 0], [-5, 2]], shear: 0.08 };
const eager = { eyes: 'wide', mouth: 'smile', arms: ['fist', 'fist'] };

const ANIMATIONS = [
    // 0 idle: its tendrils sway, blink, look around
    [
        { sway: [-1.5, 0, 1.5] },
        { sway: [0, 1.5, 0], twinkle: true },
        { eyes: 'closed', sway: [1.5, 0, -1.5] },
        { eyes: 'look', mouth: 'smile', sway: [0, -1.5, 0], twinkle: true },
    ],
    // 1 happy: flattens and jumps
    [
        variant(joy, { flat: 1.5, sway: [-3, 0, 3] }),
        variant(cheer, { flat: -1, arms: ['up', 'up'], sway: [1.5, 0, -1.5], horns: HORNS_UP, dy: -2 }),
        variant(cheer, { puff: 0.5, arms: ['up', 'up'], sway: [-5, 0, 5], horns: HORNS_UP, dy: -1, twinkle: true }),
        variant(joy, { arms: ['out', 'out'], sway: [-3, 0, 3] }),
    ],
    // 2 party: party hat, from one foot to the other
    [
        variant(partying, { arms: ['up', 'out'], step: [2.4, 0, 0], sway: [-1.5, 0, 1], shear: -0.05 }),
        variant(partying, { arms: ['up', 'up'], step: [0, 0, 0], dy: -2, twinkle: true }),
        variant(partying, { arms: ['out', 'up'], step: [0, 0, 2.4], sway: [-1, 0, 1.5], shear: 0.05 }),
        variant(partying, { mouth: 'smile', arms: ['up', 'up'], step: [0, 0, 0], dy: -1, twinkle: true }),
    ],
    // 3 fight: a light grows between its hands, and it throws it
    [
        variant(angry, { arms: ['rest', 'rest'], light: ['spark', 0, 7] }),
        variant(angry, { arms: ['rest', 'rest'], flat: 0.8, light: ['light', 0, 7], twinkle: true }),
        variant(angry, { mouth: 'open', arms: ['fist', 'thrust'], shear: -0.06, light: ['orb', 12, 0] }),
        variant(angry, { mouth: 'open', arms: ['up', 'up'], horns: HORNS_UP, flat: -1, sway: [-3, 0, 3] }),
    ],
    // 4 swim: floating on the water
    [
        variant(swimming, { eyes: 'down', arms: ['lean', 'lean'], sway: [-1.5, 0, 1.5], pool: 0 }),
        variant(swimming, { eyes: 'down', arms: ['out', 'out'], sway: [-2.5, 1, 2.5], pool: 2 }),
        variant(swimming, { eyes: 'look', arms: ['lean', 'lean'], sway: [-1.5, 0, 1.5], pool: 4, twinkle: true }),
        variant(swimming, { eyes: 'happy', arms: ['out', 'out'], sway: [-0.5, -1, 0.5], pool: 6, twinkle: true }),
    ],
    // 5 sleep: spread on the ground, slow breathing
    [
        variant(asleep, { mouth: 'smile', flat: 1.6 }),
        variant(asleep, { mouth: 'smile', flat: 2.2 }),
        variant(asleep, { mouth: 'o', flat: 1.2, puff: 0.5, twinkle: true }),
        variant(asleep, { mouth: 'o', flat: 1.8, twinkle: true }),
    ],
    // 6 victory: stars go round it
    [
        variant(starry, variant(starryLow, { planets: 0 })),
        variant(starry, variant(starryHigh, { dy: -2, planets: 1 })),
        variant(starry, variant(starryHigh, { dy: -1, planets: 2 })),
        variant(starry, variant(starryLow, { mouth: 'smile', planets: 3 })),
    ],
    // 7 relief: swells, and lets the air go
    [
        { eyes: 'closed', cheeks: true, puff: 0.8, arms: ['out', 'out'] },
        { eyes: 'closed', cheeks: true, puff: 1.5, arms: ['out', 'out'], twinkle: true },
        { eyes: 'closed', mouth: 'o', flat: 2, horns: HORNS_DROOP, sway: [-4, 0, 4] },
        { mouth: 'smile', flat: 1, sway: [-2, 0, 2] },
    ],
    // 8 dead: stagger, and it melts on the ground (the last two frames loop)
    [
        { eyes: 'wide', mouth: 'o', flat: -1, arms: ['up', 'up'], horns: HORNS_UP, shear: 0.1 },
        variant(fainted, { mouth: 'open', flat: 1.5, slump: 1, arms: ['out', 'out'], sway: [-4, 0, 4], shear: -0.08 }),
        variant(fainted, { mouth: 'tongue', flat: 3, slump: 2, arms: ['limp', 'limp'], sway: [-6, 0, 6] }),
        variant(fainted, {
            mouth: 'tongue', flat: 2.5, slump: 2, arms: ['limp', 'limp'], sway: [-6, 1, 6], twinkle: true,
        }),
    ],
    // 9 ghost: sad, floating (tinted by the addon)
    [
        variant(ghost, { tail: 0 }),
        variant(ghost, { tail: 1, arms: ['stroke', 'stroke'] }),
        variant(ghost, { tail: 2, twinkle: true }),
        variant(ghost, { eyes: 'closed', tail: 3, arms: ['stroke', 'stroke'], twinkle: true }),
    ],
    // 10 revive: dizzy, swaying, one horn up and the other down
    [
        variant(dizzy, { dx: -1, stars: 0, horns: [[-4.5, 8], [0, 0]], sway: [-2, -2, -2] }),
        variant(dizzy, { stars: 1, horns: [[-4.5, 8], [0, 0]], sway: [0, 0, 0] }),
        variant(dizzy, { dx: 1, stars: 0, horns: [[0, 0], [4.5, 8]], sway: [2, 2, 2] }),
        variant(dizzy, { mouth: 'smile', stars: 1, horns: [[0, 0], [4.5, 8]], sway: [0, 0, 0] }),
    ],
    // 11 panic: flailing and shaking
    [
        variant(panic, variant(panicTall, { dx: -1, sweat: true })),
        variant(panic, variant(panicWide, { dx: 1, sweat: true })),
        variant(panic, panicTall),
        variant(panic, variant(panicWide, { mouth: 'o' })),
    ],
    // 12 rest: a light floats over it
    [
        variant(resting, { light: ['light', 0, -11] }),
        variant(resting, { flat: 1, light: ['light', 0, -13], twinkle: true }),
        variant(resting, { eyes: 'happy', light: ['light', 2, -12] }),
        variant(resting, { mouth: 'o', flat: 0.8, light: ['light', -2, -12] }),
    ],
    // 13 dance: leans to one side and to the other
    [
        variant(joy, { shear: 0.12, sway: [-4, -4, -4], arms: ['up', 'fist'], dx: -1 }),
        variant(cheer, { flat: -1, sway: [0, 0, 0], arms: ['up', 'up'], horns: HORNS_UP, dy: -1, twinkle: true }),
        variant(joy, { shear: -0.12, sway: [4, 4, 4], arms: ['fist', 'up'], dx: 1 }),
        variant(cheer, { flat: 1.5, sway: [-4, 0, 4], arms: ['out', 'out'], twinkle: true }),
    ],
    // 14 wave: hello!
    [
        { mouth: 'smile', arms: ['down', 'wave1'] },
        variant(joy, { arms: ['down', 'wave2'] }),
        { mouth: 'open', arms: ['down', 'wave1'] },
        variant(cheer, { arms: ['down', 'wave2'] }),
    ],
    // 15 fish: cast a light, wait while it bobs, and a bite
    [
        variant(fishing, { rod: 62, shear: -0.05 }),
        variant(fishing, { rod: 32, bobber: 27, sway: [-1.5, 0, 1.5] }),
        variant(fishing, { eyes: 'down', rod: 28, bobber: 28, sway: [0, 1.5, 0], twinkle: true }),
        variant(fishing, {
            eyes: 'wide', mouth: 'open', rod: 50, bend: 75, bobber: 29, shear: -0.08, horns: HORNS_UP, sway: [2, 2, 3],
        }),
    ],
    // 16 eat: show a star, swallow it, chew, and it shines inside
    [
        variant(cheer, { arms: ['down', 'up'], light: ['star', 10, -6] }),
        { eyes: 'closed', mouth: 'gulp', arms: ['out', 'out'], flat: -0.6, swallowed: 5 },
        { eyes: 'closed', mouth: 'chew', cheeks: true, puff: 1.2, arms: ['rest', 'rest'], twinkle: true },
        variant(joy, { arms: ['out', 'out'], flat: 0.8, swallowed: 6, twinkle: true }),
    ],
    // 17 yawn: a hand comes to its mouth, and a tear
    [
        { eyes: 'sleepy', mouth: 'o', arms: ['down', 'hold'] },
        { eyes: 'closed', mouth: 'yawn', arms: ['down', 'hushLow'], flat: -0.7, shear: -0.04, horns: HORNS_BACK },
        {
            eyes: 'closed', mouth: 'yawn', arms: ['out', 'hushLow'], flat: -1.4, shear: -0.07, horns: HORNS_BACK,
            sway: [-2, 0, 2], tear: true,
        },
        { eyes: 'sleepy', flat: 1, sway: [-2, 0, 2], horns: HORNS_DROOP, tear: true },
    ],
    // 18 juggle: stars go round it
    [
        variant(juggling, { arms: ['reach', 'out'], planets: 0 }),
        variant(juggling, { arms: ['out', 'reach'], planets: 1 }),
        variant(juggling, { eyes: 'happy', mouth: 'open', arms: ['reach', 'out'], planets: 2, twinkle: true }),
        variant(juggling, { arms: ['out', 'reach'], planets: 3, twinkle: true }),
    ],
    // 19 scratch: a horn, which gives way
    [
        variant(scratching, hornTouched),
        variant(scratching, hornBent),
        variant(scratching, variant(hornTouched, { eyes: 'happy', mouth: 'o' })),
        variant(scratching, variant(hornBent, { eyes: 'happy', mouth: 'open' })),
    ],
    // 20 excited: fists clenched, it stretches and shrinks
    [
        variant(eager, { sway: [1, 0, -1] }),
        variant(eager, { mouth: 'open', flat: -1.5, horns: HORNS_UP, dy: -1, twinkle: true }),
        variant(eager, { flat: 1.5, sway: [-2, 0, 2] }),
        variant(cheer, { arms: ['up', 'up'], horns: HORNS_UP, sway: [-4, 0, 4], dy: -2, twinkle: true }),
    ],
    // 21 jump: crouch, take off, peak, land (the addon lifts the whole sprite, so there is no dy here)
    [
        { eyes: 'closed', flat: 2.2, sway: [-3, 0, 3] },
        { mouth: 'o', flat: -1.5, sway: [2, 0, -2], horns: HORNS_DROOP, noShadow: true },
        variant(joy, {
            puff: 0.6, arms: ['up', 'up'], sway: [-5, 0, 5], horns: HORNS_UP, twinkle: true, noShadow: true,
        }),
        { flat: 2, arms: ['out', 'out'], sway: [-4, 0, 4] },
    ],
];

const SCRATCH_ROW = 19;

/** The pairs of poses with a drawing between them. It scratches in an order of its own. */
const betweenOf = (row) => (row === SCRATCH_ROW ? murloc.ROUND : murloc.betweenOf(row));

//------------------------------------------------------------------------------
// Rage form: what Nihil turns into for a few seconds when it is clicked once
// too often. A hulking Void horror twice its size (64x64 frames, drawn at the
// same pixel size), all black and deep violet and almost symmetric: a smoke
// tail instead of tendrils, dark spikes on huge shoulders, long arms with
// claws, a small sunken head with Nihil's horns grown long, empty eyes with a
// faint violet glint, no mouth, and a hole of pure Void in its chest.
//------------------------------------------------------------------------------

const RAGE_SIZE = SIZE * 2;
const RAGE_PAD = 4;

// Elbow and hand of each arm pose, left side (the right one mirrors it).
const RAGE_ARMS = {
    down: { elbow: [10, 37], hand: [9, 48] },
    up: { elbow: [7, 23], hand: [9, 11] },
    out: { elbow: [7, 31], hand: [10, 42] },
};

// The four frames (sheet order): hunched as it appears, the roar, and the
// menacing sway it loops on (only the smoke moves).
const RAGE = [
    { arms: 'down', hunch: 2, tail: 0 },
    { arms: 'up', hunch: 0, tail: 1 },
    { arms: 'out', hunch: 0, tail: 2 },
    { arms: 'out', hunch: 0, tail: 3 },
];

// Faint specks on the torso, relative to the chest (mirrored).
const RAGE_SPECKS = [[-11, -4], [-7, 6], [-14, 1], [-5, -8]];

// Left eye (the right one mirrors it): empty, with a faint glint, narrowed
// by a frown.
const RAGE_EYE = ['KK....', '.KKK..', 'PsPPKK', 'PPPPPP', '.PPPP.'];

/** Three dark claws at the end of an arm, pointing away from the elbow. */
function claws(canvas, elbow, hand) {
    const dx = hand[0] - elbow[0];
    const dy = hand[1] - elbow[1];
    const length = Math.hypot(dx, dy) || 1;
    const ux = dx / length;
    const uy = dy / length;
    [-0.55, 0, 0.55].forEach((spread) => {
        const ax = ux * Math.cos(spread) - uy * Math.sin(spread);
        const ay = ux * Math.sin(spread) + uy * Math.cos(spread);
        taper(canvas, hand[0] + ax * 2, hand[1] + ay * 2, 1.4, hand[0] + ax * 7, hand[1] + ay * 7, 0.5, 'd');
    });
}

function composeRage(frame) {
    const out = new Canvas(0, RAGE_SIZE);
    const figure = new Canvas(RAGE_PAD, RAGE_SIZE);
    const layer = (draw, base = 'V', dark = 'v', light = 'u') => {
        const canvas = new Canvas(RAGE_PAD, RAGE_SIZE);
        draw(canvas);
        canvas.autoshade(base, dark, light);
        figure.draw(canvas.outline());
    };
    const shade = roundShade('V', 'v', 'u');
    const cx = 32;
    const chestY = 33 + frame.hunch;
    const shoulderY = chestY - 7;
    const headY = chestY - 13 + frame.hunch;

    // Smoke tail swirling up from a pool of Void on the ground.
    const sway = [-2, 0, 2, 0][frame.tail % 4];
    layer((canvas) => {
        ellipse(canvas, cx, 59.5, 12, 3, 'v');
        taper(canvas, cx + sway, 57, 3, cx - sway * 0.5, chestY + 9, 7, 'v');
        const puffs = [[-5, 52, 2.4], [5, 52, 2.4], [-6, 46, 2.2], [6, 46, 2.2], [-10, 57, 2], [10, 57, 2]];
        puffs.forEach(([ox, y, radius], i) => {
            ellipse(canvas, cx + ox + (i % 2 ? -sway : sway) * 0.5, y, radius, radius * 0.8, 'v');
        });
    }, 'v', 'd', 'V');

    // Dark spikes behind the shoulders.
    const spikes = [[-17, -3, -27, -16], [-12, -6, -16, -20], [-6, -7, -5, -16]];
    layer((canvas) => spikes.forEach(([x1, y1, x2, y2]) => [-1, 1].forEach((side) => {
        taper(canvas, cx + side * x1, shoulderY + y1, 2.6, cx + side * x2, shoulderY + y2, 0.6, 'v');
    })), 'v', 'd', 'V');

    // Hulking torso, huge shoulders and long arms in one layer (no seams).
    const pose = RAGE_ARMS[frame.arms];
    const arms = [-1, 1].map((side) => {
        const at = ([x, y]) => [side < 0 ? x : RAGE_SIZE - x, y + frame.hunch];
        return { shoulder: [cx + side * 13, shoulderY], elbow: at(pose.elbow), hand: at(pose.hand) };
    });
    layer((canvas) => {
        arms.forEach(({ shoulder, elbow, hand }) => {
            taper(canvas, shoulder[0], shoulder[1], 5.5, elbow[0], elbow[1], 3.6, 'V');
            taper(canvas, elbow[0], elbow[1], 3.6, hand[0], hand[1], 2.6, 'V');
            ellipse(canvas, hand[0], hand[1], 3.2, 3, 'V');
        });
        ellipse(canvas, cx, chestY - 1, 15, 9.5, shade);
        taper(canvas, cx, chestY + 4, 10, cx, chestY + 11, 6.5, 'V');
        [-1, 1].forEach((side) => ellipse(canvas, cx + side * 13, shoulderY, 8.5, 7, shade));
    });
    layer((canvas) => arms.forEach(({ elbow, hand }) => claws(canvas, elbow, hand)), 'd', 'P', 'v');

    // Small sunken head with Nihil's horns, grown long and curved.
    layer((canvas) => [-1, 1].forEach((side) => {
        taper(canvas, cx + side * 5, headY - 4, 2.4, cx + side * 10, headY - 11, 1.6, 'V');
        taper(canvas, cx + side * 10, headY - 11, 1.6, cx + side * 10, headY - 18, 0.6, 'V');
    }));
    layer((canvas) => ellipse(canvas, cx, headY, 9, 7, shade));

    // A hole of pure Void in the chest, with faint stars inside.
    ellipse(figure, cx, chestY + 1, 5.4, 4.6, 'K');
    ellipse(figure, cx, chestY + 1, 4.4, 3.6, 'P');
    [[-2, 0], [2, 2], [1, -1]].forEach(([ox, oy]) => figure.set(cx + ox, chestY + 1 + oy, 's'));

    // Faint specks, mirrored.
    RAGE_SPECKS.forEach(([ox, oy]) => [-1, 1].forEach((side) => {
        const x = Math.round(cx + side * ox - (side > 0 ? 1 : 0));
        const y = Math.round(chestY + oy);
        if (['V', 'v', 'u'].includes(figure.get(x, y))) {
            figure.set(x, y, 's');
        }
    }));

    // Empty eyes. No mouth.
    const eyeY = headY - 3;
    stamp(figure, RAGE_EYE, cx - 8, eyeY);
    stamp(figure, RAGE_EYE, cx + 2, eyeY, true);

    ellipse(out, cx, 61.5, 14, 1.8, 'z');
    out.draw(figure);
    return out;
}

//------------------------------------------------------------------------------
// Collapse: the way into the rage form (and back out of it). Nihil curls up
// and is crushed into a dense ball of Void, which then bursts open like a
// tiny big bang. Ordinary 32x32 frames: the addon shrinks them while they
// play, then swaps to the rage form as it expands.
//------------------------------------------------------------------------------

// Centre of the ball in the cell (the addon spreads its particles from there).
const BALL = { x: 16, y: 18 };

const COLLAPSE = [
    { stage: 0 }, // Nihil, fed up, clenching its fists
    { stage: 1 }, // curled up into an angry ball
    { stage: 2 }, // darkening as it is crushed
    { stage: 3 }, // a dense orb of Void, about to burst
];

function composeCollapse(frame) {
    if (frame.stage === 0) {
        return compose({ eyes: 'angry', mouth: 'frown', arms: ['fist', 'fist'], squash: true });
    }
    const out = new Canvas();
    const ball = new Canvas(PAD);
    const radius = [0, 8, 7, 6][frame.stage];
    if (frame.stage === 1) {
        // Still itself: body colours, frowning, horns tucked in.
        ellipse(ball, BALL.x, BALL.y, radius, radius, roundShade('G', 'g', 'h'));
        [-1, 1].forEach((side) => taper(ball, BALL.x + side * 3, BALL.y - 6, 1.6, BALL.x + side * 5, BALL.y - 9, 0.8, 'G'));
        ball.outline();
        const eye = ['K...', '.PPP', 'PPPP', '.PP.'];
        stamp(ball, eye, BALL.x - 5, BALL.y - 3);
        stamp(ball, eye, BALL.x + 1, BALL.y - 3, true);
    } else {
        // Crushed into Void: a dark core with a violet rim and a few specks.
        ellipse(ball, BALL.x, BALL.y, radius, radius, (nx, ny) => {
            const distance = Math.hypot(nx, ny);
            if (distance > 0.82) {
                return nx * 0.5 + ny * 0.85 > 0.4 ? 'g' : 'G';
            }
            return distance > 0.55 || frame.stage === 2 ? 'v' : 'P';
        });
        ball.outline();
        const specks = frame.stage === 2 ? [[-3, -2], [2, 3], [3, -3]] : [[-2, -1], [1, 2]];
        specks.forEach(([ox, oy]) => ball.set(BALL.x + ox, BALL.y + oy, 's'));
    }
    ellipse(out, 16, 30.8, radius * 0.8, 1.1, 'z');
    out.draw(ball);
    return out;
}

module.exports = {
    PALETTE, ANIMATIONS, compose, between, betweenOf,
    RAGE, RAGE_SIZE, composeRage, COLLAPSE, composeCollapse,
};
