'use strict';
/*
    Levelkin - Murloc companion pixel art.

    Every frame is composed from simple shapes (shaded ellipses and capsules)
    plus a few hand drawn stamps (eyes, fins, hats, props). Each part is drawn
    on its own layer and outlined before being stacked, which gives the dark
    contour between overlapping parts (arm over body, head over body...).

    The figure is drawn on a padded canvas, so it can be moved or sheared
    (staggering) before being cropped into its 32x32 cell.

    Sheet layout (32x32 cells, 8 columns x 32 rows; the Void hatchling of void-art.js
    uses the same poses and rows):
       0 idle      1 happy     2 party     3 fight     4 swim      5 sleep
       6 victory   7 relief    8 dead      9 ghost    10 revive   11 panic
      12 rest     13 dance    14 wave     15 fish     16 eat      17 yawn
      18 juggle   19 scratch  20 excited  21 jump
      22 collapse into the rage form, only for the species that have one (see
         COLLAPSE in rage-art.js)
      23 crystal that turns around the rage form (CRYSTAL in rage-art.js), in its
         upper left corner
      24 sorry, after the rage form (SORRY in void-art.js)
      25 walk
      26 ride, on a turtle or on a rift of the Void
      27 gasp, almost without air
      28 boss, beaten
      29 dive, with air left
      30 run
    Row 31 holds the 8x8 effect icons (ICONS, 4 per row of the cell).
    The Lua side (UI/Pet/Sprite.lua) must use the same row order.
*/

const SIZE = 32;
const PAD = 10; // room around the cell while composing a figure

// Palette: one character per color, '.' is transparent.
const PALETTE = {
    K: [24, 38, 31, 255],    // outline
    G: [95, 174, 78, 255],   // skin
    g: [58, 124, 62, 255],   // skin shade
    q: [35, 74, 46, 255],    // skin where a limb crosses the body
    h: [146, 212, 106, 255], // skin highlight
    B: [222, 222, 160, 255], // belly
    b: [184, 190, 120, 255], // belly shade
    W: [246, 246, 232, 255], // eye white
    P: [20, 20, 24, 255],    // pupil
    R: [228, 104, 62, 255],  // fins
    r: [176, 66, 42, 255],   // fin spines
    M: [112, 30, 44, 255],   // mouth
    T: [255, 255, 255, 255], // teeth
    S: [190, 198, 210, 255], // steel
    s: [118, 128, 142, 255], // steel shade
    w: [140, 92, 46, 255],   // wood
    Y: [244, 200, 76, 255],  // gold / party yellow / stars
    C: [79, 195, 247, 255],  // party blue (the Levelkin accent)
    Q: [255, 111, 181, 255], // party pink
    F: [128, 180, 216, 255], // fish
    f: [72, 114, 152, 255],  // fish fins
    L: [236, 236, 236, 255], // fishing line
    c: [150, 214, 255, 255], // sweat
    n: [244, 236, 212, 255], // bone
    N: [198, 180, 138, 255], // bone shade
    A: [58, 132, 200, 215],  // water
    a: [176, 226, 255, 240], // water highlight, a tear
    z: [0, 0, 0, 70],        // ground shadow
    o: [186, 122, 66, 255],  // shell of the turtle
    O: [124, 74, 44, 255],   // shell shade
    i: [226, 170, 102, 255], // shell highlight
    j: [214, 190, 104, 255], // skin of the turtle
    J: [160, 136, 70, 255],  // skin of the turtle, shade
};

const SKIN = 'GghBb';

//------------------------------------------------------------------------------
// Canvas
//------------------------------------------------------------------------------

const SIDES = [[1, 0], [-1, 0], [0, 1], [0, -1]];

class Canvas {
    /** A size x size canvas (SIZE by default) that also accepts `pad` pixels on every side. */
    constructor(pad = 0, size = SIZE) {
        this.size = size;
        this.pad = pad;
        this.width = size + pad * 2;
        this.px = new Array(this.width * this.width).fill('.');
    }

    inside(x, y) {
        return x >= -this.pad && y >= -this.pad && x < this.size + this.pad && y < this.size + this.pad;
    }

    get(x, y) {
        if (!this.inside(x, y)) {
            return '.';
        }
        return this.px[(y + this.pad) * this.width + x + this.pad];
    }

    set(x, y, color) {
        if (this.inside(x, y)) {
            this.px[(y + this.pad) * this.width + x + this.pad] = color;
        }
    }

    /** Calls fn(x, y, color) for every pixel, padding included. */
    each(visit) {
        for (let y = -this.pad; y < this.size + this.pad; y++) {
            for (let x = -this.pad; x < this.size + this.pad; x++) {
                visit(x, y, this.get(x, y));
            }
        }
    }

    /** Copies the opaque pixels of another canvas, shifted by dx, dy. */
    draw(other, dx = 0, dy = 0) {
        other.each((x, y, color) => {
            if (color !== '.') {
                this.set(x + dx, y + dy, color);
            }
        });
        return this;
    }

    /** Adds a 1px contour around the opaque pixels (4-neighbourhood). */
    outline(color = 'K') {
        const result = new Canvas(this.pad, this.size);
        result.draw(this);
        this.each((x, y, pixel) => {
            if (pixel !== '.') {
                return;
            }
            const near = SIDES.some(([ox, oy]) => {
                const neighbour = this.get(x + ox, y + oy);
                return neighbour !== '.' && neighbour !== color;
            });
            if (near) {
                result.set(x, y, color);
            }
        });
        this.px = result.px;
        return this;
    }

    /** Classic pixel art lighting: dark rim bottom-right, light rim top-left. */
    autoshade(base = 'G', dark = 'g', light = 'h') {
        const result = new Canvas(this.pad, this.size);
        result.draw(this);
        this.each((x, y, pixel) => {
            if (pixel !== base) {
                return;
            }
            if (this.get(x + 1, y) === '.' || this.get(x, y + 1) === '.') {
                result.set(x, y, dark);
            } else if (this.get(x - 1, y) === '.' && this.get(x, y - 1) === '.') {
                result.set(x, y, light);
            }
        });
        this.px = result.px;
        return this;
    }

    /** Opaque bounds: { minX, maxX, minY, maxY }, or null when empty. */
    bounds() {
        let box = null;
        this.each((x, y, pixel) => {
            if (pixel === '.') {
                return;
            }
            if (!box) {
                box = { minX: x, maxX: x, minY: y, maxY: y };
            }
            box.minX = Math.min(box.minX, x);
            box.maxX = Math.max(box.maxX, x);
            box.minY = Math.min(box.minY, y);
            box.maxY = Math.max(box.maxY, y);
        });
        return box;
    }

