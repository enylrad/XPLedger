'use strict';
/*
    Levelkin - what the kitten is made of (pixel art).

    Its parts and how each one is put on a drawing: legs, tail, trunk, seat, collar and head. tools/pet/kitten-art.js
    makes its gestures with them. A part keeps its size in every gesture, and only where it points changes.

    Only the edge of the kitten is black. Where one part crosses another its line is a dark fur, and where a leg or the
    tail is born there is none, only a shade, so that they are one body.
*/

const {
    PAD, SIDES: NEIGHBOURS, Canvas, ellipse, capsule, stamp, stampCentered, roundShade, PARTY_HAT,
} = require('./murloc-art');

// One character per color, '.' is transparent.
const PALETTE = {
    K: [36, 26, 34, 255],    // outline
    G: [232, 148, 68, 255],  // fur
    g: [192, 106, 44, 255],  // fur shade
    k: [116, 64, 34, 255],   // line of a part that crosses another
    h: [250, 184, 106, 255], // fur highlight
    m: [180, 92, 38, 255],   // stripes
    B: [255, 240, 216, 255], // socks, belly, muzzle and the tip of the tail
    b: [226, 200, 168, 255], // the same, shade
    p: [240, 158, 148, 255], // inside of the ears
    n: [232, 128, 138, 255], // nose
    q: [240, 130, 150, 255], // tongue and cheeks
    u: [132, 84, 78, 255],   // lips
    o: [120, 40, 56, 255],   // mouth
    P: [24, 18, 30, 255],    // pupil
    I: [120, 200, 96, 255],  // iris
    W: [255, 255, 255, 255], // glint of the eye
    R: [206, 62, 62, 255],   // collar
    Y: [248, 206, 84, 255],  // its bell, and gold
    r: [146, 38, 50, 255],   // cushion, shade
    y: [200, 144, 44, 255],  // gold, shade
    L: [240, 240, 236, 255], // trace of its claws
    X: [196, 190, 196, 255], // mouse
    C: [79, 195, 247, 255],  // party blue (the Levelkin accent)
    Q: [255, 111, 181, 255], // party pink
    F: [132, 186, 220, 255], // fish, and pale blue
    f: [74, 118, 160, 255],  // its fins
    a: [186, 232, 255, 255], // water highlight, and the belly of the fish
    A: [58, 132, 200, 255],  // water
    w: [150, 100, 54, 255],  // wood and leather
    d: [108, 68, 38, 255],   // the same, shade
    e: [188, 136, 78, 255],  // the same, highlight
    S: [176, 186, 198, 255], // steel
    s: [112, 122, 138, 255], // steel shade
    Z: [104, 82, 150, 255],  // a shadow
    z: [72, 56, 112, 255],   // its edge
};

const FLOOR = 30; // last row of its feet
const LEG = { length: 3.4, radius: 1.45, paw: 1.5 };
const TAIL = { steps: 11, step: 1.15, radius: 1.35, tip: 3, ring: 3 };
const TRUNK_RADIUS = 3.9;
const JOINT = 3.2; // how far from where a part is born its outline begins
const JOINT_SHADE = 2.2; // and its shade
const FUR = 'GghmBb'; // what its body is made of
const BODY = `${FUR}kKRY`; // with its lines, its collar and its bell
const STRIPE_GAP = 3; // columns between two stripes of the back

const SKULL = [
    '....GGGGGGGG....',
    '..GGGGGGGGGGGG..',
    '.GGGGGGGGGGGGGG.',
    'GGGGGGGGGGGGGGGG',
    'GGGGGGGGGGGGGGGG',
    'GGGGGGGGGGGGGGGG',
    'GGGGGGGGGGGGGGGG',
    'GGGGGGGGGGGGGGGG',
    'GGGGGGGGGGGGGGGG',
    '.GGGGGGGGGGGGGG.',
    '..GGGGGGGGGGGG..',
    '....GGGGGGGG....',
];
const MUZZLE = ['.BBBB.', 'BBBBBB', 'BBBBBB', '.bBBb.'];

// Left ear: its lower right corner is inside the head. `out` and `down` are how far it moves. The right one mirrors it.
const EARS = {
    up: { out: 0, down: 0, rows: ['.G....', '.GG...', 'GGGG..', 'GpGGG.', 'GppGGG', 'GppGGG'] },
    twitch: { out: 0, down: 0, rows: ['......', 'G.....', 'GGGG..', 'GpGGG.', 'GppGGG', '.pGGGG'] },
    back: { out: 2, down: 0, rows: ['......', '......', 'GG....', 'GpGG..', '.GppGG', '..GGGG'] },
    low: { out: 3, down: 2, rows: ['......', '......', '......', '.GGGG.', 'GppGGG', 'GGGGG.'] },
};

