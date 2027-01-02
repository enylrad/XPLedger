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
    return calls.slice(start + 1, end === -1 ? calls.length : end);
}

const BAR = 'LevelkinBar';
const BUBBLE = 'LevelkinPet/Frame2'; // where the pet says things
const PET = 'LevelkinPet/Texture1'; // its drawing
const SHADOW = 'LevelkinPet/Texture2'; // on the ground, under it

/** The sheets that the pet takes its drawings from, one after another. */
const sheetsIn = (calls) => calls
    .filter((call) => call.startsWith(`${PET}:SetTexture `))
    .map((call) => call.match(/(\w+) nil nil NEAREST$/)?.[1]);

/** What a notice is asked in one step of the walk: what it says, and where it is, shown or hidden. */
function noticesIn(calls, step) {
    return callsIn(calls, step).flatMap((call) => {
        return /^UIParent\/(Button\d+(?:\/FontString\d+)?:(?:SetText .*|SetPoint TOP .*|Show|Hide))$/.exec(call)?.[1] ?? [];
    });
}

/** What the page of the options says in one step of the walk, which opens it with a command: a line for each option. */
function optionsIn(calls, step) {
    const opened = calls.slice(calls.indexOf(`## ${step}`));
    return callsIn(opened, '/xpl options').flatMap((call) => /^option (.+)/.exec(call)?.[1] ?? []);
}

/** The page of the pet as it is in a new character, but for the pet, which can be on the screen. */
const defaultPetOptions = ({ hasPet }) => [
    '# Appearance',
    `Show pet | ${hasPet ? 'yes' : 'no'}`,
    'Companion | Murloc hatchling',
    'LevelkinPetPreviewTemplate | [drawing]',
    'Size | 2x',
    'Also show at the level cap | yes',
    'Play animations | [Play]',
    '# What it says',
    'Language of its messages | Same as the addon',
    'Unfiltered Nihil | no (dimmed)',
    'Say how often you have died | yes',
    'Cheer me on now and then | no',
    '- Every | 5 min (dimmed)',
    'Try a message | [Try]',
];

/** The pages of the options as they are in a new character, but for what the player chose to share and the pet. */
function defaultOptions({ isSharing, hasPet }) {
    const whenSharing = isSharing ? '' : ' (dimmed)';
    return [
        '# General · ?',
        'Language | Automatic (game language)',
        'Interface style | Blizzard (game style)',
        'Rate window | 15 min',
        'Idle threshold | 5 min',
        'Read /played silently | yes',
        '# Bar',
        'Show bar | yes',
        'Lock position | no',
        'Save position per character | no',
        'Scale | 100%',
        'Opacity | 100%',
        'Reset position | [Reset]',
        '# On level up',
        'Summary in the chat | yes',
        'Summary on screen | yes',
        '- Portrait | yes',
        '- Stats gained | yes',
        '- New abilities | yes',
        '- Recommended zones | yes',
        '- Size | 100%',
        '# Goals and alerts',
        'Alert when rested runs out | yes',
        'Alert when a goal is reached | yes',
        'Print a milestone every 10 levels | yes',
        'Sound with the alerts | yes',
        'Sum up the last session | yes',
        '# Friends ranking',
        `Share my progress | ${isSharing ? 'yes' : 'no'}`,
        `- Tell me when a friend dies | yes${whenSharing}`,
        `- Tell me if a friend levels up | yes${whenSharing}`,
        `- Friends sharing: ${isSharing ? 1 : 0} | [Open Friends]${whenSharing}`,
        ...defaultPetOptions({ hasPet }),
        '# What it takes',
        'LevelkinDataSizesTemplate | [drawing]',
        '# Export and import',
        'What to export | All characters and the options',
        'Copy it as text | [Export]',
        'Bring in a text | [Import]',
        '# Delete',
        'Reset this character | [Reset]',
        '# Find a fault',
        'Keep a debug log | no',
    ];
}

/** What the pet said in one step of the walk. */
function petSaysIn(calls, step) {
    return callsIn(calls, step).flatMap((call) => (call.startsWith(BUBBLE) ? (/:SetText (.+)/.exec(call)?.[1] ?? []) : []));
}

/** The usual lines of the pets in a language, and the ones of the voice without a filter, which the file has last. */
function readVoices(locale) {
    const [usual, unfiltered] = readText(`Locales/PetPhrases_${locale}.lua`).split('void_harsh = {');
    return { usual, unfiltered };
}

/** The lines of a pet in English for a moment: a key of its events or of its cheers. */
function readLines(species, key) {
    const voice = readVoices('enUS').usual.split(`\n    ${species} = {`)[1];
    return voice.split(`\n            ${key} = {`)[1].split('\n            },')[0];
}

/** The pet talks, and every line it says is one of these. */
function assertSays(said, phrases) {
    assert.notEqual(said.length, 0);
    assert.deepEqual(said.filter((line) => !phrases.includes(`"${line}"`)), []);
}

test('a pet without a filter says the usual line for one it lacks, and the English one if there is none', async () => {
    const sayWithout = async (voices) => {
        const { calls, errors } = await walk(FLAVORS[0], VISITS[0], (path) => {
            const removals = voices.map((voice) => {
                const lines = `ns.PetPhrases.esES.${voice}`;
                return `\n${lines}.cheer, ${lines}.events.poke = {}, nil`;
            });
            return readText(path) + (path === 'Locales/PetPhrases_esES.lua' ? removals.join('') : '');
        });
        assert.equal(errors, '');
        return petSaysIn(calls, 'the pet, without a filter');
    };
    assertSays(await sayWithout(['void_harsh']), readVoices('esES').usual);
    assertSays(await sayWithout(['void_harsh', 'void']), readVoices('enUS').usual);
});

