'use strict';
/* Writes the images that the game can load. */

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

module.exports = { encodeTGA };
