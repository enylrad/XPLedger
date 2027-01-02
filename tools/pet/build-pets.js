'use strict';
/*
    Builds the sprite sheets of the Levelkin companions.

      node tools/pet/build-pets.js [--rows=6-11] [--scale=5]

    Writes Media/Pet/<Species>.tga (256x1024, uncompressed 32-bit TGA that the
    game can load) for the murloc, the Void hatchling and the kitten, the run of the last one
    (Media/Pet/KittenRun.tga, a single row), how each one hides (Media/Pet/<Species>Hide.tga,
    two rows, and Media/Pet/<Species>Dash.tga and Media/Pet/<Species>Leap.tga, one), and the sheets of their rage forms (1024x512): Media/Pet/VoidRage.tga and Media/Pet/VoidBurst.tga
    of the second one, and Media/Pet/SandRage.tga of the third. Also some images to review the art:
    tools/pet/preview.png, every sheet of a species enlarged on a checkerboard,
    and tools/pet/preview-<Sheet>.png for each of the others.
*/

const fs = require('fs');
const path = require('path');
const zlib = require('zlib');
const { encodeTGA } = require('../tga');
const murloc = require('./murloc-art');
const voidling = require('./void-art');
const kitten = require('./kitten-art');
const hide = require('./hide-art');
const rage = require('./rage-art');
const burst = require('./burst-art');
const dragon = require('./dragon-art');
const sand = require('./sand-art');

const { SIZE, ICONS, SHADOW } = murloc;

// File name, palette and drawing of every species. The order matters only
// for the preview. A new species is more than a drawing: it also needs its
// own phrases, written for its personality, in every locale (see "Adding a
// new pet" in UI/Pet/Talk.lua). `collapse` is only for a species with a rage
// form: the drawings that lead to it, and `crystal` is what turns around it.
// `between(from, to)` gives the pose halfway between two, and `betweenOf(row)`
// the pairs that have one. A species whose drawings follow another order has
// `drawings()` instead: all of them by their cell, without the ones of the hourglass and the icons. `glasses()` are the
// drawings of GLASS_ROW, with a palette of their own.
const SPECIES = [
    {
        file: 'Murloc', palette: murloc.PALETTE, compose: murloc.compose, animations: murloc.ANIMATIONS,
        more: murloc.MORE_ANIMATIONS, shadow: SHADOW,
        between: murloc.between, betweenOf: murloc.betweenOf,
    },
    {
        file: 'Void', palette: voidling.PALETTE, compose: voidling.compose, animations: voidling.ANIMATIONS,
        more: voidling.MORE_ANIMATIONS, shadow: SHADOW,
        between: voidling.between, betweenOf: voidling.betweenOf,
        collapse: rage.COLLAPSE, crystal: rage.CRYSTAL,
    },
    { file: 'Kitten', palette: kitten.PALETTE, drawings: () => kitten.layOut().drawings, glasses: sand.glasses },
];

const COLUMNS = 8;
const ROWS = 32;
const WIDTH = SIZE * COLUMNS;
const HEIGHT = SIZE * ROWS;
const ICON_ROW = ROWS - 1;
const COLLAPSE_ROW = 22; // see the sheet layout in murloc-art.js
const CRYSTAL_ROW = 23;
const GLASS_ROW = 30;
// The sheets with drawings larger than a cell. UI/Pet/Giant.lua has the same numbers.
const LARGE_WIDTH = 1024;
const LARGE_HEIGHT = 512;
// Preview options: --rows=6-11 shows only those rows, --scale=5 the zoom.
const args = Object.fromEntries(process.argv.slice(2).map((arg) => arg.replace(/^--/, '').split('=')));
const [firstRow, lastRow] = (args.rows || `0-${ICON_ROW - 1}`).split('-').map(Number);
const PREVIEW_SCALE = Number(args.scale) || 3;

const root = path.resolve(__dirname, '..', '..');
const mediaDir = path.join(root, 'Media', 'Pet');

