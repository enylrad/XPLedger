'use strict';
/*
    Levelkin - Nihil, the Void hatchling companion (pixel art).

    A round, deep violet little Void creature with starry specks inside, two
    tiny horns, big shiny eyes, wispy tendril arms and three tendrils instead
    of legs. It has neither feet nor things of its own: what it does, it does with
    its tentacles, its horns and its lights. It fills the same rows of the sheet
    as the murloc (murloc-art.js).
*/

const murloc = require('./murloc-art');

const {
    SIZE, PAD, PROPS, Canvas, ellipse, stamp, stampCentered, roundShade, mouthRows,
    layersOf, cycle, aim, armsOf, orbit, drawFishing, drawPool, half, halfPoint,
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
    v: [52, 30, 102, 255],   // line of an arm over the body
    V: [62, 36, 116, 255],   // edge of the ball that it is crushed into
    X: [44, 98, 168, 255],   // light of the Void, far
    x: [26, 58, 116, 255],   // light of the Void, farther
    Z: [96, 168, 224, 255],  // light of the Void, near
});

const VOID = {
    cx: 16,
    cy: 18,
    rx: 8.4,
    ry: 7.6,
    mouth: 6, // its width
    arm: { length: 4.2, base: 2.4, tip: 1.5 },
    rod: 9.2,
};

// An arm over the body: thinner, and born lower, so that it leaves the face in sight. `born` is how far in from the
// side and how far under the centre, when it goes down and when it goes up.
const CROSSING = { base: 1.5, tip: 1.3, born: { down: [1.9, 2.6], up: [1.9, 1.5] } };
const HAND = [1.9, 1.8];
// Where an arm comes out of the body it has no line.
const ARM_JOINT = 2.6;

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

