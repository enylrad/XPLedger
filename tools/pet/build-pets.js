'use strict';
/*
    Builds the sprite sheets of the XPLedger companions.

      node tools/pet/build-pets.js [--rows=6-11] [--scale=5]

    Writes Media/Pet/<Species>.tga (256x1024, uncompressed 32-bit TGA that the
    game can load) for the murloc and the Void hatchling, and tools/pet/preview.png,
    every sheet enlarged on a checkerboard to review the art.
*/

const fs = require('fs');
const path = require('path');
const zlib = require('zlib');
const murloc = require('./murloc-art');
const voidling = require('./void-art');

const { SIZE, ICONS } = murloc;

// File name, palette and drawing of every species. The order matters only
// for the preview. A new species is more than a drawing: it also needs its
// own phrases, written for its personality, in every locale (see "Adding a
// new pet" in UI/Pet/Talk.lua). `rage` is the optional bigger form the
// species turns into when it is clicked too much: frames of rageSize pixels
// drawn by rage(frame), plus the `collapse` frames that lead into it.
// `between(from, to)` gives the pose halfway between two, and `betweenOf(row)`
// the pairs that have one.
const SPECIES = [
    {
        file: 'Murloc', palette: murloc.PALETTE, compose: murloc.compose, animations: murloc.ANIMATIONS,
        between: murloc.between, betweenOf: murloc.betweenOf,
    },
    {
        file: 'Void', palette: voidling.PALETTE, compose: voidling.compose, animations: voidling.ANIMATIONS,
        between: voidling.between, betweenOf: voidling.betweenOf,
        rage: voidling.composeRage, rageFrames: voidling.RAGE, rageSize: voidling.RAGE_SIZE,
        collapse: voidling.composeCollapse, collapseFrames: voidling.COLLAPSE,
    },
];

const COLUMNS = 8;
const ROWS = 32;
const WIDTH = SIZE * COLUMNS;
const HEIGHT = SIZE * ROWS;
// The rage form has rows 22-25 and its collapse row 26 (see the sheet
// layout in murloc-art.js).
const RAGE_ROW = 22;
const RAGE_ROWS = 4;
const COLLAPSE_ROW = 26;
// Preview options: --rows=6-11 shows only those rows, --scale=5 the zoom.
const args = Object.fromEntries(process.argv.slice(2).map((arg) => arg.replace(/^--/, '').split('=')));
const [firstRow, lastRow] = (args.rows || `0-${COLLAPSE_ROW}`).split('-').map(Number);
const PREVIEW_SCALE = Number(args.scale) || 3;

const root = path.resolve(__dirname, '..', '..');
const mediaDir = path.join(root, 'Media', 'Pet');

const ICON_SIZE = 8;
const ICON_ROW = ROWS - 1;

function putPixel(rgba, x, y, color, palette) {
    if (color === '.') {
        return;
    }
    const rgb = palette[color];
    if (!rgb) {
        throw new Error(`unknown color '${color}'`);
    }
    const offset = (y * WIDTH + x) * 4;
    rgba[offset] = rgb[0];
    rgba[offset + 1] = rgb[1];
    rgba[offset + 2] = rgb[2];
    rgba[offset + 3] = rgb[3];
}

/** Renders one species into an RGBA buffer (top-left origin). */
function renderSheet(species) {
    const rgba = Buffer.alloc(WIDTH * HEIGHT * 4);
    species.animations.forEach((poses, row) => {
        const halfway = species.betweenOf(row).map(([from, to]) => species.between(poses[from - 1], poses[to - 1]));
        const frames = poses.concat(halfway);
        if (frames.length > COLUMNS) {
            throw new Error(`the ${frames.length} frames of row ${row} do not fit in it`);
        }
        frames.forEach((pose, column) => {
            const canvas = species.compose(pose);
            for (let y = 0; y < SIZE; y++) {
                for (let x = 0; x < SIZE; x++) {
                    putPixel(rgba, column * SIZE + x, row * SIZE + y, canvas.get(x, y), species.palette);
                }
            }
        });
    });
    // Rage form: big frames, as many per row band as fit.
    if (species.rage) {
        const size = species.rageSize;
        const perBand = WIDTH / size;
        species.rageFrames.forEach((frame, index) => {
            const canvas = species.rage(frame);
            const left = (index % perBand) * size;
            const top = RAGE_ROW * SIZE + Math.floor(index / perBand) * size;
            if (top + size > (RAGE_ROW + RAGE_ROWS) * SIZE) {
                throw new Error('the rage form does not fit in its rows');
            }
            for (let y = 0; y < size; y++) {
                for (let x = 0; x < size; x++) {
                    putPixel(rgba, left + x, top + y, canvas.get(x, y), species.palette);
                }
            }
        });
        species.collapseFrames.forEach((frame, column) => {
            const canvas = species.collapse(frame);
            for (let y = 0; y < SIZE; y++) {
                for (let x = 0; x < SIZE; x++) {
                    putPixel(rgba, column * SIZE + x, COLLAPSE_ROW * SIZE + y, canvas.get(x, y), species.palette);
                }
            }
        });
    }
    // Effect icons, the same on every sheet (always in the murloc colors).
    const perRow = SIZE / ICON_SIZE;
    ICONS.forEach((rows, index) => {
        const left = (index % perRow) * ICON_SIZE;
        const top = ICON_ROW * SIZE + Math.floor(index / perRow) * ICON_SIZE;
        rows.forEach((row, y) => row.split('').forEach((color, x) => putPixel(rgba, left + x, top + y, color, murloc.PALETTE)));
    });
    return rgba;
}

