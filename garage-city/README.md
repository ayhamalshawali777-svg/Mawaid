# Garage City / مدينة الكراجات

A 2D traffic-puzzle prototype in the spirit of "build the road network and keep the city moving", but the
destinations are **garages** (repair, fuel, EV charge, body shop, wash, emergency) and the game is about
designing roads, junctions and garages so there are **no jams, no crashes and no long waits**.

Engine: **Godot 4.3** (GDScript, all graphics drawn in code, no external art). Works on **PC (Windows / Linux / macOS)**
and **Android (APK)** from the same project. English UI (prototype).

## Play

| Platform | How |
|---|---|
| Android | Install `builds/GarageCity-debug.apk` (allow "install unknown apps"). Landscape. |
| Windows | Unzip `builds/GarageCity-windows.zip` and run `GarageCity.exe` (single file, no install). |
| Any PC | Install Godot 4.3 (free), open this folder as a project, press **F5**. |

### Controls
* **Mouse / finger:** pick a tool in the bottom bar, then drag on the map. Garages are placed by dragging the ghost and releasing.
* **Right-click** = quick erase (PC). **Space** = pause, **1 / 2 / 3** = speed, **Esc** = menu.
* You can pause and keep building (planning mode).

### Rules in 30 seconds
* Houses spawn cars; every car wants a garage of its own colour. Connect houses to garages with roads.
* Each car has a **patience ring**. If it runs out, the driver gets angry and leaves (counts toward losing).
* Junctions without a **Signal** or **Roundabout** can cause **crashes** (cars from different directions in the middle at once).
  A crashed car blocks the junction for a few seconds. Bridges let roads cross with no junction at all.
* Garages have a limited number of **bays** + a small parking lot. Add bays, **Turbo**, or build more garages.
* Lose when: too many crashes, too many angry drivers (emergency cars count double), gridlock (too many cars on the road) or time runs out.
* Win by serving the goal number of cars. Stars: 1 = win, 2 = no crashes & <= 2 angry, 3 = also fast average wait.

### Stages
1. Quiet District – roads only (tutorial)
2. Market Street – signals, fuel cars, rush hours, upgrades
3. River Crossing – bridges, rain, three garage types
4. Foggy Night – night + fog, roundabouts, roadworks
5. Express Lane – avenues (fast roads), lake, five garage types
6. Rush Hour – emergency cars, rain, roadworks, all garages
* **Endless City** (unlocks after stage 3) – survive as long as you can.

## Project layout
```
project.godot, main.tscn
scripts/data.gd    constants, service types, stage definitions
scripts/sim.gd     pure simulation (grid, pathfinding, cars, garages, crashes, rules) – no rendering
scripts/game.gd    stage screen: rendering, input, HUD, pause / result panels
scripts/menu.gd    main menu, stage select, help
scripts/ui.gd, sfx.gd (procedural sounds), save.gd (stars / best score), main.gd
tools/             headless QA: bot.gd (auto-player), bot_test.gd, demand.gd, fuzz.gd, input_test.gd, shots.gd
export_presets.cfg Windows / Linux / Android presets
```

## Building the exports
```
godot --headless --export-release "Windows Desktop" build/windows/GarageCity.exe
godot --headless --export-release "Linux"           build/linux/GarageCity.x86_64
godot --headless --export-debug   "Android"         build/android/GarageCity.apk   # needs Android SDK + debug keystore
```
Needs the Godot 4.3 export templates installed. (Android: SDK platform 34, build-tools 34.0.0, JDK 17+.)

## QA / balance tools
```
godot --headless --path . -s tools/bot_test.gd -- all 1.0 5   # auto-player over every stage (5 seeds)
godot --headless --path . -s tools/demand.gd                  # requests generated per stage (used to set goals)
godot --headless --path . -s tools/fuzz.gd                    # random-input soak test with invariant checks
```

## Credits
Arabic title font: Noto Sans Arabic (SIL Open Font License 1.1). Everything else (art, sounds) is generated in code.