    /** Returns a copy leaning to the right (`amount` pixels per row above `pivotY`). */
    sheared(amount, pivotY = 30) {
        const result = new Canvas(this.pad, this.size);
        this.each((x, y, pixel) => {
            if (pixel !== '.') {
                result.set(x + Math.round((pivotY - y) * amount), y, pixel);
            }
        });
        return result;
    }
}

//------------------------------------------------------------------------------
// Shapes (continuous coordinates: the centre of pixel x is x + 0.5)
//------------------------------------------------------------------------------

function ellipse(canvas, cx, cy, rx, ry, colorAt) {
    for (let y = Math.floor(cy - ry - 1); y <= Math.ceil(cy + ry + 1); y++) {
        for (let x = Math.floor(cx - rx - 1); x <= Math.ceil(cx + rx + 1); x++) {
            const nx = (x + 0.5 - cx) / rx;
            const ny = (y + 0.5 - cy) / ry;
            if (nx * nx + ny * ny <= 1) {
                canvas.set(x, y, typeof colorAt === 'function' ? colorAt(nx, ny) : colorAt);
            }
        }
    }
}

/** Round shading for big volumes: light top-left, dark bottom-right. */
function roundShade(base, dark, light) {
    return (nx, ny) => {
        if (nx * 0.5 + ny * 0.85 > 0.62) {
            return dark;
        }
        if (-nx * 0.6 - ny * 0.75 > 0.5) {
            return light;
        }
        return base;
    };
}

function capsule(canvas, x1, y1, x2, y2, radius, color) {
    const minX = Math.floor(Math.min(x1, x2) - radius - 1);
    const maxX = Math.ceil(Math.max(x1, x2) + radius + 1);
    const minY = Math.floor(Math.min(y1, y2) - radius - 1);
    const maxY = Math.ceil(Math.max(y1, y2) + radius + 1);
    const lx = x2 - x1;
    const ly = y2 - y1;
    const length2 = lx * lx + ly * ly || 1;
    for (let y = minY; y <= maxY; y++) {
        for (let x = minX; x <= maxX; x++) {
            const px = x + 0.5;
            const py = y + 0.5;
            const along = Math.max(0, Math.min(1, ((px - x1) * lx + (py - y1) * ly) / length2));
            const dx = px - (x1 + lx * along);
            const dy = py - (y1 + ly * along);
            if (dx * dx + dy * dy <= radius * radius) {
                canvas.set(x, y, color);
            }
        }
    }
}

function line(canvas, x1, y1, x2, y2, color) {
    x1 = Math.round(x1); y1 = Math.round(y1); x2 = Math.round(x2); y2 = Math.round(y2);
    const dx = Math.abs(x2 - x1);
    const dy = -Math.abs(y2 - y1);
    const sx = x1 < x2 ? 1 : -1;
    const sy = y1 < y2 ? 1 : -1;
    let error = dx + dy;
    for (;;) {
        canvas.set(x1, y1, color);
        if (x1 === x2 && y1 === y2) {
            break;
        }
        const doubledError = 2 * error;
        if (doubledError >= dy) { error += dy; x1 += sx; }
        if (doubledError <= dx) { error += dx; y1 += sy; }
    }
}

/** Draws rows of palette characters with the top-left corner at x, y. */
function stamp(canvas, rows, x, y, mirror = false) {
    x = Math.round(x);
    y = Math.round(y);
    rows.forEach((row, oy) => {
        const chars = mirror ? row.split('').reverse() : row.split('');
        chars.forEach((color, ox) => {
            if (color !== '.') {
                canvas.set(x + ox, y + oy, color);
            }
        });
    });
}

/** Draws a stamp centred on cx, cy. */
function stampCentered(canvas, rows, cx, cy, mirror = false) {
    stamp(canvas, rows, cx - rows[0].length / 2, cy - rows.length / 2, mirror);
}

/** Builds full rows from left halves (the right half is the mirror). */
function symmetric(halves) {
    return halves.map((half) => half + half.split('').reverse().join(''));
}

//------------------------------------------------------------------------------
// Stamps (left side; the right side is mirrored)
//------------------------------------------------------------------------------

const EYES = {
    open: [
        '.KKKK.',
        'KWWWWK',
        'KWWPPK',
        'KWWPPK',
        'KWWWWK',
        '.KKKK.',
    ],
    // Both pupils to the same side (not mirrored).
    look: [
        '.KKKK.',
        'KWWWWK',
        'KPPWWK',
        'KPPWWK',
        'KWWWWK',
        '.KKKK.',
    ],
    lookRight: [
        '.KKKK.',
        'KWWWWK',
        'KWWPPK',
        'KWWPPK',
        'KWWWWK',
        '.KKKK.',
    ],
    // Looking down, at the experience bar.
    down: [
        '.KKKK.',
        'KWWWWK',
        'KWWWWK',
        'KWWPPK',
        'KWWPPK',
        '.KKKK.',
    ],
    wide: [
        '.KKKK.',
        'KWWWWK',
        'KWWWWK',
        'KWWPWK',
        'KWWWWK',
        '.KKKK.',
    ],
    happy: [
        '......',
        '......',
        '.KKKK.',
        'K....K',
        '......',
        '......',
    ],
    closed: [
        '......',
        '......',
        '......',
        'K....K',
        '.KKKK.',
        '......',
    ],
    angry: [
        'KK....',
        '.KKKKK',
        'KWWWPK',
        'KWWPPK',
        'KWWWWK',
        '.KKKK.',
    ],
    sad: [
        '....KK',
        '.KKK..',
        'KWWWWK',
        'KWWPPK',
        'KWWPPK',
        '.KKKK.',
    ],
    sleepy: [
        '......',
        '.KKKK.',
        'KggggK',
        'KWWPPK',
        'KWWPPK',
        '.KKKK.',
    ],
    x: [
        '......',
        '.K..K.',
        '..KK..',
        '..KK..',
        '.K..K.',
        '......',
    ],
    spiral: [
        '.KKKK.',
        'KWWWWK',
        'KWKKWK',
        'KWKWWK',
        'KWWWKK',
        '.KKKK.',
    ],
};

// Eyes that look the same way on both sides instead of being mirrored.
const UNMIRRORED_EYES = { look: true, lookRight: true, spiral: true };

const CRESTS = {
    small: symmetric([
        '...R',
        '..Rr',
        '.RRr',
        'RRrr',
    ]),
};

const EARS = {
    small: [
        'R...',
        'RR..',
        'RrR.',
        '.RR.',
    ],
};

const PARTY_HAT = [
    '..Q..',
    '..C..',
    '.CYC.',
    '.YCY.',
    'CYCYC',
    'CCCCC',
];