/** Uncompressed true color TGA, bottom-left origin, 8 bits of alpha. */
function encodeTGA(rgba, width, height) {
    const header = Buffer.alloc(18);
    header[2] = 2;
    header.writeUInt16LE(width, 12);
    header.writeUInt16LE(height, 14);
    header[16] = 32;
    header[17] = 0x08;
    const pixels = Buffer.alloc(width * height * 4);
    for (let y = 0; y < height; y++) {
        const source = (height - 1 - y) * width * 4;
        for (let x = 0; x < width; x++) {
            const from = source + x * 4;
            const to = (y * width + x) * 4;
            pixels[to] = rgba[from + 2];
            pixels[to + 1] = rgba[from + 1];
            pixels[to + 2] = rgba[from];
            pixels[to + 3] = rgba[from + 3];
        }
    }
    return Buffer.concat([header, pixels]);
}

const CRC_TABLE = (() => {
    const table = new Uint32Array(256);
    for (let byte = 0; byte < 256; byte++) {
        let remainder = byte;
        for (let bit = 0; bit < 8; bit++) {
            remainder = remainder & 1 ? 0xedb88320 ^ (remainder >>> 1) : remainder >>> 1;
        }
        table[byte] = remainder >>> 0;
    }
    return table;
})();

function crc32(buffer) {
    let crc = 0xffffffff;
    for (const byte of buffer) {
        crc = CRC_TABLE[(crc ^ byte) & 0xff] ^ (crc >>> 8);
    }
    return (crc ^ 0xffffffff) >>> 0;
}

function pngChunk(type, data) {
    const length = Buffer.alloc(4);
    length.writeUInt32BE(data.length);
    const body = Buffer.concat([Buffer.from(type, 'ascii'), data]);
    const crc = Buffer.alloc(4);
    crc.writeUInt32BE(crc32(body));
    return Buffer.concat([length, body, crc]);
}

function encodePNG(rgba, width, height) {
    const header = Buffer.alloc(13);
    header.writeUInt32BE(width, 0);
    header.writeUInt32BE(height, 4);
    header[8] = 8;
    header[9] = 6;
    const raw = Buffer.alloc((width * 4 + 1) * height);
    for (let y = 0; y < height; y++) {
        rgba.copy(raw, y * (width * 4 + 1) + 1, y * width * 4, (y + 1) * width * 4);
    }
    return Buffer.concat([
        Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
        pngChunk('IHDR', header),
        pngChunk('IDAT', zlib.deflateSync(raw)),
        pngChunk('IEND', Buffer.alloc(0)),
    ]);
}

/** Every sheet side by side, enlarged, over a checkerboard. */
function renderPreview(sheets) {
    const gap = 8;
    const usedRows = lastRow - firstRow + 1;
    const width = (WIDTH * sheets.length + gap * (sheets.length - 1)) * PREVIEW_SCALE;
    const height = SIZE * usedRows * PREVIEW_SCALE;
    const out = Buffer.alloc(width * height * 4);
    for (let y = 0; y < height; y++) {
        for (let x = 0; x < width; x++) {
            const to = (y * width + x) * 4;
            const sheetX = Math.floor(x / PREVIEW_SCALE);
            const sheetY = Math.floor(y / PREVIEW_SCALE) + firstRow * SIZE;
            const index = Math.floor(sheetX / (WIDTH + gap));
            const localX = sheetX - index * (WIDTH + gap);
            let red = 40, green = 40, blue = 48;
            if (localX < WIDTH) {
                const cellEdge = localX % SIZE === 0 || sheetY % SIZE === 0;
                const checker = (Math.floor(localX / 4) + Math.floor(sheetY / 4)) % 2;
                red = green = blue = cellEdge ? 150 : (checker ? 205 : 225);
                const from = (sheetY * WIDTH + localX) * 4;
                const alpha = sheets[index][from + 3] / 255;
                red = Math.round(red * (1 - alpha) + sheets[index][from] * alpha);
                green = Math.round(green * (1 - alpha) + sheets[index][from + 1] * alpha);
                blue = Math.round(blue * (1 - alpha) + sheets[index][from + 2] * alpha);
            }
            out[to] = red;
            out[to + 1] = green;
            out[to + 2] = blue;
            out[to + 3] = 255;
        }
    }
    return encodePNG(out, width, height);
}

function writeSheets() {
    fs.mkdirSync(mediaDir, { recursive: true });
    const sheets = SPECIES.map((species) => {
        const rgba = renderSheet(species);
        const file = path.join(mediaDir, `${species.file}.tga`);
        fs.writeFileSync(file, encodeTGA(rgba, WIDTH, HEIGHT));
        console.log('wrote', path.relative(root, file));
        return rgba;
    });
    const previewFile = path.join(__dirname, 'preview.png');
    fs.writeFileSync(previewFile, renderPreview(sheets));
    console.log('wrote', path.relative(root, previewFile));
}

if (require.main === module) {
    writeSheets();
}

module.exports = { SPECIES, WIDTH, HEIGHT, renderSheet, encodeTGA };