// Left eye. The right one mirrors it, but for the ones of NOT_MIRRORED, whose glint is always on the same side.
const EYES = {
    open: ['.PP.', 'PWPP', 'PPPP', 'IPPI', '.II.'],
    wide: ['.II.', 'IWPI', 'IPPI', 'IPPI', '.II.'],
    half: ['....', 'KKKK', 'PWPP', 'IPPI', '.II.'],
    down: ['....', '.II.', 'IWPI', 'IPPI', '.PP.'],
    happy: ['....', '.KK.', 'K..K', '....', '....'],
    closed: ['....', '....', 'K..K', '.KK.', '....'],
    angry: ['K...', 'KKK.', 'IWPK', 'IPPI', '.II.'],
    focus: ['....', 'KKKK', 'PWPP', 'PPPP', '.PP.'],
    sad: ['...K', '.PP.', 'PWPP', 'IPPI', '.II.'],
    x: ['....', 'K..K', '.KK.', '.KK.', 'K..K'],
    spiral: ['.KK.', 'KWWK', 'KWKK', 'KWWW', '.KK.'],
    dragon: ['.YY.', 'YYPY', 'YYPY', 'YYPY', '.YY.'],
};
const NOT_MIRRORED = ['open', 'wide', 'down', 'half', 'focus', 'spiral'];

const MOUTHS = {
    smile: ['.u..u.', '..uu..'],
    flat: ['......', '.uuuu.'],
    sad: ['......', '..uu..', '.u..u.'],
    small: ['......', '..oo..', '..oo..'],
    open: ['.uuuu.', '.oooo.', '..qq..'],
    smirk: ['....u.', '.uuu..'],
    lick: ['.uuuu.', '..qq..', '..qq..'],
    puff: ['..uu..'],
    none: [],
};

const BROW_STRIPES = ['m..mm..m', 'm..mm..m', '...mm...'];
const NAPE_STRIPES = ['m..mm..m', 'm..mm..m', 'm..mm..m', '...mm...'];
const CHEEK_STRIPES = [[-8, 1], [-7, 1], [-8, 3], [-7, 3]]; // of the left one, from the middle of the head
const PUFFED_CHEEK = ['.hhh.', 'hhhhh', 'GhhhG', '.ggg.'];

// What it has or plays with.
const THINGS = {
    mouse: ['.nn.XXX..', '.nnXXXXX.', 'XKXXXXXXn', 'XXXXXXXXn', 'nX.nX.nXn'],
    star: ['...Y...', '..YYY..', 'YYYWYYY', '.YYYYy.', '.YYyYy.', '.Y...y.'],
    yarn: ['..RRR..', '.RrRRr.', 'RRRrRrR', 'RrRRrRR', 'RRrRRrR', '.rRRrR.', '..RrR..'],
    yarnTurned: ['..RrR..', '.rRRRR.', 'RRrRRrR', 'RrRRrRR', 'RRRrRRR', '.RrRRr.', '..RRr..'],
    fish: ['..FFFF..f', '.FFFFFFff', 'FKFFFFFF.', '.FFFFFFff', '..aaaa..f'],
    dinner: ['...FFFFF...ff', '.FFFFFFFF.fff', 'FKFFfFFFFFFf.', 'FFFFfFFFFFFf.', '.FFaaaaaa.fff', '...aaaaa...ff'],
    bitten: ['...FF...F..ff', '.FFFFF..FFfff', 'FKFFfF.LFFFf.', 'FFFFfFLLLFFf.', '.FFaaaaaa.fff', '...aaaaa...ff'],
    half: ['...F.L.L...ff', '.FFF.L.L.Lfff', 'FKFFfL.L.LFf.', 'FFFFLLLLLLFf.', '.FFa.L.L.Lfff', '...a.L.L...ff'],
    bones: ['..L..L.L...LL', '.LLL.L.L.L.LL', 'LKLL.L.L.LLL.', 'LLLLLLLLLLLL.', '.LLL.L.L.L.LL', '..L..L.L...LL'],
};
const HAT = PARTY_HAT.map((cells) => cells.replace(/K/g, '.')); // it gets its contour as any other part

const MAX_TURN = 3; // how far to a side the face goes
const SIDES = [-1, 1];

