// A message that is not in ns.MESSAGES fails when its line runs, and the other tests do not run every line. This one
// reads the code instead.
import assert from 'node:assert/strict';
import test from 'node:test';
import { listFiles, parseLua, stringValue, walk } from '../tools/checks/lib.mjs';

const HOME = 'Core/Core.lua';
const PREFIX = 'XPL_';

const isTable = (node) => node.type === 'MemberExpression' && node.identifier.name === 'MESSAGES';

const defined = new Set();
walk(parseLua(HOME), (node) => {
    if (node.type === 'AssignmentStatement' && isTable(node.variables[0])) {
        const [table] = node.init[0].arguments;
        table.fields.forEach((field) => defined.add(field.key.name));
    }
});

const used = [];
const writtenByHand = [];
for (const file of listFiles('.', '.lua')) {
    walk(parseLua(file), (node) => {
        const place = `${file}:${node.loc?.start.line}`;
        if (node.type === 'MemberExpression' && isTable(node.base)) {
            used.push({ name: node.identifier.name, place });
        } else if (node.type === 'StringLiteral' && file !== HOME && stringValue(node).startsWith(PREFIX)) {
            writtenByHand.push(`${place} ${stringValue(node)}`);
        }
    });
}

test('every message that the code names exists', () => {
    const unknown = used.filter(({ name }) => !defined.has(name)).map(({ name, place }) => `${place} ${name}`);
    assert.deepEqual(unknown, []);
});

test('every message that exists is used', () => {
    const names = new Set(used.map(({ name }) => name));
    assert.deepEqual([...defined].filter((name) => !names.has(name)), []);
});

test('no message is written by hand', () => {
    assert.deepEqual(writtenByHand, []);
});
