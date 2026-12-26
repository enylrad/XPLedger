// Runs the tests of tests/*_test.lua in Lua 5.1, the version of the game, compiled to WebAssembly.
//
// The addon is loaded in the order of the TOC, without UI/: that part only runs inside the client.
import assert from 'node:assert/strict';
import { describe, test } from 'node:test';
import { Lua } from 'wasmoon-lua5.1';
import { TOC_FILE, listFiles, readText } from '../tools/checks/lib.mjs';

const TEST_FOLDER = 'tests';
const TEST_SUFFIX = '_test.lua';

/** The flavors of the game every test runs as. tests/game.lua says how each one answers. */
const FLAVORS = ['Retail', 'Forever'];

const addonFiles = readText(TOC_FILE)
    .split(/\r?\n/)
    .map((line) => line.trim().replaceAll('\\', '/'))
    .filter((path) => path.endsWith('.lua') && !path.startsWith('#') && !path.startsWith('UI/'));

/** Opens a test file in a Lua of its own, as a flavor of the game, and hands it to `use`. */
async function withTestFile(path, flavor, use) {
    const lua = await Lua.create();
    try {
        lua.ctx.readSource = readText;
        lua.ctx.addonFiles = addonFiles.join('\n');
        lua.ctx.testFile = path;
        lua.ctx.testFlavor = flavor;
        await lua.doString(`
            local read, files, path, flavor = readSource, addonFiles, testFile, testFlavor
            readSource, addonFiles, testFile, testFlavor = nil, nil, nil, nil
            local runner = assert(loadstring(read("tests/suite.lua"), "@tests/suite.lua"))(read, files, flavor)
            testNames, runTest = runner.open(path), runner.run
        `);
        const { testNames, runTest } = lua.ctx;
        return await use(testNames.split('\n').filter(Boolean), runTest);
    } finally {
        lua.global.close();
    }
}

const testFiles = listFiles(TEST_FOLDER, TEST_SUFFIX);
assert.ok(testFiles.length > 0, `there is no test file in ${TEST_FOLDER}.`);

for (const flavor of FLAVORS) {
    for (const path of testFiles) {
        const names = await withTestFile(path, flavor, (testNames) => testNames);
        assert.ok(names.length > 0, `${path} declares no test.`);
        describe(`${flavor}: ${path}`, () => {
            names.forEach((name, index) => {
                test(name, () =>
                    withTestFile(path, flavor, (_, runTest) => {
                        const problem = runTest(index + 1);
                        if (problem) {
                            // Only the trace of Lua says where it failed.
                            const failure = new Error(problem);
                            failure.stack = problem;
                            throw failure;
                        }
                    }),
                );
            });
        });
    }
}
