// The addon promises that it never plays for the player and sends nothing to anybody unless the player turns sharing
// on. Here is what would break it. That sharing starts turned off is in tests/ranking_test.lua.
//
// It reads the code, so it also finds what no test runs, and it refuses the name and not only the call: a function kept
// in a variable is a call that this would miss. It cannot find a name that the code puts together from pieces.
import assert from 'node:assert/strict';
import { describe, test } from 'node:test';
import { listFiles, parseLua, parseLuaText, stringValue, walk } from '../tools/checks/lib.mjs';

const FORBIDDEN = new Set([
    // Writes in the chat, or to somebody.
    'SendChatMessage',
    'SendCautionaryChatMessage',
    'SendWhisper',
    'BNSendWhisper',
    'ChatEdit_SendText',
    'SendText',
    'DoEmote',
    'PerformEmote',
    'C_Club',
    // Sends what no chat shows.
    'SendAddonMessage',
    'SendAddonMessageLogged',
    'SendGameData',
    'BNSendGameData',
    // Invites, accepts or throws out.
    'InviteUnit',
    'InviteToGroup',
    'InviteFriend',
    'BNInviteFriend',
    'SendTitleFriendInviteByName',
    'SendVerifiedBattleNetFriendInvite',
    'RequestInviteFromUnit',
    'ConfirmInviteUnit',
    'ConfirmInviteTravelPass',
    'ConfirmRequestInviteFromUnit',
    'AcceptGroup',
    'UninviteUnit',
    'GuildInvite',
    'Invite',
    'Uninvite',
    'AddFriend',
    'AddOrRemoveFriend',
    // Searches, or changes what the player advertises.
    'Search',
    'SearchFriends',
    'SendWho',
    'CreateListing',
    'UpdateListing',
    // Does any of the above.
    'RunMacro',
    'RunMacroText',
    'RunScript',
    'loadstring',
]);

/** The only files that may name one of them, and which. */
const ALLOWED = {
    // The messages of the friends ranking.
    'Core/Compat.lua': ['SendGameData', 'BNSendGameData'],
    // The pet answers the emotes of the player: it listens to these with hooksecurefunc.
    'UI/Pet/Situation.lua': ['DoEmote', 'PerformEmote'],
};

/** A name of the game written as a text, such as "C_LFGList.Search". A sentence that has one of the words is not. */
const PATH = /^[\w.:]+$/;

/** The forbidden names in the syntax tree of some Lua, as { line, name }. */
function findForbidden(tree) {
    const found = [];
    walk(tree, (node) => {
        const text = node.type === 'StringLiteral' ? stringValue(node) : node.name;
        if (typeof text === 'string' && PATH.test(text)) {
            const names = text.split(/[.:]/).filter((name) => FORBIDDEN.has(name));
            names.forEach((name) => found.push({ line: node.loc.start.line, name }));
        }
    });
    return found;
}

/** What breaks a promise in the code of a file, as "file:line: name". */
function brokenPromises(file, tree) {
    const allowed = ALLOWED[file] ?? [];
    return findForbidden(tree)
        .filter(({ name }) => !allowed.includes(name))
        .map(({ line, name }) => `${file}:${line}: ${name}`);
}

test('the addon never writes to anybody, invites, searches or runs a macro', () => {
    const files = listFiles('.', '.lua');
    assert.notEqual(files.length, 0);
    assert.deepEqual(files.flatMap((file) => brokenPromises(file, parseLua(file))), []);
});

test('a file is only allowed what it uses', () => {
    for (const [file, allowed] of Object.entries(ALLOWED)) {
        const used = new Set(findForbidden(parseLua(file)).map(({ name }) => name));
        assert.deepEqual(allowed.filter((name) => !used.has(name)), [], file);
    }
});

describe('a broken promise is found', () => {
    const BROKEN = {
        'a call': ['SendChatMessage("hello", "GUILD")', '1: SendChatMessage'],
        'a call of a table of the game': ['local _\nC_LFGList.Search(1)', '2: Search'],
        'a function kept for later': ['local send = C_BattleNet.SendWhisper', '1: SendWhisper'],
        'a name in a text': ['C_PartyInfo["InviteUnit"]("Somebody")', '1: InviteUnit'],
        'a path in a text': ['Resolve("C_FriendList.SendWho")', '1: SendWho'],
        'a macro': ['RunMacroText("/wave")', '1: RunMacroText'],
        'a community of the game': ['C_Club.SendMessage(1, 1, "hello")', '1: C_Club'],
        'a message of the ranking out of its file': ['C_BattleNet.SendGameData(1, "a", "b")', '1: SendGameData'],
    };
    const file = 'Core/Ranking/Queue.lua';
    for (const [what, [lua, problem]] of Object.entries(BROKEN)) {
        test(what, () => assert.deepEqual(brokenPromises(file, parseLuaText(lua)), [`${file}:${problem}`]));
    }

    test('another one in the file that sends the messages', () => {
        const tree = parseLuaText('C_BattleNet.SendGameData(1, "a", "b")\nC_BattleNet.SendWhisper(1, "b")');
        assert.deepEqual(brokenPromises('Core/Compat.lua', tree), ['Core/Compat.lua:2: SendWhisper']);
    });
});

test('what looks like one and is not breaks no promise', () => {
    const lua = `
        local results = Enum.SendAddonMessageResult
        ns:SendMessage(ns.MESSAGES.ALERT, "Search the cave and Invite nobody")
        local finder = C_LFGList.GetAvailableActivities()
    `;
    assert.deepEqual(brokenPromises('Core/Zones.lua', parseLuaText(lua)), []);
});