for (const flavor of FLAVORS) {
    for (const visit of VISITS) {
        const { calls, errors } = await walk(flavor, visit);
        const onScreen = (step) => noticesIn(calls, step).flatMap((call) => /:SetText (.*)/.exec(call)?.[1] ?? []);

        const isFlat = visit.includes('Classic') || visit.includes('Minimal'); // without the tabs of the game

        describe(`${flavor}: ${visit}`, () => {
            test('nothing fails', () => {
                assert.equal(errors, '');
            });

            test('the window shows what is in it', () => {
                assert.ok(calls.some((call) => call.endsWith(':SetText Overview')));
            });

            test('the page of the options has each one with its value, and the defaults bring them back', () => {
                const withoutCharacters = (lines) => lines.filter((line) => !line.startsWith('Characters tracked: '));
                const before = optionsIn(calls, 'the options, as they were');
                assert.equal(before.length, defaultOptions({ isSharing: true, hasPet: true }).length + 1);
                if (!visit.includes('Minimal')) {
                    assert.deepEqual(withoutCharacters(before), defaultOptions({ isSharing: true, hasPet: true }));
                }
                const after = optionsIn(calls, 'the options, by default');
                assert.deepEqual(withoutCharacters(after), defaultOptions({ isSharing: false, hasPet: false }));
            });

            test('every option changes, and the ones that depend on another are dimmed when it is off', () => {
                const before = optionsIn(calls, 'the options, as they were');
                const after = optionsIn(calls, 'the options, changed');
                const same = after.filter((line, i) => line === before[i]);
                // What the pet says now and then is the only one that was off, so its line is not dimmed any more, unless
                // the pet is now the one without words.
                const isKitten = after.includes('Companion | Purragon (kitten)');
                const [dimmed, working] = isKitten ? [['- Every | 5 min (dimmed)'], []] : [[], ['- Every | 5 min']];
                assert.deepEqual(same.filter((line) => !line.startsWith('#') && !line.includes('| [')), dimmed);
                const inside = after.filter((line) => line.startsWith('- '));
                assert.deepEqual(inside.filter((line) => !line.endsWith(' (dimmed)')), working);
                const opened = callsIn(calls, 'a dimmed button').filter((call) => call.endsWith('MainPanel:Show'));
                assert.deepEqual(opened, []);
            });

            test('the help of an option begins with the whole of a short name', () => {
                const shown = callsIn(calls, '/xpl options');
                const helpOf = (name) => shown[shown.findIndex((call) => call.startsWith(`option ${name} |`)) + 1];
                const splash = helpOf('Summary on screen');
                assert.ok(splash.startsWith('help Level up summary on screen.'));
                assert.equal(splash.includes('WoW Forever'), flavor !== 'Forever');
                assert.match(helpOf('Share my progress'), /^help Share my progress with friends\.\\n\\nTurning it on/);
            });

            test('the page on the screen follows what changes out of it, and is told of nothing else', () => {
                const told = (list, step) => callsIn(list, step).filter((call) => call.startsWith('Settings.NotifyUpdate'));
                const opened = calls.slice(calls.indexOf('## a change out of the options'));
                assert.deepEqual(told(opened, '/xpl lock'), ['Settings.NotifyUpdate Levelkin_bar.locked']);
                assert.deepEqual(told(calls, 'the options, one by one'), []);
                const counted = callsIn(calls, 'a friend, with the options open');
                assert.ok(counted.includes('Settings.SetText Friends sharing: 1'));
            });

            if (visit.includes('Minimal')) {
                test('Nihil turns into its rage form when it is clicked too much, and comes back', () => {
                    const shown = callsIn(calls, 'the pet');
                    const sheet = shown.find((call) => call.includes('VoidRage'));
                    assert.ok(sheet, 'the sheet of the rage form is not loaded');
                    const giant = sheet.slice(0, sheet.indexOf(':SetTexture'));
                    const turns = [`${PET}:SetShown false`, `${giant}:Show`, `${giant}:Hide`, `${PET}:SetShown true`];
                    const played = shown.filter((call) => turns.includes(call));
                    assert.deepEqual(played.filter((call, i) => played.indexOf(call) === i), turns);
                    assert.deepEqual(played.slice(-2), turns.slice(-2));
                });

                test('the pet walks, runs, rides, swims, dives and gasps with the player, and does not jump off its mount', () => {
                    const rowsOf = (step) => callsIn(calls, step)
                        .filter((call) => call.startsWith(`${PET}:SetTexCoord`))
                        .map((call) => Number(call.split(' ')[3]) * 32);
                    const [idle, walk, ride, swim, dive, gasp] = [0, 25, 26, 4, 29, 27]; // rows of the sheet
                    // It looks at the player some times each second, so it is idle for a moment.
                    const shown = rowsOf('the pet, on the way');
                    assert.deepEqual(shown.filter((row, i) => row !== shown[i - 1]), [idle, walk, ride, swim, dive, gasp]);
                    assert.equal(rowsOf('the pet, at its place').at(-1), idle);
                });

                test('Nihil leaves a trail of the Void behind it only when it runs', () => {
                    const isTrail = (call) => call.endsWith(':SetDrawLayer BACKGROUND');
                    assert.ok(callsIn(calls, 'the pet, on the way').filter(isTrail).length > 20);
                    assert.ok(!callsIn(calls, 'the pet, in the air').some(isTrail));
                });

                test('Nihil sinks into its rift in stealth, in a cloud of smoke and without a shadow', () => {
                    const hidden = callsIn(calls, 'the pet, in stealth');
                    const shown = callsIn(calls, 'the pet, out of stealth');
                    assert.deepEqual(sheetsIn(hidden), ['VoidHide']);
                    assert.deepEqual(sheetsIn(shown), ['Void']);
                    const rows = hidden.slice(hidden.findIndex((call) => call.includes('VoidHide')))
                        .filter((call) => call.startsWith(`${PET}:SetTexCoord`))
                        .map((call) => Number(call.split(' ')[3]) * 2);
                    assert.deepEqual(rows.filter((row, i) => row !== rows[i - 1]), [0, 1], 'on the way, and still');
                    const smokeIn = (list) => list.filter((call) => call.endsWith(':SetVertexColor 0.85 0.81 0.68 1')).length;
                    assert.deepEqual([smokeIn(hidden), smokeIn(shown)], [16, 16]);
                    const shadowIn = (list) => list.filter((call) => call.startsWith(`${SHADOW}:SetShown`)).at(-1);
                    assert.deepEqual([shadowIn(hidden), shadowIn(shown)], [`${SHADOW}:SetShown false`, `${SHADOW}:SetShown true`]);
                });

                test('Nihil leaves a wake behind its rift when the stealth is fast, and no smoke, as it was hidden', () => {
                    const shown = callsIn(calls, 'the pet, in stealth and fast');
                    assert.deepEqual(sheetsIn(shown), ['VoidDash', 'VoidHide']);
                    assert.ok(shown.filter((call) => call.endsWith(':SetDrawLayer BACKGROUND')).length > 40);
                    assert.ok(!shown.some((call) => call.endsWith(':SetVertexColor 0.85 0.81 0.68 1')), 'smoke');
                    const dashing = shown.slice(0, shown.findIndex((call) => call.includes('VoidHide')));
                    // Each drawing is shown twice. There would be 12 in a second without the speed, and there are 20 with it.
                    const drawings = dashing.filter((call) => call.startsWith(`${PET}:SetTexCoord`)).length / 2;
                    assert.ok(drawings > 15 && drawings <= 20, `${drawings} drawings in a second`);
                });

                test('Nihil jumps out of its rift in stealth and dives into it again, splashing and without smoke', () => {
                    const shown = callsIn(calls, 'the pet, jumping in stealth');
                    assert.deepEqual(sheetsIn(shown), ['VoidLeap', 'VoidHide']);
                    const colors = ['0.36 0.2 0.66', '0.48 0.31 0.82', '0.65 0.48 0.94', '0.5 0.91 1'];
                    const isVoid = (call) => colors.some((color) => call.endsWith(`:SetVertexColor ${color} 1`));
                    assert.equal(shown.filter(isVoid).length, 16 + 18, 'on the way out, and on the way in');
                    assert.ok(!shown.some((call) => call.endsWith(':SetVertexColor 0.85 0.81 0.68 1')), 'smoke or dust');
                    // The rift stays on the ground, so the whole drawing does not go up.
                    const heights = shown.filter((call) => call.startsWith(`${PET}:SetPoint TOPLEFT`))
                        .map((call) => Number(call.split(' ').at(-1)));
                    assert.ok(heights.every((height) => height === 0), heights.join());
                });

                test('the pet goes up with the player and comes down again, and its shadow stays on the ground', () => {
                    const shown = callsIn(calls, 'the pet, in the air');
                    const rows = shown.filter((call) => call.startsWith(`${PET}:SetTexCoord`))
                        .map((call) => Number(call.split(' ')[3]) * 32);
                    assert.ok(rows.includes(21), 'the drawing of the jump');
                    const heights = shown.filter((call) => call.startsWith(`${PET}:SetPoint TOPLEFT`))
                        .map((call) => Number(call.split(' ').at(-1)));
                    // Nihil is never on the ground, but it floats much lower than it jumps.
                    assert.ok(heights.at(-1) < Math.max(...heights) / 2, `${heights.at(-1)} of ${Math.max(...heights)}`);
                    assert.ok(!shown.some((call) => call.startsWith(`${SHADOW}:SetPoint`)), 'the shadow moves');
                    const sizes = shown.filter((call) => call.startsWith(`${SHADOW}:SetSize`))
                        .map((call) => Number(call.split(' ')[1]));
                    assert.ok(Math.min(...sizes) < sizes.at(-1), 'the shadow is smaller in the air');
                });

                test('the pet casts no shadow in the water', () => {
                    const shadow = callsIn(calls, 'the pet, on the way')
                        .filter((call) => call.startsWith(`${SHADOW}:SetShown`));
                    assert.equal(shadow[0], `${SHADOW}:SetShown true`);
                    assert.equal(shadow.at(-1), `${SHADOW}:SetShown false`);
                });

                test('the pet celebrates a boss only when it is beaten', () => {
                    const isBoss = (call) => call.startsWith(`${PET}:SetTexCoord`) && Number(call.split(' ')[3]) * 32 === 28;
                    assert.ok(!callsIn(calls, 'the pet, against a boss').some(isBoss));
                    assert.ok(callsIn(calls, 'the pet, with a boss beaten').some(isBoss));
                });

                test('Nihil says sorry with a gesture of its own when it comes back from its rage form', () => {
                    const shown = callsIn(calls, 'the pet');
                    const top = 24 / 32; // the row of the gesture in the sheet
                    const isGesture = (call) => call.startsWith(`${PET}:SetTexCoord`) && call.split(' ')[3] === `${top}`;
                    const back = shown.lastIndexOf(`${PET}:SetShown true`);
                    const first = shown.findIndex(isGesture);
                    assert.ok(back !== -1 && first > back, `it comes back at ${back}, and the gesture starts at ${first}`);
                    const speech = shown.findIndex((call, i) => i > first && /^LevelkinPet\/.*:SetText ./.test(call));
                    assert.ok(speech > first, 'it says nothing');
                });

                test('the Void flies around the rage form, and nothing of it is left at the end', () => {
                    const isShown = new Map();
                    callsIn(calls, 'the pet').forEach((call) => {
                        const [, texture, what] = /^(LevelkinPet\/Texture\d+):(Show|Hide|SetShown \w+)$/.exec(call) ?? [];
                        if (texture && texture !== PET && texture !== SHADOW) {
                            isShown.set(texture, what === 'Show' || what === 'SetShown true');
                        }
                    });
                    assert.ok(isShown.size > 200, `only ${isShown.size} textures`);
                    assert.deepEqual([...isShown].filter(([, shown]) => shown), []);
                });

                test('the burst opens behind the rage form, and goes away before it does', () => {
                    const shown = callsIn(calls, 'the pet');
                    const sheet = shown.find((call) => call.includes('VoidBurst'));
                    assert.ok(sheet, 'the sheet of the burst is not loaded');
                    const burst = sheet.slice(0, sheet.indexOf(':SetTexture'));
                    const giant = shown.find((call) => call.includes('VoidRage')).split(':')[0];
                    const last = shown.lastIndexOf(`${burst}:Show`);
                    assert.notEqual(last, -1, 'the burst is not shown');
                    assert.ok(shown.indexOf(`${burst}:Hide`, last) < shown.lastIndexOf(`${giant}:Show`));
                    assert.ok(calls.includes('LevelkinPet:CreateTexture nil BACKGROUND'));
                });
            }

            test('the preview of the pet goes through its states, with the species that is chosen', () => {
                const waited = callsIn(calls, 'the preview of the pet');
                const states = waited.flatMap((call) => /^UIParent\/.+:SetText (Partying!|Fighting!)$/.exec(call)?.[1] ?? []);
                assert.deepEqual(states, ['Partying!', 'Fighting!']);
                const changed = callsIn(calls, 'the preview of another pet');
                const isPreview = (call) => call.startsWith('UIParent/') && /:SetTexture .*Void /.test(call);
                assert.ok(changed.some(isPreview), changed.join('\n'));
            });

            test('the voice without a filter is for the pet that has one, and says who it was made for', () => {
                const lineOf = (step) => optionsIn(calls, step).find((line) => line.startsWith('Unfiltered Nihil'));
                assert.equal(lineOf('the options, by default'), 'Unfiltered Nihil | no (dimmed)');
                assert.equal(lineOf('the options, with another pet'), 'Unfiltered Nihil | no');
                const helpIn = (step) => {
                    const shown = callsIn(calls.slice(calls.indexOf(`## ${step}`)), '/xpl options');
                    return shown[shown.findIndex((call) => call.startsWith('option Unfiltered Nihil')) + 1];
                };
                assert.ok(!helpIn('the options, by default').includes('Made for'));
                assert.match(helpIn('the options, with another pet'), /Only for Nihil\.\\n\\n\|cff\w{6}Made for .+\|r \|T/);
            });

            test('the buttons of the pet do what they say, and the time between two cheers is the chosen one', () => {
                const pressed = callsIn(calls, 'the buttons of the pet');
                assert.ok(pressed.some((call) => call.includes('Show the pet first')));
                assert.notEqual(petSaysIn(calls, 'the buttons of the pet').length, 0);
                assert.notEqual(petSaysIn(calls, 'the animations of the pet').length, 0);
                assert.ok(optionsIn(calls, 'how often the pet cheers').includes('- Every | 20 s'));
            });

            test('the options of what the pet says are for the ones with words', () => {
                const lines = optionsIn(calls, 'the options, with a pet without words');
                assert.deepEqual(lines.slice(lines.indexOf('# What it says') + 1, lines.indexOf('# What it takes')), [
                    'Language of its messages | Same as the addon', // its name is in it
                    'Unfiltered Nihil | no (dimmed)',
                    'Say how often you have died | yes (dimmed)',
                    'Cheer me on now and then | yes (dimmed)',
                    '- Every | 20 s (dimmed)',
                    'Try a message | [Try] (dimmed)',
                ]);
            });

            test('a change of language offers to reload, until the page has the chosen one', () => {
                const windows = (step) => callsIn(calls, step).filter((call) => /^(StaticPopup_|ReloadUI)/.test(call));
                const [offered] = windows('the options, in another language');
                assert.match(offered, /^StaticPopup_Show LEVELKIN_RELOAD Levelkin ya habla este idioma\./);
                assert.deepEqual(windows('the options, in the language of before'), ['StaticPopup_Hide LEVELKIN_RELOAD']);
                assert.ok(windows('the options, reloaded').includes('ReloadUI'));
            });

            test('the window has the leather of Forever only where the game has it', () => {
                const hasLeather = calls.some((call) => call.endsWith(':SetAtlas UI-Character-Info-General-BG'));
                assert.equal(hasLeather, flavor === 'Forever' && ['Blizzard style', 'first login'].includes(visit));
            });

            test('every view of the window opens and has something to show', () => {
                const steps = {
                    'ORIGIN, SOURCES': 'By source',
                    'ORIGIN, ZONES': 'Zone',
                    'ORIGIN, PREY': 'Creature',
                    'ORIGIN, RUNS': 'Instance',
                    'STATS, FIGURES': 'Combat and quests',
                    'STATS, WHEN': 'By weekday',
                    'STATS, RECORDS': 'Account records',
                    'CHARACTERS, FRIENDS': 'Sort by',
                };
                for (const [step, text] of Object.entries(steps)) {
                    assert.ok(callsIn(calls, `open ${step}`).some((call) => call.endsWith(`:SetText ${text}`)), `${step}: ${text}`);
                }
            });

            test('the best day and the best hour stand out in their graphs', () => {
                const colors = { 'Blizzard style': '1 0.82 0 1', 'Minimal style': '0.31 0.76 0.97 1' };
                if (colors[visit]) {
                    const painted = callsIn(calls, 'open STATS, WHEN').filter((call) => call.endsWith(`:SetVertexColor ${colors[visit]}`));
                    assert.equal(painted.length, 2);
                }
            });

            test('the records show the goals, how far they are and who holds each record', () => {
                const told = callsIn(calls, 'open STATS, RECORDS');
                const textsBeside = (text) => {
                    const box = told.find((call) => call.endsWith(`:SetText ${text}`)).split('/FontString')[0];
                    return told.flatMap((call) => (call.startsWith(`${box}/FontString`) && call.includes(':SetText ') ? [call.split(':SetText ')[1]] : []));
                };
                assert.ok(textsBeside('Reach level 12').includes('reached'));
                assert.ok(textsBeside('Session: 300 XP').includes('3,360 so far'));
                assert.ok(textsBeside('Biggest gain').some((text) => text.includes('Tester')));
            });

            test('the tabs are at the side, with their icons, only where the window has the leather', () => {
                const tabs = calls.filter((call) => call.endsWith(' LargeSideTabButtonTemplate'));
                const isAtTheSide = flavor === 'Forever' && ['Blizzard style', 'first login'].includes(visit);
                assert.equal(tabs.length, isAtTheSide ? 5 : 0);
            });

            // What the button that closes the welcome says at the end of a step.
            const startOf = (step) => callsIn(calls, step).findLast((call) => /^LevelkinWelcome\/.*:SetText (Choose one|Start with)/.test(call));
            test('only the first login opens the welcome, where nothing is chosen yet', () => {
                const shown = callsIn(calls, 'login').filter((call) => call.startsWith('LevelkinWelcome:Show'));
                assert.equal(shown.length, visit === 'first login' ? 1 : 0);
                if (shown.length) {
                    assert.match(startOf('login'), /SetText Choose one$/);
                }
            });

            test('who closes the welcome with Escape goes on without a pet', { skip: visit !== 'first login' }, () => {
                assert.ok(callsIn(calls, 'the welcome, closed with Escape').some((call) => call.includes('No pet. If you change your mind')));
                assert.match(startOf('/xpl welcome'), /SetText Start without a pet$/);
            });

            test('a pet of the welcome waves when it is pointed at, and then calms down', { skip: visit !== 'first login' }, () => {
                const told = callsIn(calls, 'the card of a pet, pointed at').filter((call) => call.startsWith('LevelkinWelcome/'));
                const hello = told.findIndex((call) => call.endsWith(':SetText Hello. The Void greets you too.'));
                assert.notEqual(hello, -1);
                const bubble = told[hello].split('/FontString')[0];
                assert.ok(told.indexOf(`${bubble}:Hide`) > hello);
            });

            test('the button that is pointed at grows a little, and comes back', { skip: visit !== 'first login' }, () => {
                const scales = callsIn(calls, 'the card of a pet, pointed at').flatMap((call) => /^LevelkinWelcome\/Button\d+:SetScale (.+)/.exec(call)?.[1] ?? []).map(Number);
                assert.ok(scales.some((scale) => scale > 1 && scale < 1.03), 'it grows little by little');
                assert.equal(Math.max(...scales), 1.035);
                assert.equal(scales.at(-1), 1);
            });

            test('the mark of the welcome goes from one pet to the other, and stays there', { skip: visit !== 'first login' }, () => {
                const moved = callsIn(calls, 'one pet, and then another').filter((call) => /^LevelkinWelcome\/Frame\d+:Set(AllPoints|Point CENTER LevelkinWelcome TOPLEFT)/.test(call));
                const way = moved.flatMap((call) => / TOPLEFT ([\d.]+)/.exec(call)?.[1] ?? []).map(Number);
                assert.ok(way.length > 3, 'it takes some frames');
                assert.deepEqual(way, [...way].sort((one, other) => one - other));
                assert.match(moved.at(-1), /:SetAllPoints LevelkinWelcome\/Button\d+$/);
            });

            test('Nihil is chosen with the voice that the player ticks', { skip: visit !== 'first login' }, () => {
                const ticked = callsIn(calls, 'the voice without a filter, ticked');
                assert.ok(ticked.some((call) => call.endsWith(':SetText You chose me. Your first mistake today.')));
                assert.match(startOf('the voice without a filter, ticked'), /SetText Start with Nihil$/);
                assert.ok(callsIn(calls, 'the welcome, with the unfiltered pet').includes('LevelkinPet:SetShown true'));
            });

            test('the welcome can take the pet away, and bring another one', { skip: visit !== 'first login' }, () => {
                const petIn = (step) => callsIn(calls, step).findLast((call) => call.startsWith('LevelkinPet:SetShown'));
                assert.equal(petIn('the welcome, with no pet'), 'LevelkinPet:SetShown false');
                assert.equal(petIn('the welcome, with the murloc'), 'LevelkinPet:SetShown true');
            });

            test('the pet of the welcome says hello in the language that is chosen for it', { skip: visit !== 'first login' }, () => {
                const french = callsIn(calls, 'the language of the pet, chosen');
                assert.ok(french.some((call) => call.endsWith(':SetText Ah. C’est toi. Le Vide attendait quelqu’un de compétent.')));
                const game = callsIn(calls, 'the language of the game, for the pet');
                assert.ok(game.some((call) => call.endsWith(':SetText Mrglgl! Hello! Mrgl!')));
            });

            test('the pets of the welcome are called as in the language that is chosen for them', { skip: visit !== 'first login' }, () => {
                const saidIn = (step) => callsIn(calls, step).filter((call) => call.startsWith('LevelkinWelcome')).map((call) => call.split(':SetText ')[1]);
                assert.ok(saidIn('the language of the pet, chosen').includes('Ronragon'));
                assert.ok(!saidIn('the language of the pet, chosen').includes('Sans mascotte'), 'no pet is not a name');
                assert.ok(saidIn('the language of the kitten, chosen').includes('Start with Fusadrago'));
                assert.ok(saidIn('the language of the game, for the pet').includes('Purragon'));
            });

            test('the language waits while nobody would speak it', { skip: visit !== 'first login' }, () => {
                const enabledIn = (step) => callsIn(calls, step).flatMap((call) => /^LevelkinWelcome\/Frame\d+\/Button\d+:SetEnabled (.+)/.exec(call)?.[1] ?? []);
                assert.equal(enabledIn('the language of the pet, chosen').at(-1), 'true');
                assert.equal(enabledIn('the welcome, with no pet').at(-1), 'false');
            });

            test('a style shows at once in the first welcome, and goes away with Escape', { skip: visit !== 'first login' }, () => {
                const tried = callsIn(calls, 'the other style, tried');
                assert.ok(tried.indexOf('LevelkinWelcome:Show') > tried.indexOf('LevelkinWelcome:Hide'));
                assert.ok(tried.includes(`${BAR}:Hide`));
                assert.ok(tried.every((call) => !call.includes('The interface will reload')));
                assert.ok(callsIn(calls, 'the welcome, closed with Escape').includes(`${BAR}:SetShown true`));
            });

            test('the style that is chosen is kept, without a reload', { skip: visit !== 'first login' }, () => {
                const steps = ['the other style, tried', 'the welcome, in the other style', 'the welcome, with the murloc'];
                assert.ok(steps.every((step) => !callsIn(calls, step).includes('ReloadUI')));
                assert.ok(!callsIn(calls, 'the bar in the other style').some((call) => call.startsWith(`${BAR}:`)));
                assert.ok(callsIn(calls, 'the welcome, with the murloc').includes(`${BAR}:SetShown true`));
            });

            test('with the main window drawn, a style waits for the reload, and tells it before', { skip: visit !== 'first login' }, () => {
                const late = callsIn(calls, 'the other style, late');
                assert.ok(late.some((call) => call.startsWith('LevelkinWelcome/') && call.includes('The interface will reload')));
                assert.ok(!late.includes('LevelkinWelcome:Hide') && !late.includes('ReloadUI'));
                assert.ok(callsIn(calls, 'the late style, chosen').includes('ReloadUI'));
            });

            test('a goal that is reached shows on the screen, with its sound', () => {
                const told = callsIn(calls, 'experience');
                const alert = told.findIndex((call) => call.endsWith(':SetText Session goal reached'));
                assert.notEqual(alert, -1);
                assert.match(told[alert + 1], /:SetText 300 XP in \d+s$/);
                assert.ok(told.slice(alert).includes('PlaySound RAID_WARNING'));
            });

            test('the pet tells about a friend, and the screen does when the pet is hidden', () => {
                const withPet = callsIn(calls, 'friend, with the pet');
                assert.ok(withPet.some((call) => /^LevelkinPet.*:SetText .*Friend/.test(call)));
                assert.deepEqual(onScreen('friend, with the pet'), []);
                const [death, deaths, level, own] = onScreen('friend, without the pet');
                assert.match(death, /Friend(-Testrealm)?\|r just died$/); // Forever says the realm
                assert.equal(deaths, 'Deaths: 5');
                assert.match(level, /Friend(-Testrealm)?\|r reached level 22$/);
                assert.match(own, /^You are level \d+$/);
            });

            test('three notices stand one under another, and a fourth waits for its place', () => {
                const first = noticesIn(calls, '/xpl notices').filter((call) => call.includes('SetPoint'));
                const heights = first.slice(0, 3).map((call) => call.replace(/^Button\d+:/, ''));
                assert.deepEqual(heights, [-50, -110, -170].map((y) => `SetPoint TOP UIParent TOP 0 ${y}`));
                assert.deepEqual(onScreen('a fourth notice, which waits'), []);
                const clicked = noticesIn(calls, 'a click on the first notice');
                const hidden = clicked.findIndex((call) => call.endsWith(':Hide'));
                const fourth = clicked.findIndex((call) => call.endsWith(':SetText The fourth'));
                assert.ok(hidden !== -1 && hidden < fourth, clicked.join('\n'));
            });

            test('a notice waits while the pointer is over it, and the rest go away on their own', () => {
                const isHidden = (call) => call.endsWith(':Hide');
                const notice = /^(Button\d+)\//.exec(
                    noticesIn(calls, 'a click on the first notice').find((call) => call.endsWith(':SetText The fourth')),
                )[1];
                const gone = noticesIn(calls, 'the pointer on a notice').filter(isHidden);
                assert.equal(gone.length, 2);
                assert.ok(!gone.includes(`${notice}:Hide`));
                assert.deepEqual(noticesIn(calls, 'the pointer, away').filter(isHidden), [`${notice}:Hide`]);
            });

            test('the summary of a level tells how long the last one took, and goes away on its own', () => {
                const shown = callsIn(calls, 'the summary of a level');
                const title = /^(.*)\/Frame\d+\/Frame\d+\/FontString1:SetText Level \d+!$/;
                const banner = shown.flatMap((call) => title.exec(call)?.[1] ?? [])[0];
                assert.ok(banner, 'it has a title');
                assert.ok(shown.some((call) => /:SetText Level \d+ took you 1h 42m, .*12m less\|r than level/.test(call)));
                assert.ok(shown.lastIndexOf(`${banner}:Hide`) < shown.lastIndexOf(`${banner}:Show`), 'it stays');
                assert.ok(callsIn(calls, 'the summary, twelve seconds later').includes(`${banner}:Hide`));
            });

            test('the demo of a new character compares levels that exist', () => {
                const shown = callsIn(calls, 'the summary of a new character');
                assert.ok(shown.some((call) => /Level 2 took you 1h 42m, .*12m less\|r than level 1$/.test(call)));
            });

            test('while the summary is shown there is room for one notice, and the rest come after it', () => {
                const over = onScreen('notices with the summary');
                assert.equal(over[0], 'Session goal reached');
                assert.equal(over.length, 2);
                const after = onScreen('the summary, twelve seconds later');
                assert.match(after[0], /^Goal reached: level \d+$/);
                assert.match(after[2], /Brunna\|r reached level \d+$/);
            });

            // On the first login the pet is still going through its demo, which says the name of each state.
            test('the pet talks in the language of the addon, or in its own', { skip: visit === 'first login' }, () => {
                assertSays(petSaysIn(calls, 'the pet, in the language of the addon'), readVoices('esES').usual);
                assertSays(petSaysIn(calls, 'the pet, in a language of its own'), readVoices('enUS').usual);
            });

            test('the pet talks of what happens', { skip: visit === 'first login' }, () => {
                const species = visit === 'Minimal style' ? 'void' : 'murloc';
                const saysOnly = (step, key) => assertSays(petSaysIn(calls, step), readLines(species, key));
                const greetings = readLines(species, 'hello');
                assert.ok(petSaysIn(calls, 'login').some((line) => greetings.includes(`"${line}"`)), 'at login');
                assert.ok(!petSaysIn(calls, 'the pet, with the interface loaded again')
                    .some((line) => greetings.includes(`"${line}"`)), 'when it is only loaded again');
                saysOnly('the pet, with a boss beaten', 'boss');
                assert.deepEqual(petSaysIn(calls, 'the pet, against a boss'), []);
                saysOnly('the pet, on the way', 'gasp');
                saysOnly('the pet cheers, on a mount', 'riding');
                saysOnly('the pet cheers, in a dungeon', 'dungeon');
                saysOnly('the pet cheers, in a battleground', 'battleground');
                saysOnly('the pet cheers, in a delve at the level cap', 'maxlevel');
            });

            test('the kitten only makes its sounds, and news with a name are on the screen', () => {
                const done = callsIn(calls, 'the kitten');
                const said = petSaysIn(calls, 'the kitten');
                assertSays(said, readVoices('enUS').usual.split('kitten = {')[1]);
                const clicks = done.flatMap((call, i) => (call === 'click LevelkinPet' ? [i] : []));
                assert.equal(clicks.length, 3);
                clicks.forEach((click, i) => {
                    const answer = done.slice(click, clicks[i + 1]).find((call) => call.startsWith(BUBBLE) && call.includes(':SetText '));
                    assert.ok(answer?.endsWith(':SetText Purrrr...'), answer);
                });
                assert.ok(said.includes('Mrrow!'), 'for the achievement');
                assert.equal(petSaysIn(calls, 'the kitten, in the air').filter((line) => line === 'Mrrp!').length, 1, 'two jumps');
                assert.ok(done.some((call) => call.includes('Left-click: stroke it')));
                assert.ok(petSaysIn(calls, 'the kitten, without air').includes('Mmmfff!!'));
                assert.deepEqual(petSaysIn(calls, 'a friend, with the kitten').filter((line) => line.includes('Friend')), []);
                assert.match(onScreen('a friend, with the kitten')[0], /Friend/);
            });

            test('the kitten goes under its box, and comes out of it', () => {
                assert.deepEqual(sheetsIn(callsIn(calls, 'the kitten, in stealth')), ['KittenHide', 'Kitten']);
            });

            test('the kitten gallops under its box when the stealth is fast', () => {
                assert.deepEqual(sheetsIn(callsIn(calls, 'the kitten, in stealth and fast')), ['KittenDash', 'Kitten']);
            });

            test('the kitten jumps with its box, which raises the dust again when it falls after it', () => {
                const shown = callsIn(calls, 'the kitten, jumping in stealth');
                assert.deepEqual(sheetsIn(shown), ['KittenHide', 'KittenLeap', 'KittenHide', 'Kitten']);
                const jump = shown.slice(shown.findIndex((call) => call.includes('KittenLeap')));
                const hidden = jump.slice(0, jump.findIndex((call) => call.includes('KittenHide')));
                assert.equal(hidden.filter((call) => call.endsWith(':SetVertexColor 0.85 0.81 0.68 1')).length, 7 + 7);
            });

            test('the kitten runs with the drawings of its own sheet, and goes back to the other', () => {
                assert.deepEqual(sheetsIn(callsIn(calls, 'the kitten, running')), ['KittenRun', 'Kitten']);
            });

            test('the kitten has had enough little by little, and then washes itself', () => {
                const said = petSaysIn(calls, 'the kitten, with too many clicks').filter((line, i, lines) => line !== lines[i - 1]);
                const fedUp = said.slice(said.indexOf('Fff!'));
                assert.deepEqual(fedUp.slice(0, 3), ['Fff!', '...', '...mew?']);
                assert.ok(petSaysIn(calls, 'the kitten, with a level').includes('Meeeow!'));
            });

            test('the kitten ends up as a dragon of sand, and is itself again', () => {
                const shown = callsIn(calls, 'the kitten, with too many clicks');
                const said = petSaysIn(calls, 'the kitten, with too many clicks');
                const sounds = ['FFFFF!', 'MRRROOOWWW!', '...mew?'];
                assert.deepEqual(said.slice(said.indexOf(sounds[0])).slice(0, 3), sounds);
                const hiss = shown.findIndex((call) => call.endsWith(`:SetText ${sounds[0]}`));
                assert.equal(shown.slice(0, hiss).filter((call) => call === 'click LevelkinPet').length, 16);
                // Each of its drawings comes and goes, and then the kitten is there.
                const large = shown.filter((call) => call.includes('SandRage')).map((call) => call.split(':')[0]);
                assert.equal(new Set(large).size, 4, 'the ball, the dragon, the heap and the kitten of sand');
                large.forEach((texture) => {
                    assert.ok(shown.includes(`${texture}:Show`), `${texture} is not shown`);
                    assert.ok(shown.lastIndexOf(`${texture}:Hide`) > shown.lastIndexOf(`${texture}:Show`), `${texture} stays`);
                });
                const [shaking, washing] = [27, 22]; // rows of its sheet
                const rows = shown.slice(shown.lastIndexOf(`${PET}:SetShown true`))
                    .filter((call) => call.startsWith(`${PET}:SetTexCoord`))
                    .map((call) => Number(call.split(' ')[3]) * 32);
                const gestures = rows.filter((row, i) => row !== rows[i - 1]);
                assert.equal(gestures[gestures[0] === shaking ? 1 : 0], washing, gestures.join());
            });

            test('the kitten sneezes, and shows its shadow while it sleeps, only with luck', () => {
                const shown = petSaysIn(calls, 'the secrets of the kitten');
                assert.ok(shown.includes('PFFFSSS!'));
                assert.deepEqual(shown.slice(-2), ['Purrr... purrr...', 'Purrrr...'], 'asleep, and then its shadow');
                assert.ok(!petSaysIn(calls, 'the kitten, in the air').includes('PFFFSSS!'));
            });

            test('the demo of the kitten ends with what only it does', () => {
                const named = petSaysIn(calls.slice(calls.indexOf('## the demo of the kitten')), '/xpl pet demo');
                const own = named.indexOf('Got a star!');
                const shown = ['Got a star!', 'Washing itself', 'Warning you', 'Not looking at you', 'In its box'];
                assert.deepEqual(named.slice(own, own + 5), shown);
                assert.ok(!named.includes('It was nothing'), 'what it hides is not told');
            });

            test('Nihil talks without a filter when the player asks for it', { skip: visit === 'first login' }, () => {
                assertSays(petSaysIn(calls, 'the pet, without a filter'), readVoices('esES').unfiltered);
            });

            test('the window goes away little by little with Escape, and comes back the same way', () => {
                const changes = (step) => callsIn(calls, step).filter((call) => /^LevelkinMainPanel:(Show|Hide|SetAlpha)/.test(call));
                const alphas = (step) => changes(step).flatMap((call) => /SetAlpha (.+)/.exec(call)?.[1] ?? []).map(Number);
                const [closing, opening] = [alphas('escape'), alphas('open again')];
                assert.equal(changes('escape').at(-1), 'LevelkinMainPanel:Hide');
                assert.equal(closing.at(-1), 0);
                assert.ok(closing.some((alpha) => alpha > 0 && alpha < 1));
                assert.deepEqual(changes('open again').slice(0, 2), ['LevelkinMainPanel:SetAlpha 0', 'LevelkinMainPanel:Show']);
                assert.equal(opening.at(-1), 1);
                assert.ok(opening.some((alpha) => alpha > 0 && alpha < 1));
            });

            test('the light of a table goes from row to row without jumping, and goes out', () => {
                const told = callsIn(calls, 'from row to row');
                const light = /^(LevelkinMainPanel.*):SetPoint TOPLEFT 0 /.exec(told.find((call) => /:SetPoint TOPLEFT 0 /.test(call)))[1];
                const own = told.filter((call) => call.startsWith(`${light}:`));
                const tops = own.flatMap((call) => /SetPoint TOPLEFT 0 (.+)/.exec(call)?.[1] ?? []).map(Number);
                const [first, last] = [tops[0], Math.round(tops.at(-1))];
                assert.ok(last < first);
                assert.ok(tops.some((top) => top < first - 1 && top > last + 1));
                assert.equal(own.at(-1), `${light}:Hide`);
            });

            test('a list slides to the next entry with the wheel, and ends with whole rows', { skip: visit === 'first login' }, () => {
                const rowHeight = 36;
                const told = callsIn(calls, 'the wheel');
                const tops = told.flatMap((call) => /^LevelkinMainPanel.*Button1:SetPoint TOPLEFT 0 (.+)/.exec(call)?.[1] ?? []).map(Number);
                assert.ok(tops.length > 2);
                assert.ok(tops.slice(0, -1).every((top) => top > 0 && top < rowHeight), 'it is on its way');
                assert.deepEqual(tops.slice(0, -1), tops.slice(0, -1).toSorted((one, other) => one - other));
                assert.equal(tops.at(-1), 0);
            });

            test('the experience bar fills up to what was gained, and to its end before another level', { skip: visit.includes('Minimal') }, () => {
                const values = callsIn(calls, 'experience').flatMap((call) => /^LevelkinBar\/StatusBar1\/StatusBar2:SetValue (.+)/.exec(call)?.[1] ?? []).map(Number);
                const drops = values.flatMap((value, i) => (i > 0 && value < values[i - 1] ? [[values[i - 1], value]] : []));
                assert.ok(new Set(values).size > 20, 'it takes its time');
                assert.notEqual(drops.length, 0);
                for (const [before, after] of drops) {
                    assert.ok(before > 0.98, `it was at ${before}`);
                    assert.equal(after, 0);
                }
            });

            test('the bar shows the level of the new one once its bar is full', { skip: visit.includes('Minimal') }, () => {
                const told = callsIn(calls, 'experience').filter((call) => call.startsWith(`${BAR}/`));
                const levels = told.flatMap((call, i) => (call.startsWith(`${BAR}/Frame1/FontString1:SetText `) ? [[Number(call.split(' ').at(-1)), i]] : []));
                const rises = levels.filter(([level], i) => i > 0 && level > levels[i - 1][0]);
                assert.deepEqual(rises.map(([level]) => level), [11, 12, 13]);
                for (const [, at] of rises) {
                    const [last] = told.slice(0, at).flatMap((call) => /\/StatusBar1\/StatusBar2:SetValue (.+)/.exec(call)?.[1] ?? []).slice(-1);
                    assert.ok(Number(last) > 0.98, `the bar was at ${last}`);
                }
            });

            test('the bar has the time to level up and how far the level is, with or without the pet', () => {
                const textsIn = (step) => [2, 1].map((text) => callsIn(calls, step).findLast((call) => call.startsWith(`${BAR}/FontString${text}:SetText `))?.split(':SetText ')[1]);
                assert.match(textsIn('the summary of the bar, locked')[0], /^\d+s$/);
                assert.equal(textsIn('the summary of the bar, locked')[1], '36.0%');
                assert.ok(callsIn(calls, 'the experience, turned off').includes(`${BAR}/FontString2:SetText XP turned off`));
                if (visit !== 'first login') {
                    assert.deepEqual(textsIn('without the pet'), textsIn('with the pet again'));
                }
            });

            test('the summary goes from what is left of the level to the session, each part under its title', () => {
                const told = callsIn(calls, 'the summary of the bar').map(withoutMarks);
                const lines = told.flatMap((call) => /^GameTooltip:Add(?:Double)?Line (.+?)(?: [\d.]+){3}(?: 1 1 1| true)?$/.exec(call)?.[1] ?? []);
                const titles = ['To level up', 'Pace per hour', 'Not added yet', 'Session'];
                assert.deepEqual(lines.filter((line) => titles.includes(line)), titles);
                assert.ok(lines.includes('360 / 1,000 36.0%'));
                assert.ok(lines.includes('Experience 640'));
                assert.ok(lines.includes('Rested 300 (30%)'));
                assert.ok(lines.includes('Ready to turn in (1) 250  > 61%'));
                assert.equal(lines.at(-1), 'Click: details · Right: lock · Drag: move');
                assert.ok(callsIn(calls, 'the summary of the bar, locked').some((call) => call.includes('Right: unlock')));
            });

            test('the summary has a bar, but in a tooltip that is not of the game', () => {
                const countBars = (step) => callsIn(calls, step).filter((call) => call.startsWith('GameTooltip_InsertFrame ')).length;
                assert.equal(countBars('the summary of the bar'), 1);
                assert.equal(countBars('the summary in a tooltip that is not of the game'), 0);
                assert.ok(callsIn(calls, 'the summary in a tooltip that is not of the game').includes('foreign Experience 640'));
            });

            test('the pet stands on the bar, in front of it, and stays there when it is hidden', { skip: visit === 'first login' }, () => {
                const stands = 'LevelkinPet:SetPoint BOTTOM LevelkinAnchor TOP 0 -5';
                for (const step of ['the bar, hidden under the pet', 'the bar, as it was', 'with the pet again']) {
                    assert.equal(callsIn(calls, step).findLast((call) => call.startsWith('LevelkinPet:SetPoint ')), stands);
                }
                assert.ok(callsIn(calls, 'the bar, hidden under the pet').includes(`${BAR}:SetShown false`));
                const clamp = (step) => callsIn(calls, step).findLast((call) => call.startsWith('LevelkinAnchor:SetClampRectInsets '));
                assert.match(clamp('with the pet again'), / 59 0$/);
                assert.match(clamp('without the pet'), / 0 0$/);
                assert.ok(calls.includes('LevelkinPet:SetFrameLevel 10'));
            });

            test('a right click on the pet locks the bar too, and what is dragged is the two of them', { skip: visit === 'first login' }, () => {
                const saidIn = (step) => callsIn(calls, step).some((call) => call.includes('Bar locked.'));
                assert.ok(saidIn('the pet, locked'));
                const moved = callsIn(calls, 'moving things').filter((call) => call.endsWith(':StartMoving'));
                assert.ok(moved.includes('LevelkinAnchor:StartMoving'));
                assert.ok(!moved.some((call) => call.startsWith('LevelkinPet') || call.startsWith(BAR)));
            });

            test('at the level cap a right click on the pet opens and closes the window, and its tooltip says so', { skip: visit === 'first login' }, () => {
                const pointed = callsIn(calls, 'the pet, pointed at with the level cap');
                assert.ok(pointed.some((call) => call.includes('Right-click: open your history')));
                assert.ok(!pointed.some((call) => call.includes('lock position')));
                const opened = callsIn(calls, 'the pet, with a right click at the level cap');
                assert.ok(opened.includes('LevelkinMainPanel:Show'));
                assert.ok(!opened.some((call) => call.includes('Bar locked.')));
                assert.ok(!callsIn(calls, 'the pet, with another right click at the level cap').includes('LevelkinMainPanel:Show'));
                assert.ok(callsIn(calls, 'the bar, locked at the level cap').some((call) => call.includes('Type /xpl unlock')));
            });

            test('the data broker is also there for who logs in at the level cap', () => {
                assert.deepEqual(callsIn(calls, 'the data broker, for who logs in at the level cap').filter((call) => call.startsWith('feed')), ['feed Max level']);
            });

            test('a click on the bar opens the window', () => {
                assert.ok(callsIn(calls, 'a click on the bar').includes('LevelkinMainPanel:Show'));
            });

            test('the bar grows from its middle, and what is kept on the screen grows with it', () => {
                const sizes = callsIn(calls, 'the bar, twice as large').flatMap((call) => /^LevelkinAnchor:SetSize (.+)/.exec(call)?.[1] ?? []);
                const [[width, height], [usualWidth, usualHeight]] = sizes.map((size) => size.split(' ').map(Number));
                assert.deepEqual([width, height], [usualWidth * 2, usualHeight * 2]);
            });

            test('the pet comes down over the bar as much as the bar grows', { skip: visit === 'first login' }, () => {
                const places = callsIn(calls, 'the bar, twice as large').filter((call) => call.startsWith('LevelkinPet:SetPoint '));
                assert.equal(places[0], 'LevelkinPet:SetPoint BOTTOM LevelkinAnchor TOP 0 -10');
                assert.equal(places.at(-1), 'LevelkinPet:SetPoint BOTTOM LevelkinAnchor TOP 0 -5');
            });

            test('the bar goes away at the level cap, and says that the experience is turned off', () => {
                const shownIn = (step) => callsIn(calls, step).findLast((call) => call.startsWith(`${BAR}:SetShown`));
                assert.equal(shownIn('almost the next level'), `${BAR}:SetShown true`);
                assert.equal(shownIn('the level cap'), `${BAR}:SetShown false`);
                assert.equal(shownIn('the experience, turned off'), `${BAR}:SetShown true`);
            });

            test('the line under the tabs ends at the chosen one, and stays there', { skip: !isFlat }, () => {
                const told = callsIn(calls, 'escape');
                const [, line] = /^(LevelkinMainPanel\/Frame\d+):SetPoint TOPLEFT LevelkinMainPanel /.exec(told.find((call) => /^LevelkinMainPanel\/Frame\d+:SetPoint TOPLEFT LevelkinMainPanel /.test(call)));
                const own = told.filter((call) => call.startsWith(`${line}:`));
                const tab = told.find((call) => /^click LevelkinMainPanel\/Button\d+$/.test(call)).replace('click ', '');
                assert.deepEqual(own.slice(-2), [`${line}:SetAllPoints ${tab}`, `${line}:SetShown true`]);
            });

            test('a light goes to the tab that is chosen, and goes out', { skip: !visit.startsWith('Blizzard') && visit !== 'first login' }, () => {
                const art = calls.find((call) => /^LevelkinMainPanel.*:SetTexture Interface\\Buttons\\UI-Common-MouseHilight$/.test(call));
                if (visit === 'Blizzard style of Classic') {
                    assert.equal(art, undefined, 'its tabs have a line that stays');
                    return;
                }
                const light = art.split('/Texture')[0];
                const own = callsIn(calls, 'escape').filter((call) => call.startsWith(`${light}:`));
                const alphas = own.flatMap((call) => /SetAlpha (.+)/.exec(call)?.[1] ?? []).map(Number);
                assert.ok(own.includes(`${light}:Show`));
                assert.ok(alphas.some((alpha) => alpha > 0 && alpha < 1));
                assert.equal(own.at(-1), `${light}:SetShown false`);
            });

            test('the bars of a page grow from nothing when it opens', () => {
                const sizesOf = (step) => {
                    const sizes = new Map();
                    for (const call of callsIn(calls, step)) {
                        const [, bar, size] = /^(LevelkinMainPanel.*Texture\d+:Set(?:Width|Height)) (.+)/.exec(call) ?? [];
                        if (bar) sizes.set(bar, [...(sizes.get(bar) ?? []), Number(size)]);
                    }
                    // The experience bar is where it has to be from the start.
                    return [...sizes.values()].filter((list) => new Set(list).size > 1);
                };
                const grown = sizesOf('open again');
                assert.notEqual(grown.length, 0);
                for (const sizes of grown) {
                    assert.equal(sizes[0], 1);
                    assert.deepEqual(sizes, sizes.toSorted((one, other) => one - other));
                }
            });

            test('the first page says how far the next level is, and in how many kills', () => {
                const told = (step) => {
                    const texts = callsIn(calls, step).flatMap((call) => /^LevelkinMainPanel.*:SetText (.*)/.exec(call)?.[1] ?? []);
                    return texts.map((text) => text.replaceAll(/\|T.*?\|t /g, ''));
                };
                const says = (step, expected) => assert.deepEqual(expected.filter((text) => !told(step).includes(text)), [], step);
                // The kills so far gave 3,360 XP, which is three levels and 360 of this one: 373 for each of the 9.
                says('the level', ['13', '14', '360 / 1,000', '36.0%', '640 to go', '2', 'kills']);
                says('the level', ['Rested 300     Quests ready: 1, you get to 61%']);
                says('almost the next level', ['660 / 1,000', '340 to go', '1', 'kill', 'Rested 300     Quests ready: 1, you level up']);
                says('the level cap', ['Max level', '']);
                assert.ok(!told('the level cap').some((text) => text.includes('to go')));
                says('the experience, turned off', ['Experience gain is disabled.', '14']);
                assert.ok(!told('the experience, turned off').slice(-20).includes('Max level'));
            });

            // The character took one hour for each level up to the 9. The other one took two for the 8, and half for the 9.
            const withoutMarks = (text) => text.replaceAll(/\|T.*?\|t |\|c[0-9a-f]{8}|\|r/g, '');
            const comparing = { skip: visit === 'first login' };

            test('the characters show what they add up to, and the rested bar of each one', comparing, () => {
                const shown = callsIn(calls, 'open CHARACTERS, CHARACTERS').join('\n');
                // 13 of the walk and the one that is playing. Only the highest one rested long enough.
                assert.match(shown, /:SetText 14\n/);
                assert.match(shown, /:SetText \S+Other\|r · 20\n/);
                assert.match(shown, /:SetText 1d 6h\n/);
                assert.match(shown, /:SetText \S+150%\|r\n/);
            });

            test('a friend is compared with who is playing, and the better value of each figure stands out', comparing, () => {
                const better = { 'Blizzard style': '0.25 1 0.25', 'Minimal style': '0.37 0.8 0.48' }[visit];
                const shown = callsIn(calls, 'open CHARACTERS, FRIENDS');
                assert.ok(shown.some((call) => call.endsWith(':SetText You and Friend')));
                const colorOf = (text) => shown[shown.findIndex((call) => call.endsWith(`:SetText ${text}`)) + 1];
                if (better) {
                    assert.ok(colorOf('22 (50%)').endsWith(`:SetTextColor ${better}`), 'the level of the friend');
                    assert.ok(!colorOf('0.85 lvl/h').endsWith(`:SetTextColor ${better}`), 'the other one is not known');
                }
            });

            test('the levels are compared with the ones of another character', comparing, () => {
                const told = callsIn(calls, 'against another character').flatMap((call) => /^(LevelkinMainPanel.*\/)FontString\d+:SetText (.+)/.exec(call)?.slice(1) ?? []);
                const rows = new Map();
                for (let i = 0; i < told.length; i += 2) {
                    rows.set(told[i], [...(rows.get(told[i]) ?? []), withoutMarks(told[i + 1])]);
                }
                const firstTexts = [...rows.values()].map((texts) => texts.slice(0, 5).join(', '));
                assert.ok(firstTexts.includes('9, 1h 0m, 1h 0m, 900, +30m'));
                assert.ok(firstTexts.includes('8, 1h 0m, 1h 0m, 800, -1h 0m'));
                assert.ok(firstTexts.some((texts) => texts.includes('30m faster')));
            });

            test('the progress is a line of many short segments, with the soft image', comparing, () => {
                const told = callsIn(calls, 'the progress of every day');
                assert.ok(told.filter((call) => call.includes(':SetStartPoint ')).length > 20);
                assert.ok(calls.some((call) => /:SetTexture .*Media\\Line\.tga/.test(call)));
            });

            test('a level that ended is not in progress, also if nobody knows what it took', comparing, () => {
                const told = callsIn(calls, 'against another character');
                const rowsInProgress = told.filter((call) => /^LevelkinMainPanel.*:SetText In progress$/.test(call));
                assert.equal(new Set(rowsInProgress).size, 1);
            });

            test('a level tells where its experience came from, in both characters', comparing, () => {
                const told = callsIn(calls, 'the details of a level').map(withoutMarks);
                assert.ok(told.some((call) => call.startsWith('GameTooltip:AddDoubleLine Level 9 Tester')));
                assert.equal(told.filter((call) => call.startsWith('GameTooltip:AddDoubleLine Monsters (9) 100%')).length, 2);
                assert.equal(told.filter((call) => call.startsWith('GameTooltip_InsertFrame ')).length, 2, 'a bar for each one');
            });

            test('the details of a row tell what the row does not', comparing, () => {
                const linesOf = (view) => callsIn(calls, `the details of a row, ${view}`).flatMap((call) => /^GameTooltip:Add(?:Double)?Line (.+?)(?: [\d.]+){3}(?: 1 1 1| true)?$/.exec(withoutMarks(call))?.[1].trim() || []);
                assert.deepEqual(linesOf('ZONES'), ['Westfall 80% of your XP', 'Playing time 2h 0m', 'Your average per hour 2.0k']);
                assert.deepEqual(linesOf('PREY'), ['Wolf 18% of your XP', 'XP per kill 60']);
                const run = linesOf('RUNS');
                assert.deepEqual(run.slice(0, 5), ['Uldaman Dungeon', 'Of your best run 50%', 'Pace per hour', 'Your best run 6.0k', 'Your average 3.5k']);
                assert.deepEqual(run.slice(5, 6), ['What you did']);
                assert.deepEqual(linesOf('CHARACTERS').slice(0, 3), ['Other-Testrealm Level 20', 'Rested', 'Stored 1,500 XP']);
                assert.deepEqual(linesOf('FRIENDS').slice(0, 5), ['Friend-Testrealm Level 22', 'Level progress 50%', 'XP / hour 9.0k', 'Deaths 5', 'Click to compare']);
            });

            test('the sources of a level go from the one that gave the most, and the ones that gave nothing apart', comparing, () => {
                const calledWith = (method) => callsIn(calls, 'the sources of a level').flatMap((call) => new RegExp(`^LevelkinMainPanel.*:${method} (.+)`).exec(call)?.[1] ?? []);
                const told = calledWith('SetText').join(', ');
                assert.match(told, /XP on this level, 1,000, 5, 6, 150, /);
                assert.match(told, /Quests, 60%, 600, Monsters, 30%, 300, Exploration, 10%, 100, No experience: Pet battles, Other, /);
                assert.match(told, /Open world, 100%, 1,000, No experience: Dungeons, Raids, Battlegrounds, Scenarios & delves/);
            });

            // What each row of the tables says at the end of a step, and how long its bar is.
            const rowsIn = (step) => {
                const rows = new Map();
                for (const call of callsIn(calls, step)) {
                    const [, row, cell, value] = /^(LevelkinMainPanel.*)\/((?:FontString|Texture)\d+):(?:SetText|SetWidth) (.+)/.exec(call) ?? [];
                    if (row) rows.set(row, { ...rows.get(row), [cell]: withoutMarks(value) });
                }
                return [...rows.values()].map((cells) => Object.entries(cells).sort(([one], [other]) => one.localeCompare(other)).map(([, value]) => value).join(', '));
            };

            test('the tables of Origin start with the one that gave the most, which has the longest bar', comparing, () => {
                const has = (view, expected) => {
                    const rows = rowsIn(`another character, ${view}`);
                    const first = rows.indexOf(expected[0]);
                    assert.notEqual(first, -1, rows.join('\n'));
                    assert.deepEqual(rows.slice(first, first + expected.length), expected);
                };
                has('ZONES', ['Westfall, 4,000, 20, 10, 2.0k, 150', 'Durotar, 1,000, 30, 2, 1.0k, 37.5']);
                has('PREY', ['Boar, 30, 600, 38', 'Wolf, 15, 900, 19']);
                has('PREY', ['The Lost Map, 800, 20, 52', 'A Letter, 200, 19, 13']);
            });

            test('the runs go from the last one, and the best one stands out', comparing, () => {
                const rows = rowsIn('another character, RUNS').filter((row) => row.includes(', 1h 0m, '));
                const names = rows.map((row) => row.split(', ')[0]);
                assert.deepEqual(names, ['Uldaman', 'Gnomeregan', 'Stockade']);
                assert.deepEqual(rows.map((row) => Number(row.split(', ').at(-1))), [41, 82, 20.5]);
                const told = callsIn(calls, 'another character, RUNS');
                const [last, best, slowest] = names.map((name) => {
                    const row = told.find((call) => call.endsWith(`:SetText ${name}`)).split('/FontString')[0];
                    return told.findLast((call) => call.startsWith(`${row}/Texture`) && call.includes(':SetVertexColor ')).split(':SetVertexColor ')[1];
                });
                assert.equal(last, slowest);
                assert.notEqual(best, last);
            });

            test('each figure is beside its name, and the sources that gave something are in the legend', comparing, () => {
                const told = callsIn(calls, 'another character, FIGURES').map(withoutMarks);
                const figure = (label) => {
                    const row = calls.find((call) => call.startsWith('LevelkinMainPanel') && call.endsWith(`/FontString1:SetText ${label}`)).split('/FontString1')[0];
                    return told.findLast((call) => call.startsWith(`${row}/FontString2:SetText `))?.split(':SetText ')[1];
                };
                assert.equal(figure('Levels completed'), '2');
                assert.equal(figure('Average per level'), '1h 15m');
                assert.equal(figure('Fastest'), 'Lv 9 · 30m');
                assert.equal(figure('Slowest'), 'Lv 8 · 2h 0m');
                assert.equal(figure('Main source'), 'Quests · 60%');
                assert.ok(told.some((call) => /:SetText +Monsters +Quests +Exploration$/.test(call)));
            });

            test('the run in progress says so instead of its date', comparing, () => {
                const [first] = rowsIn('open ORIGIN, RUNS').filter((row) => row.startsWith('The Deadmines'));
                assert.match(first, /In progress/);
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

            const hasOwnLists = visit.includes('Classic') || visit.includes('Minimal');
            test('a list of the addon opens outside its page, where its clicks get to it', { skip: !hasOwnLists }, () => {
                const opened = calls.filter((call) => call.endsWith(':SetPoint TOPLEFT 4 -4'));
                assert.notEqual(opened.length, 0);
                assert.deepEqual(opened.filter((call) => !/^UIParent\/Frame\d+\/Button1:/.test(call)), []);
            });

            test('the export opens with the levels of the character', () => {
                const exported = callsIn(calls, '/xpl export');
                assert.ok(exported.some((call) => /:SetText Levels of Tester.* \(CSV\)$/.test(call)));
                assert.ok(exported.some((call) => call.includes(':SetText level,played_seconds')));
            });

            test('the page of the data says what each character takes, and the others together', () => {
                const drawn = callsIn(calls.slice(calls.indexOf('## the options, as they were')), '/xpl options');
                const sizes = drawn.filter((call) => /:SetText \d+ KB$/.test(call));
                // A new account has one character: the total, that one and the rest.
                assert.equal(sizes.length, visit === 'first login' ? 3 : 9);
                assert.equal(
                    drawn.some((call) => /:SetText \d+ more characters$/.test(call)),
                    visit !== 'first login',
                );
            });

            test('the data is exported as a text, with a warning only when it has names', () => {
                const all = callsIn(calls, 'the data, exported').join('\n');
                assert.match(all, /:SetText XPL1:(retail|forever):\d+:/);
                assert.match(all, /:SetText Ctrl\+C to copy it\. It has the names/);
                const settings = callsIn(calls, 'only the options, exported').join('\n');
                assert.match(settings, /:SetText XPL1:/);
                assert.match(settings, /:SetText Ctrl\+C to copy it\. It only has your options\./);
            });

            test('a text that cannot be read says why, and saves nothing', () => {
                const told = (step) => callsIn(calls, step).join('\n');
                assert.match(told('a text of something else, pasted'), /This text was not written by Levelkin\./);
                assert.match(told('a part of a text, pasted'), /The end of this text is missing\./);
                assert.match(told('a text of another game, pasted'), /This text is from Classic and you are in/);
                assert.doesNotMatch(told('nothing of it, imported'), /The text has been imported|StaticPopup_Show/);
            });

            test('the options of a text offer to reload, and a character that is replaced is asked for first', () => {
                const asked = (step) => callsIn(calls, step).filter((call) => call.startsWith('StaticPopup_Show'));
                assert.match(asked('its options, imported').join(), /Reload now\?/);
                const [question, ...more] = asked('a character of a text, in place of the one here');
                assert.match(question, /You lose what you have of/);
                assert.deepEqual(more, []);
            });

            test('the summary of the last session has the colors of the style', { skip: visit === 'first login' }, () => {
                const summary = callsIn(calls, 'login').find((call) => call.includes('Last session'));
                assert.match(summary, /\|cff[0-9a-f]{6}\(-25% vs previous\)\|r/);
            });
        });
    }
}

/** The errors of a walk through the addon with one more line that runs when an alert is told. */
async function errorsWith(line) {
    const { errors } = await walk(FLAVORS[0], VISITS[0], (path) => {
        const failing = `\nns:RegisterMessage(ns.MESSAGES.ALERT, function() ${line} end)`;
        return path === 'UI/Notices.lua' ? readText(path) + failing : readText(path);
    });
    return errors;
}

test('a client without the options of the game has the commands, and says so', async () => {
    const { calls, errors } = await walk(FLAVORS[0], VISITS[0], (path) => {
        const withoutOptions = '\nfunction ns.Compat.HasNativeOptions() return false end';
        return readText(path) + (path === 'Core/Compat.lua' ? withoutOptions : '');
    });
    assert.equal(errors, '');
    assert.ok(callsIn(calls, '/xpl options').some((call) => call.includes('This version of the game has no page')));
    assert.notEqual(callsIn(calls, '/xpl help').length, 0);
});

test('an error in the interface is noticed', async () => {
    assert.match(await errorsWith('error("on purpose")'), /on purpose/);
});

test('a method that the game does not have is an error, and to ask if it exists is not', async () => {
    assert.match(await errorsWith('CreateFrame("Frame"):SetGlitter(1)'), /SetGlitter/);
    assert.match(await errorsWith('CreateFrame("Frame"):SetBackdrop({})'), /SetBackdrop/);
    assert.equal(await errorsWith('if CreateFrame("Frame").SetGlitter then error("it has it") end'), '');
});

test('the same code always makes the same calls', async () => {
    const [first, second] = [await walk(FLAVORS[0], VISITS[0]), await walk(FLAVORS[0], VISITS[0])];
    assert.deepEqual(first.calls, second.calls);
});
