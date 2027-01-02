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
const { SPECIES, LARGE, IMAGES } = require('./build-pets.js');
const { encodeTGA } = require('../tga.js');
const rage = require('./rage-art.js');
const { SIZE } = require('./murloc-art.js');
const { layOut } = require('./kitten-art.js');
const dragon = require('./dragon-art.js');
const { BLOCKS, glasses } = require('./sand-art.js');

const SPRITE_FILE = 'UI/Pet/Sprite.lua';
const GIANT_FILE = 'UI/Pet/Giant.lua';
const STAGE_FILE = 'UI/Pet/VoidStage.lua';
const BYTES_PER_PIXEL = 4;
const ALPHA = 3; // the last byte of a pixel

/**
 * Every frame that the addon shows: { sheet, animation, row, between, left, right, top, bottom }. The edges are parts
 * of the sheet, and `between` names the pairs of poses with a drawing halfway, such as "1-2,2-3".
 */
async function readFrames() {
    const lua = await Lua.create();
    try {
        const source = readText(SPRITE_FILE);
        // The ones of every species, and the ones that only one has.
        const names = [...source.matchAll(/^ {4,8}(\w+) = \{\s*row = /gm)].map((match) => match[1]);
        const animations = [...new Set(names)];
        lua.ctx.source = source;
        lua.ctx.giantSource = readText(GIANT_FILE);
        lua.ctx.stageSource = readText(STAGE_FILE);
        lua.ctx.animations = animations.join(' ');
        lua.ctx.addonName = ADDON_NAME;
        const lines = await lua.doString(`
            local ns, lines = { name = addonName }, {}
            assert(loadstring(source, "@${SPRITE_FILE}"))(addonName, ns)
            assert(loadstring(giantSource, "@${GIANT_FILE}"))(addonName, ns)
            assert(loadstring(stageSource, "@${STAGE_FILE}"))(addonName, ns)
            local PetSprite, PetGiant, shown = ns.PetSprite, ns.PetGiant, nil
            local texture = setmetatable({}, { __index = function() return function() end end })
            function texture:SetTexCoord(...) shown = table.concat({ ... }, " ") end
            local parent = { CreateTexture = function() return texture end }
            function parent:GetWidth() return PetSprite.SIZE end
            for species, sheet in pairs(PetSprite.SHEETS) do
                local sprite = PetSprite.Create(parent)
                if sheet ~= "Kitten" then
                    local edges = table.concat({ PetSprite.GetShadowEdges() }, " ")
                    lines[#lines + 1] = table.concat({ sheet, "shadow", 0, "", edges }, " ")
                end
                sprite:SetSpecies(species)
                for name in animations:gmatch("%S+") do
                    if PetSprite.RAGE_FORMS[species] or name ~= "rage" then
                        sprite:SetAnimation(name, true)
                        for _ = 1, #sprite.animation.steps do
                            local animation = sprite.animation
                            local between = table.concat(animation.between, ",")
                            local file = animation.sheet or sheet
                            lines[#lines + 1] = table.concat({ file, name, animation.row, between, shown }, " ")
                            sprite:Update(sprite.animation.stepDuration)
                        end
                    end
                end
            end
            ns.PetVoidStage.Create(parent):Load("void")
            lines[#lines + 1] = table.concat({ PetSprite.SHEETS.void, "crystal", 0, "", shown }, " ")
            local drawings = {
                void = { FORM = "", BURST = "" },
                kitten = { DRAGON = "", BALL = "ball", HEAP = "heap", MOULD = "mould" },
            }
            for species, sheets in pairs(PetSprite.RAGE_FORMS) do
                for key, name in pairs(drawings[species]) do
                    local drawing = PetGiant[key]
                    local giant = PetGiant.Create(parent, drawing)
                    local time, frame = 0, 0
                    while frame < drawing.frames do
                        if drawing.getFrame(time) == frame then
                            giant:Show(time, 1, 0)
                            local sheet = sheets[drawing.sheet]
                            lines[#lines + 1] = table.concat({ sheet, name .. frame, 0, "", shown }, " ")
                            frame = frame + 1
                        end
                        time = time + 0.01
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

function isDrawn(rgba, { width, height }, { left, right, top, bottom }) {
    for (let y = top * height; y < bottom * height; y++) {
        for (let x = left * width; x < right * width; x++) {
            if (rgba[(y * width + x) * BYTES_PER_PIXEL + ALPHA] > 0) {
                return true;
            }
        }
    }
    return false;
}

const frames = await readFrames();

for (const image of IMAGES) {
    describe(image.file, () => {
        const rgba = image.render();

        test('the image is the one that the art draws', () => {
            const saved = readFileSync(join(repositoryRoot, 'Media', 'Pet', `${image.file}.tga`));
            assert.ok(saved.equals(encodeTGA(rgba, image.width, image.height)), 'run node tools/pet/build-pets.js');
        });

        test('every frame that the addon shows is drawn', () => {
            const own = frames.filter((frame) => frame.sheet === image.file);
            assert.ok(own.length > 0, 'the addon shows nothing of this sheet');
            const empty = own.filter((frame) => !isDrawn(rgba, image, frame));
            assert.deepEqual(empty, []);
        });
    });
}

for (const species of SPECIES.filter(({ betweenOf }) => betweenOf)) {
    test(`the drawings between two poses are the ones that each animation needs: ${species.file}`, () => {
        const own = frames.filter((frame) => frame.sheet === species.file && frame.between);
        assert.ok(own.length > 0, 'the addon shows no drawing between two poses');
        for (const { animation, row, between } of own) {
            const drawn = species.betweenOf(row).map((pair) => [...pair].sort().join('-')).join(',');
            assert.equal(drawn, between, animation);
        }
    });
}

test('the kitten shows all the drawings of each gesture, and no other', () => {
    const { width, height } = IMAGES.find(({ file }) => file === 'Kitten');
    const columns = width / SIZE;
    const own = frames.filter(({ sheet }) => sheet === 'Kitten');
    Object.entries(layOut().cells).forEach(([gesture, cells]) => {
        const shown = own
            .filter(({ animation }) => animation === gesture || (gesture === 'jump' && animation === 'land'))
            .map(({ left, top }) => ((top * height) / SIZE) * columns + (left * width) / SIZE);
        const sorted = (list) => [...new Set(list)].sort((one, other) => one - other);
        assert.deepEqual(sorted(shown), sorted(cells), gesture);
    });
});

for (const { file, art } of LARGE) {
    test(`the addon cuts each large drawing where it was drawn: ${file}`, () => {
        const { width, height } = IMAGES.find((image) => image.file === file);
        const own = frames.filter((frame) => frame.sheet === file);
        assert.equal(own.length, art.FRAMES);
        const perRow = Math.floor(width / art.WIDTH);
        assert.ok(Math.ceil(art.FRAMES / perRow) * art.HEIGHT <= height, 'the drawings do not fit in the sheet');
        own.forEach(({ left, right, top, bottom }, i) => {
            const x = (i % perRow) * art.WIDTH;
            const y = Math.floor(i / perRow) * art.HEIGHT;
            const cut = [left * width, right * width, top * height, bottom * height];
            assert.deepEqual(cut, [x, x + art.WIDTH, y, y + art.HEIGHT]);
        });
    });
}

test('the addon cuts the sand dragon, and what goes around it, where it was drawn', () => {
    const { width, height } = IMAGES.find((image) => image.file === 'SandRage');
    const perRow = Math.floor(width / dragon.WIDTH);
    const corner = (i, each) => [(i % each.perRow) * each.width, Math.floor(i / each.perRow) * each.height];
    const cell = { perRow, width: dragon.WIDTH, height: dragon.HEIGHT };
    const [freeLeft, freeTop] = corner(dragon.FRAMES, cell);
    const expected = new Map(Array.from({ length: dragon.FRAMES }, (_, i) => [String(i), [corner(i, cell), cell]]));
    Object.entries(BLOCKS).forEach(([name, block]) => block.draw().forEach((_, i) => {
        const [x, y] = corner(i, block);
        expected.set(name + i, [[freeLeft + block.left + x, freeTop + block.top + y], block]);
    }));
    const own = frames.filter((frame) => frame.sheet === 'SandRage');
    assert.deepEqual(own.map(({ animation }) => animation).sort(), [...expected.keys()].sort());
    own.forEach(({ animation, left, right, top, bottom }) => {
        const [[x, y], size] = expected.get(animation);
        const cut = [left * width, right * width, top * height, bottom * height];
        assert.deepEqual(cut, [x, x + size.width, y, y + size.height], animation);
    });
});

test('the hourglass shows all its drawings', () => {
    const shown = frames.filter(({ sheet, animation }) => sheet === 'Kitten' && animation === 'rage');
    assert.equal(new Set(shown.map(({ left }) => left)).size, glasses().length);
});

test('the addon cuts the whole crystal', () => {
    const { width, height } = IMAGES.find((image) => image.file === 'Void');
    const { left, right, top, bottom } = frames.find((frame) => frame.animation === 'crystal');
    assert.deepEqual([(right - left) * width, (bottom - top) * height], [rage.CRYSTAL[0].length, rage.CRYSTAL.length]);
});

test('every drawing of the rage form fits in its cell', () => {
    for (let frame = 0; frame < rage.FRAMES; frame++) {
        rage.compose(frame).each((x, y, color) => {
            assert.ok(color === '.' || y < rage.HEIGHT, `drawing ${frame}, pixel ${x}, ${y}`);
        });
    }
});
