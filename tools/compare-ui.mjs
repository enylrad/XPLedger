// Says what the interface does differently from another version of the addon, call by call: a refactor shows nothing.
//
//   npm run compare:ui                 with the commit of develop this branch comes from
//   npm run compare:ui -- <commit>     with any other
//
// Both versions go through the same walk (tests/ui/walk.lua), the one of the files on disk. It ends with an error if
// something differs, which is right for a change that players see: read the differences then.
import { execFileSync, spawnSync } from 'node:child_process';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { FLAVORS, VISITS, walk } from '../tests/ui/walk.mjs';
import { repositoryRoot } from './checks/lib.mjs';

const SHOWN_LINES = 20;
const LARGEST_OUTPUT = 256 * 1024 * 1024;

function git(...command) {
    return execFileSync('git', command, { cwd: repositoryRoot, encoding: 'utf8', maxBuffer: LARGEST_OUTPUT });
}

const commit = process.argv[2] ?? git('merge-base', 'HEAD', 'origin/develop').trim();
const textsBefore = new Map();
/** The text of a file at that commit. Every walk asks for all of them again. */
function readBefore(path) {
    if (!textsBefore.has(path)) {
        textsBefore.set(path, git('show', `${commit}:${path}`));
    }
    return textsBefore.get(path);
}
console.log(`compare: with ${git('log', '-1', '--format=%h %s', commit).trim()}`);

const folder = mkdtempSync(join(tmpdir(), 'compare-ui-'));
let differs = false;
for (const flavor of FLAVORS) {
    for (const visit of VISITS) {
        const [before, now] = [await walk(flavor, visit, readBefore), await walk(flavor, visit)];
        const files = Object.entries({ before, now }).map(([version, { calls, errors }]) => {
            const file = join(folder, `${flavor}, ${visit}, ${version}.txt`);
            writeFileSync(file, `${calls.join('\n')}\nerrors:\n${errors}\n`);
            return file;
        });
        const options = ['diff', '--no-index', '--no-color', '--unified=0', ...files];
        const { stdout } = spawnSync('git', options, { encoding: 'utf8', maxBuffer: LARGEST_OUTPUT });
        const changes = stdout.split('\n').filter((line) => /^[+-](?![+-]{2} )/.test(line));
        differs ||= changes.length > 0;
        console.log(`${flavor}, ${visit}: ${now.calls.length} calls, ${changes.length} differ`);
        changes.slice(0, SHOWN_LINES).forEach((line) => console.log(`  ${line}`));
    }
}
if (differs) {
    console.log(`compare: something differs. Every call of both versions is in ${folder}`);
    process.exitCode = 1;
} else {
    rmSync(folder, { recursive: true });
    console.log('compare: the interface does the same.');
}
