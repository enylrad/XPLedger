'use strict';
/*
    Levelkin - what the sand dragon is made of (pixel art): its colors, its shapes and how each one takes the light.

    Its contour is not black. It is the tone of what it goes round, darker, so that it looks made of sand.
*/

const { clamp, blend, oval: distanceToOval } = require('./rage-art');
const { SIDES: NEIGHBOURS } = require('./murloc-art');

// One character per color, '.' is transparent.
const PALETTE = {
    l: [255, 236, 156, 255], // sand, where the light falls
    h: [246, 196, 88, 255],  // sand highlight
    G: [214, 150, 52, 255],  // sand, its skin
    1: [176, 112, 38, 255],  // sand shade
    g: [128, 76, 32, 255],   // sand, darker
    s: [112, 62, 28, 255],   // stripes, and its darkest contour
    S: [255, 222, 130, 255], // a loose grain
    8: [255, 244, 222, 255], // plates of its neck, paws, horns and the tip of its tail
    4: [238, 212, 170, 255], // the same, in the middle
    5: [196, 158, 116, 255], // the same, shade
    w: [250, 218, 162, 255], // skin of the near wing
    m: [226, 178, 112, 255], // the same, shade
    n: [176, 122, 72, 255],  // skin of the far wing
    N: [136, 88, 54, 255],   // the same, shade
    I: [126, 232, 104, 255], // iris
    i: [214, 255, 176, 255], // iris, lit
    J: [52, 128, 62, 255],   // iris, shade
    P: [20, 14, 20, 255],    // pupil
    X: [58, 32, 26, 255],    // brow
    C: [70, 50, 48, 255],    // claws
    p: [240, 158, 148, 255], // inside of the ear
    v: [206, 62, 62, 255],   // collar
    Y: [255, 216, 92, 255],  // its bell, and fire
    y: [200, 144, 44, 255],  // the same, shade
    o: [150, 44, 40, 255],   // edge of the mouth
    O: [255, 146, 50, 255],  // fire inside it
    T: [255, 250, 232, 255], // its heart
};

// The contour of each color.
const EDGE = {
    l: '1', h: '1', G: 'g', 1: 'g', g: 's', s: 's', 8: '5', 4: 'n', 5: 'n', w: 'n', m: 'n', n: 'g', N: 's', v: 'o',
    Y: 'y', y: 'g', p: 'g', o: 's', O: 'o', T: 'o',
};

/** Always the same number for a pixel, from 0 to 1. */
function grain(x, y) {
    const value = Math.sin(x * 12.9898 + y * 78.233) * 43758.5453;
    return value - Math.floor(value);
}

//------------------------------------------------------------------------------
// Shapes: functions that say how `far` a point is from the edge, below zero inside
//------------------------------------------------------------------------------

function oval(centerX, centerY, radiusX, radiusY) {
    const distance = distanceToOval(centerX, centerY, radiusX, radiusY);
    return (x, y) => ({ far: distance(x, y) });
}

/** Of a segment from a to b: how far along it a point is, from 0 to 1, and how far from it. */
function nearestOn([ax, ay], [bx, by], x, y) {
    const wide = bx - ax;
    const tall = by - ay;
    const along = clamp(((x - ax) * wide + (y - ay) * tall) / (wide * wide + tall * tall || 1));
    const distance = Math.hypot(x - ax - wide * along, y - ay - tall * along);
    return { along, distance, turn: wide * (y - ay) - tall * (x - ax) };
}

/**
 * A curve that leaves `from` towards `through` and ends in `to`, as thick as it says at each of them. It also says how
 * far `along` it a point is, and on which `side`, from -1 to 1.
 */
function tube(from, through, to, thickness) {
    const STEPS = 18;
    const points = Array.from({ length: STEPS + 1 }, (_, i) => {
        const t = i / STEPS;
        const at = (first, second, third) => (1 - t) ** 2 * first + 2 * t * (1 - t) * second + t * t * third;
        return [at(from[0], through[0], to[0]), at(from[1], through[1], to[1]), at(...thickness)];
    });
    return (x, y) => {
        let best = { far: Infinity };
        for (let i = 0; i < STEPS; i++) {
            const { along, distance, turn } = nearestOn(points[i], points[i + 1], x, y);
            const radius = blend(points[i][2], points[i + 1][2], along);
            if (distance - radius < best.far) {
                best = {
                    far: distance - radius,
                    along: (i + along) / STEPS,
                    side: Math.sign(turn) * distance / radius,
                };
            }
        }
        return best;
    };
}

/** Two shapes that melt into each other. */
function join(softness, one, other) {
    return (x, y) => {
        const first = one(x, y);
        const second = other(x, y);
        const part = clamp(0.5 + 0.5 * (second.far - first.far) / softness);
        const far = blend(second.far, first.far, part) - softness * part * (1 - part);
        return { ...(first.far < second.far ? first : second), far };
    };
}