const ICON_SIZE = 8;

/** Draws a canvas, from its `column` and `row`, on an RGBA image (top-left origin) that is `sheetWidth` wide. */
function drawCanvas(rgba, sheetWidth, { left, top, width, height, column = 0, row = 0 }, canvas, palette) {
    for (let y = 0; y < height; y++) {
        for (let x = 0; x < width; x++) {
            putPixel(rgba, sheetWidth, left + x, top + y, canvas.get(column + x, row + y), palette);
        }
    }
}

function putPixel(rgba, sheetWidth, x, y, color, palette) {
    if (color === '.') {
        return;
    }
    if (!palette[color]) {
        throw new Error(`unknown color '${color}'`);
    }
    rgba.set(palette[color], (y * sheetWidth + x) * 4);
}

/** Renders one species into an RGBA buffer (top-left origin). */
function renderSheet(species) {
    const rgba = Buffer.alloc(WIDTH * HEIGHT * 4);
    const drawRows = (rows, left, top, palette) => {
        rows.forEach((row, y) => row.split('').forEach((color, x) => {
            putPixel(rgba, WIDTH, left + x, top + y, color, palette);
        }));
    };
    const drawCell = (row, column, canvas, palette = species.palette) => {
        const cell = { left: column * SIZE, top: row * SIZE, width: SIZE, height: SIZE };
        drawCanvas(rgba, WIDTH, cell, canvas, palette);
    };
    const drawAnimation = (poses, row) => {
        const halfway = species.betweenOf(row).map(([from, to]) => species.between(poses[from - 1], poses[to - 1]));
        const frames = poses.concat(halfway);
        if (frames.length > COLUMNS) {
            throw new Error(`the ${frames.length} frames of row ${row} do not fit in it`);
        }
        frames.forEach((pose, column) => drawCell(row, column, species.compose(pose)));
    };
    const drawings = species.drawings ? species.drawings() : [];
    if (drawings.length > ROWS * COLUMNS) {
        throw new Error(`the ${drawings.length} drawings of ${species.file} do not fit in its sheet`);
    }
    drawings.forEach((canvas, cell) => drawCell(Math.floor(cell / COLUMNS), cell % COLUMNS, canvas));
    (species.animations || []).forEach(drawAnimation);
    Object.entries(species.more || {}).forEach(([row, poses]) => drawAnimation(poses, Number(row)));
    (species.collapse || []).forEach((draw, column) => drawCell(COLLAPSE_ROW, column, draw()));
    (species.glasses ? species.glasses() : []).forEach((canvas, column) => {
        drawCell(GLASS_ROW, column, canvas, sand.PALETTE);
    });
    drawRows(species.crystal || [], 0, CRYSTAL_ROW * SIZE, species.palette);
    drawRows(species.shadow || [], SIZE, ICON_ROW * SIZE, species.palette);
    // Effect icons, the same on every sheet (always in the murloc colors).
    const perRow = SIZE / ICON_SIZE;
    ICONS.forEach((rows, index) => {
        const left = (index % perRow) * ICON_SIZE;
        const top = ICON_ROW * SIZE + Math.floor(index / perRow) * ICON_SIZE;
        drawRows(rows, left, top, murloc.PALETTE);
    });
    return rgba;
}

/** Renders a small sheet: what does not fit in the one of a species, one animation in each row. */
function renderRows(rows, palette) {
    const rgba = Buffer.alloc(WIDTH * SIZE * rows.length * 4);
    rows.forEach((drawings, row) => drawings.forEach((canvas, column) => {
        drawCanvas(rgba, WIDTH, { left: column * SIZE, top: row * SIZE, width: SIZE, height: SIZE }, canvas, palette);
    }));
    return rgba;
}

