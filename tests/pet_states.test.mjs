// A text that is missing is shown as its own name, and the name of a state is only seen in the tooltip of the pet while
// it lasts. This reads the code instead.
import assert from 'node:assert/strict';
import test from 'node:test';
import { readText } from '../tools/checks/lib.mjs';

test('every state of the pet has a text', () => {
    const code = readText('Core/PetState.lua');
    const reactions = [...code.matchAll(/\bstate = "(\w+)"/g)];
    const [resolve] = /^function PetState:Resolve[\s\S]*?^end$/m.exec(code);
    const situations = [...resolve.matchAll(/"(\w+)"/g)];
    const states = new Set([...reactions, ...situations].map(([, state]) => state));
    assert.ok(states.size > 20, `only ${states.size} states were found`);
    const texts = readText('Locales/enUS.lua');
    assert.deepEqual([...states].filter((state) => !texts.includes(`    PET_STATE_${state} = `)), []);
});
