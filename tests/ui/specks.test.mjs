// What flies around a pet in its rage, without the rest of the addon: its specks, and the whirlwind of the kitten.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { Lua } from 'wasmoon-lua5.1';
import { readText } from '../../tools/checks/lib.mjs';

const FILES = ['Specks', 'VoidSpecks', 'SandSpecks', 'SandWind'].map((name) => `UI/Pet/${name}.lua`);

/** Loads them in a frame that keeps what each texture was told, and returns what `code` does. */
async function run(code) {
    const lua = await Lua.create();
    try {
        lua.ctx.readSource = readText;
        lua.ctx.files = FILES.join(' ');
        return await lua.doString(`
            local ns = { Theme = { WHITE = "white" } }
            function ns.Round(value) return math.floor(value + 0.5) end
            for path in files:gmatch("%S+") do
                assert(loadstring(readSource(path), "@" .. path))("XPLedger", ns)
            end
            local textures = {}
            local frame = { IsShown = function() return true end }
            function frame:CreateTexture(_, layer)
                local texture = { layer = layer, isShown = true }
                function texture:SetTexture() end
                function texture:SetVertexColor(...) self.tint = table.concat({ ... }, ",") end
                function texture:SetDrawLayer(name) self.drawnIn = name end
                function texture:SetPoint(_, _, _, x, y) self.x, self.y = x, y end
                function texture:SetSize(width, height) self.width, self.height = width, height end
                function texture:SetAlpha(alpha) self.alpha = alpha end
                function texture:SetShown(isShown) self.isShown = isShown end
                function texture:Show() self.isShown = true end
                function texture:Hide() self.isShown = false end
                textures[#textures + 1] = texture
                return texture
            end
            local function GetPixel() return 1 end
            local function CountShown()
                local count = 0
                for _, texture in ipairs(textures) do
                    count = count + (texture.isShown and 1 or 0)
                end
                return count
            end
            local casts = { void = ns.PetVoidSpecks, sand = ns.PetSandSpecks }
            local function Create(cast) return ns.PetSpecks.Create(frame, GetPixel, casts[cast]) end
            ${code}
        `);
    } finally {
        lua.global.close();
    }
}

for (const cast of ['void', 'sand']) {
    test(`everything of its cast flies, and nothing of it is left: ${cast}`, async () => {
        const result = await run(`
            local cast, problems = casts["${cast}"], {}
            local function Fly(name, start)
                local specks = Create("${cast}")
                start(specks)
                for _ = 1, 4 do specks:Update(0.05) end
                if #specks.alive == 0 then problems[#problems + 1] = name .. " does not fly" end
                specks:SetStream(nil)
                for _ = 1, 50 do specks:Update(0.05) end
                if #specks.alive > 0 or CountShown() > 0 then problems[#problems + 1] = name .. " is left" end
            end
            for name in pairs(cast.streams) do Fly(name, function(specks) specks:SetStream(name) end) end
            for name in pairs(cast.bursts) do Fly(name, function(specks) specks:Burst(name) end) end
            for name in pairs(cast.waves) do Fly(name, function(specks) specks:Burst(name) end) end
            return table.concat(problems, "; ")
        `);
        assert.equal(result, '');
    });
}

test('the hourglass breaks whole: no speck of it is left out because there are too many', async () => {
    const [alive, expected] = (await run(`
        local specks = Create("sand")
        specks:SetStream("drift")
        for _ = 1, 40 do specks:Update(0.05) end
        local before = #specks.alive
        specks:Burst("blast")
        return (#specks.alive - before) .. " " .. 150 + 46 + 18 + 3 * 72
    `)).split(' ');
    assert.equal(alive, expected);
});

test('the sand that falls stays on the ground', async () => {
    const lowest = await run(`
        local specks, lowest = Create("sand"), 0
        specks:SetStream("crumble")
        for _ = 1, 40 do
            specks:Update(0.05)
            for _, speck in ipairs(specks.alive) do lowest = math.min(lowest, speck.y) end
        end
        return lowest
    `);
    assert.equal(lowest, 0);
});

test('what goes round the pet is behind it half of the way', async () => {
    const [behind, all] = (await run(`
        local specks, behind, all = Create("sand"), 0, 0
        specks:SetStream("haze")
        for _ = 1, 100 do
            specks:Update(0.05)
            for _, speck in ipairs(specks.alive) do
                local layer = speck.dots[1].layer
                assert(layer == (speck.dots[1].drawnIn or "OVERLAY"), "it is drawn in another layer")
                behind, all = behind + (layer == "BORDER" and 1 or 0), all + 1
            end
        end
        return behind .. " " .. all
    `)).split(' ').map(Number);
    assert.ok(all > 1000 && Math.abs(behind / all - 0.5) < 0.1, `${behind} of ${all}`);
});

test('the fire comes out of the mouth, where it looks, and goes out from pale to brown', async () => {
    const [aside, tints] = (await run(`
        local specks, tints, nearest = Create("sand"), {}, math.huge
        specks:SetMouth(20, 40, 0)
        specks:SetStream("fire")
        local function GetFlame() for _, speck in ipairs(specks.alive) do if speck.isFlame then return speck end end end
        repeat specks:Update(0.01) until GetFlame()
        local flame = GetFlame()
        specks:SetStream(nil)
        while flame.age < flame.life do
            nearest = math.min(nearest, flame.x)
            local tint = flame.dots[1] and flame.dots[1].tint
            if tint and tint ~= tints[#tints] then tints[#tints + 1] = tint end
            specks:Update(0.01)
        end
        return nearest .. " " .. table.concat(tints, ";")
    `)).split(' ');
    assert.ok(Number(aside) > 10, `it is born at ${aside}`);
    const reds = tints.split(';').map((tint) => Number(tint.split(',')[0]));
    assert.ok(reds.length >= 4, tints);
    assert.equal(reds.at(-1), 0.69);
});

test('the whirlwind stands up from the ground, and the ground is the first that it leaves', async () => {
    const [low, standing, whole, leaving, left] = (await run(`
        local wind = ns.PetSandWind.Create(frame, GetPixel)
        wind:Load()
        local function GetEdges(grown, gone)
            wind:Show(1, grown, gone)
            local lowest, highest = 99, 0
            for _, grain in ipairs(wind.grains) do
                if grain.isShown then
                    lowest, highest = math.min(lowest, grain.band), math.max(highest, grain.band)
                end
            end
            return lowest .. "-" .. highest
        end
        local edges = { GetEdges(0.1, 0), GetEdges(0.5, 0), GetEdges(1, 0), GetEdges(1, 0.5) }
        wind:Hide()
        edges[5] = CountShown()
        return table.concat(edges, " ")
    `)).split(' ');
    assert.deepEqual([low, standing, whole, leaving, left], ['0-0', '0-4', '0-9', '5-9', '0']);
});