const PROPS = {
    mug: [
        '.WWW..',
        'WWWWW.',
        'wYYwSS',
        'wYYw.S',
        'wYYwSS',
        'wwww..',
    ],
    fish: [
        'f...f',
        '.fff.',
        '..f..',
        '.FFF.',
        'FFFFF',
        'FKFFc',
        'FFFFc',
        '.FFc.',
    ],
    fishBitten: [
        '.....',
        '.....',
        '.....',
        '...F.',
        'F.FFF',
        'FKFFc',
        'FFFFc',
        '.FFc.',
    ],
    fishSide: [
        '.FFFF.f',
        'FKFFFff',
        'FFFFFff',
        '.cccc.f',
    ],
    // The point of the spear, a carved bone tied with red cloth.
    spear: [
        '...n...',
        '..nnN..',
        '..nnN..',
        '.nnnNN.',
        '.n.N.N.',
        '...N...',
        '.R.w.R.',
        '..RwR..',
    ],
    sweat: [
        '.c',
        'cc',
        'cc',
    ],
    star: [
        '.Y.',
        'YYY',
        '.Y.',
    ],
    bobber: [
        'RR',
        'WW',
    ],
};

/** Mouth rows for a given width. */
function mouthRows(type, width, teeth) {
    const inner = width - 2;
    const run = (char, count) => char.repeat(Math.max(0, count));
    const teethRow = () => {
        const half = [];
        for (let i = 0; i < Math.ceil(inner / 2); i++) {
            half.push(i % 3 === 0 ? 'T' : 'M');
        }
        const right = half.slice(0, Math.floor(inner / 2)).reverse();
        return 'K' + half.join('') + right.join('') + 'K';
    };
    switch (type) {
        case 'closed':
            if (!teeth) {
                return ['K' + run('.', inner) + 'K', '.' + run('K', inner) + '.'];
            }
            return ['.' + run('K', inner) + '.', teethRow(), '.' + run('K', inner) + '.'];
        case 'open':
            return [
                '.' + run('K', inner) + '.',
                teeth ? teethRow() : 'K' + run('M', inner) + 'K',
                'K' + run('M', inner) + 'K',
                'K' + run('M', inner) + 'K',
                '.K' + run('M', inner - 2) + 'K.',
                '..' + run('K', inner - 2) + '..',
            ];
        case 'smile':
            return [
                'K' + run('.', inner) + 'K',
                '.KK' + run('.', inner - 4) + 'KK.',
                '...' + run('K', inner - 4) + '...',
            ];
        case 'frown':
            return [
                '...' + run('K', inner - 4) + '...',
                '.KK' + run('.', inner - 4) + 'KK.',
                'K' + run('.', inner) + 'K',
            ];
        case 'tongue': {
            const left = Math.floor((inner - 2) / 2) + 1;
            const right = inner - 2 - left;
            return [
                '.' + run('K', inner) + '.',
                'K' + run('M', inner) + 'K',
                '.' + run('K', left) + 'QQ' + run('K', right) + '.',
                run('.', left) + 'KQQK' + run('.', right),
                run('.', left + 1) + 'KK' + run('.', right + 1),
            ];
        }
        case 'o':
            return ['.KK.', 'KMMK', '.KK.'];
        case 'snore':
            return ['.KK.', 'KMMK', 'KMMK', '.KK.'];
        case 'yawn':
            return ['.KKKK.', 'KMMMMK', 'KMMMMK', 'KMMMMK', 'KMMMMK', '.KKKK.'];
        case 'chew':
            return ['.K.K.K', 'K.K.K.'];
        default:
            throw new Error('unknown mouth ' + type);
    }
}

//------------------------------------------------------------------------------
// Proportions
//------------------------------------------------------------------------------

// The hatchling: small body, huge head and eyes, no teeth.
const MURLOC = {
    head: { cx: 16, cy: 18, rx: 8.2, ry: 6.6 },
    body: { cx: 16, cy: 25, rx: 5.6, ry: 4.4 },
    belly: { cy: 26.2, rx: 3.4, ry: 2.8 },
    feet: { y: 29, dx: 3, rx: 2.3, ry: 1.7 },
    mouth: 8, // its width
    shoulder: { dx: 5, dy: -0.8 },
    arm: { radius: 1.35, length: 3.3 },
    spear: 9, // from the hand to its point
    rod: 12,
};

//------------------------------------------------------------------------------
// Poses
//
//   eyes, mouth        their drawing (EYES, mouthRows)
//   arms, legs         where each one points (ARMS) and where the feet are (LEGS)
//   dx, dy             moves the whole figure
//   head               moves the head: [x, y]
//   shear              leans
//   squash, slump      sinks the head: a little, or as many pixels as it says
//   fins               how much the fins of the head swing
//   side               turned to the right
//   rod, bend, bobber  angle of the fishing rod, how much it gives way, and height of the float
//   juggle, tail, pool moment of the fish in the air, of the hem of the ghost and of the waves
//   mount              moment of the step of what it rides
//   cheeks             full of air
//   hat, sweat, tear, stars, weapon, prop
//------------------------------------------------------------------------------

// Where each arm points, from the shoulder of the LEFT one (negative x = outwards); the right arm mirrors x. An arm
// has the same length in every pose, so only the direction counts.
const ARMS = {
    down: [-1.4, 2.8],
    up: [-4, -4.5],
    out: [-5, -0.7],
    stroke: [-2.8, 2.5],
    reach: [-3.6, -2.8],
    rest: [2.1, 2.5],
    fist: [-2.1, 0.7],
    hold: [-2.8, 0.7],
    thrust: [-4.2, -1.6],
    raise: [-3.6, -5],
    brow: [-1.6, -4],
    scratch: [-2, -4],
    scratch2: [-3.6, -3],
    wave1: [-5, -1.6],
    wave2: [-2.4, -5],
    mouth: [2.6, -2.2],
    hush: [4, -0.6],
    hip: [-2, 2],
    flail1: [-5, 1],
    flail2: [-3, -5],
    lean: [-3.4, 2.8],
    hushLow: [4, 2.6],
    itch1: [0.2, -4],
    itch2: [2.4, -3.4],
    juggle1: [-3.4, -4],
    juggle2: [-4.4, -0.6],
    limp: [-3.5, 2.6],
    swingF: [-3, 0.4],
    swingB: [-0.6, 3],
    back: [-4.6, -3],
};

const LEGS = {
    stand: [[0, 0], [0, 0]],
    kick1: [[-0.5, -1.5], [0.3, 0]],
    kick2: [[-0.3, 0], [0.5, -1.5]],
    step1: [[-0.6, -2], [0.2, 0.2]],
    step2: [[-0.2, 0.2], [0.6, -2]],
    sit: [[-1.6, 0.4], [1.6, 0.4]],
};


