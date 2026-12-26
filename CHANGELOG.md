# Changelog

All notable changes to XPLedger are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [0.5.2] - 2026-12-26

### Fixed
- **Rested experience** is no longer lost when you log out, and it is up to date after leveling up or resting.
  Many thanks to steakbbq, who found it and sent the fix!
- A kill or a quest that gives you a level counts once, with all its experience.
- A completed dungeon stays as one run. Before, reloading the interface inside could add another one.
- A new character with the name of a deleted one starts from zero. The history of the old one is kept apart.
- The level up summary shows the right stats in every version of the game, and no longer cuts the names of spells
  and zones that fit.
- Characters that have fought many different creatures or visited many zones get the new ones counted again.
- If one part of the addon fails, the rest keeps working.
- Dates follow the language of the addon.
- The shortcut stays in its place when you change its size.
- Empty graphs no longer show old values under the mouse.
- Titan Panel, ElvUI and similar addons say when your experience is turned off.
- The pet no longer comes back enraged after hiding it, and it does not flicker when you annoy it in a fight.

### Friends ranking
- Your progress is sent only to the friends who also share theirs.
- Level and death notices that the game holds back are sent later instead of being lost.
- A friend can only change their own characters in your ranking, and cannot fill your screen with notices.
- The *Friends* tab only shows while you share.
- For the best result, ask your friends to update too.

## [0.5.2] - 2026-12-26 (Español)

### Corregido
- La **experiencia de descanso** ya no se pierde al salir del juego, y está al día después de subir de nivel o de
  descansar. ¡Muchas gracias a steakbbq, que lo encontró y envió el arreglo!
- Una muerte o una misión que te sube de nivel cuenta una sola vez, con toda su experiencia.
- Una mazmorra terminada se queda en una sola. Antes, recargar la interfaz dentro podía añadir otra.
- Un personaje nuevo con el nombre de uno borrado empieza de cero. El historial del antiguo se guarda aparte.
- El resumen de subida de nivel muestra las estadísticas correctas en todas las versiones del juego, y ya no corta los
  nombres de hechizos y zonas que caben.
- Los personajes que han luchado con muchas criaturas distintas o visitado muchas zonas vuelven a contar las nuevas.
- Si una parte del addon falla, el resto sigue funcionando.
- Las fechas siguen el idioma del addon.
- El acceso directo no se mueve de su sitio al cambiarle el tamaño.
- Las gráficas vacías ya no muestran datos antiguos al pasar el ratón.
- Titan Panel, ElvUI y otros addons parecidos avisan cuando tienes la experiencia desactivada.
- La mascota ya no vuelve enfurecida después de ocultarla, y no parpadea si la molestas en combate.

### Ranking con amigos
- Tu progreso solo se envía a los amigos que también comparten el suyo.
- Los avisos de nivel y de muerte que el juego retiene se envían más tarde en vez de perderse.
- Un amigo solo puede cambiar sus propios personajes en tu ranking, y no puede llenarte la pantalla de avisos.
- La pestaña *Amigos* solo aparece mientras compartes.
- Para que funcione mejor, pide a tus amigos que actualicen también.

## [0.5.1] - 2026-12-02

### Fixed
- The game stopped giving addons the realm name (Forever, late November). Characters were
  saved again without a realm, apart from their history, and every friends ranking
  message was dropped. The realm now comes from your saved characters (by GUID and
  server); the copies saved without a realm are folded back into their character
  (levels, totals, statistics, runs, sessions and progress), and friends still on 0.5.0
  are accepted.
- One odd figure in a friend's message (a huge
  time to level when gaining very little XP, for example) dropped the whole message; now
  that figure is just unknown, and the values sent always stay in range.
- When the game does not give who sent a message, the friend is found by character name,
  so updates and answers reach them again.
- The hello to your friends is repeated now and then, and messages are sent even if the
  game's message lockdown seems stuck.

### Added
- `/xpl friends` (`/xpl amigos`): diagnostics of the friends ranking (friends online,
  messages sent, received and dropped, and why). `/xpl friends hello` greets them now.

## [0.5.1] - 2026-12-02 (Español)

