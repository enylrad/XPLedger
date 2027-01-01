# Roadmap

What is still to be done, and only that. A pull request that finishes something here takes it out, and what the owner
wants for later is added. What is done is told in the [changelog](../CHANGELOG.md).

Whatever changes how something looks or moves needs a prototype that the owner approves before it is coded.

## Approved

Each one is a pull request of its own, or a few, opened when no other is.

- **A test that refuses the functions of the game that write in the chat, whisper or invite.** The addon promises that
  it sends nothing unless the player turns sharing on. The messages of the friends ranking stay allowed.
- **A probe for the developer**, in `Dev/`: it asks the game what no document says for sure. It is not packaged, so
  `Dev` goes into the list of `.pkgmeta`.
- **One module for the preferences of the player.** Today their defaults are in `Core/Database.lua`, and the other
  files use the saved table directly.
- **The options as a native page of the game**, with its own controls. First the main page, and then the one of the
  pet. Each waits for its mockup to be approved.
- **A debug log**, to find out later why the addon said what it said, **and what the addon costs** in processor and
  memory.
- **A review of how every part of the addon looks**, from top to bottom and one part at a time: the shortcut, the main
  window and its seven views, the tooltips, the notices, the level-up summary, the pet and the options. Each part has a
  preview that the owner approves before it is coded.
- **The main window in five tabs**: overview, levels, where the experience comes from, statistics and characters, with a
  selector of character for all of them. In Forever the tabs are on the side, with icons of the game, which are still
  to be chosen. It moves softly: it appears, the light travels from row to row and the bars grow. The mockups are
  approved.
- **A review of the pets**, with a plan of its own: what each one looks like, does and says.
- **French, German, Portuguese and Italian**, after that review, which may change texts, so that none is translated
  twice. The pets speak them too. How a language is added is in the [README](../README.md#structure).
- **The name of the addon is thought again**, last of all. Another name must not lose what the players have saved under
  this one.

## To be asked to the game

Only the owner can answer, by trying it. The questions are in [KNOWLEDGE.md](KNOWLEDGE.md), and are not repeated here:
the facts whose proof is `Guess` or `Read`, and what each one lists under "Not covered". The answer is noted there.

## To be studied

- **Smaller images for the pets.** `Media/Pet/Murloc.tga` and `Media/Pet/Void.tga` take 512 KB each. The DXT
  compression of the game would damage the pixel art: it mixes the colors of each block of 4x4 pixels from two, and 21%
  of the blocks of the murloc and 32% of the ones of Nihil have more. A BLP with a palette loses nothing, because
  neither image has more than 27 colors. What is not known is whether every flavor draws it as sharp as now, and
  whether it saves memory or only disk.