// How far from where an arm is born its own line is only a shade, and the lines under it too.
const ARM_JOINT = 3.2;
const SHOULDER = 5.2;
// Under the middle of the head.
const CHIN = 3;
const NECK = 5;
const WATER_LINE = 30; // where the float of the rod rests

/** Direction of an arm, of length 1: a name of ARMS, or what `between` found halfway. */
function aim(arm) {
    const [x, y] = Array.isArray(arm) ? arm : ARMS[arm];
    const length = Math.hypot(x, y);
    // Halfway between two opposite directions there is none: it goes outwards.
    return length < 0.2 ? [-1, 0] : [x / length, y / length];
}

const armsOf = (pose) => pose.arms || ['down', 'down'];
const feetOf = (pose) => pose.feet || LEGS[pose.legs || 'stand'];

/** Where three things in the air are, around a centre, at a moment of their turn (4 moments each). */
function orbit(moment, rx, ry) {
    return [0, 1, 2].map((i) => {
        const angle = (moment * 30 + i * 120) * Math.PI / 180;
        return [Math.cos(angle) * rx, -Math.sin(angle) * ry];
    });
}

/** Both hands on the rod, which bends at its middle. `colors` are the ones of the rod and of its line. */
function drawFishing(figure, layer, pose, { shoulder, length, rod, colors, lure, drawArm }) {
    const turn = (degrees) => [Math.cos(degrees * Math.PI / 180), -Math.sin(degrees * Math.PI / 180)];
    const along = ([x, y], [dx, dy], distance) => [x + dx * distance, y + dy * distance];
    const arm = turn(pose.rod * 0.45);
    const lower = turn(pose.rod);
    const front = along(shoulder, arm, length);
    const back = along(front, lower, -4.5);
    const middle = along(front, lower, rod / 2);
    const tip = along(middle, turn(pose.rod - (pose.bend || 0)), rod / 2);
    if (pose.bobber) {
        const x = Math.round(tip[0]);
        for (let ripple = x - 3; ripple <= x + 3; ripple++) {
            figure.set(ripple, WATER_LINE, 'a');
            figure.set(ripple, WATER_LINE + 1, 'A');
        }
        line(figure, x, tip[1], x, pose.bobber - 1, colors[1]);
        layer((canvas) => stampCentered(canvas, lure, x, pose.bobber), false);
    }
    layer((canvas) => {
        line(canvas, ...along(back, lower, -2), ...middle, colors[0]);
        line(canvas, ...middle, ...tip, colors[0]);
    }, false);
    drawArm(along(back, arm, -length), back);
    drawArm(shoulder, front);
}

/** Water around the figure, in front of it. */
function drawPool(out, moment) {
    for (let x = 1; x <= 30; x++) {
        const nx = (x + 0.5 - 16) / 15;
        const depth = Math.sqrt(1 - nx * nx) * 4.4;
        const wave = (x + moment) % 8 < 4 ? 0 : 1;
        const top = Math.round(27.4 - depth * 0.45) + wave;
        const bottom = Math.round(27.4 + depth);
        for (let y = top; y < SIZE; y++) {
            const glint = y === top || (y === top + 3 && (x + moment) % 7 < 3);
            out.set(x, y, y > bottom ? '.' : glint ? 'a' : 'A');
        }
    }
    // Nothing of the figure is seen beside the water.
    for (let y = 26; y < SIZE; y++) {
        out.set(0, y, '.');
        out.set(SIZE - 1, y, '.');
    }
}

/**
 * What puts one part on a figure, over the ones before it and with its own contour. `lineAt(x, y)` is the color of the
 * contour where it is over the skin. Without it, it is black.
 */
function layersOf(figure) {
    return (draw, shade = true, lineAt = null) => {
        const canvas = new Canvas(PAD);
        draw(canvas);
        if (shade) {
            canvas.autoshade();
        }
        canvas.outline();
        if (lineAt) {
            canvas.each((x, y, color) => {
                if (color === 'K' && SKIN.includes(figure.get(x, y))) {
                    canvas.set(x, y, lineAt(x, y));
                }
            });
        }
        figure.draw(canvas);
    };
}

/** How far the middle of a pixel is from a point. */
const distanceTo = ([fromX, fromY], x, y) => Math.hypot(x + 0.5 - fromX, y + 0.5 - fromY);

/** Where the black lines of a figure are. */
function linesOf(figure) {
    const lines = [];
    figure.each((x, y, color) => {
        if (color === 'K') {
            lines.push([x, y]);
        }
    });
    return lines;
}

/** Changes the color of the lines that are still black, except on the edge of the figure. Null leaves one as it is. */
function soften(figure, lines, colorAt) {
    lines.forEach(([x, y]) => {
        const isEdge = SIDES.some(([ox, oy]) => figure.get(x + ox, y + oy) === '.');
        const color = figure.get(x, y) === 'K' && !isEdge && colorAt(x, y);
        if (color) {
            figure.set(x, y, color);
        }
    });
}

/** What a list of four values that goes round is at a moment, which may be between two of them. */
function cycle(values, moment) {
    const index = Math.floor(moment);
    const [from, to] = [values[index % 4], values[(index + 1) % 4]];
    return from + (to - from) * (moment - index);
}

/** A turtle that walks towards us: its shell, which goes behind the rider. */
function drawTurtle(moment) {
    const figure = new Canvas(PAD);
    const layer = layersOf(figure);
    layer((canvas) => [[8, [0, 0, 1, 0]], [24, [1, 0, 0, 0]]].forEach(([x, lift]) => {
        ellipse(canvas, x, 29 - cycle(lift, moment) * 1.4, 2.7, 2, (nx, ny) => (ny > 0.3 ? 'J' : 'j'));
    }), false);
    layer((canvas) => ellipse(canvas, 16, 24, 11.5, 5.6, roundShade('o', 'O', 'i')), false);
    const plates = [[7, 23], [8, 24], [7, 25], [25, 23], [24, 24], [25, 25], [9, 27], [23, 27]];
    plates.forEach(([x, y]) => figure.set(x, y, 'O'));
    return figure;
}

/** And its head, in front. It blinks once in each turn. */
function drawTurtleHead(moment) {
    const figure = new Canvas(PAD);
    const x = 16 + cycle([-0.5, 0, 0.5, 0], moment);
    const y = 26.6 + cycle([0, 0.5, 0, 0.5], moment);
    layersOf(figure)((canvas) => ellipse(canvas, x, y, 5.6, 4, (nx, ny) => (ny > 0.7 ? 'J' : 'j')), false);
    const left = Math.round(x);
    const top = Math.round(y - 2);
    const eye = moment === 2 ? ['..', 'KK'] : ['WK', 'KK'];
    stamp(figure, eye, left - 4, top);
    stamp(figure, eye, left + 2, top);
    stamp(figure, ['K..K', '.KK.'], left - 2, top + 3);
    return figure;
}

