// Runs tests/ui/walk.lua in Lua 5.1: the whole addon, with its interface, in a made-up client.
import { Lua } from 'wasmoon-lua5.1';
import { TOC_FILE, readText } from '../../tools/checks/lib.mjs';

/** The flavors of the game, as tests/game.lua names them. */
export const FLAVORS = ['Retail', 'Forever'];

/** The ways to go in, as tests/ui/walk.lua names them. */
export const VISITS = ['Blizzard style', 'Blizzard style of Classic', 'Minimal style', 'first login'];

// What Libs/embeds.xml loads, in its order.
const LIBRARIES = [
    'Libs/LibStub/LibStub.lua',
    'Libs/CallbackHandler-1.0/CallbackHandler-1.0.lua',
    'Libs/LibDataBroker-1.1/LibDataBroker-1.1.lua',
];

/**
 * Walks through the addon and returns the calls it made to the interface and its errors.
 * `readAddon` gives the text of a file of the addon: another one walks through another version of it.
 */
export async function walk(flavor, visit, readAddon = readText) {
    const listed = readAddon(TOC_FILE)
        .split(/\r?\n/)
        .map((line) => line.trim().replaceAll('\\', '/'))
        .filter((path) => /\.(lua|xml)$/.test(path) && !/^(#|Libs\/)/.test(path));
    const lua = await Lua.create();
    try {
        lua.ctx.arguments = { readAddon, readTests: readText, files: [...LIBRARIES, ...listed].join('\n'), flavor, visit };
        await lua.doString(`
            local given = arguments
            arguments = nil
            local source = given.readTests("tests/ui/walk.lua")
            local run = assert(loadstring(source, "@tests/ui/walk.lua"))
            calls, errors = run(given.readAddon, given.readTests, given.files, given.flavor, given.visit)
        `);
        return { calls: lua.ctx.calls.split('\n'), errors: lua.ctx.errors };
    } finally {
        lua.global.close();
    }
}
