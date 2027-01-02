# Roadmap

What is still to be done, and only that. A pull request that finishes something here takes it out, and what the owner
wants for later is added. What is done is told in the [changelog](../CHANGELOG.md).

Whatever changes how something looks or moves needs a prototype that the owner approves before it is coded.

## Approved

Each one is a pull request of its own, or a few, opened when no other is.

- **Portuguese and Italian**, one after the other. The pets speak them too. How a language is
  added is in the [README](../README.md#structure).
- **The name of the addon is thought again**, last of all. Another name must not lose what the players have saved under
  this one.
- **A page of the options for the data.** It shows how much all that is saved takes, and lets the player export it and
  import it. What is exported says which version of the game it comes from, and the import checks it and tells it before
  it writes anything. Today only the levels and the runs of a character can be copied out, as a table, and nothing can
  be brought in. What is imported is not trusted, and never replaces something saved without asking.

## To be asked to the game

Only the owner can answer, by trying it. The questions are in [KNOWLEDGE.md](KNOWLEDGE.md), and are not repeated here:
the facts whose proof is `Guess` or `Read`, and what each one lists under "Not covered". The answer is noted there. The
[probe](WORKFLOW.md#asking-the-game) asks some of them.

## To be studied

- **Smaller images for the pets.** `Murloc.tga`, `Void.tga` and `Kitten.tga` of `Media/Pet` take 1 MB each, and
  `Media/Pet/VoidRage.tga`, `VoidBurst.tga` and `SandRage.tga` 2 MB each. The DXT compression of the game would damage
  the pixel art: it mixes the colors of each block of 4x4 pixels from two, and 29% of the blocks of the murloc, 39% of
  the ones of Nihil and 25% of the ones of its rage form have more than three. A BLP with a palette loses nothing in
  those three, because none has more than 26 colors. The burst mixes with what is behind it and has many more. What is
  not known is whether every flavor draws it as sharp as now, and whether it saves memory or only disk.