/** Draws the figure on a padded canvas. */
function drawFigure(shape, pose) {
    const figure = new Canvas(PAD);
    const layer = layersOf(figure);
    const [headX, headY] = pose.head || [0, 0];
    const cx = shape.head.cx + headX;
    const cy = shape.head.cy + headY + Number(pose.squash || 0) + (pose.slump || 0);
    const { body, belly } = shape;

    // Feet (a ghost has a wavy tail instead).
    if (pose.tail === undefined) {
        feetOf(pose).forEach(([ox, oy], i) => {
            const side = i ? 1 : -1;
            layer((canvas) => ellipse(canvas, body.cx + side * shape.feet.dx + ox, shape.feet.y + oy,
                shape.feet.rx, shape.feet.ry, 'G'));
        });
    }

    // Body with the belly.
    layer((canvas) => {
        const stretch = pose.tail !== undefined ? 1.5 : 0;
        ellipse(canvas, body.cx, body.cy + stretch, body.rx, body.ry + stretch, roundShade('G', 'g', 'h'));
        ellipse(canvas, body.cx + (pose.side ? 1.6 : 0), belly.cy, belly.rx, belly.ry, roundShade('B', 'b', 'B'));
        if (pose.tail !== undefined) {
            // Scalloped hem, shifted every frame so it ripples.
            const box = canvas.bounds();
            for (let x = box.minX; x <= box.maxX; x++) {
                if ((((x + pose.tail) % 4) + 4) % 4 < 2) {
                    canvas.set(x, box.maxY, '.');
                }
            }
        }
    }, false, () => 'q');

    // Fins behind the head.
    const swing = pose.fins || 0;
    layer((canvas) => stamp(canvas, CRESTS.small, Math.round(cx - 4) + swing, cy - 9), false);
    layer((canvas) => {
        stamp(canvas, EARS.small, cx - 11, cy - 3 - swing);
        if (!pose.side) {
            stamp(canvas, EARS.small, cx + 7, cy - 3 + swing, true);
        }
    }, false);

    // Head.
    layer((canvas) => ellipse(canvas, cx, cy, shape.head.rx, shape.head.ry, roundShade('G', 'g', 'h')), false);

    const lines = linesOf(figure);

    // Face. Turned to a side, the eye that is further is narrower.
    const eyesName = pose.eyes || 'open';
    const eyes = EYES[eyesName];
    if (pose.side) {
        stamp(figure, eyes, cx - 4, cy - 4);
        stamp(figure, eyes.map((cells) => cells.slice(0, 5)), cx + 3, cy - 4);
    } else {
        stamp(figure, eyes, cx - 8, cy - 4);
        stamp(figure, eyes, cx + 2, cy - 4, !UNMIRRORED_EYES[eyesName]);
    }
    if (pose.tear) {
        figure.set(Math.round(cx + 8), Math.round(cy + 1), 'a');
        figure.set(Math.round(cx + 8), Math.round(cy + 2), 'a');
    }
    if (pose.cheeks) {
        [-5, 5].forEach((ox) => ellipse(figure, cx + ox, cy + 3.6, 2.4, 1.8, 'h'));
    }
    const mouth = mouthRows(pose.mouth || 'closed', shape.mouth, false);
    stamp(figure, mouth, Math.round(cx - mouth[0].length / 2) + (pose.side ? 2 : 0), cy + 3);

    // Things on the head and around it.
    if (pose.hat) {
        layer((canvas) => stamp(canvas, PARTY_HAT, cx + 1, cy - 12), false);
    }
    if (pose.sweat) {
        layer((canvas) => stamp(canvas, PROPS.sweat, cx + 7, cy - 7), false);
    }
    if (pose.stars !== undefined) {
        const spots = pose.stars ? [[-7, -1], [0, -4], [7, -1]] : [[-4, -3], [4, -3]];
        layer((canvas) => spots.forEach(([ox, oy]) => {
            stampCentered(canvas, PROPS.star, cx + ox, cy - shape.head.ry + oy);
        }), false);
    }
    if (pose.juggle !== undefined) {
        layer((canvas) => orbit(pose.juggle, 8, 3.4).forEach(([ox, oy], i) => {
            stampCentered(canvas, PROPS.fishSide, cx + ox, cy - 9 + oy, i % 2 === 1);
        }), false);
    }

    // Arms, and what the right hand holds.
    const drawArm = (from, to) => layer(
        (canvas) => capsule(canvas, ...from, ...to, shape.arm.radius, 'G'),
        true,
        (x, y) => (distanceTo(from, x, y) < ARM_JOINT ? 'g' : 'q'),
    );
    const shoulderY = body.cy + shape.shoulder.dy;
    if (pose.rod !== undefined) {
        drawFishing(figure, layer, pose, {
            shoulder: [body.cx + 4.4, body.cy - 0.6], length: shape.arm.length, rod: shape.rod,
            colors: ['w', 'L'], lure: PROPS.bobber, drawArm,
        });
        return figure;
    }
    const [left, right] = armsOf(pose).map((arm, i) => {
        const side = i ? 1 : -1;
        const [x, y] = aim(arm);
        const from = [body.cx + side * shape.shoulder.dx, shoulderY];
        return { from, to: [from[0] - side * x * shape.arm.length, from[1] + y * shape.arm.length] };
    });
    const [handX, handY] = right.to;
    if (pose.weapon) {
        const point = PROPS.spear;
        const topX = Math.round(handX + 2);
        const topY = Math.round(handY - shape.spear);
        layer((canvas) => {
            line(canvas, handX - 0.5, handY + 5, topX, topY, 'w');
            stamp(canvas, point, topX - Math.floor(point[0].length / 2), topY - point.length + 1);
        }, false);
    }
    [left, right].forEach((arm) => drawArm(arm.from, arm.to));
    // The arms, the body and the head are one skin at the shoulders. The chin keeps its line, for the face.
    soften(figure, lines, (x, y) => {
        if (y >= cy + CHIN && [left, right].some((arm) => distanceTo(arm.from, x, y) < SHOULDER)) {
            return 'g';
        }
        const isHead = Math.hypot((x + 0.5 - cx) / (shape.head.rx + 1), (y + 0.5 - cy) / (shape.head.ry + 1)) <= 1;
        return isHead || y < cy + NECK ? null : 'q';
    });
    if (pose.prop) {
        const rows = PROPS[pose.prop];
        const grip = pose.prop === 'mug' ? 3 : 2; // rows of it under the hand
        layer((canvas) => stamp(canvas, rows, handX - 1.5, handY - rows.length + grip), false);
    }
    return figure;
}

