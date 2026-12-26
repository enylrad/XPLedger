// Walks through the whole addon in a made-up client, in every flavor and style, and looks at what the player is told.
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
        const onScreen = (step) => callsIn(calls, step).filter((call) => call.startsWith('RaidNotice_AddMessage'));
        const petSays = (step) =>
            callsIn(calls, step).flatMap((call) => /^XPLedgerPet.*:SetText (.+)/.exec(call)?.[1] ?? []);

        describe(`${flavor}: ${visit}`, () => {
            test('nothing fails', () => {
                assert.equal(errors, '');
            });

            test('the options and the window show what is in them', () => {
                const says = (text) => calls.some((call) => call.endsWith(`:SetText ${text}`));
                assert.ok(says('Share my progress with friends'));
                assert.ok(says('Overview'));
            });

            test('only the first login asks if the player wants a pet', () => {
                const isAsked = callsIn(calls, 'login').some((call) => call.includes('XPLEDGER_PET_INTRO'));
                assert.equal(isAsked, visit === 'first login');
            });

            test('a goal that is reached shows on the screen, with its sound', () => {
                const told = callsIn(calls, 'experience');
                const alert = told.findIndex((call) => call.includes('RaidWarningFrame Session goal reached: 300 XP'));
                assert.notEqual(alert, -1);
                assert.equal(told[alert + 1], 'PlaySound RAID_WARNING');
            });

            test('the pet tells about a friend, and the screen does when the pet is hidden', () => {
                const withPet = callsIn(calls, 'friend, with the pet');
                assert.ok(withPet.some((call) => /^XPLedgerPet.*:SetText .*Friend/.test(call)));
                assert.deepEqual(onScreen('friend, with the pet'), []);
                const [death, level] = onScreen('friend, without the pet');
                assert.match(death, /Friend.*\|r just died \(5 deaths\)/);
                assert.match(level, /Friend.*\|r reached level 22/);
            });

            // On the first login the pet is still going through its demo, which says the name of each state.
            test('the pet talks in the language of the addon, or in its own', { skip: visit === 'first login' }, () => {
                const checkLanguage = (step, locale) => {
                    const phrases = readText(`Locales/PetPhrases_${locale}.lua`);
                    const said = petSays(step);
                    assert.notEqual(said.length, 0);
                    assert.deepEqual(said.filter((line) => !phrases.includes(`"${line}"`)), []);
                };
                checkLanguage('the pet, in the language of the addon', 'esES');
                checkLanguage('the pet, in a language of its own', 'enUS');
            });

            test('a click on the pet opens or closes the window when the player asks for that', () => {
                const done = callsIn(calls, 'the pet, with the window on a click');
                assert.equal(done.filter((call) => call.startsWith('XPLedgerMainPanel:SetShown')).length, 1);
            });

            test('a command does the same by its other name, and an unknown one tells which there are', () => {
                const told = (step) => callsIn(calls, step).filter((call) => call.startsWith('chat '));
                const opened = (step) => callsIn(calls, step).filter((call) => call.startsWith('OpenToCategory'));
                assert.notEqual(told('/xpl friends').length, 0);
                assert.deepEqual(told('/xpl amigos'), told('/xpl friends'));
                assert.notEqual(opened('/xpl options').length, 0);
                assert.deepEqual(opened('/xpl config'), opened('/xpl options'));
                assert.notEqual(told('/xpl help').length, 0);
                assert.deepEqual(told('/xpl not a command'), told('/xpl help'));
            });

            // The template of the game that moves the other sliders is not here to turn them.
            const isOwnSlider = visit.includes('Classic') || visit.includes('Minimal');
            test('the wheel moves a slider to the end of its range, and saves it', { skip: !isOwnSlider }, () => {
                const valuesOf = (label, list) => {
                    // Two sliders say "Size": the last one is the pet's.
                    const holder = calls.findLast((call) => call.endsWith(`:SetText ${label}`)).split('FontString')[0];
                    const ownCalls = list.filter((call) => call.startsWith(holder));
                    return ownCalls.flatMap((call) => /:SetText (\d[\d.]*)/.exec(call)?.[1] ?? []).map(Number);
                };
                const moved = callsIn(calls, '/xpl options');
                const reopened = calls.slice(calls.lastIndexOf('## /xpl options'));
                assert.equal(Math.min(...valuesOf('Rate window', moved)), 5);
                assert.equal(valuesOf('Rate window', moved).at(-1), 40);
                assert.equal(valuesOf('Rate window', reopened)[0], 40);
                assert.equal(valuesOf('Size', moved).at(-1), 4);
            });

            test('the export opens with the levels of the character', () => {
                const exported = callsIn(calls, '/xpl export');
                assert.ok(exported.some((call) => /:SetText Levels of Tester.* \(CSV\)$/.test(call)));
                assert.ok(exported.some((call) => call.includes(':SetText level,played_seconds')));
            });

            test('the summary of the last session has the colors of the style', { skip: visit === 'first login' }, () => {
                const summary = callsIn(calls, 'login').find((call) => call.includes('Last session'));
                assert.match(summary, /\|cff[0-9a-f]{6}\(-25% vs previous\)\|r/);
            });
        });
    }
}

test('an error in the interface is noticed', async () => {
    const faulty = 'UI/Notices.lua';
    const { errors } = await walk(FLAVORS[0], VISITS[0], (path) => {
        const failing = '\nns:RegisterMessage(ns.MESSAGES.ALERT, function() error("on purpose") end)';
        return path === faulty ? readText(path) + failing : readText(path);
    });
    assert.match(errors, /on purpose/);
});

test('the same code always makes the same calls', async () => {
    const [first, second] = [await walk(FLAVORS[0], VISITS[0]), await walk(FLAVORS[0], VISITS[0])];
    assert.deepEqual(first.calls, second.calls);
});
