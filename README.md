# Levelkin

A World of Warcraft addon with a pixel art pet that levels up with you: a murloc hatchling, a little Void
hatchling or a kitten that reacts to what you do. It stands on a small bar with the time left to your next
level, and behind it there is the leveling history of every character on your account.

Supports **Retail (Midnight)**, **WoW: Forever**, **Classic Era / Anniversary** and the
**Classic progression** realms from a single package. Available in **English**, **Spanish**,
**French**, **German**, **Brazilian Portuguese** and **Italian**.

## Install

Get it from [CurseForge](https://www.curseforge.com/wow/addons/xpledger) with any addon manager, or download the zip of the
[latest release](https://github.com/enylrad/Levelkin/releases/latest) and unpack its `Levelkin` folder into
`Interface\AddOns` of your game. Then type `/levelkin`, or `/xpl`.

Found a bug or have an idea? [Open an issue](https://github.com/enylrad/Levelkin/issues/new/choose). To work on the
addon, see [CONTRIBUTING.md](CONTRIBUTING.md).

## Features

- **Pet** (optional, asked on the first login): a pixel art companion that levels up with
  you. Pick a murloc hatchling, Nihil, a little Void hatchling, or Purragon, a kitten that
  says no word: it only purrs, meows and hisses, and what follows about lines is for the other two.
  - It can cheer you on now and then (off by default, every 20 seconds to 30 minutes) with
    text in its speech bubble that fits what you are doing: fighting, low on health,
    questing, in a dungeon or a battleground, swimming, fishing, riding, flying, dancing,
    resting, dead, about to level up, at the level cap... Over 300 lines per pet, and none comes
    back until it has said the rest of its kind. Click it and it talks too; keep clicking and it gets
    annoyed in its own way (push Nihil too far and it turns into a Void horror for a few
    seconds; Purragon warns you with its paw, turns its back and hides in its box, and if you go on
    it bursts into a dragon of sand). The murloc talks mostly in murloc; Nihil is a sweet pessimist,
    with an optional unfiltered voice that mocks how you play. Their language, and with it their
    name, can differ from the addon's.
  - It keeps count of your deaths (the game's *Total deaths* statistic where the client has
    it) and tells you on each one (optional), with special lines
    on the 5th, 10th, 20th... and 100th death. With the friends ranking on, it also tells you
    when one of your Battle.net friends dies or levels up (with Purragon, a notice on the screen does).
  - It reacts to what you do: greets you when you log in, cheers on a level up, parties on an
    achievement, fights in combat (and panics at low health where the game shows it), celebrates a win or wipes its
    brow when you run away, is knocked out when you die and floats as a ghost until you are
    back, walks when you move, runs when something makes you faster on foot, hides when you are in
    stealth (the murloc in a bush, Nihil in a rift, Purragon under a box) and hurries and jumps with
    it if you do, rides when you ride or fly (the murloc on a turtle, Nihil on a rift of the Void,
    Purragon in a saddlebag), swims, dives while you have air, gasps when it runs out, fishes and
    eats the catch, sleeps while you are away, rests with a mug in inns, jumps and lands when you
    do, celebrates the bosses you beat, dances with your `/dance` until you move and copies emotes
    like `/wave` or `/roar`.
  - When nothing happens it yawns, juggles fish or scratches its head, and it gets nervous
    when the level bar is almost full. Purragon also washes itself, and catches a star when you level up.
  - A welcome window lets you meet the three and choose one, or none, the first time you play
    with the addon. The language it speaks and the style of the interface are chosen
    there too, and you hear and see them at once.
    `/xpl welcome` opens it again.
  - It stands on the bar, and the two move and lock together. Unlike the bar it stays at the
    level cap (optional), where a **right-click** on it opens your history, and it also stays if you hide the bar.
  - Drag it anywhere (or move it from Edit Mode on Retail). It has its own page in the
    options with an animated preview.
- **Bar**: a small box with your level, the time to level, your progress, and an XP bar with the
  rested overlay and, in gold, the experience of the completed quests waiting to be turned in.
  The pet stands on it, if you want one.
  - Drag it anywhere, and the pet goes with it. **Right-click** to lock or unlock its position.
  - **Left-click** opens the main window. Hover for a detailed summary, with the bar of the
    level on top: what is left of it in time, kills, quests and runs, your pace, the rested and
    quest experience that is not added yet, and the session.
- **Main window**, which opens and changes page softly
  - *Overview*: how far the next level is, with the rested experience and the quests ready to turn
    in, the time to get there, and about how many kills, quests or runs it takes. Below, the
    XP/hour of the session in time blocks and the progress over time (session, 24 hours, 7 days or
    all).
  - *Levels*: what each level took, in a graph and in a table (played, real time, XP, where it came
    from), optionally compared against another character, and tiles for current level, recent pace,
    total and comparison. Hover a level or a tile for details.
  - *Origin*: where the experience comes from, in four pages. *Sources* (monsters, quests,
    exploration, pet battles, other, and open world, dungeons, raids, battlegrounds, scenarios and
    delves), *Zones* (XP, kills, quests and XP/hour of each one), *Prey* (most killed creatures and
    best rewarded quests) and *Runs* (every dungeon, delve and scenario run with its duration, XP
    and XP/hour, and the best one in green).
  - *Stats*: over forty statistics, in three pages. *Figures* (levels, sessions, instances,
    experience, combat and quests, each in its group), *When* (XP per weekday and per hour, with
    the best one marked, best day, streaks) and *Records* (how far the level goal and the
    session goal are, and the account records: best session, best hour, biggest gain, best run and
    the fastest time of every level).
  - *Characters*: how many you have, the highest, the time played with all of them and how many are
    fully rested. Then every tracked character with level, played time, average time per
    level, estimated rested experience (it keeps growing while offline) and when it was
    last seen. Export a character's levels as CSV. While sharing is on, a second page, *Friends*,
    shows your characters and your friends', sorted by deaths, level, XP per hour, leveling speed
    (levels per hour played) or optimization (levels per active hour, AFK left out). Click a row to
    compare it with the character you are playing, with the better value of each figure marked:
    level, XP per hour, time to level, optimization, speed, time played, deaths, kills, quests,
    runs and XP share by source.
  - The list at the top of the window chooses the character that the tabs show. The statistics,
    the zones and the prey can also be the ones of the whole account, and then each best names the
    character that holds it.
- **Friends ranking** (optional, off by default): your Battle.net friends who use Levelkin
  with sharing on see each other in the *Characters* tab, and can be told when one of them dies
  ("Brunna just died") or levels up ("Brunna reached level 30"). The data travels hidden over
  Battle.net and only reaches the friends who share. To find them, the addon asks your
  friends online, and that question only carries the name and class of your character. The
  ranking shares the level and progress of each character, deaths, XP/hour, optimization,
  time to level, time played, kills, quests, runs and XP share by source.
- **Goals and alerts**: a level goal with an optional deadline (projected from your recent
  pace) and an experience goal per session. Alerts when a goal is reached or the
  rested pool runs out, in the chat and in a small box at the top of the screen, which goes away
  on its own or with a click. Plus a message in the chat every 10 levels.
- **Session summary**: the last session is summarized at login, and `/xpl session` compares
  the current one with the previous.
- **Level up summary**
  - *On screen* (WoW: Forever): a wide band over your character with your portrait, how long the last level took
    and if it was faster than the one before, the stats gained, the new abilities and the recommended zones,
    side by side. It goes away on its own, waits while the mouse is over it and
    closes on click. Each part can be turned off. `/xpl levelup demo` shows it in any version of the game.
  - *In chat*: played and real time spent on the level and its main source.
- **Options** in the game's AddOns settings: language, interface style, rate window, idle
  threshold, bar, level up summary, goals and alerts, friends ranking, pet and data.
  Its three pages have the game's own controls, its search and its button for the defaults, and
  explain the options when you point at them.
- **Your data**: a page of the options shows how much each character takes, copies them and
  your options as a text, to keep it or to take it to another computer, and deletes what you no
  longer want. Your friends never go in that text. It also brings a text in: it shows what is in
  it, and you choose character by character. What you have is never replaced without asking, and
  the characters of another version of the game are not mixed with yours.
- **Two interface styles**
  - *Blizzard* (default): built from the game's own templates, fonts and art, so the addon
    looks native in every client: Retail frames on Retail, Forever's art on Forever (the tabs are
    at the side there, as in its character window), the
    classic dialogs on older clients. Missing templates fall back to classic Blizzard art.
  - *Minimal*: a flat, compact look. Changing the style reloads the interface.
- **Data Broker** feed for Titan Panel, ElvUI, Bazooka and similar, and an entry in the
  Retail/Forever addon compartment.

## Commands

| Command | Action |
| --- | --- |
| `/xpl`, or `/levelkin` | Open or close the main window |
| `/xpl options` | Open the options |
| `/xpl lock` / `/xpl unlock` | Lock or unlock the bar |
| `/xpl show` / `/xpl hide` | Show or hide the bar |
| `/xpl reset` | Move the bar back to the center |
| `/xpl goal <level> [days]` | Set a level goal, optionally with a deadline |
| `/xpl goal session <xp>` | Set an experience goal per session (`0` turns it off) |
| `/xpl goal` / `/xpl goal clear` | Show or remove the level goal |
| `/xpl session` | Summary of the current session |
| `/xpl export [runs]` | Copy your levels (or runs) as CSV |
| `/xpl pet` | Show or hide the pet |
| `/xpl pet demo` | Play every animation of the pet |
| `/xpl welcome` | Open the welcome window, to choose your pet and the style again |
| `/xpl notices` | Show some notices, with sample data |
| `/xpl levelup` / `/xpl levelup demo` | Preview the level up summary, with your level or with sample data |
| `/xpl friends` | Diagnostics of the friends ranking: who shares, and what was sent, received and dropped |
| `/xpl friends hello` / `/xpl friends test` | Look for your friends now, or send a message to yourself |
| `/xpl debug` | Turn the debug log on or off |
| `/xpl log` / `/xpl log clear` | What the addon costs and the last lines of the debug log, or empty it |
| `/xpl help` | List the commands |

## How it works

- **Rate**: XP/hour over a rolling window (15 minutes by default). Gaps without experience
  longer than the idle threshold only count up to the threshold, so a break does not ruin
  the estimate. The session survives a `/reload` or a quick relog.
- **Time per level**: `/played` reports the time spent on the current level, so the played
  time of a level is exact even if the addon was installed mid-level. The reply is read
  silently (can be turned off in the options).
- **Experience sources**: the game does not say where experience comes from, so each gain is
  matched with what happened around it: the kill message, the quest turn-in, the exploration
  message, or a pet battle. The activity comes from the instance type you are in.
  Message patterns are built from the client's own strings, so it works in any language.
- **Rested experience of alts**: the pool is saved each time it changes and grows offline with the game
  rules: 5% of the level bar every 8 hours in an inn or city (a quarter of that elsewhere),
  up to 150%.
- **Runs**: entering a party or scenario instance starts a run; it ends when you leave.
  Coming back to the same instance within 10 minutes (a corpse run) continues it, unless the
  run was completed or the instance was reset.
- **Characters**: a new character with the name of a deleted one starts from zero, and the history
  of the old one is kept as "Name (2)".
- **Level cap**: at the maximum level the addon goes passive. Nothing new is recorded and the
  bar is hidden, but a right-click on the pet, the Data Broker feed and `/xpl` still open the panel
  with the leveling history of the character and the rested experience of the alts. A line in the chat
  says so when you get there. `/xpl lock` and `/xpl unlock` lock the pet.

### Known limitations

- Since Midnight, chat payloads can be hidden from addons while in combat or in instances.
  Levelkin never reads them in that case: experience gained in or right after combat is
  counted as monsters, which is correct for nearly every case.
- Since Midnight the kill message is often hidden in combat and in instances, so the
  creature ranking of the *Origin* tab misses those kills on Retail. The when/where/prey
  statistics start counting with the version that introduced them.
- On WoW: Forever a character is identified by first name and surname, so two characters
  with the same first name are kept apart. Characters tracked by older versions are
  matched to the first one that logs in with that first name.
- Levels gained before installing the addon have no history. The level that was in progress
  when tracking started is marked as *partially tracked* (its played time is still exact).

## Development

The repository can be linked into every installed flavor with a directory junction:

```powershell
./tools/link-wow.ps1                                   # all flavors in the default WoW folder
./tools/link-wow.ps1 -WowRoot "D:\World of Warcraft"   # custom installation folder
./tools/link-wow.ps1 -Remove                           # remove the links
```

Then `/reload` in game after each change. Enable Lua errors with `/console scriptErrors 1`.

The pets' sprite sheets (`Media/Pet/*.tga`) are generated from code. Edit the drawing and the poses
in `tools/pet/murloc-art.js`, `tools/pet/void-art.js` or `tools/pet/kitten-art.js`, or how the first two hide in
`tools/pet/hide-art.js`, or the rage form of Nihil
and its burst in `tools/pet/rage-art.js` and `tools/pet/burst-art.js`, or the sand dragon and what goes around
it in `tools/pet/dragon-art.js` and `tools/pet/sand-art.js`, and rebuild them with Node (no dependencies).
The script also writes `tools/pet/preview.png`, and one more for each large sheet, to review the result:

```powershell
node tools/pet/build-pets.js
```

Commit the images with the drawing: `npm run check` fails if they are not the ones it makes, or if the addon
shows a cell that is empty.

What the pets say lives in `Locales/PetPhrases_<locale>.lua`.

### Checks

Once after cloning, install the tools and turn on the git hooks (needs Node.js, the version in `.nvmrc`):

```powershell
./tools/setup.ps1
```

Then every check runs with one command, and `npm run format` formats the code:

```powershell
npm run check
```

It runs the linter (luacheck), the formatter (StyLua), the checks of the locales, the TOC and the version,
and the tests, in Lua 5.1 and against a made-up game: `npm run test:core` tests the logic of `Core/`, and
`npm run test:ui` walks through the whole addon, with an interface that draws nothing. After a refactor,
`npm run compare:ui` says what the interface does differently from `develop`.
The hooks in `.githooks` run the formatter and the linter on each commit and every check on each push, and
CI runs them again on every pull request.

To try a build in the game before it is published, download the `Levelkin` artifact of the pull request's CI
run: it is the addon packaged as a release would be.

### Structure

`Levelkin.toc` lists every file in the order the game loads it.

```
Core/     namespace, events and message bus, localization, compatibility layer, database, what was saved with
          the old name, preferences, debug log, tracker (rate engine), source attribution, level history,
          rested estimate, quest log experience, instance runs, records, goals and alerts, session
          summaries, statistics, deaths, friends ranking (messages, figures, queue, rows, report), the data as
          a text and how much it takes,
          what each level up gives (stats, class abilities, recommended zones), CSV export,
          easing and curves, what the pet is doing
Locales/  enUS (base), esES (also used for esMX), frFR, deDE, ptBR and itIT, and what the pets say
UI/       theme facade, skins (Blizzard, Minimal), bar, notices, tooltip, welcome,
          graph widget, level-up summary, main panel, views (overview, levels, characters, sources,
          runs, stats, records, friends), pets (sprite, rage form and what flies around it, effects,
          speech, clicks and rage, states, frame, situation of the player), options (main page, pages of the pet
          and of the data), data broker
Legacy/   the folder of the old name, XPLedger, packaged beside this one: it has no code, and brings what the
          players had saved
Dev/      the probe, which asks the game what it answers, and what the pet hides. It is not packaged
Media/    pet sprite sheets (generated by tools/pet), the line of the graphs (by tools/graph) and the icon
          (by tools/icon)
Libs/     LibStub, CallbackHandler-1.0, LibDataBroker-1.1 (vendored, never edited)
tools/    linking into the game, setup, the checks of npm run check, the comparison of the interface
          with another version, the pet art, the line of the graphs, the icon
tests/    the tests of Core/, a walk through the whole addon, and the made-up game they run against
tooling/  the guards behind the git hooks
docs/     how a change is made (WORKFLOW.md), how a version is published (RELEASING.md), what the game
          answered and how good the proof is (KNOWLEDGE.md), and what is still to be done (ROADMAP.md): a
          pull request that finishes something takes it out
```

Adding a language: copy `Locales/enUS.lua` and `Locales/PetPhrases_enUS.lua`, translate the values,
register both in the TOC, with its `Notes` and `Category`, add its code to `ns.AVAILABLE_LOCALES` in
`Core/Locale.lua` and to the languages of `tools/checks/toc.mjs`, and its name (`LANGUAGE_`) to every language.

## License

Copyright (C) 2026-2027 enylrad and the contributors of Levelkin.

The addon is free software, the drawings of its pets included, under the GNU Lesser General Public License v3.0
(LGPL-3.0). See [LICENSE](LICENSE) for the LGPL terms and [COPYING](COPYING) for the GNU GPL v3 they build on. The
libraries in `Libs/` belong to their own authors.

To reuse it, keep the author, say what you changed, and give yours another name and another icon:
[NOTICE.md](NOTICE.md) has the exact terms.

World of Warcraft, its murlocs and the rest of its world belong to Blizzard Entertainment, and this license does not
cover them. Levelkin is made by players: Blizzard neither makes it nor endorses it.