/** Draws the figure on a padded canvas. */
function drawFigure(shape, pose) {
    const figure = new Canvas(PAD);
    const layer = layersOf(figure);
    const flat = pose.flat || 0;
    const puff = pose.puff || 0;
    const rx = shape.rx + puff + flat;
    const ry = shape.ry + puff - flat;
    const { cx } = shape;
    const cy = shape.cy + (pose.slump || 0) + Number(pose.squash || 0) + Math.max(0, flat);
    const turned = pose.side ? 2 : 0;

    // Tendril arms. One that stays outside is part of the silhouette; one that crosses the body goes in front, with a
    // soft line.
    const reach = pose.reach || 0;
    const arms = armsOf(pose).map((name, i) => {
        const side = i ? 1 : -1;
        const lift = i ? reach : 0;
        const [x, y] = aim(name);
        const handOf = (from) => [from[0] - side * x * shape.arm.length, from[1] + y * shape.arm.length];
        const beside = [cx + side * (rx - 1.5 + lift * 0.2), cy + 0.5 - lift];
        const crosses = lift > 0 || side * (handOf(beside)[0] + 0.5 - cx) < rx - 1.5;
        if (!crosses) {
            return { from: beside, to: handOf(beside), crosses, width: shape.arm };
        }
        const [inset, drop] = pose.born || (y < 0 ? CROSSING.born.up : CROSSING.born.down);
        const from = lift ? beside : [cx + side * (rx - inset), cy + drop];
        return { from, to: handOf(from), crosses, width: CROSSING };
    });
    const drawArm = (canvas, { from, to, width }) => {
        taper(canvas, ...from, width.base, ...to, width.tip, 'G');
        ellipse(canvas, ...to, ...HAND, () => 'G');
    };
    const softLineOf = ({ from: [jointX, jointY] }) => (x, y) => {
        return Math.hypot(x + 0.5 - jointX, y + 0.5 - jointY) < ARM_JOINT ? 'G' : 'v';
    };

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
            if (pose.fallen !== undefined) {
                const bend = [cx + side * (rx - 0.6), root - 2.4 + pose.fallen * 0.5];
                taper(canvas, cx + side * (rx - 4), root + 0.6, 1.9, ...bend, 1.5, 'G');
                taper(canvas, ...bend, 1.5, cx + side * (rx + 2.4), root + 1.6 + pose.fallen, 0.8, 'G');
                return;
            }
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
        layer((canvas) => stamp(canvas, PROPS.sweat, cx + (reach ? -11 : 7), cy - 7), false);
    }
    if (pose.stars !== undefined) {
        const spots = pose.stars ? [[-7, -1], [0, -4], [7, -1]] : [[-4, -3], [4, -3]];
        layer((canvas) => spots.forEach(([ox, oy]) => {
            stampCentered(canvas, PROPS.star, cx + ox, cy - shape.ry + oy);
        }), false);
    }

    // What is in front of the body.
    if (pose.rod !== undefined) {
        const width = { base: 2, tip: shape.arm.tip };
        drawFishing(figure, layer, pose, {
            shoulder: [cx + 4.4, cy + 3], length: shape.arm.length, rod: shape.rod,
            colors: ['y', 'e'], lure: LIGHTS.light,
            drawArm: (from, to) => layer((canvas) => drawArm(canvas, { from, to, width })),
        });
    } else {
        arms.filter((arm) => arm.crosses).forEach((arm) => {
            layer((canvas) => drawArm(canvas, arm), true, softLineOf(arm));
        });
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
    if (from.fallen !== undefined && to.fallen !== undefined) {
        pose.fallen = half(from.fallen, to.fallen);
    }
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

/** What it rides: a rift that turns under it, with the tentacles of something that looks out. */
function drawRift(moment) {
    const figure = new Canvas(PAD);
    const layer = layersOf(figure);
    layer((canvas) => {
        [-1, 1].forEach((side, i) => {
            const curl = cycle([0, 1.5, 3, 1.5], moment + i * 2);
            const bend = [16 + side * 13, 21 - curl * 0.5];
            taper(canvas, 16 + side * 9.6, 26, 2.4, ...bend, 1.8, 'X');
            taper(canvas, ...bend, 1.8, 16 + side * (10 + curl), 16.5 - curl * 0.6, 0.8, 'X');
        });
        canvas.autoshade('X', 'x', 'Z');
    }, false);
    layer((canvas) => ellipse(canvas, 16, 26, 14, 4.9, (nx, ny) => {
        const distance = Math.hypot(nx, ny);
        if (distance > 0.88) {
            return 'e';
        } else if (distance > 0.72) {
            return 'X';
        } else if (distance < 0.22) {
            return 'E';
        }
        const arm = (Math.atan2(ny, nx) / Math.PI * 2 + distance * 3 - moment * 0.5 + 8) % 2;
        return arm < 0.8 ? 'X' : 'P';
    }), false);
    return figure;
}

function compose(pose) {
    const shape = VOID;
    const out = new Canvas();
    let figure = drawFigure(shape, pose);
    if (pose.shear) {
        figure = figure.sheared(pose.shear);
    }
    addRim(figure);
    if (pose.mount !== undefined) {
        out.draw(drawRift(pose.mount));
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
//   fallen         the horns hang at the sides, like ears: how low their tips are
//   born           where its arms come out of the body, when they go over it: how far in, and how far under the centre
//   sits           rests on its tendrils
//   reach          how much the right arm goes up, to reach the horn
//   itch           moment of the sparks of the horn that it scratches
//   planets        moment of the stars that go round it
//   mount          moment of the turn of the rift that it rides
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
const asleep = {
    eyes: 'closed', arms: [[3, 0.3], [3, 0.3]], born: [1.8, 6.4], fallen: 0, sway: [-1.5, 0, 1.5], sits: true, slump: 1,
};
const starry = variant(cheer, { horns: HORNS_UP });
const starryLow = { arms: ['out', 'out'], sway: [-3, 0, 3], flat: 1 };
const starryHigh = { arms: ['up', 'up'], sway: [1, 0, -1], flat: -0.8 };
const fainted = { eyes: 'x', horns: HORNS_DROOP, sits: true };
const ghost = { eyes: 'sad', mouth: 'frown', horns: HORNS_DROOP };
const dizzy = { eyes: 'spiral', mouth: 'o' };
const panic = { eyes: 'wide', mouth: 'open', horns: HORNS_UP };
const panicTall = { arms: ['flail2', 'flail1'], sway: [-4, 3, -4], flat: -1 };
const panicWide = { arms: ['flail1', 'flail2'], sway: [4, -3, 4], flat: 1, twinkle: true };
const resting = { eyes: 'closed', mouth: 'smile', arms: ['lean', 'lean'], sway: [1.5, 0, -1.5], flat: 0.5 };
const swimming = { mouth: 'smile', dy: -3 };
const fishing = { mouth: 'smile', side: true, dx: -5 };
const juggling = { eyes: 'look', mouth: 'smile' };
const scratching = { eyes: 'closed', mouth: 'smile', reach: 4 };
const hornTouched = { arms: ['down', 'itch1'], itch: 0, horns: [[0, 0], [-2.5, 0]], shear: 0.05 };
const hornBent = { arms: ['down', 'itch2'], itch: 1, horns: [[0, 0], [-5, 2]], shear: 0.08 };
const ashamed = { arms: ['down', 'itch1'], reach: 4, sweat: true };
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
    // 5 sleep: curled up in a ball, with its hands together, slow breathing
    [
        variant(asleep, { flat: 0.5 }),
        variant(asleep, { flat: 1.1, fallen: 0.8 }),
        variant(asleep, { mouth: 'o', flat: 0.1, puff: 0.5, twinkle: true }),
        variant(asleep, { mouth: 'o', flat: 0.7, fallen: 0.4, twinkle: true }),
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
        { mouth: 'o', flat: -1.5, sway: [2, 0, -2], horns: HORNS_DROOP },
        variant(joy, {
            puff: 0.6, arms: ['up', 'up'], sway: [-5, 0, 5], horns: HORNS_UP, twinkle: true,
        }),
        { flat: 2, arms: ['out', 'out'], sway: [-4, 0, 4] },
    ],
];

const gliding = { eyes: 'look', mouth: 'smile', shear: -0.1 };
const riding = { mouth: 'smile', arms: ['out', 'out'], sits: true, dy: -5 };
const gasping = { mouth: 'frown' };
const diving = { mouth: 'smile', dy: -2 };
const triumphant = { eyes: 'happy', mouth: 'open', arms: ['up', 'up'] };
const gaspingLeft = { eyes: 'wide', arms: ['flail1', 'flail2'], sway: [-3, 2, -3] };
const gaspingRight = { eyes: 'sad', arms: ['flail2', 'flail1'], sway: [3, -2, 3] };

// Back from its rage form: what have I done, a hand on its head, and an embarrassed laugh.
const SORRY = [
    { eyes: 'wide', mouth: 'o', arms: ['down', 'down'], dy: -1, horns: [[0.6, -0.5], [-0.6, -0.5]] },
    variant(ashamed, { eyes: 'look', mouth: 'o', horns: [[-1, 1], [-2, 0.5]] }),
    variant(ashamed, variant(joy, {
        cheeks: true, arms: ['down', 'itch2'], horns: [[-1.5, 1.5], [-4, 2]], shear: 0.07,
    })),
    variant(ashamed, variant(cheer, { cheeks: true, horns: [[-1.5, 1.5], [-2.5, 1]], shear: 0.04, dy: -1, puff: 0.3 })),
];

const SCRATCH_ROW = 19;
const SORRY_ROW = 24;
// What it does in an order of its own.
const BETWEEN = {
    [SCRATCH_ROW]: murloc.ROUND,
    [SORRY_ROW]: [[1, 2], [2, 3], [3, 4]],
};

// The rows after the drawings of its rage form, by their number.
const MORE_ANIMATIONS = {
    [SORRY_ROW]: SORRY,
    // It does not walk: it glides, with its tendrils behind.
    [murloc.WALK_ROW]: [
        variant(gliding, { sway: [1.5, 2.2, 3], arms: ['back', 'down'] }),
        variant(gliding, { sway: [3, 2.6, 1.6], arms: ['out', 'stroke'], twinkle: true }),
        variant(gliding, { sway: [2, 3, 2.4], arms: ['out', 'stroke'] }),
        variant(gliding, { sway: [1.2, 1.8, 3], arms: ['back', 'down'], twinkle: true }),
    ],
    [murloc.RIDE_ROW]: [
        variant(riding, { mount: 0, sway: [-2, 0, 2], horns: [[-1, 0], [0, 0]] }),
        variant(riding, { mount: 1, sway: [-2, 1, 2], horns: [[-2, 1], [-1, 1]] }),
        variant(riding, variant(cheer, {
            mount: 2, sway: [-3, 0, 3], arms: ['up', 'up'], horns: [[-1, 0], [0, 0]], twinkle: true,
        })),
        variant(riding, { eyes: 'look', mount: 3, sway: [-2, -1, 2], horns: [[-2, 1], [-1, 1]], twinkle: true }),
    ],
    // It swells with the air that it has left.
    [murloc.GASP_ROW]: [
        variant(gasping, variant(gaspingLeft, { cheeks: true, puff: 0.6, dx: -1 })),
        variant(gasping, variant(gaspingRight, { cheeks: true, puff: 1.4, dx: 1 })),
        variant(gasping, variant(gaspingLeft, { mouth: 'o', flat: -1, horns: HORNS_UP })),
        variant(gasping, variant(gaspingRight, { flat: 0.5, arms: ['rest', 'rest'], horns: [[-4.5, 3], [4.5, 3]] })),
    ],
    // A star grows over its head, and the others go round it.
    [murloc.BOSS_ROW]: [
        variant(triumphant, { flat: 1.5, arms: ['out', 'out'], sway: [-3, 0, 3], planets: 0 }),
        variant(triumphant, { flat: -1, sway: [1, 0, -1], horns: HORNS_UP, planets: 1, light: ['orb', 0, -13] }),
        variant(triumphant, {
            puff: 0.6, sway: [-5, 0, 5], horns: HORNS_UP, planets: 2, light: ['orb', 0, -14], twinkle: true,
        }),
        variant(triumphant, { mouth: 'smile', arms: ['reach', 'reach'], sway: [-2, 0, 2], planets: 3 }),
    ],
    // As a jellyfish: it opens, closes at once and goes up with the push.
    [murloc.DIVE_ROW]: [
        variant(diving, { arms: ['out', 'out'], flat: 1.8, sway: [-4.5, 0, 4.5], dy: -1 }),
        variant(diving, {
            mouth: 'o', arms: ['stroke', 'stroke'], flat: -1.4, sway: [3, 0, -3], horns: [[-1.5, 1.5], [1.5, 1.5]],
            twinkle: true,
        }),
        variant(diving, {
            eyes: 'happy', flat: -0.7, sway: [1.5, 0, -1.5], horns: [[-1, 1], [1, 1]], dy: -3, twinkle: true,
        }),
        variant(diving, { arms: ['lean', 'lean'], flat: 0.7, sway: [-2, 0, 2] }),
    ],
};

/** The pairs of poses with a drawing between them. */
const betweenOf = (row) => BETWEEN[row] || murloc.betweenOf(row);

module.exports = { PALETTE, ANIMATIONS, MORE_ANIMATIONS, compose, between, betweenOf, addRim };
