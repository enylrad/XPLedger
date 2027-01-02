'use strict';
/*
    XPLedger - the wings and the head of the sand dragon (pixel art), made of the shapes of tools/pet/dragon-shapes.js.

    Each one follows a pose, which has:
      headX, headY  where its head is
      bendX, bendY  what its neck goes through
      look          how its head is turned, down is more
      jaw           how open its mouth is
      wing, open    how high its wings are, and how spread
      lid           how closed its eyes are
      mood          what it does, such as breathing fire
*/

const { stamp } = require('./murloc-art');
const { blend } = require('./rage-art');
const {
    grain, oval, tube, join, polygon, paint, skinOf, farSkin, bone, cream,
} = require('./dragon-shapes');

//------------------------------------------------------------------------------
// Wings
//------------------------------------------------------------------------------

// Where each finger points, in radians from the wrist, and how long it is.
const FINGERS = [[0.12, 25], [-0.48, 27], [-1.08, 27]];

/** The corners of its skin: it hangs between two fingers, so its edge goes in. */
function wingCorners({ root, elbow, wrist, fingers, hip }) {
    const corners = [root, elbow, wrist, fingers[0]];
    const tips = [...fingers, hip];
    tips.slice(1).forEach((tip, i) => {
        for (const t of [0.25, 0.5, 0.75]) {
            const dip = Math.sin(t * Math.PI) * 0.24;
            corners.push([0, 1].map((axis) => blend(blend(tips[i][axis], tip[axis], t), wrist[axis], dip)));
        }
        corners.push(tip);
    });
    return corners;
}

/** The skin of a wing is sand that never stops falling: it runs down, and its edge comes apart in grains. */
function drawWingSkin(figure, corners, wrist, isFar, flow) {
    const fromWrist = (x, y) => Math.hypot(x - wrist[0], y - wrist[1]) + Math.max(0, y - wrist[1]) * 0.25;
    const toneAt = ({ x, y, deep }) => {
        const column = Math.floor(x);
        const row = Math.floor(y);
        const distance = fromWrist(x, y);
        const loose = grain(column, row - flow);
        if (distance > 20 && loose < (distance - 20) / 13) {
            return null;
        }
        if (distance > 20 && loose > 0.8) {
            return isFar ? 'g' : 'l';
        }
        const stream = grain(column, Math.floor((row - flow * 2) / 5));
        if (isFar) {
            return stream > 0.72 || deep < 1.2 ? 'n' : 'N';
        }
        if (stream > 0.76) {
            return 'l';
        }
        return stream < 0.3 || distance > 24 ? 'm' : 'w';
    };
    const contourAt = (x, y) => {
        const distance = fromWrist(x, y);
        if (distance < 18) {
            return isFar ? 's' : 'g';
        }
        return distance < 25 && grain(x, y) > 0.35 ? (isFar ? 'g' : 'y') : null;
    };
    paint(figure, polygon(corners), toneAt, { contourAt });
}

/** An arm, and three fingers with skin between them. `side` is 1 for the one on the right, which is the far one. */
function drawWing(figure, root, side, pose, flow) {
    const { wing: up, open } = pose;
    const isFar = side > 0;
    const skin = isFar ? farSkin : skinOf(flow);
    const toward = ([x, y], angle, length) => [x + side * Math.cos(angle) * length, y - Math.sin(angle) * length];
    const halfway = (one, other, dx, dy) => [(one[0] + other[0]) / 2 + dx, (one[1] + other[1]) / 2 + dy];

    const elbow = toward(root, 1.25 + up * 0.35, 19);
    const wrist = toward(elbow, 1.2 + up * 0.5, 17 * (0.6 + 0.4 * open));
    const fingers = FINGERS.map(([angle, length]) => toward(
        wrist,
        (angle + up * 0.55) * (0.5 + 0.5 * open) - (1 - open) * 0.9,
        length * (isFar ? 0.72 : 0.94) * (0.72 + 0.28 * open),
    ));
    const hip = [root[0] + side * 2, root[1] + 13];
    drawWingSkin(figure, wingCorners({ root, elbow, wrist, fingers, hip }), wrist, isFar, flow);
    fingers.forEach((tip) => {
        paint(figure, tube(wrist, halfway(wrist, tip, side, -1.6), tip, [1.5, 1.1, 0.5]), skin, {
            joint: [...wrist, 3],
        });
    });
    paint(figure, tube(root, halfway(root, elbow, -side * 2, 0), elbow, [3.6, 2.8, 2.2]), skin);
    paint(figure, tube(elbow, halfway(elbow, wrist, side, 0), wrist, [2.3, 2, 1.7]), skin, { joint: [...elbow, 3.4] });
    const claw = toward(wrist, 1.9 + up * 0.5, 5);
    paint(figure, tube(wrist, [wrist[0], wrist[1] - 2], claw, [1.3, 1, 0.4]), bone, { joint: [...wrist, 2] });
}

//------------------------------------------------------------------------------
// Head
//------------------------------------------------------------------------------

