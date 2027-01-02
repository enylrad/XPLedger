---
paths:
  - "**/*.lua"
  - "*.toc"
---

# Lua for the game

- **Lua 5.1, as the client runs it.** No `goto`, integer division or bit operators, and no `require`, `os`, `io` or
  `debug`. `time()` and `date()` are globals of the game.
- **One namespace.** Every file starts with `local _, ns = ...` and hangs what it shares from `ns`. A module is made
  with `ns:NewModule` and starts in `OnInitialize` and `OnLogin`. By then every file of the TOC has loaded, so nothing
  asks if a module exists. No new global: the ones that exist are listed in `.luacheckrc`, and a frame only gets a
  global name when the game needs one.
- **A new file goes into `Levelkin.toc` in the same commit**, after what it needs. `Core/Core.lua` loads first and
  `Levelkin.lua` last.
- **One code for every flavor.** The TOC names twelve versions of the game, in four families: Retail, Forever, Classic
  Era and the Classic progression realms. An API that differs between them is called only from `Core/Compat.lua`, which
  probes for it (`if C_Thing and C_Thing.Get then`) and never branches on the flavor. Register events with
  `ns:RegisterEvent`, which skips the ones a client does not know.
- **`Dev/` is for the developer and is not packaged.** Nothing in the addon may need it. `Dev/Probe.lua` calls the game
  by name, because an API that is missing is an answer too.
- **Say how sure you are of an API.** Whether it exists in each flavor, what it returns and whether it is protected is
  checked on warcraft.wiki.gg, and what could not be checked is said.
- **Look in [docs/KNOWLEDGE.md](../../docs/KNOWLEDGE.md) before asking the owner to try something.** It says what the
  game answered already, and how good the proof is. What is learned is noted there in the pull request that uses it,
  with its proof and its flavor, and also what does not work.
- **Secret values.** Since Retail 12 some values the game hands to addons raise an error on any arithmetic, comparison,
  concatenation or use as a table key. What comes from a `Unit*` or combat API goes through `ns.SafeNumber`,
  `ns.SafeString` or `ns.IsSecret` first, and through `ns.PositiveNumber` where a 0 means that the game does not know.
- **`Core/` holds the logic and `UI/` shows it.** `Core/` creates no visible frame and does not call `UI/`: it sends a
  message with `ns:SendMessage`, and `UI/` listens. A message is always `ns.MESSAGES.<NAME>`, never its text, and a new
  one is added to that table (`Core/Core.lua`) with what goes along with it. Logic comes with its test.
- **What is saved outlives the version.** `LevelkinDB` is read by every later version: a change of its shape is a
  new entry in `MIGRATIONS` (`Core/Database.lua`), with a test that loads the old shape, and never a check in the module
  that reads it. Every list that grows has a named cap.
- **What the player chooses is a preference**, described once in `Core/Preferences.lua`: its default and the values it
  takes. `ns.settings.pet.scale` reads it, and only `ns.Preferences:Set("pet.scale", value)` changes it, which checks
  the value and tells it with `SETTINGS_CHANGED`.
- **What helps to know later why the addon said something** goes to `ns.Trace:Write`, which does nothing while the debug
  log is off. A word of an entry is added to `WORDS` (`Core/Trace.lua`), and any other text is not kept.
- **Nothing protected.** No change to a secure frame in combat (`InCombatLockdown`), no replacing a function of the game
  (`hooksecurefunc` only), nothing that plays for the player.
- **What another player sends is not trusted.** An addon message has a version, fits its size limit, and every field is
  checked for type and range before it is used or saved (`Decode` in `Core/Ranking/Protocol.lua`).
- **Hot paths make no garbage.** Nothing that runs every frame (`OnUpdate`), every second (`MESSAGES.TICK`) or on every
  gain creates a table or a closure.
- **Numbers have a name**, at the top of the file, with a comment when the name cannot say why. Colors, fonts and sizes
  that are shared live in `UI/Theme.lua` and the skins.
- **`Libs/` is not ours.** It is never edited, linted or formatted. A library is updated by replacing its folder.
- **The tests run the addon against a made-up game, which draws nothing.** `npm run check` is the proof before a commit;
  the game is the proof before a release, and only the owner can give it. Never say a change works in the game: say what
  to try there.
