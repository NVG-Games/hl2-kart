<p align="center">
  <img src="docs/media/banner.jpg" alt="Half-Life 2: Kart">
</p>

<p align="center">
  <b>A Mario Kart–style racer for Godot 4.7, built from your own copies of Half-Life 2 and Half-Life.</b><br>
  Seven long circuits with shortcuts · a battle arena · 12 racers · 6 vehicles · HL2 items · track hazards · drifting, slipstreams and tricks · split screen for up to four · LAN and internet multiplayer · in English and Russian
</p>

<p align="center">
  <img alt="Godot 4.7" src="https://img.shields.io/badge/Godot-4.7-478cbf?logo=godotengine&logoColor=white">
  <img alt="License: PolyForm Noncommercial" src="https://img.shields.io/badge/license-PolyForm%20Noncommercial-orange">
  <img alt="Platform: Windows, Linux" src="https://img.shields.io/badge/platform-Windows%20%7C%20Linux-0078d6">
  <img alt="Fan project, not affiliated with Valve" src="https://img.shields.io/badge/fan%20project-not%20affiliated%20with%20Valve-555">
</p>

<p align="center">
  <a href="https://github.com/NVG-Games/hl2-kart/releases/latest"><img alt="Download for Windows" src="https://img.shields.io/badge/DOWNLOAD-Windows-ff9b00?style=for-the-badge&logo=windows&logoColor=white"></a>
  <a href="#linux-and-the-steam-deck"><img alt="Download for Linux and the Steam Deck" src="https://img.shields.io/badge/DOWNLOAD-Linux%20%26%20Steam%20Deck-ff9b00?style=for-the-badge&logo=linux&logoColor=white"></a>
  <a href="https://github.com/NVG-Games/hl2-kart/releases"><img alt="Latest release" src="https://img.shields.io/github/v/release/NVG-Games/hl2-kart?style=for-the-badge&label=version&color=333"></a>
</p>

<p align="center"><a href="README.ru.md">Русская версия</a> · <a href="#new">What's new</a> · <a href="#play">How to play</a> · <a href="#track-editor">Track editor</a> · <a href="CONTRIBUTING.md">Contribute</a></p>

> **Free, non-commercial fan project, not affiliated with Valve.** This repository holds
> the code only. To play you need **Half-Life 2** and **Half-Life** on Steam: one script
> builds every model, texture, sound and track from them on your own computer.
> See [LEGAL.md](LEGAL.md).

<a id="new"></a>
## New in 0.4.0

<table>
  <tr>
    <td width="33%"><img src="docs/media/new_split.webp" alt="Split screen for four: four views of one race, each following its own kart"></td>
    <td width="33%"><img src="docs/media/new_battle.webp" alt="Battle mode in Crossfire: the air strike is called in the bunker, the doors come down and the yard outside is blasted"></td>
    <td width="33%"><img src="docs/media/new_slipstream.webp" alt="Slipstream: a buggy tucks in behind another one, streaks of air fly past and it shoots ahead with SLIPSTREAM!"></td>
  </tr>
  <tr>
    <td align="center" valign="top"><b>Split screen</b>: two to four players on one PC</td>
    <td align="center" valign="top"><b>Battle mode</b>: Crossfire, frags and the air strike</td>
    <td align="center" valign="top"><b>Slipstream</b>: two seconds in the tow, then a boost</td>
  </tr>
  <tr>
    <td><img src="docs/media/new_trick.webp" alt="A trick: the buggy flips off a ramp and lands with TRICK! and a boost"></td>
    <td><img src="docs/media/new_replay.webp" alt="The finish replay: the karts come over the line again in slow motion, seen from the roadside"></td>
    <td><img src="docs/media/new_russian.jpg" alt="A race in Russian: МАРШ! in the middle of the screen and the HUD in Russian"></td>
  </tr>
  <tr>
    <td align="center" valign="top"><b>Tricks</b>: turn over in the air, boost on landing</td>
    <td align="center" valign="top"><b>Finish replay</b>, and a photo mode in the pause menu</td>
    <td align="center" valign="top"><b>In Russian</b>: the whole game and the track editor</td>
  </tr>
</table>

The first start after updating builds the content again, once. Online, 0.4.0 still speaks
network protocol 5 and can race 0.3.0 and 0.3.1, but only 0.4.0 has slipstreams and tricks:
for a fair race, everyone updates.

