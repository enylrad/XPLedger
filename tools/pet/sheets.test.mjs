// The sheets of Media/Pet are what the art of this folder draws, and the addon shows no empty cell of them: the pet
// would not be seen. Both agree on which drawings go between two poses.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { join } from 'node:path';
import { describe, test } from 'node:test';
import { Lua } from 'wasmoon-lua5.1';
import { ADDON_NAME, readText, repositoryRoot } from '../checks/lib.mjs';

const require = createRequire(import.meta.url);
const { SPECIES, WIDTH, HEIGHT, renderSheet, encodeTGA } = require('./build-pets.js');

const SPRITE_FILE = 'UI/Pet/Sprite.lua';
const BYTES_PER_PIXEL = 4;
const ALPHA = 3; // the last byte of a pixel

/**
 * Every frame that the addon shows: { sheet, animation, row, between, left, right, top, bottom }. The edges are parts of
 * the sheet, and `between` names the pairs of poses with a drawing halfway, such as "1-2,2-3".
 */
async function readFrames() {
    const lua = await Lua.create();
    try {
        const source = readText(SPRITE_FILE);
        const animations = [...source.matchAll(/^ {4}(\w+) = \{ row = /gm)].map((match) => match[1]);
        lua.ctx.source = source;
        lua.ctx.animations = animations.join(' ');
        lua.ctx.addonName = ADDON_NAME;
        const lines = await lua.doString(`
            local ns, lines = { name = addonName }, {}
            assert(loadstring(source, "@${SPRITE_FILE}"))(addonName, ns)
            local PetSprite, shown = ns.PetSprite, nil
            local texture = setmetatable({}, { __index = function() return function() end end })
            function texture:SetTexCoord(...) shown = table.concat({ ... }, " ") end
            for species, sheet in pairs(PetSprite.SHEETS) do
                local sprite = PetSprite.Create({ CreateTexture = function() return texture end })
                sprite:SetSpecies(species)
                for name in animations:gmatch("%S+") do
                    if PetSprite.RAGE_FORMS[species] or (name ~= "rage" and name ~= "collapse") then
                        sprite:SetAnimation(name, true)
                        for _ = 1, #sprite.animation.steps do
                            local animation = sprite.animation
                            local between = table.concat(animation.between, ",")
                            lines[#lines + 1] = table.concat({ sheet, name, animation.row, between, shown }, " ")
                            sprite:Update(sprite.animation.stepDuration)
                        end
                    end
                end
            end
            return table.concat(lines, "\\n")
        `);
        return [...new Set(lines.split('\n'))].map((line) => {
            const [sheet, animation, row, between, ...edges] = line.split(' ');
            const [left, right, top, bottom] = edges.map(Number);
            return { sheet, animation, row: Number(row), between, left, right, top, bottom };
        });
    } finally {
        lua.global.close();
    }
}

function isDrawn(rgba, { left, right, top, bottom }) {
    for (let y = top * HEIGHT; y < bottom * HEIGHT; y++) {
        for (let x = left * WIDTH; x < right * WIDTH; x++) {
            if (rgba[(y * WIDTH + x) * BYTES_PER_PIXEL + ALPHA] > 0) {
                return true;
            }
        }
    }
    return false;
}

const frames = await readFrames();

for (const species of SPECIES) {
    describe(species.file, () => {
        const rgba = renderSheet(species);

        test('the image is the one that the art draws', () => {
            const image = readFileSync(join(repositoryRoot, 'Media', 'Pet', `${species.file}.tga`));
            assert.ok(image.equals(encodeTGA(rgba, WIDTH, HEIGHT)), 'run node tools/pet/build-pets.js');
        });

        test('every frame that the addon shows is drawn', () => {
            const own = frames.filter((frame) => frame.sheet === species.file);
            assert.ok(own.length > 0, 'the addon shows nothing of this sheet');
            const empty = own.filter((frame) => !isDrawn(rgba, frame));
            assert.deepEqual(empty, []);
        });

        test('the drawings between two poses are the ones that each animation needs', () => {
            const own = frames.filter((frame) => frame.sheet === species.file && frame.between);
            assert.ok(own.length > 0, 'the addon shows no drawing between two poses');
            for (const { animation, row, between } of own) {
                const drawn = species.betweenOf(row).map((pair) => [...pair].sort().join('-')).join(',');
                assert.equal(drawn, between, animation);
            }
        });
    });
}
