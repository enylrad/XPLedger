import assert from 'node:assert/strict';
import { test } from 'node:test';
import { ADDON_NAME, TOC_FILE } from './lib.mjs';
import { runCheckOn } from './made-up-repository.mjs';

const TAGS = ['Interface: 120100', 'Title: A', 'Version: 1.0.0']
    .concat(['Notes', 'Category'].flatMap((tag) => ['', '-esES', '-esMX', '-frFR', '-deDE', '-ptBR', '-itIT'].map((locale) => `${tag}${locale}: A`)))
    .map((tag) => `## ${tag}`);
const START = '#@do-not-package@';
const END = '#@end-do-not-package@';
const [CORE, PROBE, BOOTSTRAP] = ['Core\\Core.lua', 'Dev\\Probe.lua', `${ADDON_NAME}.lua`];

/** What the check answers when the TOC lists these lines, in a repository that has the three files. */
function checkToc(lines, ignored = '  - Dev', legacyTags = TAGS) {
    const files = {
        [TOC_FILE]: [...TAGS, ...lines, ''].join('\n'),
        '.pkgmeta': `ignore:\n${ignored}\n`,
        'Legacy/XPLedger.toc': legacyTags.join('\n'),
        'Core/Core.lua': '',
        'Dev/Probe.lua': '',
        [BOOTSTRAP]: '',
    };
    return runCheckOn(files, ['toc.mjs', 'lib.mjs']);
}

test('a file of Dev between its marks is accepted', () => {
    const { status, stderr } = checkToc([CORE, START, PROBE, END, BOOTSTRAP]);
    assert.equal(status, 0, stderr);
});

test('a file of Dev out of its marks is refused, because the package would name it', () => {
    for (const lines of [[CORE, PROBE, BOOTSTRAP], [CORE, START, END, PROBE, BOOTSTRAP]]) {
        const { status, stderr } = checkToc(lines);
        assert.equal(status, 1);
        assert.match(stderr, /Dev\/Probe\.lua must be between the marks/);
    }
});

test('a file of the addon between the marks is refused, because the package would lack it', () => {
    const { status, stderr } = checkToc([START, CORE, PROBE, END, BOOTSTRAP]);
    assert.equal(status, 1);
    assert.match(stderr, /Core\/Core\.lua must be out of the marks/);
});

test('marks that are never closed are refused', () => {
    const { status, stderr } = checkToc([CORE, BOOTSTRAP, START, PROBE]);
    assert.equal(status, 1);
    assert.match(stderr, /#@end-do-not-package@ is missing/);
});

test('a package that would have the folder Dev is refused', () => {
    const { status, stderr } = checkToc([CORE, START, PROBE, END, BOOTSTRAP], '  - docs');
    assert.equal(status, 1);
    assert.match(stderr, /\.pkgmeta does not ignore Dev/);
});

test('the folder of the old name is refused with another version, or without one of its languages', () => {
    const lines = [CORE, START, PROBE, END, BOOTSTRAP];
    const older = checkToc(lines, undefined, TAGS.map((tag) => tag.replace('1.0.0', '0.5.2')));
    assert.equal(older.status, 1);
    assert.match(older.stderr, /Legacy\/XPLedger\.toc: "## Version:" is not the one of/);
    const untranslated = checkToc(lines, undefined, TAGS.filter((tag) => !tag.includes('Notes-itIT')));
    assert.equal(untranslated.status, 1);
    assert.match(untranslated.stderr, /"## Notes-itIT:" is missing/);
});