const clamp = (value, low, high) => Math.max(low, Math.min(high, value));
const both = (value) => (Array.isArray(value) ? value : [value, value]);

/** Where an angle points, in degrees: 0 is to the right and 90 up. */
function toward(degrees) {
    const radians = degrees * Math.PI / 180;
    return [Math.cos(radians), -Math.sin(radians)];
}

/** The line of a part that is born behind another: a shade of the fur. */
const SHADED = () => 'g';
/** The one of a part that crosses another. */
const CROSSED = () => 'k';

function topOf(canvas, x) {
    for (let y = -PAD; y < canvas.size; y++) {
        if (canvas.get(x, y) !== '.') {
            return y;
        }
    }
    return null;
}

/** Calls visit(x, y, color) for what is drawn of some rows, with their top left corner at a point. */
function eachCell(rows, left, top, visit) {
    rows.forEach((cells, row) => [...cells].forEach((color, column) => {
        if (color !== '.') {
            visit(left + column, top + row, color);
        }
    }));
}

/** As roundShade, with less of both tones: the face is in the middle. */
function skullShade(nx, ny) {
    if (nx * 0.5 + ny * 0.85 > 0.66) {
        return 'g';
    }
    return -nx * 0.6 - ny * 0.75 > 0.55 ? 'h' : 'G';
}

/** The fur of the head with its ears and its stripes, before it leans. `x`, `y` is its middle. */
function drawSkull(x, y, { ears, turn, behind }) {
    const skull = new Canvas(PAD);
    const [left, right] = both(ears).map((ear) => EARS[ear]);
    const shift = Math.round(turn / 3); // the ear of the far side comes closer
    stamp(skull, left.rows, x - 8 + Math.max(0, shift) - left.out, y - 10 + left.down);
    stamp(skull, right.rows, x + 2 + Math.min(0, shift) + right.out, y - 10 + right.down, true);
    if (behind) {
        skull.each((px, py, color) => color === 'p' && skull.set(px, py, 'g'));
    }
    eachCell(SKULL, 0, 0, (column, row) => {
        skull.set(x - 8 + column, y - 6 + row, skullShade((column - 7.5) / 8, (row - 5.5) / 6));
    });
    if (behind) {
        stamp(skull, NAPE_STRIPES, x - 4, y - 5);
        return skull;
    }
    stamp(skull, BROW_STRIPES, x - 4 + turn, y - 6);
    CHEEK_STRIPES.forEach(([ox, oy]) => {
        skull.set(x + ox, y + oy, 'm');
        skull.set(x - 1 - ox, y + oy, 'm');
    });
    return skull;
}

/** The color of the line of a part of the kitten over what is there already. `finish` makes its edge black. */
function lineOver(under, getLine) {
    if (under === '.') {
        return 'k';
    }
    if ('kK'.includes(under)) {
        return under;
    }
    const line = getLine();
    return line === 'k' && !FUR.includes(under) ? 'K' : line;
}

/** One drawing of the kitten. Each part goes over the ones before it. */
class Kitten {
    constructor() {
        this.figure = new Canvas(PAD);
    }

    /**
     * Puts a part with its contour. `lineAt(x, y)` is the color of its line over the body, or null for none. What is not
     * of the kitten, such as a fish, has no `lineAt`: its line is always black.
     */
    layer(draw, { isShaded = false, lineAt = null } = {}) {
        const canvas = new Canvas(PAD);
        draw(canvas);
        if (isShaded) {
            canvas.autoshade();
        }
        canvas.outline().each((x, y, color) => {
            if (color === '.') {
                return;
            }
            const shown = color === 'K' && lineAt ? lineOver(this.figure.get(x, y), () => lineAt(x, y)) : color;
            if (shown) {
                this.figure.set(x, y, shown);
            }
        });
    }

    /** A leg from its shoulder. `isFar` is the one of the other side. */
    leg(x, y, degrees = 270, isFar = false) {
        const [dx, dy] = toward(degrees);
        const pawX = x + dx * LEG.length;
        const pawY = y + dy * LEG.length;
        this.layer((canvas) => {
            capsule(canvas, x, y, pawX, pawY, LEG.radius, isFar ? 'g' : 'G');
            canvas.each((px, py, color) => {
                if (color !== '.' && Math.hypot(px + 0.5 - pawX, py + 0.5 - pawY) < LEG.paw) {
                    canvas.set(px, py, isFar ? 'b' : 'B');
                }
            });
        }, {
            lineAt: (px, py) => {
                const distance = Math.hypot(px + 0.5 - x, py + 0.5 - y);
                if (distance >= JOINT) {
                    return 'k';
                }
                return distance > JOINT_SHADE && px + 0.5 > x ? 'g' : null;
            },
        });
    }

