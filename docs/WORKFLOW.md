# Workflow

How a change goes from an idea to `develop`, so that the last one is as good as the first. What holds in any repository
of the owner is in [git.md](../.claude/rules/general/git.md); this is what is particular here.

## The cycle of a change

1. **Decide.** A fix or a tool change needs nothing first. Something a player will see differently, such as a window or
   how the pet moves, is shown to the owner before it is coded: a drawing for how it looks, and a page that can be
   touched for how it moves.
2. **Build**, on a branch from `develop`: the logic in `Core/` with its test, then what is saved, then what `UI/` shows.
   A fixed fault starts with the test that shows it.
3. **Self-check.** `npm run check`, and the whole diff read again as if somebody else had written it.
4. **Try it in the game.** Only the owner can: say what to try, and on which games. What it teaches of the game is noted
   in [KNOWLEDGE.md](KNOWLEDGE.md). See below.
5. **Open the pull request**, with the documents updated in it, once no other is open.
6. **Correct** with new commits. **The owner approves and merges, always.**

## Checks

| Moment | What is checked |
| --- | --- |
| Claude runs a command | It does not skip the hooks, rewrite pushed history, push to the main branches, approve or merge |
| `git commit` | The branch, the message, and that the staged Lua is formatted and passes the linter |
| `git push` | The branch, that nothing is left uncommitted, and `npm run check` |
| Pull request | All of it again on a clean machine, with its title, and that the addon packages as a release would |

`npm run check` runs, in order: the linter (luacheck), the formatter (StyLua), the locales, the TOC, the version, the
tests of the guards, the tests of `Core/` and a walk through the whole addon in a made-up interface. Each one says the
file and what is wrong. `npm run format` formats the code.

`npm run compare:ui` is not one of them: it takes the same walk through the version on `develop` and says every call to
the interface that differs. The pull request of a refactor of `UI/` says that there is none.

`./tools/setup.ps1` prepares a clone once: the hooks, the tools of npm and the linter.

## Trying it in the game

Nothing here can run the game, so no check replaces this. What the game answered already is in
[KNOWLEDGE.md](KNOWLEDGE.md), with how good the proof is: look there first.

- `./tools/link-wow.ps1 -WowRoot "<World of Warcraft folder>"` links the clone into every installed game. The game then
  loads **the branch that is checked out**: do not switch branches while trying one.
- `/reload` loads a change. `/console scriptErrors 1` shows the errors of Lua.
- Try a change on the games it can behave differently in. Retail and Forever share the modern API, Classic Era and the
  Classic progression realms the older one: anything that touches `Core/Compat.lua` or `UI/` goes through at least one
  of each.
- `/xpl pet demo` and `/xpl levelup demo` show the pet and the level-up notice without waiting for them.
  `/xpl welcome` opens what a new player sees.
- To try exactly what would be published, download the `Levelkin` artifact of the pull request's CI run and unpack it
  into `Interface\AddOns`, in place of the link.

## Seeing what the pet hides

The kitten shows two of its gestures only with luck, and neither the demo nor the options tell of them. `/xpl secret`,
also of the developer, shows them at once: the sneeze while nothing happens, and the shadow while it sleeps (`/afk`).

## Asking the game

What no document says for sure is asked to the game with the probe, `Dev/Probe.lua`. It is a tool of the developer: the
packager leaves it out, and it speaks only English.

| Command | What it asks |
| --- | --- |
| `/xpl probe env` | The client, and what it hides from addons where the player is. Worth asking in the world, in an instance and in combat |
| `/xpl probe xp` | For ten minutes, what comes with each gain and each level, and when the bar, the level and the rested pool change. Kill, hand in a quest, discover a zone and level up |
| `/xpl probe friends` | For ten minutes, whether the messages of the ranking could go out, with one every five seconds to the own account and none to a friend. Go into an instance and fight a boss meanwhile. It also says whether the names of the friends online come with a surname and a realm |