/** Renders the drawings of a large sheet, one after another. `draw(rgba, cell, frame)` puts one in its cell. */
function renderLarge(art, draw) {
    const rgba = Buffer.alloc(LARGE_WIDTH * LARGE_HEIGHT * 4);
    const perRow = Math.floor(LARGE_WIDTH / art.WIDTH);
    for (let frame = 0; frame < art.FRAMES; frame++) {
        const left = (frame % perRow) * art.WIDTH;
        const top = Math.floor(frame / perRow) * art.HEIGHT;
        draw(rgba, { left, top, width: art.WIDTH, height: art.HEIGHT }, frame);
    }
    return rgba;
}

function drawRage(rgba, cell, frame) {
    drawCanvas(rgba, LARGE_WIDTH, cell, rage.compose(frame), rage.PALETTE);
}

function drawBurst(rgba, { left, top, width, height }, frame) {
    const drawing = burst.compose(frame);
    for (let y = 0; y < height; y++) {
        drawing.copy(rgba, ((top + y) * LARGE_WIDTH + left) * 4, y * width * 4, (y + 1) * width * 4);
    }
}

/** The sheet of the sand dragon. What goes around it is in the cells that it leaves free. */
function renderSand() {
    const rgba = renderLarge(dragon, (image, cell, frame) => {
        drawCanvas(image, LARGE_WIDTH, cell, dragon.compose(frame), dragon.PALETTE);
    });
    const perRow = Math.floor(LARGE_WIDTH / dragon.WIDTH);
    const freeLeft = (dragon.FRAMES % perRow) * dragon.WIDTH;
    const freeTop = Math.floor(dragon.FRAMES / perRow) * dragon.HEIGHT;
    Object.values(sand.BLOCKS).forEach((block) => block.draw().forEach((canvas, i) => {
        const left = freeLeft + block.left + (i % block.perRow) * block.width;
        const top = freeTop + block.top + Math.floor(i / block.perRow) * block.height;
        drawCanvas(rgba, LARGE_WIDTH, { ...block, left, top }, canvas, sand.PALETTE);
    }));
    return rgba;
}

const LARGE = [
    { file: 'VoidRage', art: rage, draw: drawRage },
    { file: 'VoidBurst', art: burst, draw: drawBurst },
];

// Every image of Media/Pet.
const IMAGES = [
    ...SPECIES.map((species) => ({
        file: species.file, width: WIDTH, height: HEIGHT, render: () => renderSheet(species),
    })),
    ...LARGE.map(({ file, art, draw }) => ({
        file, width: LARGE_WIDTH, height: LARGE_HEIGHT, render: () => renderLarge(art, draw),
    })),
    {
        file: 'KittenRun', width: WIDTH, height: SIZE,
        render: () => renderRows([kitten.drawGesture('run')], kitten.PALETTE),
    },
    ...hide.SHEETS.map(({ file, palette, drawRows }) => {
        const rows = drawRows();
        return { file, width: WIDTH, height: rows.length * SIZE, render: () => renderRows(rows, palette) };
    }),
    { file: 'SandRage', width: LARGE_WIDTH, height: LARGE_HEIGHT, render: renderSand },
];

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

function writeImages() {
    const write = (file, data) => {
        fs.writeFileSync(file, data);
        console.log('wrote', path.relative(root, file));
    };
    fs.mkdirSync(mediaDir, { recursive: true });
    const drawn = IMAGES.map((image) => image.render());
    IMAGES.forEach(({ file, width, height }, i) => {
        write(path.join(mediaDir, `${file}.tga`), encodeTGA(drawn[i], width, height));
    });
    write(path.join(__dirname, 'preview.png'), renderPreview(drawn.slice(0, SPECIES.length)));
    IMAGES.slice(SPECIES.length).forEach(({ file, width, height }, i) => {
        write(path.join(__dirname, `preview-${file}.png`), encodePNG(drawn[SPECIES.length + i], width, height));
    });
}

if (require.main === module) {
    writeImages();
}

module.exports = { SPECIES, LARGE, IMAGES };
