# Levelkin

Levelkin is an addon for World of Warcraft that tracks the experience rate of a character, estimates the time left to
level up and keeps the leveling history of every character of the account, with a pet that follows the progress and a
ranking shared between friends. It never plays for the player or touches a protected action, never loses what a
character has recorded, and sends nothing to anybody unless the player turns sharing on.

This file is about Levelkin. The rules that hold in any repository of the owner (working together, code, git) are in
`.claude/rules/general/`. Claude Code loads both; with another assistant, read them.

## Where things are

Read what the task needs, not everything.

| To | Read |
| --- | --- |
| Write Lua | [.claude/rules/lua.md](.claude/rules/lua.md) |
| Write or translate a text, a pet line or the release notes | [.claude/rules/texts.md](.claude/rules/texts.md) |
| Write a test, or know what is checked where | [.claude/rules/tests.md](.claude/rules/tests.md) |
| Know what loads, and in which order | [Levelkin.toc](Levelkin.toc) |
| Know how a flavor of the game differs | The header of [Core/Compat.lua](Core/Compat.lua) |
| Know what the game answered already, before asking the owner to try it, or note what was learned | [docs/KNOWLEDGE.md](docs/KNOWLEDGE.md) |
| Know what is still to be done, or note something for later | [docs/ROADMAP.md](docs/ROADMAP.md) |
| Follow the process, run the checks, try a change in the game, open a pull request | [docs/WORKFLOW.md](docs/WORKFLOW.md) |
| Publish a version, or handle a secret | [docs/RELEASING.md](docs/RELEASING.md) |
| Know what GitHub enforces on `develop` and `master` | [.github/rulesets/](.github/rulesets/) |

Claude Code loads `lua.md` and `texts.md` on its own when a task touches Lua, a text or the changelog.

## What is particular here

- Branches start from `develop`: `feature/<name>`, `fix/<topic>`, `docs/<topic>`, `build/<topic>` or
  `release/<version>`. `master` holds released versions only.
- Pull requests into `develop` are always squashed; releases reach `master` with a merge commit. A pull request from
  outside the project is welcome, and its squash keeps its author.
- **A `v*` tag publishes.** Pushing one uploads the addon to CurseForge within seconds, and it cannot be taken back.
  Never create or push a tag unless the owner says so, after trying the build in the game.
- **The game runs nowhere but in the game.** The tests run `Core/` against a made-up API (`npm run test:core`), and
  walk through the whole addon in a made-up interface that draws nothing (`npm run test:ui`). `npm run check` is every
  check there is: the linter, the formatter, the locales, the TOC, the version, the tests of the guards and those two.
  `npm run compare:ui`, which is not in it, proves that a refactor of `UI/` changes nothing. After that the owner
  tries the change in the game, which loads the checked-out branch through the links of `tools/link-wow.ps1`:
  `/reload`, with `/console scriptErrors 1`. Say what to try and on which flavors. Never say a change was verified in
  the game.
- **There are no previews.** Where the general rules ask for a preview of a screen, here the owner looks at it in the
  game, in both skins (Blizzard and Minimal). `/xpl pet demo` and `/xpl levelup demo` show the pet and the level-up
  notice without waiting for them.
- **Screenshots are a recommendation.** Where the general rules ask for them in light and dark, here they are welcome
  when the interface changes, one for each skin, and no pull request waits for them.
- The product speaks English, Spanish (the one of Spain), French, German, the
  Portuguese of Brazil and Italian.
- `gh` acts as the account of the owner, in the same call: `GH_TOKEN=$(gh auth token -u enylrad) gh …` in Git Bash, or
  `$env:GH_TOKEN = gh auth token -u enylrad; gh …` in PowerShell.
