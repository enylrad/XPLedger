// Starts the whole addon in a made-up client, in every flavor and style.
import assert from 'node:assert/strict';
import { describe, test } from 'node:test';
import { readText } from '../../tools/checks/lib.mjs';
import { FLAVORS, VISITS, walk } from './walk.mjs';

/** What the addon asked of the game in one step of the walk. */
function callsIn(calls, step) {
    const start = calls.indexOf(`## ${step}`);
    assert.notEqual(start, -1, `the walk has no step "${step}"`);
    const end = calls.findIndex((call, position) => position > start && call.startsWith('## '));
    return calls.slice(start + 1, end);
}

for (const flavor of FLAVORS) {
    for (const visit of VISITS) {
        const { calls, errors } = await walk(flavor, visit);

        describe(`${flavor}: ${visit}`, () => {
            test('nothing fails', () => {
                assert.equal(errors, '');
            });

            test('the options and the window show what is in them', () => {
                const says = (step, text) => callsIn(calls, step).some((call) => call.endsWith(`:SetText ${text}`));
                assert.ok(says('/xpl options', 'Share my progress with friends'));
                assert.ok(says('/xpl ', 'Overview'));
            });

            test('only the first login asks if the player wants a pet', () => {
                const isAsked = callsIn(calls, 'login').some((call) => call.includes('XPLEDGER_PET_INTRO'));
                assert.equal(isAsked, visit === 'first login');
            });
        });
    }
}

test('an error in the interface is noticed', async () => {
    const faulty = 'UI/Launcher.lua';
    const { errors } = await walk(FLAVORS[0], VISITS[0], (path) => {
        const failing = `\nlocal _, addon = ...\nfunction addon.Launcher:OnLogin() error("on purpose") end`;
        return path === faulty ? readText(path) + failing : readText(path);
    });
    assert.match(errors, /on purpose/);
});

test('the same code always makes the same calls', async () => {
    const [first, second] = [await walk(FLAVORS[0], VISITS[0]), await walk(FLAVORS[0], VISITS[0])];
    assert.deepEqual(first.calls, second.calls);
});
