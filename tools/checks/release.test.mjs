import assert from 'node:assert/strict';
import { test } from 'node:test';
import { CHANGELOG_FILE } from './changelog.mjs';
import { TOC_FILE } from './lib.mjs';
import { runCheckOn } from './made-up-repository.mjs';

const PROJECT_LINE = '## X-Curse-Project-ID: 1234567';

/** What the check answers for a version that the TOC and the changelog agree on, and for its tag if there is one. */
function checkRelease(version, { projectLine = PROJECT_LINE, tag } = {}) {
    const heading = `## [${version}] - 2026-03-01`;
    const files = {
        [TOC_FILE]: `## Version: ${version}\n${projectLine}\n`,
        [CHANGELOG_FILE]: `${heading}\n\n- Hello.\n\n${heading} (Español)\n\n- Hola.\n`,
    };
    // Always set, because these tests also run in GitHub Actions for a real tag.
    const env = { GITHUB_REF_TYPE: tag ? 'tag' : 'branch', GITHUB_REF_NAME: tag ?? 'develop' };
    return runCheckOn(files, ['release.mjs', 'changelog.mjs', 'lib.mjs'], env);
}

test('a version and a beta are accepted', () => {
    for (const version of ['0.6.0', '0.6.0-beta.1']) {
        const { status, stderr } = checkRelease(version);
        assert.equal(status, 0, stderr);
    }
});

test('a version that the packager would not read as it was meant is refused', () => {
    for (const version of ['0.6', '0.6.0-beta', '0.6.0-rc.1']) {
        const { status, stderr } = checkRelease(version);
        assert.equal(status, 1, version);
        assert.match(stderr, /is neither like 0\.5\.1 nor/);
    }
});

test('a tag is accepted with the number of the project of CurseForge', () => {
    for (const version of ['0.6.0', '0.6.0-beta.1']) {
        const { status, stderr } = checkRelease(version, { tag: `v${version}` });
        assert.equal(status, 0, stderr);
    }
});

test('a tag without the number of the project of CurseForge is refused', () => {
    for (const projectLine of ['', '## X-Curse-Project-ID:', '## X-Curse-Project-ID: 0', `#${PROJECT_LINE}`]) {
        const { status, stderr } = checkRelease('0.6.0', { projectLine, tag: 'v0.6.0' });
        assert.equal(status, 1, projectLine);
        assert.match(stderr, /X-Curse-Project-ID: <number>" is missing/);
    }
});

test('without a tag nothing is published, so the project is not asked for', () => {
    const { status, stderr } = checkRelease('0.6.0', { projectLine: '' });
    assert.equal(status, 0, stderr);
});

test('a tag that is not the version is refused', () => {
    const { status, stderr } = checkRelease('0.6.0', { tag: 'v0.6.0-beta.1' });
    assert.equal(status, 1);
    assert.match(stderr, /the tag must be v0\.6\.0\./);
});
