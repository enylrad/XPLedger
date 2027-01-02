// The icon that the game loads is the one its drawing makes, and the addon shows it everywhere it has one.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { join } from 'node:path';
import { describe, test } from 'node:test';
import { ADDON_NAME, TOC_FILE, readText, repositoryRoot } from '../checks/lib.mjs';

const require = createRequire(import.meta.url);
const { buildIcon } = require('./build-icon.js');

const ICON_FILE = ['Media', 'Icon.tga'];

describe('the icon', () => {
    test('is the one that its drawing makes', () => {
        const saved = readFileSync(join(repositoryRoot, ...ICON_FILE));
        assert.ok(saved.equals(buildIcon()), 'run node tools/icon/build-icon.js');
    });

    test('has a size that every version of the game loads', () => {
        const saved = readFileSync(join(repositoryRoot, ...ICON_FILE));
        assert.deepEqual([saved.readUInt16LE(12), saved.readUInt16LE(14)], [64, 64]);
    });

    test('is the one of the addon list and the one of the data broker', () => {
        const inGame = ['Interface', 'AddOns', ADDON_NAME, ...ICON_FILE].join('\\');
        assert.ok(readText(TOC_FILE).split(/\r?\n/).includes(`## IconTexture: ${inGame}`));
        assert.match(readText('UI/Broker.lua'), /ns\.name \.\. "\\\\Media\\\\Icon\.tga"/);
    });
});