const half = (first = 0, second = 0) => (Number(first) + Number(second)) / 2;
const halfPoint = (first, second) => first.map((value, i) => half(value, second[i]));

/** The pose halfway between two: what is measured is in the middle, and the face and the props are the first ones. */
function between(from, to) {
    const pose = Object.assign({}, from);
    ['dx', 'dy', 'shear', 'squash', 'slump', 'fins'].forEach((key) => {
        pose[key] = half(from[key], to[key]);
    });
    pose.head = halfPoint(from.head || [0, 0], to.head || [0, 0]);
    pose.arms = armsOf(from).map((arm, i) => halfPoint(aim(arm), aim(armsOf(to)[i])));
    pose.feet = feetOf(from).map((foot, i) => halfPoint(foot, feetOf(to)[i]));
    // What goes round comes back to its first moment after the last one.
    Object.entries({ juggle: 4, planets: 4, tail: 4, pool: 8, mount: 4 }).forEach(([key, turn]) => {
        if (from[key] !== undefined && to[key] !== undefined) {
            pose[key] = half(from[key], to[key] < from[key] ? to[key] + turn : to[key]);
        }
    });
    if (from.rod !== undefined && to.rod !== undefined) {
        pose.rod = half(from.rod, to.rod);
        pose.bend = half(from.bend, to.bend);
    }
    if (from.bobber && to.bobber) {
        pose.bobber = Math.round(half(from.bobber, to.bobber));
    }
    return pose;
}

function compose(pose) {
    const shape = MURLOC;
    const out = new Canvas();
    let figure = drawFigure(shape, pose);
    const isRiding = pose.mount !== undefined;

    if (pose.shear) {
        figure = figure.sheared(pose.shear);
    }

    if (isRiding) {
        out.draw(drawTurtle(pose.mount));
    }
    out.draw(figure, Math.round(pose.dx || 0), Math.round(pose.dy || 0));
    if (isRiding) {
        out.draw(drawTurtleHead(pose.mount));
    }
    if (pose.pool !== undefined) {
        drawPool(out, pose.pool);
    }
    return out;
}

//------------------------------------------------------------------------------
// Animations (one sheet row each): four poses, and then the drawings that go
// between two of them, in the order of BETWEEN.
//------------------------------------------------------------------------------

const WALK_ROW = 25;
const RIDE_ROW = 26;
const GASP_ROW = 27;
const BOSS_ROW = 28;
const DIVE_ROW = 29;
const RUN_ROW = 30;

const idle = { eyes: 'open', mouth: 'closed' };
const variant = (base, changes) => Object.assign({}, base, changes);

const relief = { eyes: 'closed', mouth: 'o', arms: ['down', 'brow'], sweat: true };
const panic = { eyes: 'wide', mouth: 'open', sweat: true };
const rest = { eyes: 'open', mouth: 'smile', legs: 'sit', arms: ['rest', 'hold'], prop: 'mug' };
const swimming = { mouth: 'smile', dy: 3 };
const fishing = { mouth: 'smile', side: true, dx: -5 };
const dizzy = { eyes: 'spiral', mouth: 'o' };
const excited = { eyes: 'down', mouth: 'smile', arms: ['fist', 'fist'] };