### Corregido
- El juego dejó de dar a los addons el nombre del reino (Forever, finales de noviembre). Los
  personajes se guardaban de nuevo sin reino, separados de su historial, y todos los mensajes
  del ranking con amigos se descartaban. Ahora el reino sale de tus personajes guardados (por
  GUID y servidor); las copias guardadas sin reino se juntan con su personaje (niveles,
  totales, estadísticas, runs, sesiones y progreso), y se aceptan los amigos que sigan con la 0.5.0.
- Un dato raro en el mensaje de un amigo (por
  ejemplo, un tiempo para subir enorme al ganar muy poca XP) hacía que se descartara el
  mensaje entero; ahora ese dato queda como desconocido, y lo que se envía siempre está en rango.
- Si el juego no dice quién envió un mensaje, el amigo se busca por el nombre del personaje,
  así que las actualizaciones y respuestas le vuelven a llegar.
- El saludo a tus amigos se repite de vez en cuando, y los mensajes se envían aunque el
  bloqueo de mensajes del juego parezca atascado.

### Añadido
- `/xpl amigos` (`/xpl friends`): diagnóstico del ranking con amigos (amigos conectados,
  mensajes enviados, recibidos y descartados, y por qué). `/xpl amigos hola` los saluda ya.

## [0.5.0] - 2026-11-16

### Added
- *Friends* tab: the friends ranking has its own tab, sorted by deaths, level, leveling
  speed (levels per hour played) or optimization (levels gained per active hour, AFK left out). Click a row
  to see its breakdown: level, deaths, XP/hour, optimization, time to level,
  time played, speed, kills, quests, runs and the share of XP from each source (kills,
  quests, exploration...).
- The friends ranking also shares XP/hour, optimization, time to level, time
  played, kills, quests, runs and the XP share of each source.
