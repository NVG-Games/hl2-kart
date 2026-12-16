# Changelog

All notable changes to Half-Life 2: Kart. Versions follow [semantic versioning](https://semver.org):
`MAJOR.MINOR.PATCH` (while in 0.x, MINOR is a feature release and PATCH a fix).

## [0.4.0] - 2026-12-16

Battle mode in Half-Life's Crossfire with its air strike, split screen for two to four players on
one PC, slipstreams, tricks, a finish replay and a photo mode, the whole game and the track editor
in Russian, a download for Linux and the Steam Deck, and a first start about three times faster.
The first start after updating builds the content again, once (content 5). Online, 0.4.0 still
speaks network protocol 5 and can race 0.3.0 and 0.3.1, but only 0.4.0 has slipstreams and
tricks: for a fair race, everyone updates.

### Added
- Split screen: two to four players on one PC, offline. NEW RACE > SPLIT SCREEN opens the players
  screen: a player joins by pressing its own device (Space for the keyboard's W A S D side, Enter
  for its arrow side, the bottom face button on a gamepad) or by a click on the device's line,
  picks a racer and a vehicle with that device and presses again when ready. Two players can
  share one keyboard; nobody can pick a racer someone else has.
- Each player has a view of its own with its camera, counters, item box, map, messages and
  prompts in its own keys. Two views stand one above the other or side by side (the players
  screen asks), three and four take a quarter of the screen each, and with three the free quarter
  shows the map and the standings. Computer drivers fill the grid to eight karts.
- The pause menu covers every view and lists each player's keys. A finish shows in the player's
  own view and the results come when the last player of the PC is in. Each pad buzzes for its own
  player, and a pad that goes away pauses the race and says whose it was.
- Slipstream: right behind another racer, both at speed, streaks of air fly past the kart and
  the AUX POWER box fills blue; after about two seconds in the tow the kart gets a boost
  (SLIPSTREAM!) and the next one can charge four seconds later. The computer drivers get it by
  the same rule.
- Tricks: in the air (off a jump, a ledge, a crest) the drift button turns the vehicle once
  round: a flip, or a roll or a spin to the side it steers. Every trick that came round before
  the landing earns a boost there (TRICK!, DOUBLE TRICK!, TRIPLE TRICK!); a landing in the
  middle of one earns nothing, and a drift's hop is no trick. Computer drivers turn tricks of
  their own, and online everyone sees everyone's.
- The race music plays 12 % faster from the moment the player starts the final lap.
- Finish replay: a second and a half after the player's kart crosses the line, the last four
  seconds before it are shown again from two trackside cameras, in slow motion over the line,
  with the engines and the spectators; then the results. Any press skips it, and OPTIONS >
  GAME > Finish replay turns it off. Offline races with one player only.
- Photo mode, in the pause menu of an offline race (alone, in split screen, in the editor's
  test drive): a free camera with the mouse and keyboard or a pad, tilt and zoom, six filters,
  a soft background with the focus on the racer in the middle of the picture, a jump to a
  three-quarter view of each racer, and a PNG without any panels in Pictures/HL2 Kart.
- HOW TO PLAY > DRIVING explains the slipstream and the tricks.
- Battle mode (BATTLE in the main menu, offline, alone or in split screen): eight racers in an
  arena, frags in place of laps. A hit on another racer is a frag, a hit a racer does itself takes
  one away, and whoever was just hit is guarded for two seconds. The time limit (2, 3 or 5
  minutes) or the frag limit (10, 15, 25 or none) ends it; the results list frags and times hit.
  The LAP box counts FRAGS, TIME runs down, a feed says who hit whom and with what, and the music
  picks up for the last thirty seconds.
- The Crossfire arena, built on the player's machine from their own copy of Half-Life's
  deathmatch map (tools/arena.py) at three times its size: the yard, the offices, the tunnels
  and the bunker, lit by the map's own lightmaps, with supply crates where the map keeps its
  weapons and the arena's floor plan as the minimap.
- Crossfire's air strike: the pad in front of the bunker's button calls it (25 seconds into a
  battle, 45 after each strike); sirens, the bunker's doors come down after nine seconds, the
  blast at fourteen throws every racer outside the bunker, a frag each for whoever pressed. The
  Hud counts down and says whether the player is sheltered; the map marks the ground it hits.
- Computer drivers for arenas: they find their way over a drive grid of the arena, fetch crates,
  hunt with what they hold, press the strike's button and take shelter when the sirens go. The
  manhack, the canister, the headcrabs and the Xen teleport work in an arena (the nearest racer,
  the leader by frags, the racers nearest by, the far side of the arena).
- HOW TO PLAY > BATTLE.
- The game content is number 5 (the arena and the strike's sounds are new): a copy whose content
  was built for 0.3.1 builds it again at its next start.
- Russian. The menus, the race, the battle, the results, the help pages, OPTIONS, the first
  start and the track editor follow the system's language, or the one picked in OPTIONS > GAME >
  Language (AUTO, ENGLISH, РУССКИЙ). The text is `locale/ru.po`, keyed by the English in the scripts and read by
  the game itself (`scripts/core/lang.gd`): what a screen shows is looked up when it is shown, so
  a line with numbers and names in it has a pattern for an entry ("LAP %d/%d"), and a word can
  follow a number (1 фраг, 2 фрага, 5 фрагов). Racers, tracks and items carry the names of
  Half-Life's own Russian edition. About 2400 entries: 840 for the game, 1550 for the editor. Names of
  models, materials and skies in the editor stay as their files have them.
- `tools/l10n_extract.py` lists the scripts' text, and with `--missing locale/ru.po` what has no
  entry yet; `tests/ui_fit.tscn -- <out> <size> ru` checks that every menu screen fits in Russian
  and lists what it still shows in English; `tests/lang_test.tscn` does the same for a race and a
  battle and for the first-start screen in each of its states (the games found, every step of
  the build with the message the setup sends for it, a failure, a game missing, no Python), and
  the editor's case `case_lang` for every tool of the track editor.
- Linux and the Steam Deck: `Play HL2 Kart.sh` starts the game, the release workflow builds
  `HL2Kart-v…-linux.tar.gz` with Godot's Linux build and a Python of its own
  (`tools/package_release.py --platform linux`), and a workflow builds that download and tries it.
  The tools find Steam's libraries where Linux keeps them (the distribution's Steam, Flatpak, Snap,
  a Deck's SD card) and open the two games' files whatever the case of their names
  (`steam_paths.game_path`). A Steam Deck starts with the whole screen, MEDIUM graphics and FEW
  spectators, and the prompts show its own buttons. Not played on a real Linux PC or a Deck yet.
- The interface's text is Verdana where the system has it (Windows, macOS) and DejaVu Sans where
  it does not (most of Linux). The two are not equally wide, so every screen is checked with
  both: the checks on GitHub run on Linux, and on Windows the environment variable
  `HL2KART_UI_FONT=<DejaVuSans.ttf>;<DejaVuSans-Bold.ttf>` lays the screens out exactly as Linux
  does (`HL2KART_UI_FONT=none`: as a machine with neither font, which uses Godot's own). The
  track editor's right column widens into the free area if a line is ever wider than it, never
  past the window's edge, and the NEW RACE and BATTLE screens give up some of the gaps between
  their rows when a taller font needs the height (Godot's own font on a 16:9 window; with
  Verdana and DejaVu Sans nothing moves).
- On GitHub every check runs even when one before it failed, so one push shows all of them.
- Under a test scene the game starts in English whatever language this machine's settings name
  (the tests read the screens' English text; one that wants Russian switches to it itself).
- `tools/check_paths.py` (in the checks: Steam library lists, paths whatever their case) and
  `tools/check_case.py` (on a built copy: every file name the scripts and the built data ask for
  is spelled as the disk has it, which is what Linux needs).

### Changed
- The first start is two to three minutes where it was six (measured on one PC: a fast
  processor, the games on a hard disk; 2 min 00 s with the games' files in the disk cache,
  about 2 min 40 s without), and no longer twenty when the user's folder is on a hard disk:
  - the tools that do not depend on each other run at once (`tools/setup_assets.py --jobs`, by
    the processor's threads and the memory): the skies, the seven circuits and the arena are
    nine jobs, and `extract_all.py` gives its models, textures and sounds to several processes.
    What they make is the same, file for file, as one process makes;
  - Godot imports what was extracted while the tracks are built, and a second, short import
    takes the tracks;
  - Godot's output reaches the log through a pipe. Written straight into a file it cost up to
    40 ms a line on a hard disk, and an import prints fifteen thousand lines;
  - textures are compressed on the processor (`compress_with_gpu=false`): with the graphics card
    doing it, the import broke off whenever the game's own window was open, which the first
    start always has, and was started over;
  - PNG files are written at compression level 2 (half the time, 6 % larger), and the demo race
    the menu's four Highway 17 stills are taken from runs at four times the speed.
  The first-start screen's bar now moves inside each step.
- A computer driver keeps pace with the player nearest to it along the road (with one player
  nothing changes).

## [0.3.1] - 2026-11-20

The track editor, fixed by hand: its buttons take every click, PAINT paints what it says, ITEMS
and HAZARDS place where you click, and the panels are smaller. Online, 0.3.0 and 0.3.1 play
together.

### Fixed
- Track editor: the buttons in TOOL OPTIONS and the inspector (PAINT's layers and PICK LAYER,
  ITEMS' kinds, the HAZARDS list, every toggle) ignored a normal click; only a press and release
  in the same frame got through.
- PAINT: on most themes DIRT painted grass and the ground was an olive sand. Every theme's layers
  now look like their names (grass, brown dirt, rock, paving, sand), and the layer buttons show
  the texture each one paints.
- ITEMS and HAZARDS: a click beside the road (up to 14 m past its edge) places on the road, on an
  open road too; a click that does nothing says why in a message, not only in the status bar.

### Changed
- Track editor: while there is no road or the loop is still open the badge reads DRAFT · DRAW A
  ROAD or DRAFT · CLOSE THE LOOP instead of an error, with no red pin on the map.
- Track editor: the panels and text are 15 % smaller; VIEW > UI SIZE picks SMALL, MEDIUM or LARGE.
- OBJECTS: a taller catalog with the categories in a list down its left side (with their counts),
  bigger pictures, a wider search, and an arrow that makes it taller still.
- Every tool's options start with a line on what the tool does and how to use it.
- The EMPTY FIELD template is a grass field.

## [0.3.0] - 2026-11-20

Two new tracks make seven: Nova Prospekt and White Forest. Highway 17 moved to the coast,
CT17 lies in ruins and Xen is alive. Every track has its own rescue. There is a track editor:
build a track in 3D, drive it, and race it online, where friends download it in the lobby.
Any gamepad works, with its own button pictures. The first start after updating builds the
content again, once. Online, everyone needs 0.3.0.

### Added
- A TRACK EDITOR in the main menu: build your own track in 3D, drive it and race it with friends.
  Its home lists MY TRACKS, DOWNLOADED and five TEMPLATES (EMPTY FIELD, COMBINE TEST OVAL, CANALS
  FIGURE EIGHT, WHITE FOREST HILLS, CITY 17 BLOCK) as picture cards with search and details, and
  has EDIT, PLAY, HOST, DUPLICATE, RENAME, DELETE, KEEP, REMIX and OPEN FOLDER. A template opens in
  the editor at once; a `.hl2kt` file dropped on the window is checked and imported. Tracks are
  saved in your tracks folder with autosave, recovery after a crash and the last five versions
  (FILE > OLDER VERSIONS); the first save of a new track asks for its name, the one your friends
  see when you host it; SAVE AS (Ctrl+Shift+S) saves a copy under a new name and leaves the
  original as it was. The editor's tools:
  - SELECT: click, Shift / Ctrl and box selection, a move / rotate / scale gizmo with grid, angle
    and surface snaps, Alt + drag to duplicate, copy and paste between tracks, undo and redo of
    every edit (Esc takes back a drag you are still holding); H hides the selection and SHOW
    HIDDEN brings it back.
  - ROAD: click round to lay points (each one after the last, Shift + click for the other end)
    and click the first one to close the loop (a lap of 200 m to 20 km), draw a road freehand,
    drag points (they follow the ground) and their handles with live radius, grade and width
    read-outs; per segment jumps with kickers, banking, barriers on each side and see-saw
    stretches; open roads, city streets, bridges with pillars and lit tunnels, and a small road
    style editor.
  - BRANCH: forks and shortcuts (up to 8 km each) laid in three steps on the green spots of the
    lap; the computer drivers take them too.
  - TERRAIN: raise, lower, smooth, flatten and noise brushes, roads that follow the ground you
    sculpt, lakes, the world's size, or no terrain at all.
  - PAINT: dirt, rock, paving and sand layers with their textures, an eyedropper and AUTO PAINT.
  - OBJECTS: a catalog of the Half-Life props on your computer with categories, search,
    favourites, recent and thumbnails; stamp, scatter and line a road with them, turn them with
    , and . and mark the light ones PHYSICS to be knocked over; lights, fires, embers and
    Breencast screens.
  - ITEMS: crate rows, crates, boost pads, barrels and low-gravity zones, and AUTO ITEMS.
  - HAZARDS: all 19 traps and enemies of the circuits, with what each needs built for it (a
    level crossing's rails and signals, a footbridge for the Combine column, a tentacle pit, the
    see-saw's ravine), green spots where a placement is legal, each one standing in the view as
    its own model, and EASY / NORMAL / BRUTAL.
  - CROWDS: groups of spectators that keep off the road, drops and water (stand-ins show where
    they will be), and the G-Man, a hologram, birds, zombies and other extras.
  - WORLD: seven Half-Life themes, sky, lighting presets, sun, ambient light, fog (seen in the
    view while WORLD is open, so it never hides your work), the sea, the start arch, City 17's
    skyline, the rescue, laps and music.
  - TEST DRIVE (F5): from the start, from where you point or watching a bot lap (hold Tab or RT to
    fast forward; a pin marks where the bot got stuck), back to the editor with F5 or the pause
    menu, with your lap and the line you drove shown there. The errors the track still has stay
    on screen while you drive, and under PAUSED in the pause menu. An open road can not be
    driven: close the loop (C) first.
  - A checklist of what keeps a track from being raced, with pins on the problems and one-click
    FIX buttons, a COMPLEXITY meter, AUTO DRESS (crate rows, boost pads, rails on tight bends,
    scenery from the theme and a start grandstand in one step), hint cards for every tool and a
    help screen for keyboard, mouse and controller (F1).
  - VIEW: ZONES, a GRID drawn on the ground, LABELS with the OUTLINER's names and the issue pins;
    the race direction (an arrow every 50 m) and the grid slots behind the start are always
    drawn. The editor plays the menu music (VIEW > MUSIC).
  - Icons on the tools, the top bar (UNDO, REDO, SAVE, TOP VIEW, FRAME TRACK, the snap toggles,
    HELP), the tool options, the OUTLINER, the menus and the checklist, with tooltips that name
    each key.
  - The mouse and keyboard edit everything; a controller flies the camera (the status bar shows
    its buttons), test-drives (A / X / Y) and works the EDITOR MENU (Start: tools, UNDO, REDO,
    save, the thumbnail and more).

  Pipes and caves are not part of the editor.
- Custom tracks online. Host a server on one of your tracks (HOST in the TRACK EDITOR, or pick it
  in CREATE SERVER) and friends who do not have it download it in the lobby in the background,
  with a progress bar and the time left; a download that drops resumes (at most two unfinished
  downloads are kept, however many tracks a server switches through), a track you raced once is
  cached, and every file is checked before it is built. The lobby's TRACK column shows who has the
  track; a friend whose download fails stays in the lobby with the reason and RETRY (once every
  30 seconds, five times a track), and KEEP TRACK moves a download to DOWNLOADED for good. FIND
  SERVERS has a TRACK column and names a server's custom track with its author and size, and
  OPTIONS > GAME has DOWNLOAD TRACKS FROM SERVERS (off: the lobby asks first). NEW RACE has a MY
  TRACKS card to race your own and downloaded tracks offline.
- Dedicated servers race custom tracks from a tracks folder: `sv_tracks` (`--tracks <dir>`) adds
  a folder, `mp_tracklist` (`--tracklist`) with `mp_rotate` rotates through tracks after every
  race (without `mp_track` the server starts on the list's first track), `sv_downloads 0` turns
  away a player who lacks the track and `sv_download_rate` caps the downloads during a race.
  `mp_track` also takes a custom track's file name. New console commands: `tracks`, `rescan`
  (reads the tracks folder again: files added or replaced while the server runs), `track <name>`
  and `next`; `status` shows each player's download.
- Proper gamepad support. Any pad drives the kart, not only the first one plugged in: Xbox,
  PlayStation, Nintendo Switch, Steam Deck and others. The game recognises the pad and shows its
  own buttons everywhere (menus, the HUD, How to Play), and switches between keyboard keys and
  pad buttons as soon as you use the other one. Every menu works with the pad alone: A picks,
  B goes back, LB / RB switch tabs, and holding the D-pad keeps scrolling a list. The pad
  vibrates on crashes, boosts, landings, bumps, the countdown and explosions. If the pad you
  are racing with goes away, an offline race pauses until you reconnect it or carry on with the
  keyboard.
- OPTIONS has two tabs for the controls, KEYBOARD & MOUSE and CONTROLLER, and both can be set up
  whatever is plugged in. CONTROLLER draws your pad big (Xbox Series, Xbox 360, PlayStation 3, 4
  and 5, Switch Pro, Steam Deck or a plain pad) with each button's action written beside it: press
  a label, then the new button. Two pad buttons per action; a button another action had swaps
  over. KEYBOARD & MOUSE keeps the table of three keys per action and lights them up on a drawn
  keyboard and mouse. Ready-made layouts: STANDARD, TRIGGERS, CLASSIC KART and LEFT-HANDED for
  pads, WASD, ARROWS and ONE HAND for the keyboard. CONTROLLER also sets the button icons, the
  vibration strength, the stick's dead zone and whether Nintendo pads confirm with A.
- The pause menu shows your controls beside it, on a picture of the pad in your hands or of the
  keyboard.
- A HOW TO DRIVE card shows the controls for the pad or keyboard you are using while a race loads
  and counts down. OPTIONS > GAME turns it off.
- The bathtub has thrusters now: two propane tanks along its sides at the back, Garry's Mod
  style, with jets that follow the throttle, go long and blue-white on a boost and roar like
  a rocket.
- The supercharged gravity gun, the Citadel's blue one, is a new item, mostly for the back of
  the race. It blasts every kart in a wide cone in front of you high into the air (they keep
  little of their speed and can come down off the road), sets off barrels and bursts
  watermelons.
- Xen comes alive. Controllers from Half-Life float over the void beside the first root bridge
  and the arch; once in a while one winds up, an orange glow growing between its hands, and
  throws a slow orange energy ball at the road where a kart will be. An orange ring marks the
  spot and your HUD shows the lock: change your line and it bursts behind you, hold it and you
  spin. Bullsquids sit at the edges of the plateau and the bay, turn to the karts coming and
  spit acid in a high arc; it leaves a glowing green puddle on the road for a few seconds, and
  driving through it spins you. All of them move with Half-Life's own animations.
- Antlions sleep under the beach sand. Keep your wheels on the boards and the road and they stay
  down; drive out onto the sand for more than a moment and the ground starts to rumble: the sand
  bulges and dust rises where they are about to come up, a ring marks where each one will land
  and your HUD shows the lock. A second later one to three antlions dig out ahead of you, run at
  where you are heading and pounce; one that reaches you spins you out. Get back onto the boards
  in time and they land behind you, stand a moment and dig back in. They never come onto the
  road, a group bites you once at most on a pass, and a Combine thumper keeps the sand around it
  quiet, thumping away.
- A dock crane stands on Highway 17's quay with a big magnet on its cable. Every few
  seconds its cab turns and swings the magnet out over the road; the magnet switches on with a
  clank and a hum, a glowing yellow ring marks the spot under it, your HUD shows the lock, and it
  comes down to just over the karts' roofs. Drive under it while it is down and it grabs your
  kart, lifts it, carries it a few metres on as the boom swings and drops it back on the road with
  a spin. Steer round the ring, or wait for it to go back up. It grabs the same kart only once
  a pass, and a gravity gun's beam can still pull a kart off it.
- Highway 17's rescue is the rebels' crane: when you fall off or get stuck, its magnet comes down
  out of the sky on its cable, clamps onto your kart and lifts it, and in a warm flash you hang
  over the road under it; it sets you down on your wheels and is wound back up.
- A new track, Nova Prospekt: the Combine prison on its sea cliff, on two storeys. From the entry
  yard through the gatehouse into a cell block's tall ground floor, the tiled canteen and up a
  long ramp onto the upper level: walkways over both yards, round the depot's roof and along the
  gallery of a ruined cell block, then down into the collapsed yard over the antlion caves, out
  along the cliff road between the outer wall and the fence, the sea far below, and back in
  through the laundry. Shortcuts: the upper tier along the cell block's wall (it drops you back
  onto the floor at its end) and a ventilation duct across the depot's roof.
- Nova Prospekt's boss, the antlion guard, and the antlion caves under the prison. The guard
  bursts up through the collapsed yard's floor and charges whoever comes down the ramp; it roars,
  the ground shakes, a ring marks where it will ram and your HUD shows the lock. If it catches you
  it shoves you across the slab into the hole where the floor gave way, and you drop into Episode
  Two's antlion caves: glowing grubs, hive nests, web sacks and stalactites, a hall of grubs and
  sleeping antlions. Nobody fishes you out: drive out yourself, up the miners' tunnel and a rock
  cutting onto the cliff road, and you come out about level with where you would have been, with
  a long boost and, holding no item, one of the strongest items over the others. Get stuck down
  there and the Combine teleport puts you back on the road. Two more holes, in the gallery's
  floor and on the yard's far side, take whoever drives too wide; hazard stripes mark each hole's
  edge and a wall stands round it. The guard comes out on every difficulty (slower and with a
  longer warning on EASY). Combine floor turrets guard the canteen, and the prison is dressed: its
  other blocks stand round the yards, cell doors, bunks, tables, dryers, signs and Breen's screens,
  light masts, ruins and antlion mounds, with prison guards watching from the yards and the
  depot's roof.
- Nova Prospekt's rescue is a Combine teleport, in the prison's cold blue-white. Two rings of
  blue light mark the ground under your kart like a teleport pad, two hoops of energy come up
  round it, leaning and turning like a gyroscope with lights racing round them, and arcs crackle
  onto the kart as the machine winds up. Then the hoops spin into a ball, a white-blue bubble
  swells inside it with the suck-in, it bursts in a blue flash and you stand on the road inside
  the bubble, which collapses onto you as the hoops are flung out and fade. R calls it there too.
- A new track, White Forest: Episode Two's forest on the way to the White Forest base, a lap of
  2.7 km on broken asphalt and logging roads through the pines. From the start beside the railway
  down into a rock cutting under the railway's girder bridge, along the gorge road onto the see-saw
  bridge over the river gorge, round the east hill and down the valley under the high bridge the
  Combine column marches over (twice, round a hairpin at the valley's end), through a cutting in
  the ridge, along the river, through the sawmill's yard and over the mill bridge, then up the
  west bank and over the railway at the level crossing. Shortcuts: the logging trail through the
  pines, with a jump over a dry gully, and straight through the sawmill's long shed.
- White Forest's trains, see-saw and Combine column. A freight train runs the main line from the
  south tunnel to the north one. At the level crossing on the west bank the lamps flash and the
  bell rings, the striped barrier arms come down well before the train and the road is shut for
  about five seconds; it never holds up the same kart two laps running, and computer drivers
  stop short of the arms too and wait until they are up again. Then the same train races you up the start straight behind its fence and
  rumbles over the girder bridge above the rock cutting. The see-saw bridge over the gorge,
  Episode Two's span on its pivot, tips toward whichever end the karts are on: you climb it as
  it rises and ride it down as it swings past level. The Combine
  column marches across the high bridge over the valley; where the lap passes under it, it halts,
  steps up to the railing, paints glowing red strips on the road where karts will be, raises its
  rifles and fires a moment later.
  Change your line and you are through. The forest is dressed: pines along the roads and the tree
  line on the hills, standing freight trains on the sidings and a derailed wagon, the cars that
  fell with the old bridge lying in the river under the see-saw, the sawmill's log stacks, rocks
  and fallen trees, the rebels' camp; rebels and vortigaunts watch, Combine soldiers guard a
  barricade under the column's bridge, and the wind blows in the pines.
- White Forest's rescue is the vortigaunts. When you fall off, sink or get stuck, three of them
  step out of green flashes beside you, rear back as their hands charge and crackle, then thrust
  them at your kart and hold it in lime-green beams, with arcs wrapping round it as it rises off
  the ground. In a green-yellow flash you are on the road among them, hanging in their beams;
  they set you down on your wheels, one of them says a word and they vanish. R calls them.

### Changed
- START RACE in the lobby waits until every player has the track and every other player is READY
  (the host as well: there is no start without them any more). The dedicated server's console
  `start` skips the READY wait, never the track.
- The master server lists servers of every version; FIND SERVERS shows the ones you can not join
  as *(different version)*. The network protocol is 5.
- Small keyboard and mouse changes that came with the gamepad support: Esc on the main menu
  moves to QUIT instead of doing nothing; leaving the lobby (Esc or LEAVE / STOP SERVER) asks
  first; Space skips the offline intro too, as E, Ctrl and Enter do; Page Up and Page Down
  switch a dialog's tabs and wrap round; Esc in a text field only stops the typing; the mouse
  takes the focus on hover only after it has moved a little.
- The houndeye packs pace up and down the verge now, and when a kart comes they run out to meet
  it, up to the road's edge but never onto it, before they charge and blast as before. Keep to
  the far side of the road when they chirp and the blast still cannot reach you.
- The gravity gun pulls now instead of punting. Its beam grabs the nearest kart ahead (up to
  60 m), lifts it, carries it back over your head and drops it just behind you, spinning:
  the two of you swap places. With nobody in reach it only clicks.
- The scanner rescue is a photo now. The scanner flies in to hang in front of your kart, its eye
  blinking as it takes aim, and photographs you: the screen goes white, and as it fades you are
  back on the road with the scanner beside you, climbing away. Sinking, falling off an edge or
  calling it with R all end that way; other players see the flash of its camera. No more drop
  from under the scanner: you are put on your wheels and drive off as the white fades, a little
  sooner than before.
- Every track has its own rescue now. City 17 (CT17) keeps the scanner's photo, and the
  coast of Highway 17 has the rebels' crane (see Added). At Black Mesa and on Surface
  Tension a Half-Life teleport builds up round you instead: a green-yellow column of light,
  sparks spiralling in, the suck-in, then a flash, and you materialise on the road in a
  second swirl. On Xen a ball of green energy forms over you, swallows you in a green flash
  and spits you out on the road. The timing is the same everywhere, the screen flashes in the
  rescuer's colour, and R calls whichever it is.
- Dog runs with Half-Life 2's own animations now: it stands with its idle pose, walks off
  with its walk and gallops on its knuckles with its run, blended by speed. At kart speeds the
  stride tops out at three a second and the feet slide, instead of the legs blurring. The
  animations are read from your Half-Life 2 when the content is built (tools/mdl_anim.py):
  content built before this keeps the old swinging legs, which no longer blur either.
- Striders hunt any kart now, not only the leader. A strider can walk its own route beside
  the road, stepping leg by leg with its feet planted on the ground, sidestepping along the
  street with its guns on you, and halts at the next spot to crouch and fire its warp cannon
  at the nearest kart it can see. A blue laser lies on that kart first, slides to where it
  will be and stays there with the ring, so you have time to swerve. As it walks it rakes the
  road with its machine gun: a short blue laser sweep and its hunting chirp, then a line of
  impacts walking down the road towards you; drive into it and you spin. It never aims at a
  kart being rescued or just put back.
- Xen has a stretch of its own instead of the cave that rolled you round (the same trick as the
  pipes elsewhere): a bridge grown of living roots, wrapped in roots and trailing them into
  the void, climbs out to three small floating islands, and between them you hop the void in
  Xen's low gravity, floating over it in long slow arcs. Green motes rise round you there,
  columns of light come up out of the void under each hop and the air hums. Even a kart slowed
  by a hit still makes it across. A second root bridge curls up to the crystal plateau. The lap
  is about 150 m longer (2.6 km).
- CT17's route goes through the ruins of City 17 now. The Combine pipe that rolled you up the
  wall is gone (the same trick as the pipes elsewhere): out of the underpass you climb onto a
  broken viaduct over the canal, its jerseys torn out in places, and one of its spans has
  collapsed, so you drive down its sagging slab and up the next. On the boulevard toward the
  Citadel the road goes in through a hole blown in a block's facade, across its ground floor
  between the pillars and out through another, then up a ramp of rubble onto the long roof of
  a collapsed building and down its fallen floor slab. The rooftops shortcut is a long way over
  the old town's roofs instead of one jump that needed a boost: a ramp spiralling up off the
  hill road, three jumps over alleys, a run along the roofs beside the street and down a fallen
  slab into it, about as quick as the hairpins below. Drop into an alley and you try that jump
  again. The lap is about 60 m longer (2.6 km).
- CT17 is the ruined City 17 of Anticitizen One. Rubble is heaped under the collapsed span and
  along the ramp up to the fallen roof, broken edges hang round the holes blown in the block
  and soot blackens its facades, craters, burnt-out cars and the burnt hull of an APC line the
  road, rubble and junk shut the side streets, most street lamps are dead, and gutted and
  fallen-in blocks and the destroyed dome stand on the skyline under the Citadel. Fires burn
  in the wrecks, the heaps and the hall of the blasted block, and columns of smoke rise from
  burning buildings all over the city. Three striders walk the route instead of the one that
  stood at the canal corner: on the inside of the viaduct's bend, between the canal jump and
  the canal corner, and beside the flyover's way down to the boulevard. Refugees and rebels
  watch the race now, fewer of them.
- Highway 17 is the coast of Half-Life 2's Highway 17 and Sandtraps now instead of City 17 and
  the canal (CT17 has the city). From the cliff-top highway you cross an inlet of the sea on the
  long bay bridge, where the gunship strafes you, and dive into the headland: a concrete portal,
  then a bore where the road rolls all the way round, over the ceiling, and out above the sea. A
  cliff road winds down to the docks and the rebels' magnet crane, a wooden bridge crosses the
  inlet's mouth onto the antlion beach, where the boardwalk is the only safe road (run off the
  planks onto the sand and you slow down and wake the antlions), and the coast road climbs the
  east cliff back to the highway. The shortcuts are the old coast bridge straight across the
  inlet, its middle span fallen into the water (jump it; short of the far side you swim), and
  the stepping stones, boards laid straight along the shore with sand between every one. The
  checkpoint's force field and the hopper mines are gone. The lap is about 500 m longer (2.6 km).
- Highway 17's coast looks lived in. Rusted wrecks line the highway, some still smoking, with
  the burnt-out APC of a Combine roadblock before the bay bridge and a rebel barricade at the
  east end; pylons stride over the hills, Highway 17's big bridge stands far up the inlet's
  valley and the old bridge's fallen span lies in the water under its gap. A trawler rides in
  the harbour by an idle dock crane, the rebels sit round a fire at their camp behind the quay
  (Gnome Chompski is with them), antlion hills rise over the dunes, driftwood and boats lie
  along the tide line, a trawler lies beached under the east cliff and a lighthouse stands on
  its point. Rebels cheer from the containers and their camp, refugees from the dunes, and
  seagulls circle all along the coast.
- Online, everyone needs this version (network protocol 4).
- NEW RACE lays the track cards out in two rows (seven tracks: four over three), a little
  shorter than before, so every track fits beside its description in any window. The arrow keys
  and a gamepad move along a row and stop at its end, down from the cards to START RACE, and up
  from START RACE to the track you picked.
- The road no longer rolls round a pipe at Black Mesa or on Surface Tension: only Highway 17's
  tunnel through the headland keeps that trick, and each of the two has a stretch of its own
  instead. At Black Mesa the tram tunnel runs into the Anomalous Materials accelerator's service
  tunnel, flat and fast: the beam line runs beside you behind a railing, its glowing beam pipe
  through blue magnets with copper coils and yellow quadrupoles, cooling lines along the other
  wall, and you pass under the ring magnets' yellow arches with their blue light strips. On
  Surface Tension the road leaves the HECU camp between two wing walls and runs down the dam's
  dry spillway, a concrete channel cut through the mountain, with marines and survivors
  looking down from its lips and the dam's water main on concrete saddles along one of them,
  crossing high over the channel halfway. Both laps keep their length.

### Removed
- The weather choice. It only ever changed Highway 17's sky; every circuit keeps its own
  sky now (Highway 17 the coast's daytime sky). The race setup, the
  server screens and the dedicated server (`mp_weather`, `--weather`) no longer have it.

### Fixed
- A player joining a server whose track they do not have no longer races Highway 17 in its
  place: they download the track in the lobby, or stay there with the reason. A track that can
  not be built online stops with the reason: a player leaves the server with it, and on the host
  everyone goes back to the lobby on another track.
- CT17's chain-link fences show their wire mesh instead of a blank sheet, and the shield
  panes of the Combine booths and barricades and the shells of Black Mesa's Xen crystals are
  see-through tinted glass instead of opaque white.
- The HEV overcharge knocks a kart over once per touch. A kart pressed against you was thrown
  again on every frame the two of you touched and could fly far off the road.
- On Xen a low rim of rock runs along the outside of the first floating island's bend: a kart
  spun or knocked over at the end of the first root bridge went straight on there and slid off
  the island.
- A kart pulled back over the finish line by a gravity gun just after crossing it no longer loses
  a lap: crossing the line forwards again gives the lap back.
- A kart the scanner puts back well behind where it stopped (out of a hazard's way) is no longer
  taken again a few seconds later for not getting back there in time.
- A long message across the middle of the screen ("WAITING FOR PLAYERS") is set smaller to fit
  instead of running off its edges.
- A track that your content does not have built yet can not be picked (in NEW RACE, CREATE SERVER,
  the lobby and the dedicated server's config) instead of racing Highway 17 under its name.
- The dedicated server's server.cfg: a comment after a value (server.cfg.example has one on every
  line) is no longer read as part of it. A server set up from the example as it was turned every
  player away with a wrong password, ran without bots and ignored the track it was given.
- The first-start setup finishes on a Half-Life 2 copy without Episode Two's content (an old
  install with no ep2 folder): the tracks are built without Episode Two's trains, trees and
  forest props instead of the setup stopping at CT17 and the game never starting.
- Online, the server passes on a track hazard's event from a player's game only when that player's
  kart set the hazard off (a tripmine's beam). A modified client could otherwise make every other
  player's trains, see-saw, Combine column or antlions do what it liked.
- A computer driver a hazard tells to stop (at CT17's train, by the tentacle) stands still until it
  may go, instead of creeping on and nosing into the passing train; the stuck-kart watchdog waits
  with any kart held there, so nobody is "rescued" in the middle of the wait.

## [0.2.0] - 2026-11-12

Shortcuts, track hazards and spectators on five redesigned circuits. This release also
brings 0.1.1's first start that begins building by itself (0.1.1 never had a download of its
own). The download is the `.zip` only: 0.1.1's one-file `.exe` is gone again. Online,
everyone needs 0.2.0.

### Added
- Two shortcuts on every circuit, most of them ending in a jump that takes speed:
  - Highway 17: the headland trail, a dirt track over two crests, and the quarry jump straight
    across the flooded quarry.
  - CT17: the canal jump straight over the canal, and the rooftops, a ramp onto the old town's roofs
    and a jump over the street below that needs a suit battery or HEV boost.
  - Black Mesa: the crane gantry along the storage hall's wall, above the slime pit and the turrets
    (you drop off its end back onto the road), and the coolant jump over the broken catwalk.
  - Xen: the high root, a narrow root over the void with no rim at all, and the island hop across
    the bay over two floating rocks.
  - Surface Tension: the rim drop along the canyon's edge, and the washout jump over the river.
- Shortcut signs and hints: chevron boards before and at every fork, a DANGER sign before a risky
  shortcut's jump, and stripes and red lamps on the jump lips. The HUD names a shortcut the first
  time you come up to it, the minimap draws shortcuts as dashes, SHORTCUT! shows when you land one,
  and the results have a SHORTCUTS column (online the same on every screen).
- Missing a shortcut's jump: the scanner puts you back on its run-up for one more try when a
  standing start can still make the jump; otherwise, or after a second miss, you rejoin the main
  road. Fall into the flooded quarry and you are put down past the gap.
- Track hazards, each with a warning before it strikes:
  - Highway 17: a force-field gate at the Combine checkpoint, a gunship strafing the coast road and
    hopper mines on the dirt road.
  - CT17: a Combine train across the rail yard, a strider at the canal corner and floor turrets at
    the checkpoint.
  - Black Mesa: laser tripmines in the offices and labs, ceiling turrets in the storage hall and the
    Lambda core's discharges on the high walk.
  - Xen: houndeye packs, alien slaves throwing lightning and a tentacle by the long bridge.
  - Surface Tension: an Apache over the start straight, sentry guns in the HECU camp and mortars on
    the dam.
- Hazard rules: one run through a group of hazards costs at most one hit, and on EASY they warn
  longer and fire less often. A red chevron at the edge of the screen points at a turret or alien
  slave that has locked on you; the minimap marks hazards with triangles that blink red while they
  fire. TRACK HAZARDS turns them on or off in NEW RACE, CREATE SERVER and the lobby (online the
  host's choice counts for everyone), and `mp_hazards` / `--hazards` on a dedicated server.
- Spectators along every circuit: citizens, refugees, rebels, metrocops, Combine soldiers,
  scientists, security guards, HECU marines, vortigaunts and alien slaves. They cheer the start and
  the finish, react to hits, explosions, falls and headcrabs, and hop out of the way of a kart on an
  open road. Some know your racer: metrocops condemn Gordon and salute Dr. Breen, vortigaunts bow
  to a vortigaunt racer and the marines salute Shephard. Options > Video > Spectators: OFF, FEW or
  FULL.
- Easter eggs: the G-Man turns up now and then from the second lap, and there are more to find.
- Water and slime: drive in and you splash and sink, with a wash of colour over the screen, before
  the scanner hauls you out.
- WRONG WAY: a flashing red warning with a beep while you drive back along the road.
- Tubes: on CT17, Black Mesa, Xen and Surface Tension a stretch of road runs inside a pipe and rolls
  round it (up the wall, over the ceiling, or all the way round twice). Gravity pulls towards the
  pipe wall there and the camera rolls with the kart. Before a pipe ends you are brought back down
  to its bottom, so you leave it upright.
- Open edges: Xen's ledge down to the arch (only a low rim of rock) and its high root, the Surface
  Tension cliff road and rim road, and Black Mesa's coolant road round the core, where the railing
  is torn out in places. Run wide and you fall or swim; the scanner fishes you out.
- A second jump on Black Mesa (the storage hall) and Surface Tension (the HECU camp). CT17's jump on
  the lap is now in the rail yard; the canal jump became a shortcut.
- Seven new items: energy ball (bounces off walls), watermelon and 3x watermelon (spin out whoever
  hits them), hopper mine (jumps at whoever comes close), sawblade (cuts through everyone in front),
  headcrab (covers the faces of up to three racers just ahead for a couple of seconds; only one is
  in play at a time) and Xen teleport (140 m down the road).
- Clusters of explosive barrels on the road.

### Changed
- All five circuits are redesigned, 2.1 to 2.5 km a lap:
  - Highway 17: out through the Combine checkpoint, round the headland, over the inlet, out round a
    flooded quarry and back up the canal.
  - CT17: a figure-8 from the station plaza through a cutting and an underpass, the Combine pipe,
    the rail yard, the canal corner, the checkpoint and the old-town hairpins, over the flyover and
    back along the boulevard.
  - Black Mesa: across the reactor room twice, on the high walk past the core and round it at
    coolant level, with the offices, labs, accelerator, storage hall and waste processing between.
  - Xen: a figure-8 of floating islands with the cave tube, the chasm, an arch over the root bridge,
    the bay and the long bridge.
  - Surface Tension: the canyon, the gorge bridge, the HECU camp, the dam's water main, the cliff
    road and the dam's crest, then a viaduct over the start straight.
- More supply crate rows and boost pads: 8 to 12 of each a lap, and some on the shortcuts. No pad
  lies near the start grid.
- Item odds per race position: the nine original items keep their old proportions and 80 % of
  every position's odds; the seven new ones share the other 20 %, so they turn up now and then.
- Raised decks and walled roads have unseen walls above their barriers, and explosions and hazard
  hits throw a kart far less high, so it comes down on its own road.
- The scanner also comes for a kart stuck behind a wall (after 2 s) and catches a fall into the
  void sooner.
- Computer drivers stuck nose-first on a wall back off with the wheels turned and try once more
  the other way before the scanner comes. They no longer hold a long slide through S-bends, and
  they take a shortcut's jump only when they can reach the speed it needs.
- Dr. Breen taunts whoever he hits with a short line instead of a whole Breencast.
- Online: network protocol 3. Everyone needs this same version; a server of another version shows
  as "(different version)" in the server list and turns you away.
- Online: the start, the countdown and the race clock follow the server's clock on every PC. A
  player whose PC loads the race slowly is no longer dropped: the server waits up to 45 s, then
  starts, and the late player joins the race under way.
- A loading card covers the first frames of a race.
- Game content version 3: the first start after updating builds the game content again.

### Fixed
- The POSITION and LAP numbers sit right-aligned in their HUD boxes; the speed reads 0 during a
  rescue, and 3x items count down on their name.
- Karts no longer creep forward on the start grid during the countdown.
- Holes and seams in Black Mesa's walls and doorways that showed the empty world behind them.
- Short stalls the first time an effect or an item model showed up in a race.
- Karts thrown 10-20 m into the air by a pile-up, a wall scrape, a steep bank or several explosions
  going off at once: a hit now gives a hop of about 1.5 m at most.
- The camera keeps a kart in view while it sinks short of a jump, instead of showing the road above.
- Spectators' easter-egg lines went silent while your racer was talking; they now speak under him,
  and a line for a crowd you have already passed is dropped instead of said late.
- Online: the results order and the finish times match on every screen, and other players' karts
  no longer dip into the road when they land.
- Black Mesa: at the end of the storage hall, railings run diagonally across both side floors and
  lead you back onto the road into waste processing. You no longer get stuck in the corner by the
  toxic channels or climb the low fence there into the slime.
- Surface Tension: the HECU camp's supply crates sit just past the camp jump's landing, so nobody
  fires an item at you on the kicker, and the explosive barrels stand at the camp's entrance, before
  the sentry guns, so a kart spun there has room to get back up to speed. The guard rail on the
  cliff road meets the road's edge: a kart knocked off drops to the beach and the scanner picks it
  up at once instead of leaving it stuck beside the rail.
- Xen: the island hop's kickers are longer and smoother, so heavy rides such as the Dog no longer
  slam into the ramp and flip back before the lip; the jump needs the same speed as before. The
  landing past the chasm is much wider on the outside of the bend, so a kart hit just before the
  jump usually lands on ground.
- Xen: the G-Man now watches from a spot every racer passes, including those who take the island
  hop.

## [0.1.1] - 2026-10-25

### Added
- `HL2Kart-v0.1.1-windows.exe`: the whole download in one file. The first run unpacks it to
  `%LOCALAPPDATA%\HL2Kart` and every run starts the game from there.

### Changed
- The first start begins building the game content by itself when both Half-Life 2 and
  Half-Life are found; a click is only needed when a game has to be located by hand.

## [0.1.0] - 2026-10-24

The first public build.

### Added
- Five circuits of about 2 km each: **Highway 17**, **CT17** (Combine-held City 17),
  **Black Mesa** (indoors, around the Lambda reactor), **Xen** (floating islands) and
  **Surface Tension** (the desert, the gorge bridge and the dam).
- 12 racers from Half-Life 2 and Half-Life, 6 vehicles, HL2 items, drifting and turbo boosts.
- Multiplayer over LAN and the internet: server browser, lobby with chat, bots, dedicated
  server and master server.
- First-start setup inside the game: it finds Half-Life 2 and Half-Life through Steam and
  builds all the game content from them.
- Update check: the main menu shows a download button when a newer release exists
  (can be turned off in Options > Game).
- Windows download with Godot and Python included, so nothing else needs installing.
