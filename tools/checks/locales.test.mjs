import assert from 'node:assert/strict';
import { test } from 'node:test';
import { runCheckOn } from './made-up-repository.mjs';

/** What the check answers when French has these phrases, and English both voices of a pet. */
function checkPhrases(french) {
    const files = {
        'Locales/enUS.lua': 'ns.Locales.enUS = {}',
        'Locales/frFR.lua': 'ns.Locales.frFR = {}',
        'Locales/PetPhrases_enUS.lua': 'ns.PetPhrases.enUS = { void = { "Hi", "Oh" }, void_harsh = { "You", "Ugh" } }',
        'Locales/PetPhrases_frFR.lua': `ns.PetPhrases.frFR = { ${french} }`,
    };
    return runCheckOn(files, ['locales.mjs', 'lib.mjs']);
}

test('a language may lack the unfiltered voice of a pet', () => {
    const { status, stderr } = checkPhrases('void = { "Salut", "Oh" }');
    assert.equal(status, 0, stderr);
});

test('a language that has the unfiltered voice has all of it', () => {
    const { status, stderr } = checkPhrases('void = { "Salut", "Oh" }, void_harsh = { "Toi" }');
    assert.equal(status, 1);
    assert.match(stderr, /void_harsh\.#2 is missing/);
});

test('the usual voice is never left out', () => {
    const { status, stderr } = checkPhrases('');
    assert.equal(status, 1);
    assert.match(stderr, /void\.#1 is missing/);
});
