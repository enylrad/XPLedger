# Roadmap

What is still to be done, and only that. A pull request that finishes something here takes it out, and what the owner
wants for later is added. What is done is told in the [changelog](../CHANGELOG.md).

Whatever changes how something looks or moves needs a prototype that the owner approves before it is coded.

## Approved

Each one is a pull request of its own, or a few, opened when no other is.

- **The addon is renamed to Levelkin**, last of all. Another one on CurseForge, XP Ledger, has the same folder, the same
  `/xpl` and the same `XPLedgerDB`. In this order:
  1. **Keep what the players have saved**, tried in the game before anything else. The game ties the saved file to the
     folder, so a new folder starts empty. The package would carry for some versions a second small addon, in the folder
     `XPLedger`, that only loads `XPLedgerDB`, and Levelkin would copy it once, without touching the original. It takes
     only data with a `schema`, which the one of XP Ledger does not have.
  2. **The name in the repository**, in a pull request with nothing else: the folder and the TOC, the texts in every
     language, the frames, the tests, the tools and the documents. `/xpl` stays beside `/levelkin`. The prefix of the
     messages of the ranking stays as it is, or friends with different versions would not see each other.
  3. **When that version is published**: the name of the repository on GitHub and the links to it, and on CurseForge the
     name, the address, the logo and the description. It is the same project, so that players get it as an update.
     Before it, see whether CurseForge redirects the old address. Then `tools/link-wow.ps1` links the game again.

## Before the next release

- **Everything since `master` is tried in the game.** `master` is still 0.5.2, and nearly all of the addon has changed
  since. No list says what was tried and on which games. Nothing of it goes into `master` until this is done:
  1. **Write the battery of tests**, from `git log --first-parent origin/master..origin/develop`, so that no change is
     left out. Each test says what to do, what has to happen and on which games. It covers at least:
     - what 0.5.2 saved, opened with the new version: nothing is lost, and it is still there after a `/reload` and a
       logout. A copy of `WTF` is made first;
     - a new player, from the welcome on, and a character at the level cap;
     - how experience is counted: kills, quests, discoveries, rested, an instance, a death and a level up;
     - the window with every tab and table, the bar, the shortcut, the tooltips, the notices and the summary of a level;
     - every page of the options, and every command;
     - each pet with its gestures, its rage form and its moments: on foot, mounted, in flight, swimming, falling, in a
       fight and with a boss;
     - the ranking with a friend, also with one who still has 0.5.2, and with sharing off;
     - every language, for texts that are cut or missing;
     - what it costs, with `/xpl log`, and no error with `/console scriptErrors 1`.
  2. **The owner goes through it** in both styles, Blizzard and Minimal, in Retail, in Forever, and in one of the games
     with the older API at least. What fails is fixed in a pull request of its own, and its test is done again.
  3. **Try the package that would be published**, as [RELEASING.md](RELEASING.md) says, and do again the tests of
     whatever changed since the battery.

## To be asked to the game

Only the owner can answer, by trying it. The questions are in [KNOWLEDGE.md](KNOWLEDGE.md), and are not repeated here:
the facts whose proof is `Guess` or `Read`, and what each one lists under "Not covered". The answer is noted there. The
[probe](WORKFLOW.md#asking-the-game) asks some of them, and it still has to be run:

- **In Forever, `/xpl probe xp`**, again: the first time there was no gain of experience in its ten minutes. Kill, hand
  in a quest and, if possible, level up.
- **In Forever, `/xpl probe env` and `/xpl probe friends`** in an instance, in combat and with a boss. They were only
  asked in the world and out of combat.
- **In Retail, the three of them.** None was asked there.

A `/reload` at the end saves the reports.

## To be studied

- **Smaller images for the pets.** `Murloc.tga`, `Void.tga` and `Kitten.tga` of `Media/Pet` take 1 MB each, and
  `Media/Pet/VoidRage.tga`, `VoidBurst.tga` and `SandRage.tga` 2 MB each. The DXT compression of the game would damage
  the pixel art: it mixes the colors of each block of 4x4 pixels from two, and 29% of the blocks of the murloc, 39% of
  the ones of Nihil and 25% of the ones of its rage form have more than three. A BLP with a palette loses nothing in
  those three, because none has more than 26 colors. The burst mixes with what is behind it and has many more. What is
  not known is whether every flavor draws it as sharp as now, and whether it saves memory or only disk.
- **A pose of its own for the pet when the player flies.** Today it rides its mount in the same way on the ground and in
  the air. The game tells them apart in two ways, which were only read and not tried:
  - `IsFlying`, which the addon already asks, is true only in the air. It is the better one: the pet would change as the
    player takes off. A flight path is told apart, by `UnitOnTaxi`.
  - `C_MountJournal` gives the type of each mount (`mountTypeID`: 230 for most of the ground, 248 for most that fly,
    402 and 424 for skyriding) and which one is active. A flying mount on the ground would look as if it flew, and the
    list of types grows with the game. In the Classic games it was not checked that it answers.

  Nihil has a free row in its sheet. The murloc and the kitten would need an image of their own, as theirs are full. To
  be seen first: whether `IsFlying` answers the same with skyriding, when gliding and in the form of a druid.
