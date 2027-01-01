// The check reads the files of the repository it is in, so each test runs a copy beside a made-up TOC and changelog.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { copyFileSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { test } from 'node:test';
import { CHANGELOG_FILE } from './changelog.mjs';
import { TOC_FILE, repositoryRoot } from './lib.mjs';

const CHECKS_FOLDER = join('tools', 'checks');
const COPIED_FILES = ['release.mjs', 'changelog.mjs', 'lib.mjs'];
/** Ignored by git, and inside the repository so that the copy finds node_modules. */
const COPIES_FOLDER = join(repositoryRoot, '.release');

const PROJECT_LINE = '## X-Curse-Project-ID: 1234567';

/** What the check answers for a version that the TOC and the changelog agree on, and for its tag if there is one. */
function checkRelease(version, { projectLine = PROJECT_LINE, tag } = {}) {
    mkdirSync(COPIES_FOLDER, { recursive: true });
    const root = mkdtempSync(join(COPIES_FOLDER, 'release-check-'));
    try {
        mkdirSync(join(root, CHECKS_FOLDER), { recursive: true });
        for (const file of COPIED_FILES) {
            copyFileSync(join(repositoryRoot, CHECKS_FOLDER, file), join(root, CHECKS_FOLDER, file));
        }
        writeFileSync(join(root, TOC_FILE), `## Version: ${version}\n${projectLine}\n`);
        const heading = `## [${version}] - 2026-03-01`;
        writeFileSync(join(root, CHANGELOG_FILE), `${heading}\n\n- Hello.\n\n${heading} (Español)\n\n- Hola.\n`);
        // Always set, because these tests also run in GitHub Actions for a real tag.
        const env = { ...process.env, GITHUB_REF_TYPE: tag ? 'tag' : 'branch', GITHUB_REF_NAME: tag ?? 'develop' };
        return spawnSync(process.execPath, [join(root, CHECKS_FOLDER, 'release.mjs')], { encoding: 'utf8', env });
    } finally {
        rmSync(root, { recursive: true });
    }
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
