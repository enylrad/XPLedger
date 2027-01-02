'use strict';
/*
    Builds the icon of the addon from its drawing.

      node tools/icon/build-icon.js

    Writes Media/Icon.tga, which the game shows at 16 to 32 pixels: it is twice
    as large, for the screens that scale the interface.
*/

const fs = require('fs');
const path = require('path');
const { encodeTGA } = require('../tga');
const { SIZE, renderIcon } = require('./icon-art');

const TIMES = 2;

const buildIcon = () => encodeTGA(renderIcon(TIMES), SIZE * TIMES, SIZE * TIMES);

if (require.main === module) {
    const root = path.resolve(__dirname, '..', '..');
    const file = path.join(root, 'Media', 'Icon.tga');
    fs.writeFileSync(file, buildIcon());
    console.log('wrote', path.relative(root, file));
}

module.exports = { buildIcon };
