# Writing tests

**A test is useful if it fails when the behavior breaks.** Coverage only says that the code ran.

Nothing here can run the game. A test loads the Lua of the addon outside it, with the API of the game replaced by
made-up answers: the logic of `Core/` is tested, and `UI/` is walked through. No coverage figure is asked for: no tool
measures it without a native Lua.

`npm run test:core` runs every `tests/*_test.lua` in Lua 5.1, each test in a new one, once as Retail and once as
Forever: `game.key` is the name the addon gives the character in each. A file starts with
`local suite = ...` and gets from it `test`, `equal`, `load` (the addon, before any event), `login` (with the saved
variables given) and `game`, which is `tests/game.lua`: the player, the clock, the timers and the events. When `Core/`
starts using another API of the game, its answer is added there as the client gives it, checked on warcraft.wiki.gg.
An error inside a module or a handler does not stop the addon, but it fails the test, unless the test expects it and
takes it with `game.takeErrors()`. Three more run with them and only read the code. `tests/messages.test.mjs`: every
message it names is in `ns.MESSAGES`. `tests/promises.test.mjs`: nothing in it writes to anybody, invites, searches or
runs a macro, and only `Core/Compat.lua` names the functions that send the messages of the ranking.
`tests/pet_states.test.mjs`: every state of the pet has a text.

`npm run test:ui` goes through the whole addon in every style as a player would: `tests/ui/walk.lua` types, clicks
what is on the screen by its text, and sends the events of the game. The interface of the game is
`tests/ui/widgets.lua`, and its options are `tests/ui/options.lua`: it draws nothing and writes down each call the
addon makes to it. So it says that nothing fails and what is asked of the game, and never how it looks. A method of a
widget that is not there is nil, as in the game, and the ones that come with a template are only in the frames that
use it. When `UI/` starts using another method or a global of the game, it is added there after reading in the source
of the client ([Gethe/wow-ui-source](https://github.com/Gethe/wow-ui-source)) that it exists in every family.
Something new that the player can do is added to the walk.

**A refactor of `UI/` is proved with `npm run compare:ui`**: the same walk through this version and through the commit
of `develop` the branch comes from, or another one (`npm run compare:ui -- <commit>`), and every call that differs. A
refactor shows none. In a change that players see, they are the change: read them.

| What | How it is checked |
| --- | --- |
| Logic in `Core/`: rates, goals, statistics, history, sessions, runs, records, export | A test, through the interface of its module |
| What is saved: defaults, migrations, merging of characters | A test that loads data as an earlier version saved it |
| Messages from other players (`Core/Ranking.lua`, `Core/Ranking/`) | A test with malformed, oversized and hostile input |
| `UI/` goes on without an error, in every style, and what the player is told | `npm run test:ui` |
| `UI/` does the same after a refactor | `npm run compare:ui` |
| `Core/Compat.lua`, and how `UI/` looks and answers | In the game, by the owner. Say on which flavors |
| Texts, the TOC and the version | `npm run check` |

- Test what a player or another module would notice, not how it is done inside: rewriting the code without changing what
  it does breaks no test.
- Write the expected value by hand. Calculating it with the same code proves nothing.
- Include what is awkward: nothing yet, zero, the level cap, a level gained twice at once, a value the game gives as 0
  or nil at login and logout, the same event twice, events out of order.
- Replace only what is outside: the API of the game and the clock.
- A fixed fault in `Core/` starts with the test that shows it.
- Moving logic to `UI/` to avoid a test, or a test that checks nothing, is cheating.