// Green as the ones of the kitten, with an hourglass for a pupil, and brighter while it breathes fire.
const EYES = {
    open: ['XX........', '.XXXX.....', 'sJJJXXXX..', 'sIPPPIIIXX', 'sIIPIIIis.', '.sPPPIIs..', '..sssss...'],
    lit: ['XX........', '.XXXX.....', 'sIIIXXXX..', 'siPPPiiiXX', 'siiPiiiis.', '.sPPPiis..', '..sssss...'],
    shut: ['..........', '..........', 'XX........', '.XXX....XX', '...XXXXXX.', '..........', '..........'],
};
const LIT_WHILE = ['inhale', 'lunge', 'fire'];
const FACE_STRIPES = [[-3, -4], [-3, -3], [-5, 1], [-6, 1], [-4, 3], [-5, 3]];
const HINGE = [0, 3]; // of its jaw
const TURN_STEP = 0.07;

function turned([x, y], angle) {
    return [x * Math.cos(angle) - y * Math.sin(angle), x * Math.sin(angle) + y * Math.cos(angle)];
}

/** Its head turns in steps, so that its pixels do not tremble. */
const headAngle = (look) => Math.round(look / TURN_STEP) * TURN_STEP;

/** What puts a point of its head on the figure. `opened` is how much of the turn of its jaw it follows. */
function headPlace({ headX, headY, look, jaw }) {
    const angle = headAngle(look);
    return (x, y, opened = 0) => {
        const [hingeX, hingeY] = opened ? HINGE : [0, 0];
        const [fromX, fromY] = turned([x - hingeX, y - hingeY], jaw * opened);
        const [dx, dy] = turned([fromX + hingeX, fromY + hingeY], angle);
        return [headX + dx, headY + dy];
    };
}

function drawMouth(figure, at, { jaw }, time) {
    if (jaw > 0.2) {
        const [throatX, throatY] = at(3, 5, 0.5);
        paint(figure, polygon([at(-1, 2), at(15, 3), at(13.5, 4.6, 1), at(0, 6, 1)]), ({ x, y, deep }) => {
            const distance = Math.hypot(x - throatX, y - throatY);
            if (deep < 1.1) {
                return 'o';
            }
            return distance < 3.5 ? 'T' : distance < 6 ? 'Y' : 'O';
        });
    }
    const lowerJaw = tube(at(-2, 4, 1), at(6, 6.8, 1), at(14, 5, 1), [3, 2.1, 1.3]);
    paint(figure, lowerJaw, (spot) => (spot.side > 0 ? cream(spot) : 'G'));
    // Whiskers under its chin.
    for (let i = 0; i < 3; i++) {
        const [x, y] = at(7 + i * 1.6, 7 - i * 0.4, 1);
        const sway = Math.sin(time * 6 + i) * 1.2;
        for (let step = 0; step < 6 - i; step++) {
            figure.set(Math.round(x - step * 0.5 + sway * step / 5), Math.round(y + step), step > 3 ? '5' : '8');
        }
    }
}

function drawHead(figure, pose, time, skin) {
    const at = headPlace(pose);
    const pixelAt = (x, y) => at(x, y).map(Math.round);
    // Its horns go back, one behind the other, and between them, the ear of a cat.
    const farHorn = tube(at(-1, -5), at(-8, -12), at(-18, -11), [2.4, 1.9, 0.5]);
    paint(figure, farHorn, ({ light }) => (light > 0.2 ? '5' : 'n'));
    drawMouth(figure, at, pose, time);

    const [skullX, skullY] = at(0, 0);
    const ball = oval(-1, -0.2, 7, 6);
    const skull = (x, y) => ball(...turned([x - skullX, y - skullY], -headAngle(pose.look)));
    paint(figure, join(3, skull, tube(at(1, 0.4), at(8, -0.8), at(16, 2.2), [5.2, 3.9, 2.4])), skin);
    paint(figure, polygon([at(-6.5, -3.5), at(-7.5, -12.5), at(0.5, -5.5)]), ({ deep }) => (deep > 1.2 ? 'p' : 'G'), {
        joint: [...at(-3, -3.5), 3],
    });
    paint(figure, tube(at(1, -4.5), at(-3.5, -12.5), at(-15, -16), [2.6, 2.2, 0.5]), bone, {
        joint: [...at(1, -4), 2.6],
    });
    paint(figure, tube(at(8.5, -3), at(9, -6), at(7, -8.5), [1.6, 1.2, 0.4]), bone, { joint: [...at(8.5, -2.5), 2] });
    FACE_STRIPES.forEach(([x, y]) => {
        const [column, row] = pixelAt(x, y);
        if ('hGl1g'.includes(figure.get(column, row))) {
            figure.set(column, row, 's');
        }
    });

    const eye = EYES[pose.lid > 0.9 ? 'shut' : LIT_WHILE.includes(pose.mood) ? 'lit' : 'open'];
    const [eyeX, eyeY] = pixelAt(3.4, -1);
    stamp(figure, eye, eyeX - 4, eyeY - 4);
    const [noseX, noseY] = pixelAt(15.4, 0.6);
    stamp(figure, ['gs'], noseX - 1, noseY);
    for (let x = 4; pose.jaw < 0.2 && x < 17; x++) {
        figure.set(...pixelAt(x, 4.1 - (x > 12 ? 0.8 : 0)), 's');
    }
}

module.exports = { drawWing, drawHead };