const ANIMATIONS = [
    // 0 idle: breathe, blink, look around
    [
        idle,
        variant(idle, { squash: true }),
        variant(idle, { eyes: 'closed' }),
        variant(idle, { eyes: 'look', mouth: 'smile' }),
    ],
    // 1 happy: crouch and jump with the arms up
    [
        { eyes: 'happy', mouth: 'smile', squash: true },
        { eyes: 'happy', mouth: 'open', arms: ['up', 'up'], dy: -2 },
        { eyes: 'happy', mouth: 'open', arms: ['up', 'up'], dy: -1 },
        { eyes: 'happy', mouth: 'smile', arms: ['reach', 'reach'] },
    ],
    // 2 party: party hat, alternating cheers
    [
        { eyes: 'happy', mouth: 'open', hat: true, arms: ['up', 'down'] },
        { eyes: 'happy', mouth: 'open', hat: true, arms: ['up', 'up'], dy: -2 },
        { eyes: 'happy', mouth: 'open', hat: true, arms: ['down', 'up'] },
        { eyes: 'happy', mouth: 'smile', hat: true, arms: ['up', 'up'], dy: -1 },
    ],
    // 3 fight: spear ready, thrust, hop, raise
    [
        { eyes: 'angry', mouth: 'open', weapon: true, arms: ['fist', 'hold'] },
        { eyes: 'angry', mouth: 'open', weapon: true, arms: ['fist', 'thrust'] },
        { eyes: 'angry', mouth: 'closed', weapon: true, arms: ['fist', 'hold'], dy: -1 },
        { eyes: 'angry', mouth: 'open', weapon: true, arms: ['up', 'raise'] },
    ],
    // 4 swim: paddling, half in the water
    [
        variant(swimming, { arms: ['out', 'reach'], legs: 'kick1', pool: 0 }),
        variant(swimming, { arms: ['reach', 'out'], legs: 'kick2', pool: 2, fins: 1 }),
        variant(swimming, { mouth: 'open', arms: ['out', 'reach'], legs: 'kick1', pool: 4 }),
        variant(swimming, { eyes: 'happy', arms: ['reach', 'out'], legs: 'kick2', pool: 6, fins: 1 }),
    ],
    // 5 sleep: sitting, slow breathing and snoring
    [
        { eyes: 'closed', mouth: 'smile', arms: ['rest', 'rest'], legs: 'sit' },
        { eyes: 'closed', mouth: 'smile', arms: ['rest', 'rest'], legs: 'sit', squash: true },
        { eyes: 'closed', mouth: 'snore', arms: ['rest', 'rest'], legs: 'sit', squash: true },
        { eyes: 'closed', mouth: 'o', arms: ['rest', 'rest'], legs: 'sit' },
    ],
    // 6 victory: weapon up, little hops
    [
        { eyes: 'happy', mouth: 'open', weapon: true, arms: ['fist', 'raise'] },
        { eyes: 'happy', mouth: 'open', weapon: true, arms: ['up', 'raise'], dy: -2 },
        { eyes: 'happy', mouth: 'open', weapon: true, arms: ['up', 'raise'], dy: -1 },
        { eyes: 'happy', mouth: 'smile', weapon: true, arms: ['fist', 'raise'] },
    ],
    // 7 relief: wipe the brow, then breathe out
    [
        relief,
        variant(relief, { squash: true }),
        { eyes: 'closed', mouth: 'smile', squash: true },
        { eyes: 'open', mouth: 'smile' },
    ],
    // 8 dead: stagger, knees give way, knocked out (the last two frames loop)
    [
        { eyes: 'wide', mouth: 'o', arms: ['up', 'up'], shear: 0.15 },
        { eyes: 'x', mouth: 'open', arms: ['out', 'out'], legs: 'sit', slump: 1, shear: -0.12 },
        { eyes: 'x', mouth: 'tongue', arms: ['limp', 'limp'], legs: 'sit', slump: 3 },
        { eyes: 'x', mouth: 'tongue', arms: ['limp', 'out'], legs: 'sit', slump: 3, squash: true },
    ],
    // 9 ghost: sad, floating on a rippling tail (tinted by the addon)
    [
        { eyes: 'sad', mouth: 'frown', tail: 0 },
        { eyes: 'sad', mouth: 'frown', tail: 1, arms: ['stroke', 'stroke'] },
        { eyes: 'sad', mouth: 'frown', tail: 2, squash: true },
        { eyes: 'closed', mouth: 'frown', tail: 3, arms: ['stroke', 'stroke'] },
    ],
    // 10 revive: dizzy, swaying, stars around the head
    [
        variant(dizzy, { dx: -1, stars: 0 }),
        variant(dizzy, { stars: 1 }),
        variant(dizzy, { dx: 1, stars: 0 }),
        variant(dizzy, { mouth: 'smile', stars: 1 }),
    ],
    // 11 panic: flailing and shaking
    [
        variant(panic, { arms: ['flail1', 'flail2'], dx: -1 }),
        variant(panic, { arms: ['flail2', 'flail1'], dx: 1 }),
        variant(panic, { arms: ['flail1', 'flail2'], dy: -1, sweat: false }),
        variant(panic, { arms: ['flail2', 'flail1'], mouth: 'o' }),
    ],
    // 12 rest: sitting with a mug, sipping
    [
        rest,
        variant(rest, { eyes: 'closed', mouth: 'closed', arms: ['rest', 'mouth'] }),
        variant(rest, { eyes: 'happy', squash: true }),
        variant(rest, { eyes: 'closed' }),
    ],
    // 13 dance: arms and hips side to side
    [
        { eyes: 'happy', mouth: 'smile', arms: ['up', 'hip'], legs: 'kick1', dx: -1 },
        { eyes: 'happy', mouth: 'open', arms: ['hip', 'up'], legs: 'kick2', dx: 1 },
        { eyes: 'happy', mouth: 'smile', arms: ['up', 'hip'], legs: 'kick2', dx: -1, dy: -1 },
        { eyes: 'happy', mouth: 'open', arms: ['hip', 'up'], legs: 'kick1', dx: 1, dy: -1 },
    ],
    // 14 wave: hello!
    [
        { mouth: 'smile', arms: ['down', 'wave1'], shear: -0.05 },
        { eyes: 'happy', mouth: 'smile', arms: ['down', 'wave2'], shear: 0.05, fins: 1 },
        { mouth: 'open', arms: ['down', 'wave1'], shear: -0.05 },
        { eyes: 'happy', mouth: 'open', arms: ['down', 'wave2'], shear: 0.05, fins: 1 },
    ],
    // 15 fish: cast, wait while the float bobs, and a bite
    [
        variant(fishing, { rod: 62, shear: -0.05 }),
        variant(fishing, { mouth: 'closed', rod: 32, bobber: 28 }),
        variant(fishing, { eyes: 'down', rod: 28, bobber: 29, squash: true }),
        variant(fishing, { eyes: 'wide', mouth: 'open', rod: 50, bend: 75, bobber: 30, shear: -0.08, legs: 'kick1' }),
    ],
    // 16 eat: show the fish, bite, chew
    [
        { eyes: 'happy', mouth: 'open', arms: ['fist', 'up'], prop: 'fish' },
        { eyes: 'open', mouth: 'open', arms: ['fist', 'mouth'], prop: 'fish' },
        { eyes: 'closed', mouth: 'chew', arms: ['fist', 'mouth'], prop: 'fishBitten' },
        { eyes: 'happy', mouth: 'chew', arms: ['rest', 'rest'], squash: true },
    ],
    // 17 yawn: a hand comes to its mouth, and a tear
    [
        { eyes: 'sleepy', mouth: 'o', arms: ['down', 'hold'] },
        { eyes: 'closed', mouth: 'yawn', arms: ['down', 'hush'], head: [0, -1], shear: -0.04, fins: 1 },
        { eyes: 'closed', mouth: 'yawn', arms: ['stroke', 'hush'], head: [0, -2], shear: -0.07, fins: 1, tear: true },
        { eyes: 'sleepy', mouth: 'closed', squash: true, tear: true },
    ],
    // 18 juggle: three fish around the head
    [
        { eyes: 'open', mouth: 'smile', arms: ['juggle1', 'juggle2'], juggle: 0 },
        { eyes: 'open', mouth: 'smile', arms: ['juggle2', 'juggle1'], juggle: 1 },
        { eyes: 'look', mouth: 'open', arms: ['juggle1', 'juggle2'], juggle: 2 },
        { eyes: 'open', mouth: 'smile', arms: ['juggle2', 'juggle1'], juggle: 3 },
    ],
    // 19 scratch: the head leans to the hand, as the arm is short
    [
        { eyes: 'look', mouth: 'closed', arms: ['down', 'scratch'], head: [1, 0], shear: 0.05 },
        { eyes: 'look', mouth: 'closed', arms: ['down', 'scratch2'], head: [2, 0], shear: 0.06, fins: 1 },
        { eyes: 'look', mouth: 'closed', arms: ['down', 'scratch'], head: [1, 0] },
        { eyes: 'closed', mouth: 'smile', arms: ['down', 'scratch2'], head: [1, 0], shear: 0.05 },
    ],
    // 20 excited: staring at the bar, fists clenched, hopping
    [
        excited,
        variant(excited, { mouth: 'open', dy: -1 }),
        variant(excited, { squash: true }),
        { eyes: 'happy', mouth: 'open', arms: ['up', 'up'], dy: -2 },
    ],
    // 21 jump: crouch, take off, peak, land (played once when the player
    // jumps; the addon lifts the whole sprite, so there is no dy here)
    [
        { eyes: 'closed', mouth: 'closed', squash: true },
        { eyes: 'open', mouth: 'o', arms: ['out', 'out'], legs: 'kick1' },
        { eyes: 'happy', mouth: 'smile', arms: ['up', 'up'], legs: 'kick2' },
        { eyes: 'open', mouth: 'closed', arms: ['reach', 'reach'], squash: true },
    ],
];