Asking again what is still being watched starts it over. The last 40 reports are in `LevelkinDB.dev`, in
`WTF\Account\<account>\SavedVariables\Levelkin.lua` of the game, after a `/reload` or a logout. Each one says the client
and where it was asked, and holds no name, GUID, account or text that somebody wrote: of those, only the length. Each
line of a watch has the seconds since its start, and `order` says what the values at its end are.

The answer is noted in [KNOWLEDGE.md](KNOWLEDGE.md), in the pull request that uses it.

## The debug log

`Core/Trace.lua` tells why the addon said what it said, after it happened. It ships with the addon, off by default, and
a player who reports a fault can turn it on too.

| Command | What it does |
| --- | --- |
| `/xpl debug` | Turns the log on or off, like its option in "Data". It stays that way after a `/reload` |
| `/xpl log` | Tells what the addon takes of the processor and of the memory, and shows the last ten lines |
| `/xpl log clear` | Empties it |

The last 3,000 lines are in `LevelkinDB.log`, in the same file as the reports of the probe, after a `/reload`. Each one
has the moment, in epoch seconds, what happened and its values, which `WORDS` explains in that file. It holds no name of
a player, a creature or a place.

A `GAIN` is an experience and why it got its source:

```
1800000000 GAIN mob 100 100 10 world NAMED_KILL true kill -0.50 -
```

It went to the kills: 100 of experience, of the 100 that the kill gave, at level 10 and in the open world, because a
message named the creature. There was a fight, and the only hint at hand was that message, half a second before, without
an amount of its own. Each other hint adds three values more, also the ones that came too early to count.

Every five minutes, a `COST` has the share of the processor in percent, the milliseconds of the worst frame, and the
frames where the addon took more than 5 and more than 50 milliseconds.

## Pull requests

- **`develop` only takes squash merges**, and the title of the pull request is the commit that stays. GitHub makes whoever
  opened the pull request the author of that commit, also when they are from outside the project.
- **`master` only takes the merge commit of a release**: see [RELEASING.md](RELEASING.md).
- **One at a time**: `gh pr list --state open` says if there is another, and a non-empty list means stop. The pull
  requests Dependabot opens count too: it opens at most one for the actions and one for the npm tools, each with all
  its updates together.
- **About 400 lines written by hand.** Translations of texts already counted, pet lines in the second language,
  generated files and a formatting pass do not count.
- **Screenshots are recommended, not required**, when a change shows in the interface: in both skins (Blizzard and
  Minimal) if possible, with made-up names. A pull request is not held back for lacking them. They are kept outside the
  repository.
- **Never `gh pr create --fill`**: the description is the template, filled in. It is a draft while it isn't ready.
- **What is published under the owner's name has no em dashes.**

## Commits

- **Types:** `feat`, `fix`, `refactor`, `perf`, `docs`, `test`, `build`, `ci`, `chore`, `revert`.
- **Scope**, optional: a module or an area, such as `ranking`, `pet` or `release`.
- **Summary:** in lower case, imperative ("add", not "added"), no final period, 72 characters at most with the type and
  the scope.
- **Body**, optional: what changed and why, in plain technical prose. No attribution lines.

```
feat(pet): let the pet say how many deaths a friend has
fix(rested): keep the rested data when the logout save reads 0
chore(release): 0.5.2
```

## Documents

| Document | When it changes |
| --- | --- |
| `CLAUDE.md` and `.claude/rules` | A rule was missing, or is not needed any more |
| `README.md` | What the addon does, or how to work on it, changes |
| `docs/CURSEFORGE.md` | What the addon does changes. It is the description of the addon on CurseForge |
| `CHANGELOG.md` | In the pull request of each release: see [RELEASING.md](RELEASING.md) |
| `CONTRIBUTING.md` | How to take part changes |
| `docs/WORKFLOW.md` | Something in the process failed |
| `docs/ROADMAP.md` | Something is left for later, or is finished: the pull request that finishes it takes it out |
| `docs/RELEASING.md` | How to publish changes |
| `.github/rulesets` | With the ruleset on GitHub, in the same change |

`.claude/rules/general/` names nothing of this repository, so it can be copied as it is to any other of the owner. A new
rule goes there only if it would be true with another language and another product.