- Level up notices: when a friend who shares levels up, the pet tells you ("Luis reached
  level 30"), or a message shows in the middle of the screen if the pet is hidden. Optional,
  in the options.

### Changed
- The friends ranking is no longer experimental. Sharing stays as you had it, and the new
  notices start on.
- The *Friends* tab only shows while sharing is on. Its options say what is shared, how
  notices arrive, how many friends share this session, and open the tab.
- Less traffic: only the first hello goes to every Battle.net friend online; updates only go
  to the friends who share, and progress updates are sent at most every 5 minutes.
- The main window is wider, so the seven tabs and the character name fit.
- Friends on 0.4.2 cannot read 0.5.0 messages, so update together.

## [0.5.0] - 2026-11-16 (Español)

### Añadido
- Pestaña *Amigos*: el ranking con amigos tiene su propia pestaña, que se puede ordenar por
  muertes, nivel, velocidad de subida (niveles por hora jugada) u optimización (niveles
  subidos por hora activa, sin el tiempo AFK). Haz clic en una fila para ver su desglose:
  nivel, muertes, XP por hora, optimización, tiempo para subir, tiempo jugado, velocidad, enemigos muertos,
  misiones, runs y el % de XP de cada fuente (enemigos, misiones, exploración...).
- El ranking con amigos también comparte la XP por hora, la optimización, el
  tiempo para subir, el tiempo jugado, los enemigos muertos, las misiones, las runs y el % de
  XP de cada fuente.
- Avisos de subida de nivel: cuando un amigo que comparte sube de nivel, te lo dice la
  mascota («Luis ha subido a nivel 30»), o sale un mensaje en el centro de la pantalla si la
  mascota está oculta. Opcional, en las opciones.

### Cambiado
- El ranking con amigos deja de ser experimental. Compartir sigue como lo tenías y los
  avisos nuevos vienen activados.
- La pestaña *Amigos* solo aparece con compartir activado. Sus opciones dicen qué se
  comparte, cómo llegan los avisos y cuántos amigos comparten en esta sesión, y abren la pestaña.
- Menos tráfico: solo el saludo inicial llega a todos tus amigos de Battle.net conectados; las
  actualizaciones solo van a los amigos que comparten, y el progreso se envía como mucho cada
  5 minutos.
- La ventana principal es más ancha, para que quepan las siete pestañas y el nombre del
  personaje.
- Los amigos con la 0.4.2 no pueden leer los mensajes de la 0.5.0, así que actualizad todos.

## [0.4.2] - 2026-11-16

### Changed
- Long realm names are shortened wherever a realm shows: on Forever,
  "CAMWOWEU4Realm1PvE" now reads "PvE".
- Friend death notices only say the first name, plus the short realm when it is not yours.
- The death counter follows the game's *Total deaths* statistic where the client has it, so
  it includes the deaths from before XPLedger was installed. Elsewhere it keeps counting by
  itself.
- Friends ranking (experimental): it also shares the progress of the current level, shown
  next to the level ("23 (45%)"). Friends on 0.4.1 cannot read 0.4.2 messages, so update
  together.

### Fixed
- Two runs of the same dungeon in a row (leave, reset, enter again) were joined into one.
  A reset, a completed dungeon or another copy of the instance now starts a new run; a
  corpse run still continues the same one.
- The level progress graph is drawn as one continuous line instead of dotted segments.

## [0.4.2] - 2026-11-16 (Español)

### Cambiado
- Los nombres de reino largos se acortan en todos los sitios donde se muestra un reino: en
  Forever, «CAMWOWEU4Realm1PvE» ahora se ve como «PvE».
- Los avisos de muerte de un amigo solo dicen el nombre, más el reino corto cuando no es el
  tuyo.
- El contador de muertes sigue la estadística *Muertes totales* del juego cuando el cliente
  la tiene, así que incluye las muertes de antes de instalar XPLedger. Si no la tiene, sigue
  contando por su cuenta.
- Ranking con amigos (experimental): también comparte el porcentaje del nivel actual, que
  se ve junto al nivel («23 (45%)»). Los amigos con la 0.4.1 no pueden leer los mensajes de
  la 0.4.2, así que actualizad todos.

### Corregido
- Dos runs seguidas de la misma mazmorra (salir, reiniciar y volver a entrar) se juntaban
  en una. Un reinicio, una mazmorra completada u otra copia de la instancia empiezan ahora
  una run nueva; volver corriendo tras morir sigue siendo la misma run.
- La gráfica de progreso de nivel se dibuja como una línea continua en vez de a trozos.

## [0.4.1] - 2026-11-06

### Changed
- Friends ranking (experimental): there is no group code anymore. All your Battle.net
  friends who use XPLedger with sharing on see each other while you are online at the same
  time. It does not exchange data with 0.4.0, so update together.

## [0.4.1] - 2026-11-06 (Español)

### Cambiado
- Ranking con amigos (experimental): ya no hay código de grupo. Tú y todos tus amigos de
  Battle.net que usen XPLedger con la opción de compartir activada os veis cuando estáis
  conectados a la vez. No intercambia datos con la 0.4.0, así que actualizad todos.

## [0.4.0] - 2026-11-06

### Added
- Death counter: every death of each character is counted, also at the level cap.
- The pet tells you how many times you have died, on each death (optional, in the pet
  options), with special lines on the 5th, 10th, 20th, 30th... and 100th death, and on every
  hundred after that.
- Friends ranking (**experimental for now**; optional, off by default): Battle.net friends who use XPLedger and share
  a group code see each other's deaths in the new *Friends* page of *Stats*. Create a code in
  the options and give it to your friends, or type theirs. The data travels hidden over
  Battle.net: nothing is written in the chat, and only your characters, levels and deaths
  are shared.
- Death notices (experimental, part of the friends ranking; optional): when a friend of your group dies, the pet tells you ("Luis just
  died... that's 23"), or a message shows in the middle of the screen if the pet is hidden.

## [0.4.0] - 2026-11-06 (Español)

### Añadido
- Contador de muertes: se cuentan todas las muertes de cada personaje, también a nivel
  máximo.
- La mascota te dice cuántas veces has muerto en cada muerte (opcional, en las opciones de
  la mascota), con frases especiales en la muerte 5, 10, 20, 30... y 100, y en cada centena
  a partir de ahí.
- Ranking con amigos (**experimental por ahora**; opcional, desactivado por defecto): los amigos de Battle.net que usan
  XPLedger y comparten un código de grupo ven las muertes de los demás en la nueva página
  *Amigos* de *Estadísticas*. Crea un código en las opciones y pásaselo a tus amigos, o
  escribe el suyo. Los datos viajan ocultos por Battle.net: no se escribe nada en el chat, y
  solo se comparten tus personajes, niveles y muertes.
- Avisos de muerte (experimental, parte del ranking con amigos; opcional): cuando muere un amigo de tu grupo, te lo dice la mascota
  («Luis acaba de morir... y van 23»), o sale un mensaje en el centro de la pantalla si la
  mascota está oculta.

## [0.3.1] - 2026-11-05

### Changed
- The pets have over 300 new lines in each language: every pet now has more than 200. Each
  event (greeting, level up, achievement, death, resurrection, catching a fish and almost
  leveling) has five lines instead of one, and every situation has at least twelve.

### Fixed
- The pets no longer repeat themselves so much: catching a fish always gave the same line,
  and cheers came back after a few minutes. Now every line of a list is said once, in random
  order, before any of them comes back, and never twice in a row.

## [0.3.1] - 2026-11-05 (Español)

### Cambiado
- Las mascotas tienen más de 300 frases nuevas en cada idioma: ahora cada una pasa de 200.
  Cada evento (saludo, subida de nivel, logro, muerte, resurrección, pescar un pez y estar a
  punto de subir) tiene cinco frases en vez de una, y cada situación tiene al menos doce.

### Corregido
- Las mascotas ya no se repiten tanto: al pescar un pez siempre decían la misma frase, y los
  ánimos volvían a los pocos minutos. Ahora cada frase de una lista sale una vez, en orden
  aleatorio, antes de que vuelva ninguna, y nunca dos veces seguidas.

## [0.3.0] - 2026-11-04

### Added

- A second pet to choose from: Nihil, a little Void hatchling.
- Optional cheers (off by default): every so often (from 20 seconds to 30 minutes, 5 minutes
  by default) the pet says something in its speech bubble that fits what you are doing, with
  over 100 lines per pet. Clicking the pet makes it talk too, and if you keep clicking it gets
  annoyed in its own way. The murloc talks mostly in murloc; Nihil is a sweet pessimist. The
  pet's language can be set apart from the addon's.
- Unfiltered Nihil (off by default): the same Nihil with harsher lines that mock how you
  play, without swearing.
- Push Nihil past its last annoyed line and it collapses into a ball of Void that bursts
  into a hulking Void horror twice its size for a few seconds, then shrinks back.
- WoW: Forever: a level up summary in the middle of the screen with your portrait, the stats
  gained, the new abilities at your trainer and the recommended zones for your faction.
  `/xpl levelup demo` shows it with sample data.
- Scroll bars on the options pages.

### Changed

- The murloc stays a hatchling: the grown and veteran stages are gone.
- Long speech bubbles wrap onto several lines.
- The pet's tooltip opens below it (beside it near the bottom of the screen), so it no
  longer covers the speech bubble.
- `/xpl pet demo` no longer takes a stage.

### Fixed

- The pet's effects no longer create garbage on every frame.

## [0.3.0] - 2026-11-04 (Español)

### Añadido

- Una segunda mascota a elegir: Nihil, una pequeña cría del Vacío.
- Ánimos opcionales (desactivados por defecto): cada cierto tiempo (de 20 segundos a
  30 minutos, 5 minutos por defecto) la mascota dice en su bocadillo algo acorde con lo que
  estás haciendo, con más de 100 frases por mascota. Si haces clic en ella, también te
  habla, y si no paras de hacer clic se enfada a su manera. El múrloc habla casi todo en
  múrloc; Nihil es un pesimista entrañable. El idioma de la mascota puede ser distinto del del addon.
- Nihil sin filtro (desactivado por defecto): el mismo Nihil con frases más duras que se
  burlan de cómo juegas, sin palabrotas.
- Si sigues haciendo clic después de la última frase de enfado de Nihil, se comprime en una
  bola de Vacío que estalla en un horror del Vacío del doble de tamaño durante unos
  segundos, y luego vuelve a encogerse.
- WoW: Forever: un resumen de la subida de nivel en el centro de la pantalla con tu retrato,
  las estadísticas ganadas, las nuevas habilidades del instructor y las zonas recomendadas
  para tu facción. `/xpl levelup demo` lo muestra con datos de ejemplo.
- Barras de desplazamiento en las páginas de opciones.

### Cambiado

- El múrloc se queda en cría: desaparecen las fases de adulto y veterano.
- Los bocadillos largos se reparten en varias líneas.
- El tooltip de la mascota se abre debajo (al lado si está pegada al borde inferior de la
  pantalla), así que ya no tapa el bocadillo.
- `/xpl pet demo` ya no admite una fase.

### Corregido

- Los efectos de la mascota ya no generan basura en cada fotograma.

## [0.2.0] - 2026-10-11

### Added

- An optional murloc pet in pixel art that levels up with you. On the first login XPLedger
  asks whether you want it. It grows in three stages (hatchling, grown and, at the level
  cap, a veteran with a helmet).
  - It cheers when you level up, parties when you earn an achievement, fights in combat
    and panics at low health (where the game lets addons read it), celebrates a win or
    wipes its brow when you get away, is knocked out when you die and floats as a ghost
    until you are back on your feet.
  - It swims, fishes with you and eats the catch, sleeps while you are away, rests with a
    mug in inns and cities, jumps when you jump, copies emotes such as `/dance`, `/wave`,
    `/cheer`, `/roar` or `/kiss`, fidgets when nothing happens and gets nervous when the
    level bar is almost full.
  - It can show an experience bar, a text and a level badge, open the main window on
    click and show the experience summary in its tooltip, so it can replace the shortcut.
    Unlike the shortcut it stays at the level cap, unless you turn that off.
  - Drag it anywhere, or move it from Edit Mode on Retail. It has its own page in the
    options with an animated preview, and the `/xpl pet`, `/xpl pet reset` and
    `/xpl pet demo [1-3]` commands. The sprites add about 1.5 MB to the addon.

## [0.2.0] - 2026-10-11 (Español)

### Añadido

- Una mascota múrloc opcional en pixel art que sube de nivel contigo. La primera vez que
  entras, XPLedger te pregunta si la quieres. Crece en tres fases (cría, adulto y, al llegar
  al nivel máximo, veterano con casco).
  - Se alegra cuando subes de nivel, hace fiesta cuando ganas un logro, lucha en combate y
    entra en pánico con poca vida (donde el juego deja leerla), celebra la victoria o se
    seca el sudor si escapas, queda K.O. cuando mueres y flota como fantasma hasta que
    vuelves a estar en pie.
  - Bucea, pesca contigo y se come lo que sacas, duerme cuando estás ausente, descansa con
    una jarra en posadas y ciudades, salta cuando saltas, imita emotes como `/bailar`,
    `/saludar`, `/animar`, `/rugir` o `/besar`, se entretiene cuando no pasa nada y se
    pone nervioso cuando la barra de nivel está casi llena.
  - Puede mostrar una barra de experiencia, un texto y una insignia de nivel, abrir la
    ventana principal con un clic y mostrar el resumen de experiencia en su tooltip, así
    que puede sustituir al acceso directo. A diferencia de este, sigue visible a nivel
    máximo, salvo que lo desactives.
  - Puedes arrastrarla a donde quieras o moverla desde el Modo edición en Retail. Tiene su
    propia página en las opciones con una vista previa animada, y los comandos `/xpl pet`,
    `/xpl pet reset` y `/xpl pet demo [1-3]`. Los sprites añaden unos 1,5 MB al addon.

## [0.1.1] - 2026-10-03

### Fixed

- The game froze with "script ran too long" when opening the main window while a
  level progress graph was flat.
- A renamed character, or a WoW: Forever character whose surname was read late,
  started a new empty record instead of keeping its history. Characters are now also
  matched by their GUID, and a record saved without a surname can no longer be
  claimed by another character with the same first name.
- The *Stats* tab ignored the running session until the next login, did not update
  after a death and did not refresh while no experience was gained.

## [0.1.1] - 2026-10-03 (Español)

### Corregido

- El juego se bloqueaba con "script ran too long" al abrir la ventana principal si un
  gráfico de progreso de nivel era plano.
- Un personaje renombrado, o un personaje de WoW: Forever cuyo apellido se leía tarde,
  empezaba un registro vacío en lugar de conservar su historial. Ahora los personajes
  también se reconocen por su GUID, y otro personaje con el mismo nombre de pila ya no
  puede quedarse con un registro guardado sin apellido.
- La pestaña *Estadísticas* no tenía en cuenta la sesión en curso hasta el siguiente
  inicio de sesión, no se actualizaba al morir y no se refrescaba sin ganar experiencia.

## [0.1.0] - 2026-10-03

First release.

### Added

- Experience tracking with a rolling XP/hour rate, session rate and time-to-level
  estimate, plus the kills, quests and runs left to level up.
- Source attribution of every gain (monsters, quests, exploration, pet battles, other)
  and of the activity (open world, dungeons, raids, battlegrounds, scenarios, delves).
- Per-level history with played time, real time, XP and main source of every level.
- Movable, lockable launcher bar with level, time to level, XP bar with rested overlay
  and the experience of completed quests waiting to be turned in.
- Main window with the *Overview*, *Levels*, *Characters*, *Sources*, *Runs* and
  *Stats* tabs:
  - *Levels*: cumulative played time line, optional comparison with another
    character, per-level table and pace tiles.
  - *Characters*: every tracked character with an estimate of the rested experience
    earned while offline.
  - *Runs*: dungeon, delve and scenario runs with their duration, XP and XP/hour, and a
    *Records* mode with the level goal and the account records.
  - *Stats*: over forty statistics of a character or of the whole account, split in
    *Summary*, *When*, *Where* and *Prey*.
- Level goal with an optional deadline and an experience goal per session.
- Alerts for reached goals, beaten records, an empty rested pool and every 10 levels.
- Session summaries: the last session is printed at login and `/xpl session` compares
  the current one with the previous.
- CSV export of a character's levels and runs.
- Passive mode at the level cap.
- Native Blizzard and minimal interface styles.
- Options panel, LibDataBroker feed and addon compartment entry.
- English and Spanish localization.
- Support for Retail (Midnight), WoW: Forever, Classic Era / Anniversary and the
  Classic progression realms from a single package.

## [0.1.0] - 2026-10-03 (Español)

Primera versión.

### Añadido

- Seguimiento de la experiencia con ritmo de XP/hora reciente, ritmo de la sesión y
  estimación del tiempo para subir de nivel, además de los enemigos, misiones e
  instancias que faltan para subir.
- Origen de cada ganancia (enemigos, misiones, exploración, duelos de mascotas, otros) y
  de la actividad (mundo abierto, mazmorras, bandas, campos de batalla, gestas y
  profundidades).
- Historial por nivel con tiempo jugado, tiempo real, XP y fuente principal de cada nivel.
- Barra de acceso rápido movible y bloqueable con el nivel, el tiempo para subir, la
  barra de XP con la experiencia descansada y la experiencia de las misiones completadas
  pendientes de entregar.
- Ventana principal con las pestañas *Resumen*, *Niveles*, *Personajes*, *Fuentes*,
  *Instancias* y *Estadísticas*:
  - *Niveles*: línea de tiempo jugado acumulado, comparación opcional con otro
    personaje, tabla por nivel y fichas de ritmo.
  - *Personajes*: todos los personajes registrados con una estimación de la experiencia
    descansada acumulada mientras están desconectados.
  - *Instancias*: mazmorras, profundidades y gestas con su duración, XP y XP/hora, y un
    modo *Récords* con el objetivo de nivel y los récords de la cuenta.
  - *Estadísticas*: más de cuarenta estadísticas de un personaje o de toda la cuenta,
    repartidas en *Resumen*, *Cuándo*, *Dónde* y *Presas*.
- Objetivo de nivel con fecha límite opcional y objetivo de experiencia por sesión.
- Avisos al alcanzar un objetivo, batir un récord, agotar la experiencia descansada y
  cada 10 niveles.
- Resúmenes de sesión: la última sesión se muestra al conectar y `/xpl session` compara
  la actual con la anterior.
- Exportación a CSV de los niveles y las instancias de un personaje.
- Modo pasivo al llegar al nivel máximo.
- Estilos de interfaz nativo de Blizzard y minimalista.
- Panel de opciones, fuente de LibDataBroker y entrada en el menú de addons del minimapa.
- Traducción al inglés y al español.
- Soporte para Retail (Midnight), WoW: Forever, Classic Era / Anniversary y los reinos
  de progresión de Classic en un solo paquete.

[0.1.1]: https://github.com/enylrad/XPLedger/compare/v0.1.0...v0.1.1
[0.1.0]: https://github.com/enylrad/XPLedger/releases/tag/v0.1.0