    /** The tail leaves towards `degrees`, and turns `bend` at each step and `end` from its half on. */
    tail(x, y, degrees, bend, end = bend, puffed = 0) {
        const points = [[x, y]];
        let angle = degrees;
        for (let i = 0; i < TAIL.steps; i++) {
            const [dx, dy] = toward(angle);
            const [lastX, lastY] = points[i];
            points.push([lastX + dx * TAIL.step, lastY + dy * TAIL.step]);
            angle += i < TAIL.steps / 2 ? bend : end;
        }
        const isTip = (i) => i > TAIL.steps - TAIL.tip;
        this.layer((canvas) => {
            points.forEach(([px, py], i) => {
                const color = isTip(i) ? 'B' : i % TAIL.ring === TAIL.ring - 1 ? 'm' : 'G';
                ellipse(canvas, px, py, TAIL.radius + puffed, TAIL.radius + puffed, color);
            });
            // Hairs on end, one to each side.
            points.forEach(([px, py], i) => {
                if (puffed && i % 2) {
                    canvas.set(Math.round(px + (i % 4 === 1 ? 3 : -3)), Math.round(py), isTip(i) ? 'B' : 'G');
                }
            });
        }, { isShaded: true, lineAt: (px, py) => (Math.hypot(px + 0.5 - x, py + 0.5 - y) < JOINT ? null : 'k') });
    }

    /** The trunk from the side, from the hips to the chest. An arched back goes through `middle`. */
    trunk(hips, chest, { middle, isSpiky = false } = {}) {
        const through = middle || [(hips[0] + chest[0]) / 2, (hips[1] + chest[1]) / 2 + 0.2];
        this.layer((canvas) => {
            capsule(canvas, ...hips, ...through, TRUNK_RADIUS, 'G');
            capsule(canvas, ...through, ...chest, TRUNK_RADIUS, 'G');
            for (let x = Math.round(hips[0] - 2); isSpiky && x < chest[0]; x += 2) {
                const top = topOf(canvas, x);
                if (top !== null) {
                    canvas.set(x, top - 1, 'G');
                }
            }
            this.stripes(canvas, hips[0], chest[0]);
        }, { isShaded: true, lineAt: SHADED });
    }

    /** The stripes of a back between two columns. `topAt(x)` is the row where each one begins. */
    stripes(canvas, from, to, topAt = (x) => topOf(canvas, x)) {
        for (let x = Math.round(from) - 1; x < to - 1; x += STRIPE_GAP) {
            const top = topAt(x);
            if (top !== null) {
                [0, 1, 2].forEach((down) => canvas.set(x, top + down, 'm'));
            }
        }
    }

    /** Sitting, from the front or from behind. `legs` are the columns of the front ones that are on the ground. */
    seat(x, y, { behind = false, legs = [] } = {}) {
        this.layer((canvas) => SIDES.forEach((side) => ellipse(canvas, x + side * 4.4, 29.3, 2.3, 1.6, 'G')), {
            isShaded: true,
            lineAt: CROSSED,
        });
        this.layer((canvas) => {
            ellipse(canvas, x, y, 5.4, 5, roundShade('G', 'g', 'h'));
            legs.forEach((ox) => {
                capsule(canvas, x + ox, 25.5, x + ox, 29.2, LEG.radius, 'G');
                for (let px = Math.round(x + ox - 1.5); px < x + ox + 1; px++) {
                    canvas.set(px, FLOOR - 1, 'B');
                    canvas.set(px, FLOOR, 'B');
                }
            });
            for (let py = 26; legs.length === 2 && py <= FLOOR; py++) {
                canvas.set(Math.round(x) - 1, py, py > 27 ? '.' : 'g');
            }
            if (behind) {
                [-3, -1, 1].forEach((down) => canvas.set(Math.round(x), Math.round(y + down), 'm'));
            } else {
                ellipse(canvas, x, y - 2, 2.7, 3, 'B');
            }
        }, { lineAt: SHADED });
    }

    /** The collar with its bell. `half` is half of its width. */
    collar(x, y, half = 4) {
        this.layer((canvas) => {
            for (let column = -half; column < half; column++) {
                canvas.set(Math.round(x + column), Math.round(y), 'R');
            }
        }, { lineAt: CROSSED });
        stamp(this.figure, ['YY', 'KY'], Math.round(x) - 1, Math.round(y) + 1);
    }

