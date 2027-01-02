# Roadmap

What is still to be done, and only that. A pull request that finishes something here takes it out, and what the owner
wants for later is added. What is done is told in the [changelog](../CHANGELOG.md).

Whatever changes how something looks or moves needs a prototype that the owner approves before it is coded.

## Approved

Each one is a pull request of its own, or a few, opened when no other is.

- **A debug log**, to find out later why the addon said what it said, **and what the addon costs** in processor and
  memory.
- **The tooltips of the levels, the runs, the zones, the prey, the days and the records**, made like the ones of the
  characters and the friends: a head, a bar, and only what the row does not tell. Their look is approved.
- **A review of the pets**, with a plan of its own: what each one looks like, does and says.
- **French, German, Portuguese and Italian**, after that review, which may change texts, so that none is translated
  twice. The pets speak them too. How a language is added is in the [README](../README.md#structure).
- **A welcome screen**, towards the end, for who opens the addon for the first time: whether they want a pet, and which
  one. Who wants none goes on without it. It takes the place of the question with yes and no that the game asks today,
  and has a preview that the owner approves before it is coded.
- **One bar in place of two**, along with that screen: the small one under the pet is the one that stays, alone when
  there is no pet. What the shortcut does passes to it: its tooltip, its click, and moving and locking it. It has a
  preview first too.
- **The name of the addon is thought again**, last of all. Another name must not lose what the players have saved under
  this one.

## To be asked to the game

Only the owner can answer, by trying it. The questions are in [KNOWLEDGE.md](KNOWLEDGE.md), and are not repeated here:
the facts whose proof is `Guess` or `Read`, and what each one lists under "Not covered". The answer is noted there. The
[probe](WORKFLOW.md#asking-the-game) asks some of them.

## To be studied

- **Smaller images for the pets.** `Media/Pet/Murloc.tga` and `Media/Pet/Void.tga` take 1 MB each, and
  `Media/Pet/VoidRage.tga` and `Media/Pet/VoidBurst.tga` 2 MB each. The DXT compression of the game would damage the
  pixel art: it mixes the colors of each block of 4x4 pixels from two, and 29% of the blocks of the murloc, 39% of the
  ones of Nihil and 25% of the ones of its rage form have more than three. A BLP with a palette loses nothing in those
  three, because none has more than 26 colors. The burst mixes with what is behind it and has many more. What is not
  known is whether every flavor draws it as sharp as now, and whether it saves memory or only disk.
