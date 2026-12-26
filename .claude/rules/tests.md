# Writing tests

**A test is useful if it fails when the behavior breaks.** Coverage only says that the code ran.

Nothing here can run the game. A test loads the Lua of `Core/` outside it, with the API of the game replaced by
made-up answers, so only logic can be tested. No coverage figure is asked for: no tool measures it without a native Lua,
and `UI/` only runs inside the client.

| What | How it is checked |
| --- | --- |
| Logic in `Core/`: rates, goals, statistics, history, sessions, runs, records, export | A test, through the interface of its module |
| What is saved: defaults, migrations, merging of characters | A test that loads data as an earlier version saved it |
| Messages from other players (`Core/Ranking.lua`) | A test with malformed, oversized and hostile input |
| `Core/Compat.lua` and `UI/` | In the game, by the owner. Say on which flavors |
| Texts, the TOC and the version | `npm run check` |

- Test what a player or another module would notice, not how it is done inside: rewriting the code without changing what
  it does breaks no test.
- Write the expected value by hand. Calculating it with the same code proves nothing.
- Include what is awkward: nothing yet, zero, the level cap, a level gained twice at once, a value the game gives as 0
  or nil at login and logout, the same event twice, events out of order.
- Replace only what is outside: the API of the game and the clock.
- A fixed fault in `Core/` starts with the test that shows it.
- Moving logic to `UI/` to avoid a test, or a test that checks nothing, is cheating.