    /**
     * The head. `turn` is where it looks, from -MAX_TURN to MAX_TURN, `nod` how much lower its face is and `tilt` how
     * much it leans, in rows for each column. `eyes` and `ears` may be one for each side. `puffed` is full of air, and
     * `hat` is the one of a party.
     */
    head(centerX, centerY, pose = {}) {
        const { eyes = 'open', mouth = 'smile', ears = 'up', nod = 0, tilt = 0, behind, blush, puffed, hat } = pose;
        const turn = clamp(pose.turn || 0, -MAX_TURN, MAX_TURN);
        const x = Math.round(centerX);
        const y = Math.round(centerY);
        const lean = (column) => Math.round((column - x) * tilt);
        const skull = new Canvas(PAD);
        drawSkull(x, y, { ears, turn, behind }).each((px, py, color) => {
            if (color !== '.') {
                skull.set(px, py + lean(px), color);
            }
        });
        this.layer((canvas) => canvas.draw(skull), { lineAt: CROSSED });
        if (behind) {
            return;
        }

        const faceX = x + turn;
        const faceY = y + nod;
        // Nothing of the face goes out of the head, except the tongue.
        const put = (rows, left, top, isFree = false) => {
            eachCell(rows, left, top + lean(left + 2), (px, py, color) => {
                if (isFree || skull.get(px, py) !== '.') {
                    this.figure.set(px, py, color);
                }
            });
        };
        put(MUZZLE, faceX - 3, faceY + 2);
        both(eyes).forEach((eye, i) => {
            const side = SIDES[i];
            const isMirrored = side > 0 && !NOT_MIRRORED.includes(eye);
            const rows = isMirrored ? EYES[eye].map((cells) => [...cells].reverse().join('')) : EYES[eye];
            // Turned as far as it goes, the eye of that side is seen narrower.
            const isNarrow = side * turn === MAX_TURN;
            const left = side < 0 ? faceX - 6 + (isNarrow ? 1 : 0) : faceX + 2;
            put(isNarrow ? rows.map((cells) => cells.slice(0, 2) + cells[3]) : rows, left, faceY - 2);
        });
        put(['nn'], faceX - 1, faceY + 2);
        put(MOUTHS[mouth], faceX - 3, faceY + 3, mouth === 'lick');
        if (blush) {
            put(['qq'], faceX - 7, faceY + 3);
            put(['qq'], faceX + 5, faceY + 3);
        }
        if (puffed) {
            put(PUFFED_CHEEK, faceX - 7, faceY + 2);
            put(PUFFED_CHEEK, faceX + 3 - (turn > 1 ? 1 : 0), faceY + 2);
        }
        if (hat) {
            this.layer((canvas) => stamp(canvas, HAT, x - 3, y - 13));
        }
    }

    /** One of THINGS, with its middle at a point. */
    thing(name, x, y, isMirrored = false) {
        this.layer((canvas) => stampCentered(canvas, THINGS[name], x, y, isMirrored));
    }

    /** A paw over the edge of something. */
    paw(x, y, rx = 1.9, ry = 1.5) {
        this.layer((canvas) => ellipse(canvas, x, y, rx, ry, 'B'), { lineAt: CROSSED });
    }

    /** Loose pixels, without a contour. */
    light(points, color) {
        points.forEach(([x, y]) => this.figure.set(Math.round(x), Math.round(y), color));
    }

    /** What is drawn, with the edge in black: the lines that touch something that is not its body. */
    finish() {
        const isInside = (x, y) => BODY.includes(this.figure.get(x, y));
        const edge = [];
        this.figure.each((x, y, color) => {
            if (color === 'k' && !NEIGHBOURS.every(([ox, oy]) => isInside(x + ox, y + oy))) {
                edge.push([x, y]);
            }
        });
        this.light(edge, 'K');
        return this.figure;
    }

    /** Moves all that is drawn up. */
    lift(rise) {
        this.figure = new Canvas(PAD).draw(this.figure, 0, -rise);
    }

    /** Turns all that is drawn to the other side. */
    mirror() {
        const mirrored = new Canvas(PAD);
        this.figure.each((x, y, color) => mirrored.set(mirrored.size - 1 - x, y, color));
        this.figure = mirrored;
    }
}

module.exports = { PALETTE, Kitten, SHADED };
