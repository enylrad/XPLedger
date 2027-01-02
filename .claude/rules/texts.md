---
paths:
  - "Locales/**"
  - "*.toc"
  - "CHANGELOG.md"
---

# Texts

- **Every text a player sees** is a key in `Locales/enUS.lua` and in the file of each other language, with the same
  key in the same place. No text for people is written in `Core/` or `UI/`, apart from the words of the slash command.
- **Keys** are in upper case with the area first (`GOAL_`, `STATS_`). A family built at run time (`"SOURCE_" .. id`) has
  one key for each value, and a new value adds its key in every language.
- **The same values in every language**: a text that takes `%d` in English takes `%d` in the others. `%%` is a percent
  sign. There are no plural forms: a text with a count reads well for one and for
  many, or has another key for one, with the same name and `_ONE`.
- **Set the text of a frame with `Theme:SetLocalizedText`**, so that it follows a change of language. Never keep
  `L[...]` in a local of the file.
- **Spanish is the one of Spain, with the words of the official client**: delves are "profundidades" and scenarios are
  "gestas". esMX uses the same texts. What the game already translates, such as the name of a class or a zone, is used
  as the game gives it.
- **French addresses the player as "vous", as the client does**, and the pets say "tu". Delves are "gouffres". A mark
  after a space (`!`, `?`, `:`) has a no-break space before it.
- **German addresses the player as "du"**, and experience is "EP", as in the client. Delves are "Tiefen".
- **Portuguese is the one of Brazil**, with "você". The Void is "Caos" and delves are "imersões", as in the client.
- **Italian addresses the player as "tu"**, and experience is "PE", as in the client. Delves are "scorribande".
- **Comments and keys are in English**, also in the files of the other languages. Only the values are translated, and the
  `Notes-` and `Category-` lines of each language in the TOC, which change with the English ones.
- **Numbers and durations** go through `ns.FormatInteger`, `ns.FormatNumber` and `ns.FormatDuration`.
- **Dates** go through `ns.FormatDate` and `ns.FormatShortDate`. Their formats are the `DATE_` keys, the only ones that
  may take other values in each language, because each one orders a date its own way.
- **`npm run check:locales`** refuses a text that is missing in a language, one that takes other values, one the code
  asks for and is not defined, and one nobody shows.

## The pets

- Each pet has its own voice, and every line is written for it, never copied or adapted from another. A new pet needs
  every key in every language, with the same number of lines: see "Adding a new pet" in `UI/Pet/Talk.lua`.
- The murloc speaks broken in every language, with its verbs as they come: "¡Tú volver!" and never "¡Has vuelto!".
- What a line may take for granted at each moment is in the header of `UI/Pet/Talk.lua`.
- The pets are original characters of the world of the game. Nothing of another franchise: no name, look or quote.
- A pet speaks with text in its bubble, never with sound.

## Release notes

`CHANGELOG.md` is what CurseForge shows to players as the notes of each version.

- **Written for the player**: what they will notice, and which fault was fixed, told as what they saw. Nothing
  technical: no file, API, refactor, tool or check. Work a player cannot notice is left out.
- **Always in English and in Spanish**: one entry `## [version] - date` and one `## [version] - date (Español)`.