// The pairs of poses (from 1) with a drawing between them, by row. They are the ones that the order of each animation
// in UI/Pet/Sprite.lua needs, and come in that order: sheets.test.mjs checks it. The rest go round.
const walking = { mouth: 'smile' };
const stepping = variant(walking, { squash: true });
const riding = { mouth: 'smile', legs: 'sit', dy: -8 };
const gasping = { mouth: 'frown' };
const diving = { mouth: 'smile', dy: -2 };
const running = { mouth: 'open' };
const bounding = variant(running, { arms: ['back', 'back'], fins: 1, dy: -3 });
const triumphant = { eyes: 'happy', mouth: 'open', weapon: true, arms: ['up', 'raise'] };

// The rows after the drawings that only one of them has, by their number.
const MORE_ANIMATIONS = {
    [WALK_ROW]: [
        variant(walking, { legs: 'step1', arms: ['swingB', 'swingF'], dx: -1, shear: 0.05, fins: 1 }),
        stepping,
        variant(walking, { legs: 'step2', arms: ['swingF', 'swingB'], dx: 1, shear: -0.05, fins: -1 }),
        stepping,
    ],
    [RIDE_ROW]: [
        variant(riding, { mount: 0 }),
        variant(riding, { arms: ['lean', 'lean'], mount: 1, dy: -9, fins: 1 }),
        variant(riding, { eyes: 'happy', mouth: 'open', mount: 2 }),
        variant(riding, { arms: ['lean', 'lean'], mount: 3, dy: -9, fins: 1 }),
    ],
    [GASP_ROW]: [
        variant(gasping, { eyes: 'wide', cheeks: true, arms: ['flail1', 'flail2'], dx: -1, legs: 'kick1' }),
        variant(gasping, { eyes: 'sad', cheeks: true, arms: ['flail2', 'flail1'], dx: 1, legs: 'kick2' }),
        variant(gasping, { eyes: 'wide', mouth: 'o', arms: ['flail1', 'flail2'], legs: 'kick1', fins: 1 }),
        variant(gasping, { eyes: 'sad', arms: ['hush', 'hush'], legs: 'kick2' }),
    ],
    [BOSS_ROW]: [
        variant(triumphant, { squash: true }),
        variant(triumphant, { legs: 'kick1', fins: 1 }),
        variant(triumphant, { legs: 'kick2', fins: -1 }),
        variant(triumphant, { mouth: 'smile', arms: ['fist', 'raise'] }),
    ],
    // Breaststroke: it goes up with each pull.
    [DIVE_ROW]: [
        variant(diving, { arms: ['reach', 'reach'], legs: 'kick1', fins: 1 }),
        variant(diving, { arms: ['out', 'out'], legs: 'kick2', dy: -3 }),
        variant(diving, { eyes: 'happy', arms: ['stroke', 'stroke'], legs: 'kick1', fins: -1, dy: -3 }),
        variant(diving, { eyes: 'look', legs: 'kick2' }),
    ],
    // With a bound on each stride.
    [RUN_ROW]: [
        variant(running, { legs: 'step1', arms: ['flail1', 'swingF'], dx: -1, shear: 0.1, fins: -1, squash: true }),
        bounding,
        variant(running, { legs: 'step2', arms: ['swingF', 'flail1'], dx: 1, shear: -0.1, fins: -1, squash: true }),
        bounding,
    ],
};

const ROUND = [[1, 2], [2, 3], [3, 4], [4, 1]];
const BETWEEN = {
    0: [[1, 2], [1, 3], [2, 4]], // idle
    3: [[1, 2], [2, 3], [3, 4], [1, 4]], // fight
    7: [[1, 2], [2, 3], [3, 4]], // relief
    8: [[1, 2], [2, 3], [3, 4]], // dead
    12: [[1, 2], [1, 3], [1, 4]], // rest
    15: [[1, 2], [2, 3], [2, 4], [3, 4]], // fish
    16: [[1, 2], [2, 3], [3, 4]], // eat
    17: [[1, 2], [2, 3], [2, 4]], // yawn
    19: [[1, 2], [2, 3], [1, 3], [2, 4]], // scratch
    20: [[1, 2], [2, 3], [1, 3], [1, 4]], // excited
    21: [[1, 2], [2, 3], [3, 4]], // jump
};
const betweenOf = (row) => BETWEEN[row] || ROUND;

//------------------------------------------------------------------------------
// Effect icons (8x8, drawn in the first cell of the last row, left to right
// and top to bottom). The order must match ICONS in UI/Pet/Effects.lua.
//------------------------------------------------------------------------------

// The shadow on the ground, next to the icons. The addon puts it under the pet: see UpdateShadow in
// UI/Pet/Sprite.lua.
const SHADOW = ['z'.repeat(20), `..${'z'.repeat(16)}..`];

const ICONS = [
    // 0 heart
    [
        '.KK.KK..',
        'KQQKQQK.',
        'KQTQQQK.',
        'KQQQQQK.',
        '.KQQQK..',
        '..KQK...',
        '...K....',
        '........',
    ],
    // 1 music note
    [
        '...KK...',
        '...KYK..',
        '...KYYK.',
        '...KYKYK',
        '.KKKK.K.',
        'KYYYK...',
        'KYYYK...',
        '.KKK....',
    ],
    // 2 star
    [
        '...K....',
        '..KYK...',
        'KKKYKKK.',
        'KYYYYYK.',
        '.KYYYK..',
        'KYK.KYK.',
        'KK...KK.',
        '........',
    ],
    // 3 exclamation mark
    [
        '..KKK...',
        '..KYK...',
        '..KYK...',
        '..KYK...',
        '..KKK...',
        '..KYK...',
        '..KKK...',
        '........',
    ],
    // 4 Z
    [
        'KKKKKKK.',
        'KCCCCCK.',
        'KKKKCK..',
        '..KCK...',
        '.KCKKKK.',
        'KCCCCCK.',
        'KKKKKKK.',
        '........',
    ],
];

module.exports = {
    SIZE, PAD, SIDES, PALETTE, ANIMATIONS, MORE_ANIMATIONS, WALK_ROW, RIDE_ROW, GASP_ROW,
    BOSS_ROW, DIVE_ROW, RUN_ROW, ICONS, SHADOW, compose, between, betweenOf, ROUND,
    // Shared with void-art.js.
    layersOf, cycle, aim, armsOf, orbit, drawFishing, drawPool, half, halfPoint,
    Canvas, ellipse, capsule, line, stamp, stampCentered, roundShade, mouthRows,
    PROPS, PARTY_HAT,
};