Two to four players can race on one PC now, two of them on one keyboard, and **Battle** puts
eight racers in Half-Life's deathmatch map Crossfire, where the button in the bunker still
calls an air strike. The racing got slipstreams, tricks in the air, faster music on the final
lap, a replay of the finish and a photo mode. The whole game speaks Russian, there is a
download for [Linux and the Steam Deck](#linux-and-the-steam-deck), and the first start is
twice as fast (under four minutes on our test PC, where 0.3.1 took eight). Every change is in
[CHANGELOG.md](CHANGELOG.md#040---2026-12-16).

## The circuits

Every lap is 2.1 to 2.7 km, with two shortcuts off it, hazards along it and spectators
at the roadside. The road, walls, tunnels and bridges are built by the track tools, then
dressed with the games' own textures, models, skies, signs and music. Nova Prospekt and
White Forest are new in 0.3.0.

<table>
  <tr>
    <td width="50%"><img src="docs/media/city17_circuit.webp" alt="Highway 17: the boardwalk over the antlion beach"></td>
    <td width="50%"><img src="docs/media/ct17.webp" alt="CT17: through the burning ruins of City 17"></td>
  </tr>
  <tr>
    <td valign="top"><b>Highway 17</b>: Half-Life 2's coast, with a gunship over the bay bridge and a tunnel where the road runs over the ceiling.<br>
      <sub><b>Hazards:</b> gunship, magnet crane, antlions · <b>Shortcuts:</b> old bridge, stepping stones · <b>Rescue:</b> the rebels' magnet crane</sub>
      <details><summary>The full lap</summary>The coast of Half-Life 2's Highway 17 and Sandtraps: the highway on the cliffs over the sea, the long bay bridge over an inlet of the sea under a strafing gunship, a tunnel into the headland where the road rolls all the way round its bore, over the ceiling, a cliff road down to the docks and the rebels' magnet crane, a wooden bridge over the inlet's mouth and the antlion beach, where the boardwalk is the only safe road (run onto the sand and the antlions wake), then up the east cliff back to the highway. Wrecks and a burnt-out Combine APC line the highway, rebels cheer from their camp at the docks, a Combine thumper keeps the last of the beach quiet and a lighthouse stands on the east point. Come off the road and a rebel crane fishes you out with its magnet.<br><br><i>Shortcuts:</i> the <b>old bridge</b>, the old coast bridge straight across the inlet with its middle span fallen into the water (it takes speed; short of the far side you swim), and the <b>stepping stones</b>, boards laid straight along the shore with sand between every one (shorter than the boardwalk's swing round the dunes, but every gap is sand).</details>
    </td>
    <td valign="top"><b>CT17</b>: City 17 in ruins, a figure-8 through fires, rubble and a blown-out block, with three striders on the prowl.<br>
      <sub><b>Hazards:</b> three striders, a Combine train, floor turrets · <b>Shortcuts:</b> canal jump, rooftops · <b>Rescue:</b> a scanner takes your photo</sub>
      <details><summary>The full lap</summary>City 17 in ruins as a figure-8: the station plaza under the Breencasts, a cutting and an underpass, a broken viaduct over the canal whose collapsed span you drive down into and up out of, the rail yard with its jump and a Combine train at the level crossing, the canal corner, the checkpoint's floor turrets, the old-town hairpins, the flyover and the boulevard toward the Citadel: in through a hole blown in a block's facade and out the other side, up a ramp of rubble onto a collapsed building's roof and down its fallen floor slab. Fires burn and smoke rises among the rubble, burnt-out cars and gutted blocks, and three striders walk beside the road, firing their warp cannons and machine guns at whoever comes near.<br><br><i>Shortcuts:</i> the <b>canal jump</b> straight over the canal instead of round the corner (flat out; short of the far bank you swim), and the <b>rooftops</b>, the long way over the old town's roofs instead of its hairpins: a ramp spiralling up onto them, three jumps over alleys and down a fallen slab into the street (no boost needed; short of a roof you drop into the alley and try that jump again).</details>
    </td>
  </tr>
  <tr>
    <td><img src="docs/media/xen.webp" alt="Xen: racing over the floating islands"></td>
    <td><img src="docs/media/black_mesa.webp" alt="Black Mesa: the accelerator's service tunnel"></td>
  </tr>
  <tr>
    <td valign="top"><b>Xen</b>: floating islands over the void, low-gravity hops, bridges of living roots and locals who are wide awake.<br>
      <sub><b>Hazards:</b> controllers, houndeyes, bullsquids, alien slaves, a tentacle · <b>Shortcuts:</b> high root, island hop · <b>Rescue:</b> a Xen portal</sub>
      <details><summary>The full lap</summary>Floating islands over the void, as a figure-8: the start island with its healing pool, a root bridge, then bridges grown of living roots out to three small floating islands that you hop across in Xen's low gravity, floating over the void in long slow arcs, and back up to the plateau. Xen is alive: controllers float over the void beside the root bridge and the arch and throw slow orange energy balls at the road where you will be, packs of houndeyes pace the verges and run out to the road's edge to blast you, bullsquids at the island edges spit acid that leaves a glowing puddle on the road, alien slaves throw lightning on the crystal plateau. Then a chasm jump, a ledge with no railings down to an arch over the root bridge, and a tentacle by the long bridge home. The Nihilanth watches from afar.<br><br><i>Shortcuts:</i> the <b>high root</b>, a narrow root over the void with not even a rim, ending in a drop onto a deck, and the <b>island hop</b> across the bay over two floating rocks (two jumps that take speed).</details>
    </td>
    <td valign="top"><b>Black Mesa</b>: indoors through the Research Facility, twice across the reactor room, down the accelerator's beam line and over two slime pits.<br>
      <sub><b>Hazards:</b> laser tripmines, ceiling turrets, the Lambda core's discharges · <b>Shortcuts:</b> crane gantry, coolant jump · <b>Rescue:</b> a Black Mesa teleport</sub>
      <details><summary>The full lap</summary>Indoors through the Research Facility: the Sector C lobby, the high walk across the reactor room past the Lambda core's discharges, offices and labs with laser tripmines, the tram tunnel and the accelerator's service tunnel, flat and fast beside the beam line, its glowing beam pipe running through blue magnets under the yellow arches of the ring magnets, the storage hall with its slime-pit jump and ceiling turrets, waste processing with a second slime jump, and back round the core at coolant level, where the railing is torn out in places. The VOX announcer is on.<br><br><i>Shortcuts:</i> the <b>crane gantry</b> along the hall's wall above the pit and the turrets (any speed, a boost pad on it; you drop off its end back onto the road), and the <b>coolant jump</b> over the broken catwalk across the coolant pool (jump the gap or swim).</details>
    </td>
  </tr>
  <tr>
    <td><img src="docs/media/surface_tension.webp" alt="Surface Tension: the Apache over the canyon road"></td>
    <td><img src="docs/media/nova_prospekt.webp" alt="Nova Prospekt: the antlion guard shoves a kart into the caves"></td>
  </tr>
  <tr>
    <td valign="top"><b>Surface Tension</b>: the desert outside Black Mesa, with an Apache, a red-rock canyon, the HECU camp and mortars on the dam.<br>
      <sub><b>Hazards:</b> Apache, sentry guns, mortars · <b>Shortcuts:</b> rim drop, washout · <b>Rescue:</b> a Black Mesa teleport</sub>
      <details><summary>The full lap</summary>The desert outside Black Mesa: an Apache over the start straight, a washed-out road to jump, a hairpin down into the red-rock canyon, the steel bridge over the river gorge, the HECU camp by a landed Osprey with its sentry guns and a jump, the dam's dry spillway, a concrete channel cut through the mountain with the dam's water main crossing over it, the cliff road with mostly nothing between you and the drop, mortars on the crest of the dam, and a viaduct back over the start straight.<br><br><i>Shortcuts:</i> the <b>rim drop</b>, a dirt road along the canyon's rim with no barrier that drops back onto the road at the hairpin's foot (it takes speed; short of it you land on the canyon floor), and the <b>washout</b>, a jump over the river from a broken causeway instead of the trip round by the gorge bridge (a boost pad on the run-up; short of it you swim).</details>
    </td>
    <td valign="top"><b>Nova Prospekt</b> <sup>NEW</sup>: the Combine prison on its sea cliff, on two storeys, with an antlion guard waiting in the collapsed yard.<br>
      <sub><b>Hazards:</b> the antlion guard, floor turrets · <b>Shortcuts:</b> upper tier, ventilation duct · <b>Rescue:</b> a Combine teleport</sub>
      <details><summary>The full lap</summary>The Combine prison on its sea cliff, on two storeys: from the entry yard under a high walkway, through the gatehouse into cell block A's tall ground floor, the tiled canteen and a long ramp up onto the upper level, the walkways over both yards and round the depot's roof, and the gallery of a ruined cell block whose floor fell into the antlion caves. Down into the collapsed yard, where the antlion guard bursts up through the floor and charges: if it catches you it shoves you into the hole where the floor gave way, and you drop into Episode Two's antlion caves, lit by glowing grubs. Drive out yourself, up a rock cutting onto the cliff road, and you come out about level with the others, with a long boost and, if you hold no item, one of the strongest items over them. Then out through the west gate along the cliff road between the outer wall and the fence, the sea far below, and back in through the laundry. Floor turrets guard the canteen and Combine prison guards watch from the yards and the roofs. Off the road, a Combine teleport puts you back.<br><br><i>Shortcuts:</i> the <b>upper tier</b>, the gallery along cell block A's wall, off the floor and up past the cells, dropping you back onto the floor at its end (a boost pad on it), and the <b>ventilation duct</b>, a narrow duct across the depot's roof that cuts its corner.</details>
    </td>
  </tr>
  <tr>
    <td><img src="docs/media/white_forest.webp" alt="White Forest: the Combine column paints red strips on the road and fires"></td>
    <td rowspan="2" align="center"><b>Your track here?</b><br>A circuit is one Python module in <code>tools/circuits/</code> and an entry in two lists. <a href="CONTRIBUTING.md">CONTRIBUTING.md</a> shows how.</td>
  </tr>
  <tr>
    <td valign="top"><b>White Forest</b> <sup>NEW</sup>: Episode Two's pine forest, with trains, a see-saw bridge and a Combine column firing from above.<br>
      <sub><b>Hazards:</b> the Combine column, the see-saw bridge, a freight train at the level crossing · <b>Shortcuts:</b> logging trail, sawmill shed · <b>Rescue:</b> vortigaunts</sub>
      <details><summary>The full lap</summary>Episode Two's forest on the way to the White Forest base: broken asphalt and logging roads through the pines. From the start beside the railway, where a freight train can race you along the fence, down into a rock cutting under the railway's girder bridge and out onto the gorge road and the see-saw bridge: a steel span on a pivot over the river gorge that tips toward whichever end the karts are on, so you climb it or ride it down. Round the east hill and down into the valley under the high bridge the Combine column marches across (where it halts over the road it paints red strips where karts will be and opens fire a moment later: change your line), round the hairpin at the valley's end and back under the bridge again, through a cutting in the ridge, along the river, through the sawmill's yard and over the mill bridge, then up the west bank and over the railway at the level crossing, where the barrier arms come down well before a short train comes through. Standing trains wait on the sidings with a derailed wagon beside one, the cars that fell with the old bridge lie in the river under the see-saw, and rebels and vortigaunts watch from the verges and their camp. Off the road, the vortigaunts pull you back with their green energy.<br><br><i>Shortcuts:</i> the <b>logging trail</b> through the pines, with a jump over a dry gully (short of the far side you drop into it), and the <b>sawmill shed</b>, straight through the long shed while the yard road swings round the log stacks.</details>
    </td>
  </tr>
</table>

## Racers and vehicles

<p align="center"><img src="docs/media/racers.jpg" alt="Racers"></p>

Alyx, Barney, Kleiner, Eli, Father Grigori, Dr. Breen, the G-Man, a Metrocop, a
Vortigaunt and a Zombie from Half-Life 2, plus Gordon Freeman and Adrian Shephard
from Half-Life. Each one talks with their own lines from the games.

<p align="center"><img src="docs/media/vehicles.jpg" alt="Vehicles"></p>

The scout car, Gordon's muscle car from Episode Two, the Combine APC, a military APC,
Dog (carrying the racer on his shoulders) and a bathtub on wheels with two propane-tank
thrusters, Garry's Mod style, each with its own speed, acceleration, weight, handling and
engine sound.

## Features

- **Split screen** for two to four players on one PC: two on one keyboard, or a gamepad each.
- **In English and in Russian:** the menus, the race, the help pages and the track editor
  follow the system's language, or the one picked in Options → Game → Language.
- **Battle mode:** frags in place of laps, in an arena built from Half-Life's own deathmatch
  map Crossfire, with its bunker, its sirens and the button that calls an air strike on
  everyone left outside.
- **Items** from HL2 supply crates, fourteen of them: a homing manhack, a rollermine, an
  explosive barrel, a HEV battery boost, the gravity gun (it pulls the kart ahead back over
  you), the Citadel's supercharged gravity gun (it blasts the karts in front sky-high), a
  headcrab canister strike on the leader, the HEV overcharge (seven seconds invulnerable,
  and whoever you touch goes flying), the AR2's energy ball (bounces off walls), watermelons
  to slip on, a hopper mine, Ravenholm's sawblade, headcrabs on the faces of the racers just
  ahead and a Xen teleport 140 m down the road. Batteries, manhacks and watermelons also
  come in threes.
- **Shortcuts:** two on every circuit. Chevron boards mark the forks, the HUD names a
  shortcut the first time you come up to it and the minimap draws them as dashes. Most
  end in a jump that takes speed or a boost; miss it and the rescue gives you one more
  try from the run-up when a standing start can still make it.
- **Track hazards:** turrets, striders, a Combine train, a gunship, a magnet crane,
  antlions under the sand, the antlion guard, laser tripmines, the Lambda core's
  discharges, controllers, houndeyes, bullsquids, alien slaves, a tentacle, an Apache,
  mortars, a freight train at a level crossing and a Combine column on a bridge. Each one
  warns before it strikes, a red chevron at the edge of the screen points at whatever has
  locked on you, and one run through a group of them costs at most one hit. TRACK HAZARDS
  in NEW RACE turns them off.
- **A rescue for every track:** drive into water or slime and you splash and sink; fall
  off, get wedged or end up behind a wall and help comes (R calls it). On CT17 a Combine
  scanner flies to you and takes your photo, on Highway 17 the rebels' crane lowers its
  magnet out of the sky and lifts you back, at Black Mesa and on Surface Tension a Black
  Mesa teleport builds up round you, on Xen a Xen portal swallows you, at Nova Prospekt a
  Combine teleport wraps you in a blue-white bubble, in White Forest vortigaunts pull you
  out with their green energy. In its flash you're back on the road. WRONG WAY flashes
  when you drive back along the road.
- **Spectators:** citizens, rebels, metrocops, scientists, guards, HECU marines and
  vortigaunts line the roads. They cheer the start and the finish, flinch at explosions,
  hop out of a kart's way, and some know your racer: metrocops condemn Gordon and salute
  Dr. Breen, the marines salute Shephard. Keep an eye out for the G-Man; a few more
  easter eggs are left to find. Fewer or none: Options > Video > Spectators.
- **Low gravity, a tube and open edges:** Xen's island hops float you over the void, the
  road in Highway 17's headland tunnel climbs the wall and runs over the ceiling, White
  Forest's see-saw bridge tips under the karts, and some bridges and cliff roads have no
  railings, so a wide line ends in a fall.
- **Drifting:** hold jump in a turn, let AUX POWER charge and release for a mini or
  super turbo. Hold the throttle on "one" for a rocket start.
- **Slipstream:** tuck in right behind another racer. Streaks of air fly past, AUX POWER
  fills blue, and after two seconds in the tow you get a boost to pass with. The computer
  drivers use it on you too.
- **Tricks:** in the air off a jump, a ledge or a crest press jump: the vehicle flips, or
  rolls the way you steer. Land it and you get a boost; a second trick on a long flight
  makes the boost longer. Land in the middle of one and you get nothing.
- **Final lap:** the music picks up its pace when you start the last lap.
- **Finish replay:** the last seconds before the line are shown again from two trackside
  cameras, in slow motion over the line, before the results. Any press skips it;
  Options > Game > Finish replay turns it off.
- **Photo mode:** pause an offline race and pick PHOTO MODE. The race stands still while a
  free camera flies round it, with filters, a soft background and a jump to each racer; the
  picture is saved without any panels as a PNG in Pictures/HL2 Kart.
- **Multiplayer:** LAN and internet, a Half-Life style server browser, a lobby with chat,
  bots for the empty grid slots, a dedicated server and a master server.
- **Source look and feel:** VertexLitGeneric / LightmappedGeneric style shaders, HL2 and
  HL1 skyboxes, `sv_gravity 600`, vehicle and surface properties read from the game
  scripts, HL2 and HL1 music. Dog, the antlions, the antlion guard, Xen's controllers,
  houndeyes and bullsquids, the Combine column's soldiers and White Forest's vortigaunts
  move with the games' own animations.

<table>
  <tr>
    <td width="33%"><img src="docs/media/menu.jpg" alt="Main menu"></td>
    <td width="33%"><img src="docs/media/new_race.jpg" alt="New race"></td>
    <td width="33%"><img src="docs/media/lobby.jpg" alt="Lobby"></td>
  </tr>
  <tr>
    <td align="center">Main menu</td>
    <td align="center">New race</td>
    <td align="center">Online lobby</td>
  </tr>
</table>

<a id="play"></a>
## Play

1. Have **Half-Life 2** and **Half-Life** installed on Steam (Windows 10 or 11).
2. Download **HL2Kart-v…-windows.zip** from the [latest release](https://github.com/NVG-Games/hl2-kart/releases/latest)
   and unzip it anywhere.
3. Run **Play HL2 Kart.bat**.

The first start finds your two games and builds the game from them: 2 to 5 minutes (longer
when the games are on a hard disk) and about 2 GB. After that it starts straight into the
menu. The download carries Godot and a small Python, so there is nothing else to install, and
nothing from Valve: the game's content is made on your computer from your own copies. When a new version is out, the
main menu shows a download button. When an update changes the game content (new tracks,
spectators, hazards), its first start builds the content again the same way.

If Windows SmartScreen warns about an unknown app: *More info* → *Run anyway*.

### Linux and the Steam Deck

1. Have **Half-Life 2** and **Half-Life** installed on Steam.
2. Download **HL2Kart-v…-linux.tar.gz** from the [latest release](https://github.com/NVG-Games/hl2-kart/releases/latest)
   and unpack it in your home folder.
3. Run **Play HL2 Kart.sh**.

On a Steam Deck do steps 2 and 3 in Desktop Mode, then in Steam choose *Games* → *Add a
Non-Steam Game to My Library* → *Browse* and pick `Play HL2 Kart.sh`; after that the game starts
from Gaming Mode like any other. The Deck begins with its own settings (the whole screen,
MEDIUM graphics, FEW spectators) and shows its own buttons in the prompts.

The game finds Steam's libraries where Linux keeps them (the distribution's Steam, Flatpak,
Snap, a Deck's SD card), and reads the two games' files whatever the case of their names.
The Linux download is new: it is built and tried by an automated check, and has not been
played on a real Linux PC or a Steam Deck yet. Reports are welcome.

### From source

For development, or to run the latest `dev` code:

- **Godot 4.7** (standard build: the free "Godot Engine" on Steam, or
  [godotengine.org](https://godotengine.org)) and **Python 3.10+** with `numpy` and `Pillow`.

```bash
git clone https://github.com/NVG-Games/hl2-kart.git
cd hl2-kart
pip install numpy pillow
godot --path .
```

The first start builds the content the same way (or run `python tools/setup_assets.py`;
`--only <step>` and `--from <step>` repeat or resume a step:
`extract, music, skies, tracks, import, ui`).

## Controls

| Action | Keyboard | Gamepad |
|---|---|---|
| Throttle | W / ↑ | A, right trigger |
| Brake / reverse | S / ↓ | X, left trigger |
| Steer | A / D, ← / → | left stick, D-pad |
| Jump and drift; a trick in the air | Shift / Space | RB |
| Use item | E / Ctrl / Enter | LB, B |
| Chat (online) | Y / T | |
| Look back | C | Y |
| Call for help | R | Back |
| Pause | Esc / P | Start |

Gamepad buttons are named as on an Xbox pad here. Any pad works (Xbox, PlayStation, Nintendo
Switch, Steam Deck and others), and the game shows that pad's own buttons. Every control can be
changed in Options → Keyboard & mouse and Options → Controller, which draws your pad with each
button's action and has ready-made layouts.

<p align="center"><img src="docs/media/controller.jpg" width="720" alt="Options, Controller: a large Xbox pad picture with every button's action, layouts and vibration"></p>

### Split screen

Two to four players race on one PC: **New race → Split screen**. Each player joins by pressing
its own device, picks a racer and a vehicle with it and presses again when ready. Two players can
share one keyboard, and any gamepad plugged in is one more player.

| Action | Keyboard, left side | Keyboard, right side | Gamepad |
|---|---|---|---|
| Join, ready | Space | Enter | A |
| Throttle / brake | W / S | ↑ / ↓ | as in the table above |
| Steer | A / D | ← / → | |
| Jump and drift | left Shift / Space | right Shift / Num 0 | |
| Use item | E / left Ctrl | Enter / right Ctrl | |
| Look back | Q | Delete / Num 1 | |
| Call for help | R | Backspace | |

Two players see their views one above the other or side by side (the players screen asks);
three and four get a quarter of the screen each. Computer drivers fill the grid to eight karts.
The pause menu lists every player's keys.

<p align="center"><img src="docs/media/split_players.jpg" width="720" alt="The players screen: player 1 on W A S D, player 2 on the arrows, player 3 on a gamepad, each with a racer, a vehicle and its own keys"></p>

<p align="center"><img src="docs/media/split.jpg" width="720" alt="Split screen for two: Alyx above in a scout car, Gordon below in a muscle car, each with its own position, lap, map and speed"></p>

### Battle

**Battle** in the main menu: eight racers in an arena, frags in place of laps. Every hit on
another racer is a frag for you; a hit you do yourself takes one away, and whoever was just hit
can not be hit again for two seconds. The battle ends when the time is up (2, 3 or 5 minutes) or
someone reaches the frag limit (10, 15, 25 or none). Two to four players can fight on one PC
(Split screen on the Battle screen). Offline only.

The arena is **Crossfire**, Half-Life's desert base, converted on your machine from your own copy
of Half-Life at three times its size: the yard, the offices, the tunnels under the yard and the
bunker. Supply crates stand where the map keeps its weapons.

Deep in the bunker a pad glows green when the air strike's button works (25 seconds into a
battle, then 45 seconds after each strike). Drive onto it and the sirens start. Nine seconds
later the bunker's doors come down, at fourteen everything outside the bunker is blasted (a
frag for you for each racer caught), and the doors open again. The line under the item box
counts the seconds and says whether you are sheltered; the map shows the ground the blast hits.

Computer drivers find their own way round the arena: they fetch crates, hunt with what they
get, press the button and run for the bunker when the sirens go.

<p align="center"><img src="docs/media/battle.jpg" width="720" alt="Battle in Crossfire: the yard and the bunker with its two towers, the frags box, the scoreboard and the arena's plan"></p>

<p align="center"><img src="docs/media/battle_strike.jpg" width="720" alt="The air strike called: the pad in the bunker's control room counts down, the line under the item box says the player is sheltered, the plan marks the ground the blast hits"></p>

The arena is part of the game's content (content 5): a copy of the game whose content was built
before battle mode builds it again at its next start.

### Photo mode

Pause an offline race (alone or in split screen) and pick **Photo mode**. Nothing in the race
moves until you leave it.

| | Keyboard and mouse | Gamepad |
|---|---|---|
| Move | W A S D | left stick |
| Look | mouse | right stick |
| Down / up | Q / E | LT / RT |
| Tilt | Z / C | LB / RB |
| Zoom | wheel | D-pad up / down |
| Faster | Shift | press the left stick |
| Filter (vivid, noir, sepia, cold, warm) | F | X |
| Focus (a soft background behind the racer in the middle) | G | Y |
| Next racer, three-quarters from the front | T | D-pad right |
| Level the camera and reset the lens | R | press the right stick |
| Hide the hints | H | Back |
| Take the photo | Enter, Space or a click | A |
| Open the photos folder | O | |
| Back to the pause menu | Esc | B |

Photos are PNG files as large as the game's window, in `Pictures/HL2 Kart`.

<p align="center"><img src="docs/media/photo_mode.jpg" width="720" alt="Photo mode: Alyx's scout car seen three-quarters from the front, the gantry behind it out of focus, the keys along the foot of the screen"></p>

<p align="center"><img src="docs/media/replay.jpg" width="720" alt="The finish replay: black bars, REPLAY in the corner, the karts crossing the line seen from the roadside"></p>

<a id="track-editor"></a>
## Track editor

TRACK EDITOR in the main menu opens your tracks (MY TRACKS), the ones you downloaded
(DOWNLOADED) and five templates to start from: an empty field, a test oval, a figure eight over
a bridge, forest hills with a jump and a shortcut, and a City 17 block with a tunnel. Pick a
template and the editor opens on it; press F5 at any time to drive what you have.

<table>
  <tr>
    <td width="50%"><img src="docs/media/editor_build.webp" alt="A road drawn point by point on an empty field, then a hill raised under it with the terrain brush"></td>
    <td width="50%"><img src="docs/media/editor.jpg" alt="The editor: a road over a hill, a sentry turret selected with its SIDE, ZONE and DIFFICULTY"></td>
  </tr>
  <tr>
    <td align="center" valign="top">Click round to lay the road, then raise a hill under it</td>
    <td align="center" valign="top">A turret on the road, set up in the inspector</td>
  </tr>
</table>

- **Tools** (keys 1 to 0): SELECT, ROAD, BRANCH (forks and shortcuts the computer drivers take
  too), TERRAIN, PAINT, OBJECTS (the Half-Life props on your computer), ITEMS (crate rows, boost
  pads, barrels, low-gravity zones), HAZARDS (the circuits' 19 traps and enemies), CROWDS
  (spectators and extras) and WORLD (theme, sky, light, fog, sea, music, laps). AUTO DRESS adds
  crate rows, boost pads, rails and scenery in one step.
- **Camera:** hold the right mouse button and fly with WASD, the wheel moves to the cursor, the
  middle button pans, Alt + drag orbits, T is the top view and F frames the selection.
- **Test drive:** F5 from the start, Shift + F5 from where you point, Ctrl + F5 to watch a bot
  lap; F5 or the pause menu brings you back with your lap and line. An open road can not be
  driven: click its first point (or press C) to close the loop first.
- **Checklist:** F3 lists what keeps the track from being raced, with pins on the problems and
  FIX buttons. Undo and redo (Ctrl + Z / Ctrl + Y) cover every edit; F1 shows every key.
- **Controller:** the mouse and keyboard edit everything; a pad flies the camera, test-drives
  (A from here, X from the start, Y watching a bot) and works the EDITOR MENU (Start).
- **Files:** a track is one `.hl2kt` file in your tracks folder (OPEN FOLDER in the TRACK EDITOR
  shows it; on Windows `%APPDATA%\Godot\app_userdata\Half-Life 2: Kart\tracks`). The editor
  saves an autosave every minute, brings back unsaved work after a crash and keeps the last five
  versions (FILE > OLDER VERSIONS). Drop a `.hl2kt` file on the game window to import it. A
  track file holds only your own road, terrain and placements, with the Half-Life content
  named by key: share it freely.

Pipes and caves are not part of the editor.

## Multiplayer

The networking works like Source servers: UDP 27015 for the game, 27016 for the server
browser and LAN discovery, and optionally a master server on UDP 27010 for the INTERNET
tab.

- **Host:** CREATE SERVER, set the name, password, player limit, bots, laps, difficulty,
  track hazards and track. The host races too.
- **Join:** FIND SERVERS. On the same network the server shows up under LAN; over the
  internet type the host's address. Without UPnP on the host's router, forward UDP
  27015–27016 or play over a virtual LAN (Radmin VPN, ZeroTier, Tailscale).
- **Same version on every PC:** this build speaks network protocol 5. A server running
  another version shows as *(different version)* in FIND SERVERS and turns you away, so
  everyone updates together.
- **Lobby:** pick a nickname, racer and vehicle; the host changes the rules and starts
  once every player has the track and every other player is READY.
  Track hazards ON or OFF is the host's rule and counts for everyone (the lobby line reads
  "hazards off" when they are off); spectators are each player's own option.
- **Racing:** the start, the countdown and the race clock follow the server, so times and
  results match on every screen. The server waits up to 45 s for a slow PC to load the
  race, then starts, and the late player joins it under way. A player who leaves
  mid-race is replaced by a bot.

Dedicated server (no window, srcds-like console; settings can also go in `server.cfg`,
see `server.cfg.example`):

```bash
godot --headless --path . -- --dedicated --name "City 17 GP" --max 8 --bots on --laps 3 --track xen
```

Track ids: `city17_circuit`, `ct17`, `black_mesa`, `xen`, `surface_tension`, `nova_prospekt`,
`white_forest`.
`--hazards off` (`mp_hazards 0` in `server.cfg`, `set mp_hazards 0` in the console) races
without the track hazards.
Console: `status`, `say <text>`, `kick <nick>`, `start`, `lobby`, `set <cvar> <value>`, `rules`, `quit`.

Master server for the INTERNET tab, on any machine with UDP 27010 open:

```bash
godot --headless --path . -- --master-server --port 27010
```

### Multiplayer: custom tracks

- **Hosting your track:** HOST in the TRACK EDITOR (or pick it under MY TRACKS in CREATE
  SERVER). The track must have no errors in its checklist.
- **Downloads:** a friend who does not have the track downloads it in the lobby in the
  background: their row in the TRACK column shows the percent, and their own screen the size
  and the time left. A dropped download resumes; a failed one keeps them in the lobby with the
  reason and RETRY. Downloads are cached (KEEP TRACK moves one to DOWNLOADED for good) and every
  file is checked before it is built. OPTIONS > GAME > DOWNLOAD TRACKS FROM SERVERS off makes
  the lobby ask first.
- **Starting:** START RACE works once every player has the track and every other player is
  READY.
- **FIND SERVERS** shows each server's track in the TRACK column, and for a custom track its
  author and size or "you have it".

A dedicated server races the `.hl2kt` files of its tracks folder: the folder named by
`sv_tracks` / `--tracks <dir>` first, then `tracks/` next to the executable, then `tracks/` in
the project, then its own tracks folder. `mp_track` (`--track`) also takes a custom track's file
name (without `.hl2kt`), its name, its `c_` id or the start of its hash. Five settings for them:

| cvar | flag | default | what it does |
|---|---|---|---|
| `sv_tracks` | `--tracks` | "" | an extra folder of tracks, searched first |
| `sv_downloads` | | 1 | 0 turns away a player who does not have the track |
| `sv_download_rate` | | 192 | KB/s for all downloads while a race runs |
| `mp_tracklist` | `--tracklist` | "" | tracks to rotate through, comma-separated; without `mp_track` the server starts on the first |
| `mp_rotate` | | 1 | with a list: the next track after every race |

```bash
godot --headless --path . -- --dedicated --tracks ./mytracks --tracklist "canal_run, xen, Old Docks"
```

Console: `tracks` lists the circuits and custom tracks, `rescan` reads the tracks folders again
(a file added or replaced while the server runs; `tracks`, `track` and `next` do it too),
`track <name>` changes the track (after the race during one), `next` rotates now, `status` shows
each player's download and `start` starts without waiting for READY (never without the track).

## Sharing it with friends

- Share the link to the [releases page](https://github.com/NVG-Games/hl2-kart/releases).
  Everyone downloads the zip and builds the content from their own Half-Life 2 and
  Half-Life on the first start, servers included.
- Re-sharing the official zip is fine. Do **not** share a folder after its first start,
  the `assets/` folder or any extracted files: that content belongs to Valve.
- Forks, mods and new tracks are welcome under the same non-commercial license. Tracks made
  in the TRACK EDITOR (`.hl2kt` files) hold no Valve content and can be shared as they are.

## Contributing

Help is welcome: code, new tracks, testing, translations, ideas. Read
[CONTRIBUTING.md](CONTRIBUTING.md), pick an issue labelled `good first issue`, or open one
to discuss an idea. Work happens on the **`dev`** branch (the default); **`main`** only
moves for a release, and every release is listed in [CHANGELOG.md](CHANGELOG.md).

## For developers

- `scripts/`: the game (GDScript). `shaders/`: Source-style shaders.
- `tools/`: Python. VPK, MDL/VVD/VTX, GoldSrc MDL, VTF, VMT and WAD readers;
  `track_gen.py` builds the circuits from the definitions in `tools/circuits/` (a spline of
  styled stretches: street, open road, tunnel or hall, tube, bridge, cutting, jump), with their
  terrain, props, lights and signs (`build_track.py`, the first Highway 17's builder, is legacy).
  It takes the shortcuts through `branches.py`, the hazards through `hazards.py` and the
  spectators through `crowds.py`. `source_world.py` / `goldsrc_world.py` convert whole
  HL2 / HL1 maps if you want to experiment with real levels.
- `tests/`: headless AI races with stats (`race_stats.tscn`), photo tours, menu layout
  checks (`ui_fit.tscn`), shortcut, hazard and spectator checks (`branch_check.tscn`,
  `hazard_test.tscn`, `crowd_check.tscn`), network walkthroughs, a compile check of
  every script, and the track editor's tests (`level_test.tscn`, `editor_test.tscn`,
  `net_track_test.tscn`).

A new circuit is one Python module in `tools/circuits/` plus an entry in `TRACKS` in
`scripts/core/game.gd` and in `CIRCUITS` in `tools/setup_assets.py` (see
[CONTRIBUTING.md](CONTRIBUTING.md)). `tools/package_release.py` builds the Windows download; the
*Release build* workflow runs it and drafts the GitHub release when `version.json`
changes on `main`.

## License

The code is © NVG Games under the [PolyForm Noncommercial License 1.0.0](LICENSE.md):
free to use, change and share for any non-commercial purpose. Half-Life content is ©
Valve Corporation and is not included; see [LEGAL.md](LEGAL.md).
