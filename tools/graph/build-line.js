'use strict';
/*
    Builds the image of the lines of the graphs.

      node tools/graph/build-line.js

    Writes Media/Line.tga, in white so that the addon gives it its color. The
    game puts the width of the image along the line, so that the rows are what
    is across it: clear at the sides and solid in the half between them.
*/

const fs = require('fs');
const path = require('path');
const { encodeTGA } = require('../tga');

const ALPHA_OF_ROWS = [0, 128, 255, 255, 255, 255, 128, 0];
const SIZE = ALPHA_OF_ROWS.length;
const WHITE = [255, 255, 255];

const pixels = ALPHA_OF_ROWS.flatMap((alpha) => Array.from({ length: SIZE }, () => [...WHITE, alpha]).flat());
const root = path.resolve(__dirname, '..', '..');
const file = path.join(root, 'Media', 'Line.tga');
fs.writeFileSync(file, encodeTGA(Buffer.from(pixels), SIZE, SIZE));
console.log('wrote', path.relative(root, file));
