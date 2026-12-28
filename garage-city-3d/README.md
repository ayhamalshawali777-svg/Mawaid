# Pit Stop City (v1.1.0, Windows)

The rules of *Pit Stop City* (`../garage-city-full`, 2D, left as it is) in a living 3D town. Godot 4.5.2, Forward+, GDScript.

Saves: `%APPDATA%\Godot\app_userdata\Pit Stop City 3D` - the name of the first version, set in `project.godot`. Do not change it: players would lose
their progress, and without the "3D" it would be the folder of the 2D game.
Houses send out cars; each car needs a garage of the same colour. Draw roads, bridges and tracks, set signals, roundabouts and
cameras, build garages, and keep the town moving. 30 stages in 5 regions, endless city, daily challenge, coins and upgrade tree,
challenges, album, Arabic and English.

## Controls
| | |
|---|---|
| Left button | use the tool; without a tool: move the town |
| Right button | hold and move: turn and tilt; a click puts the tool back |
| Wheel, + − | zoom, down to the street; Home or 0: whole town; double click: close-up |
| WASD / arrows, Q E, R F | move, turn, tilt |
| Enter, Backspace, Z | build the plan, drop it, undo |
| 1 2 3, H, Esc, F11 | speed, traffic view, pause, full screen |

## Layout
```
scripts/core/     the rules: sim.gd (simulation without any drawing), tram, emergency.gd (hospital + fire station), rush hour, levels, map generator, skills
scripts/game/     game.gd (input, windows), construction.gd (crews and sites), planner.gd, marks.gd (drawings on the ground), tags.gd (signs above houses), replay.gd (film)
scripts/world3d/  the town: town3d.gd puts together env (sky, light, weather), ground, roads, rails, nature, buildings3d, cars3d, life3d, works3d + machines, rig (camera);
                  mats.gd makes the materials from the names in the models, crowd.gd draws many equal things at once, menu_town.gd is the town behind the menus
scripts/ui/       menus, HUD, help, album, upgrade tree;  scripts/systems/  save file, texts, sound
assets/3d/        models (made by tools/art3d in Blender 4.0) and textures;  assets/3d/towns/  the towns behind the menus
tools/art3d/      blender -b -P tools/art3d/<file>.py      all models;  make_textures.py;  import_settings.py after new textures
tools/dev3d/      pictures for checking (stage, work, game_shot, menu_shot), make_pics3d.gd (stage and region pictures, menu towns), make_cover.gd, cpu.gd
tools/tests/      tests;  tools/run_checks.sh runs all of them
```
One cell of the map is 8 m (38 map units); map x = x, map y = z.

## Run, test, export
```
godot --path .
GODOT=/path/to/godot tools/run_checks.sh
godot --headless --path . --export-release "Windows Desktop" build/windows/PitStopCity.exe
```
Graphics: low / medium / high in the settings. The first start picks low for graphics chips without own memory, medium otherwise,
and the game goes one step down by itself when it runs below 32 pictures a second, until the player has chosen a level.
