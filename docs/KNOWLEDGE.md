# What we know of the game

What the game answered, and how good the proof is, so that nothing is tried twice. **Look here before asking the owner
to try something.** How the flavors differ is in the header of [Core/Compat.lua](../Core/Compat.lua).

## How it is written

Each fact has a proof:

| Proof | It means |
| --- | --- |
| `Solid` | Seen in the game several times and with more than one character, or in two ways that agree |
| `Once` | Seen in the game one time, or with a single character |
| `Read` | It is in the source of the client, and nobody has noted seeing it work |
| `Told` | A guide or another source says it |
| `Guess` | We suppose it, and it is still to be tuned |

- A fact says how it was tried: when, on which game and version of the client, how many times and with which characters.
  What is not known of an old proof is said too.
- The answer to something that was tried goes here in the pull request that uses it, with what it does not cover. **What
  does not work is noted too.**
- What was seen in one flavor says nothing of the others. A fact is asked again only if its proof is not enough for what
  will be built on it, or if the client changed.
- No names of players, characters or accounts.

"Source" is [Gethe/wow-ui-source](https://github.com/Gethe/wow-ui-source), in the branch of each flavor.

## Characters and realms

| Fact | Flavor | Proof | How it was tried | Not covered |
| --- | --- | --- | --- | --- |
| **`UnitXPMax("player")` answers 0 at `PLAYER_LOGOUT`**, not nil, so a last save there needs a check | Forever 1.60.1 | `Solid` | At every logout of several characters, in what was saved. The date was not noted | The other flavors |
| **The name of the realm comes empty** since late November 2026. The server is still in the GUID | Forever | `Solid` | Characters were saved again without a realm, and fixed from the GUID. The build was not noted | Whether a later build gives it back |
| `UnitName("player")` gives the surname as its second value, where the others give the realm | Forever | `Read` | It is how `Core/Compat.lua` reads it. No test in the game was noted | |

## Leveling up

| Fact | Flavor | Proof | How it was tried | Not covered |
| --- | --- | --- | --- | --- |
| `PLAYER_LEVEL_UP` gives level, health, power, talents, slots of PvP talents, strength, agility, stamina, intellect and spirit, in that order | All | `Read` | Source, 2026-12-26 | How many values each client really sends. A beta of Retail left the spirit out |

## Fights

| Fact | Flavor | Proof | How it was tried | Not covered |
| --- | --- | --- | --- | --- |
| `PARTY_KILL` tells of a creature that the player or the group kills, also without experience. Retail and Forever may hide who killed and who died, so only its arrival is used | All | `Read` | Source, 2027-01-02, in the branches `live`, `forever`, `classic`, `classic_era` and `classic_anniversary`. The one of `classic_beta` does not document it | Whether it comes before the end of the fight, whether the kill of a pet counts, and how far the group can be |
| `ENCOUNTER_END` tells how the encounter with a boss ends, and its fifth value, `success`, is a number | All | `Read` | Source, 2027-01-02, in the branches `live`, `forever`, `classic`, `classic_era`, `classic_anniversary` and `classic_beta` | That `success` is 1 when the boss is beaten. Which bosses have an encounter, and whether it comes before the end of the fight, so both orders count |

## Moving

| Fact | Flavor | Proof | How it was tried | Not covered |
| --- | --- | --- | --- | --- |
| `IsPlayerMoving` says whether the player moves, and nothing marks it as secret | All | `Read` | Source, 2027-01-02, in the branches `live`, `forever`, `classic`, `classic_era`, `classic_anniversary` and `classic_beta` | Whether it is true when the player is carried, falls or is pushed |
| `GetUnitSpeed("player")` gives first how fast the player goes now, in yards per second: 7 on foot. Retail and Forever mark it `SecretWhenUnitStatsRestricted` | All | `Read` | 2027-01-02: source, in the branches `live` and `forever`, and its page in warcraft.wiki.gg. The 7 was seen in the game by another addon of the owner, which also saw 9.24 as a cat and 9.94 in travel form, with a night elf | When it is hidden: the pet walks then, or sneaks in stealth. How fast a rogue or a druid goes in stealth. What it says while the player jumps, falls or goes backwards |
| `GetUnitSpeed("player")` tells the addon when the player goes faster on foot: the pet ran, which it only does above 8.4 yards per second | Forever | `Once` | 2027-01-02, by the owner, with the pet of `develop` (74ff00c or the one before). 1.60.1.71619 is the client installed that day. The character and what made it faster were not noted | The value itself, and whether it is hidden in an instance or in combat |
| `UnitOnTaxi("player")` says whether the player is on a flight path | All | `Read` | Source, 2027-01-02. It is documented in `live` and `forever`, and the button to leave a vehicle or `UIParent.lua` use it in the other four | |
| `IsStealthed` says whether the player is in stealth: Stealth, Prowl, Camouflage and Shadowmeld. Nothing marks it as secret | All | `Read` | 2027-01-02: source, in the branches `live` and `forever`, and its page in warcraft.wiki.gg, which is where the list is. The branches of the older games do not document it | Any game. Invisibility, by a potion or a spell, which the list does not have |
| `IsMounted` says whether the player is on a mount | Retail and Forever | `Read` | Source, 2027-01-02, in the branches `live` and `forever` | The other flavors: it is not documented there, and no use of it was found in the files that were read. A druid in travel or flight form |
| The pet rides while the player is on a mount, still or moving, and in flight | Forever | `Once` | 2027-01-02, by the owner, who went through a list with the pet of `develop` (74ff00c) and saw nothing wrong. 1.60.1.71619 is the client installed that day. The character was not noted | Whether the flight was on a mount or on a flight path |
| `GetMirrorTimerInfo(index)` and `GetMirrorTimerProgress("BREATH")` say how much air is left and how much fits, in milliseconds | All | `Read` | Source, 2027-01-02, in the branches `live`, `forever`, `classic`, `classic_era`, `classic_anniversary` and `classic_beta` | What they answer at 0, while the player drowns, and with a potion to breathe |
| While the player dives, `GetMirrorTimerInfo` and `GetMirrorTimerProgress` give the air as it goes down: the pet dived, which it only does with the bar going down and more than a quarter left | Forever | `Once` | 2027-01-02, by the owner, with the pet of `develop` (d284140). 1.60.1.71619 is the client installed that day. The character was not noted | A character that breathes under the water |
| The air is told down to its last quarter, and when it comes back: the pet gasps in the first and swims again in the second | Forever | `Once` | 2027-01-02, by the owner, who went through a list with the pet of `develop` (74ff00c) and saw nothing wrong. 1.60.1.71619 is the client installed that day. The character was not noted | The air at 0, while the player drowns |
| `IsSwimming` and `IsSubmerged` say whether the player swims, and is under the water | Retail and Forever | `Read` | Source, 2027-01-02, in the branches `live` and `forever` | The other flavors, where they are not documented. What each one answers on the water and under it, so the addon asks both |
| At least one of `IsSwimming` and `IsSubmerged` is true under the water: the pet swam there | Forever | `Once` | 2027-01-02, by the owner, diving with the pet of `develop`. 1.60.1.71619 is the client installed that day. The character was not noted | Which of the two it was |
| `IsFalling` says whether the player is falling | All | `Read` | 2027-01-02: source, in the branches `live` and `forever`, and for the others its page in warcraft.wiki.gg, which lists 1.15.9, 2.5.6 and 5.5.4 | Whether it is already true on the way up of a jump, which neither says: the pet jumps when it turns true. Whether it stays true on a slow fall, and what it says on steps and slopes |
| `IsFalling` is true in a jump and in a fall from high, and false on landing: the pet jumps and lands with the player, and does not jump in the water | Forever | `Once` | 2027-01-02, by the owner, who went through a list with the pet of `develop` (74ff00c) and saw nothing wrong. 1.60.1.71619 is the client installed that day. The character was not noted | The moment of the jump in which it turns true, a slow fall, steps and slopes |
| The channel of the fishing spell tells when the player fishes, and `IsFishingLoot` that what was opened is a catch: the pet takes out the rod, puts it away and eats | Forever | `Once` | 2027-01-02, by the owner, who went through a list with the pet of `develop` (74ff00c) and saw nothing wrong. 1.60.1.71619 is the client installed that day. The character was not noted | |

## Messages between Battle.net friends

| Fact | Flavor | Proof | How it was tried | Not covered |
| --- | --- | --- | --- | --- |
| A friend with the addon shows up in the ranking, so the messages arrive | Forever | `Once` | The owner and a friend, 2026-12-26 | Retail, and the notices of deaths and level ups |
| `C_BattleNet.SendGameData` gives a result: 0 is sent, and 3, 8 and 11 mean not now | All | `Read` | Source, 2026-12-26. That 0 is sent was seen in Forever: see the next one | When a real client puts a message off, and for how long |
| A message to the own game account is sent and comes back, with a number as its sender. One every five seconds is never put off | Forever | `Once` | `/xpl probe friends`, 2027-01-02, 1.60.1.71619, started in the world and without a fight, a character of level 40: for ten minutes 121 were sent, all with the result 0, and 120 came back before the count ended, just after the last one went out | The other flavors, an instance, and a message to a friend |
| `C_ChatInfo.InChatMessagingLockdown` says whether the messages are blocked | Retail and Forever | `Read` | Source. In Forever it answered false for the ten minutes of the test above, while they went out | In an instance or an encounter |
| `C_ChatInfo.AreOutgoingAddonChatMessagesRestricted` does not tell whether these messages go out: it answers true while they do | Forever | `Once` | The same test | What it does stop |
| The game gives the character of a friend with the surname, and no realm | Forever | `Once` | The same test, with one friend online | Whether it is always so. The name without the surname is still accepted |

## What the client hides from addons

| Fact | Flavor | Proof | How it was tried | Not covered |
| --- | --- | --- | --- | --- |
| The client can hide values (`C_Secrets.HasSecretRestrictions` is true), but in the world and out of combat no restriction is on, and the name and the stats of the player are not secret | Forever | `Once` | `/xpl probe env`, 2027-01-02, 1.60.1.71619: the six of `C_RestrictedActions.GetAddOnRestrictionState` answered 0 | In combat, in an instance and with a boss. The other flavors |

## What an addon costs

| Fact | Flavor | Proof | How it was tried | Not covered |
| --- | --- | --- | --- | --- |
| The game measures each addon by itself, with `C_AddOnProfiler`, and no option has to be turned on | All | `Read` | Source, 2027-01-02, in the branches `live`, `forever`, `classic`, `classic_era`, `classic_anniversary` and `classic_beta` | The clients 4.4.2 and 3.80.2 of the TOC, which have no branch. Without it `/xpl log` tells no cost |
| The average of an addon, `SessionAverageTime`, weighs what it took at the login for minutes, and the one of all of them does not: a share came out up to twice too high | Retail | `Solid` | A probe of another addon of the owner, 2026-12-31, with 104 addons, at eleven moments | Forever and the others |
| The averages do not start again on `/reload` | Retail | `Solid` | The same probe | Going back to the list of characters, and the others |
| The memory is only known after `UpdateAddOnMemoryUsage`, which counts every addon and stops the game: 97 to 119 milliseconds with 65 addons, and 167 to 226 with 106 | Retail and Forever | `Solid` | A probe of the same addon, 2026-12-31, eight times in Forever and four in Retail | The others |

## Packing data

| Fact | Flavor | Proof | How it was tried | Not covered |
| --- | --- | --- | --- | --- |
| The game packs a table by itself: `C_EncodingUtil` has `SerializeCBOR`, `CompressString` and `EncodeBase64`, and their opposites. Base64 is letters, digits, `+`, `/` and `=` | All | `Read` | Source, 2027-01-02, in the branches `live`, `forever`, `classic`, `classic_era`, `classic_anniversary` and `classic_beta` | The clients 4.4.2 and 3.80.2. If the keys that are numbers come back as numbers, and how long it takes |
| What 167 KB of saved data take in such a text is some 52 KB | None | `Guess` | The saved file of an account, 2027-01-02, compressed out of the game with the same method | The game, and how long a box of text takes to show or to paste it |

## The saved file

| Fact | Flavor | Proof | How it was tried | Not covered |
| --- | --- | --- | --- | --- |
| In Windows each line of the file ends in CR and LF, nothing is indented, and a list goes without its keys. Counted that way in memory, three files of 4, 19 and 171 KB come out up to 4 % short | Retail, Forever | `Solid` | The files of two accounts, 2027-01-02, measured out of the game | macOS, and the other flavors |
| The game ties what an addon saves to its folder. A folder with a TOC and no code still loads what it has saved, and gives it to the addon that names it in `OptionalDeps` | Forever 1.60.1.71619, Retail 12.1.7.71586 | `Solid` | 2027-01-02, the first login with the folder renamed and another one after leaving the game. What Levelkin saved was compared with the old files. In Forever, with three characters, one with 40 levels, and in Retail, with four, only what was played since was different. The old files kept their data | Classic, the old folder turned off at the first login, and the apps that update the addons |

## Art of the game

| Fact | Flavor | Proof | How it was tried | Not covered |
| --- | --- | --- | --- | --- |
| The leather of the character window (`UI-Character-Info-General-BG`) is only in Forever. An atlas that a client does not have is drawn as nothing, without an error | Retail and Forever | `Once` | Another addon of the owner was transparent in Retail 12.1.7.71586 on 2026-12-31. The table `UiTextureAtlasMember` of that build does not have it, and the one of 1.60.2.71567 does | Classic |
| The side tab is `LargeSideTabButtonTemplate`. It is no button: it tells of a click with `SetCustomOnMouseUpHandler`, plays the sound of a tab by itself, and `SetFillToInterior(true)` gives the icon its size | Retail and Forever | `Once` | Another addon of the owner uses it since 2026-12-31. That it plays the sound is only read in the source | How it looks beside a window with the leather |
| A `Line` puts the width of its image along it, and the height across | Retail and Forever | `Read` | The flight map draws its routes with the atlas `_UI-Taxi-Line-horizontal` (`FM_FlightPathDataProvider.xml`), source, 2027-01-02, in the branches `live` and `forever` | The other flavors, and how the soft sides of `Media/Line.tga` look |
| The five icons of the tabs are in the files of the client | Forever | `Read` | Table `ManifestInterfaceData` of 1.60.2.71567, 2027-01-01 | Other builds |
| The window of `ButtonFrameTemplate` has `Bg`, `TopTileStreaks`, `Inset.Bg` and `Inset.NineSlice` | All | `Read` | Source, 2027-01-01, in the branches `live`, `forever`, `classic`, `classic_era`, `classic_anniversary` and `classic_beta` | How they look when they are hidden or covered |

## The options of the game

| Fact | Flavor | Proof | How it was tried | Not covered |
| --- | --- | --- | --- | --- |
| A menu of the addon inside the page of the options, which scrolls, is seen but its clicks do not get to it. To ask for its strata each time it opens does not fix it. As a child of the whole screen, like the menus of the game, it gets them | Forever | `Once` | The owner, 2027-01-01 and 2027-01-02, with the Minimal style, in 1.60: first it failed, and with the change it worked. The error log was empty. How the game does it is in the source (`Blizzard_Menu/Menu.lua`) | Why it happens, and the other flavors |
| The functions for a page with the controls of the game are there: `Settings.RegisterVerticalLayoutCategory`, `RegisterProxySetting`, `CreateCheckbox`, `CreateSlider` and `CreateDropdown`, which return the line, and `CreateSettingsButtonInitializer` | All | `Read` | Source, 2027-01-02, in the branches `live`, `forever`, `classic`, `classic_era`, `classic_anniversary` and `classic_beta` | The clients 4.4.2 and 3.80.2 of the TOC, which have no branch. Without the functions the addon has no page, only its commands |
| The name of a line has 195 px, 180 with a parent, in one line that is cut with dots | Retail | `Read` | Source, 2027-01-01, branch `live`. The texts were measured with the font of the game | How it looks, and the other flavors |
| `SetParentInitializer` indents a line and dims it when its condition is false. **The button of a line is the exception**: in Retail and Forever it stops working but its name is not dimmed, and in Classic Era and Anniversary neither happens, so the addon checks it in the click | All | `Read` | Source, 2027-01-02, in the branches `live`, `forever`, `classic`, `classic_era`, `classic_anniversary` and `classic_beta` | How it looks |
| A page keeps the texts it was given, so another language needs a reload. The text of a button line is asked for with `GetName` each time it is drawn | All | `Read` | Source, 2027-01-02, in the branches `live`, `forever`, `classic`, `classic_era`, `classic_anniversary` and `classic_beta` | In `classic_beta` the name of a setting is kept too, where the others ask for it |
| `Settings.NotifyUpdate` writes the value again in the line, and a box that is told of it makes its sound, also if nothing changed | All | `Read` | Source, 2027-01-02, in the branches `live`, `forever`, `classic`, `classic_era`, `classic_anniversary` and `classic_beta` | Whether two sounds at once are heard as one |
| `Settings.CreatePanelInitializer` makes a line that the addon draws, in a page of the game. It needs an XML template: the game takes the height of the line from its size, keeps the frame, and gives it to `InitFrame` of the line each time it comes into view | All | `Read` | Source, 2027-01-02, in the branches `live`, `forever`, `classic`, `classic_era`, `classic_anniversary` and `classic_beta` | How it looks, and whether the scroll moves it well |
| `IsParentInitializerInLayout` of a line says if it is indented and has the small letter. One that answers no still follows its parent | All | `Read` | Source, 2027-01-02, in the branches `live`, `forever`, `classic`, `classic_era`, `classic_anniversary` and `classic_beta` | How it looks |
| The help of a line can be a function, which the game calls each time it shows it | All | `Read` | Source, 2027-01-02, in the branches `live`, `forever`, `classic`, `classic_era`, `classic_anniversary` and `classic_beta` | |
| The list of addons shows an addon under the one whose folder it names in `## Group:`. Without `IconTexture` or `IconAtlas` it has a red question mark | All but the one of `classic_beta` | `Read` | `Blizzard_AddOnList/AddonList.lua`, 2027-01-02 | How it looks. The list of `classic_beta` is an older one, and it was not read |
