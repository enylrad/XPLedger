// Refuses a version that the TOC, the changelog and the tag do not agree on.
//
// The TOC version is what players see in the options, the top entry of the changelog is what CurseForge shows as
// the notes of the file, and the tag is what publishes. Any of them left behind ships wrong and cannot be taken
// back. The notes are for players, so every version has them in English and in Spanish.
import { ADDON_NAME, createReport, readText } from './lib.mjs';

const TOC_FILE = `${ADDON_NAME}.toc`;
const CHANGELOG_FILE = 'CHANGELOG.md';
const TAG_PREFIX = 'v';
/** The marker of the Spanish entry of a version: "## [0.5.1] - 2026-12-02 (Español)". */
const SPANISH_MARKER = '(Español)';

const report = createReport('release');

const tocVersion = readText(TOC_FILE).match(/^## Version:\s*(\S+)\s*$/m)?.[1];
if (!tocVersion) {
    report.problem(`${TOC_FILE}: "## Version:" is missing.`);
} else if (!/^\d+\.\d+\.\d+$/.test(tocVersion)) {
    report.problem(`${TOC_FILE}: the version "${tocVersion}" is not three numbers, such as 0.5.1.`);
}

const headings = [...readText(CHANGELOG_FILE).matchAll(/^## \[([^\]]+)\] - (\d{4}-\d{2}-\d{2})(.*)$/gm)].map(
    ([, version, date, rest]) => ({ version, date, isSpanish: rest.includes(SPANISH_MARKER) }),
);
const newest = headings[0];
if (!newest) {
    report.problem(`${CHANGELOG_FILE}: no "## [version] - date" heading was found.`);
} else if (tocVersion && newest.version !== tocVersion) {
    report.problem(`${CHANGELOG_FILE}: its newest entry is ${newest.version}, but ${TOC_FILE} says ${tocVersion}.`);
} else {
    const entries = headings.filter((heading) => heading.version === newest.version);
    if (!entries.some((heading) => !heading.isSpanish)) {
        report.problem(`${CHANGELOG_FILE}: ${newest.version} has no entry in English.`);
    }
    if (!entries.some((heading) => heading.isSpanish)) {
        report.problem(`${CHANGELOG_FILE}: ${newest.version} has no entry in Spanish, marked "${SPANISH_MARKER}".`);
    }
}

// GitHub Actions sets these when the workflow runs for a tag.
const tag = process.env.GITHUB_REF_TYPE === 'tag' ? process.env.GITHUB_REF_NAME : undefined;
if (tag !== undefined && tocVersion && tag !== TAG_PREFIX + tocVersion) {
    report.problem(`the tag is ${tag}, but ${TOC_FILE} says ${tocVersion}: the tag must be ${TAG_PREFIX}${tocVersion}.`);
}

report.finish(`${tocVersion} in ${TOC_FILE} and ${CHANGELOG_FILE}${tag === undefined ? '' : `, and in the tag ${tag}`}.`);
