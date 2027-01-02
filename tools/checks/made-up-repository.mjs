// For the tests of the checks. A check reads the files of the repository it is in, so a test runs a copy of it in a
// made-up one.
import { spawnSync } from 'node:child_process';
import { copyFileSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { repositoryRoot } from './lib.mjs';

const CHECKS_FOLDER = join('tools', 'checks');
/** Ignored by git, and inside the repository so that the copy finds node_modules. */
const COPIES_FOLDER = join(repositoryRoot, '.release');

/**
 * Runs a check on `files`, the text of each one by its path, and returns how the process ended. `scripts` are the check
 * and what it imports from its folder, and `env` what is added to the environment.
 */
export function runCheckOn(files, scripts, env = {}) {
    mkdirSync(COPIES_FOLDER, { recursive: true });
    const root = mkdtempSync(join(COPIES_FOLDER, 'made-up-'));
    try {
        mkdirSync(join(root, CHECKS_FOLDER), { recursive: true });
        for (const script of scripts) {
            copyFileSync(join(repositoryRoot, CHECKS_FOLDER, script), join(root, CHECKS_FOLDER, script));
        }
        for (const [path, text] of Object.entries(files)) {
            mkdirSync(dirname(join(root, path)), { recursive: true });
            writeFileSync(join(root, path), text);
        }
        const command = [join(root, CHECKS_FOLDER, scripts[0])];
        return spawnSync(process.execPath, command, { encoding: 'utf8', env: { ...process.env, ...env } });
    } finally {
        rmSync(root, { recursive: true });
    }
}