function polygon(corners) {
    return (x, y) => {
        let isInside = false;
        let nearest = Infinity;
        corners.forEach((corner, i) => {
            const next = corners[(i + 1) % corners.length];
            nearest = Math.min(nearest, nearestOn(corner, next, x, y).distance);
            const [ax, ay] = corner;
            const [bx, by] = next;
            if ((ay > y) !== (by > y) && x < (bx - ax) * (y - ay) / (by - ay) + ax) {
                isInside = !isInside;
            }
        });
        return { far: isInside ? -nearest : nearest };
    };
}

/**
 * Draws a shape with its contour. `toneAt` gives the color of a point, or null for a hole, from what its shape says,
 * its place (x, y), how `deep` it is and how much `light` it takes, from -1 to 1. `joint` is where it is born, [x, y,
 * radius]: there it has no line over the body. `contourAt(x, y, color)` is the line beside a color, or null for none.
 */
function paint(figure, shape, toneAt, { joint, contourAt = (x, y, color) => EDGE[color] || 's' } = {}) {
    const NEAR = 0.4;
    const inside = new Map();
    const keyOf = (x, y) => `${x},${y}`;
    const addSpot = (column, row, spot) => {
        const x = column + 0.5;
        const y = row + 0.5;
        // Where its edge is, and so where it faces. The light comes from above on the left.
        const facesX = shape(x + NEAR, y).far - shape(x - NEAR, y).far;
        const facesY = shape(x, y + NEAR).far - shape(x, y - NEAR).far;
        const light = -(facesX * 0.55 + facesY * 0.84) / (Math.hypot(facesX, facesY) || 1);
        const color = toneAt({ ...spot, x, y, deep: -spot.far, light });
        if (color) {
            inside.set(keyOf(column, row), [column, row, color]);
        }
    };
    const end = figure.size + figure.pad;
    for (let row = -figure.pad; row < end; row++) {
        for (let column = -figure.pad; column < end; column++) {
            const spot = shape(column + 0.5, row + 0.5);
            if (spot.far < 0) {
                addSpot(column, row, spot);
            } else {
                column += Math.max(0, Math.floor(spot.far * 0.5 - 2)); // nothing of it is that near
            }
        }
    }
    for (const [column, row, color] of inside.values()) {
        for (const [ox, oy] of NEIGHBOURS) {
            const x = column + ox;
            const y = row + oy;
            const isBorn = joint && figure.get(x, y) !== '.' && Math.hypot(x - joint[0], y - joint[1]) < joint[2];
            const line = !isBorn && !inside.has(keyOf(x, y)) && contourAt(x, y, color);
            if (line) {
                figure.set(x, y, line);
            }
        }
    }
    for (const [column, row, color] of inside.values()) {
        figure.set(column, row, color);
    }
}

//------------------------------------------------------------------------------
// Tones
//------------------------------------------------------------------------------

/** Its skin is sand that runs down: `flow` is how far, in pixels. */
function skinOf(flow) {
    return ({ deep, light, x, y }) => {
        const loose = grain(Math.floor(x), Math.floor(y) - flow);
        if (deep > 1.2 && loose > 0.93) {
            return light > -0.2 ? 'l' : 'h';
        }
        if (deep > 1.2 && loose < 0.09) {
            return light > -0.2 ? '1' : 'g';
        }
        if (deep < 1.1 && light > 0.5) {
            return 'l';
        }
        if (deep < 3 && light > 0.2) {
            return 'h';
        }
        if (deep < 2.4 && light < -0.35) {
            return 'g';
        }
        // Here and there, a scale.
        const isScale = (Math.round(x) + Math.round(y) * 2) % 7 === 0 && Math.round(y) % 3 === 0;
        return isScale || (light < -0.3 && deep < 5) ? '1' : 'G';
    };
}

/** What is on its far side. */
function farSkin({ deep, light }) {
    if (deep < 1.2 && light > 0.4) {
        return 'G';
    }
    return light < -0.2 ? 'g' : '1';
}

/** A horn, with its rings. */
function bone({ deep, light, along }) {
    const isRing = Math.floor(along * 9) % 2 === 1 && deep < 9 && along < 0.8;
    return isRing ? '5' : light > 0.1 ? '8' : '4';
}

function cream({ light, deep }) {
    if (light < -0.35 && deep < 2) {
        return '5';
    }
    return light > 0.1 || deep > 2 ? '8' : '4';
}

module.exports = { PALETTE, grain, oval, tube, join, polygon, paint, skinOf, farSkin, bone, cream };
