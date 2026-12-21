# Garage City / مدينة الكراجات

A 2D traffic-puzzle prototype in the spirit of "build the road network and keep the city moving", but the
destinations are **garages** (repair, fuel, EV charge, body shop, wash, emergency) and the game is about
designing roads, junctions and garages so there are **no jams, no crashes and no long waits**.

Engine: **Godot 4.3** (GDScript, all graphics drawn in code, no external art). Works on **PC (Windows / Linux / macOS)**
and **Android (APK)** from the same project. **English and Arabic** UI (switch in Settings).

## Play

| Platform | How |
|---|---|
| Android | Install `builds/GarageCity-debug.apk` (allow "install unknown apps"). Landscape. |
| Windows | Unzip `builds/GarageCity-windows.zip` and run `GarageCity.exe` (single file, no install). |
| Any PC | Install Godot 4.3 (free), open this folder as a project, press **F5**. |

### Controls
* **Mouse / finger:** pick a tool in the bottom bar, then drag on the map. Garages are placed by dragging the ghost and releasing.
* **Zoom / pan:** pinch with two fingers or mouse wheel to zoom (up to 3x); drag with two fingers, middle mouse, or arrow keys / WASD to move the map; the buttons at the right edge zoom in/out/fit; `+` / `-` / `0` on the keyboard.
* **Phone:** touch is handled natively; the build point sits slightly above your fingertip so your finger does not hide it (Settings -> "Build above finger"). Android Back opens the pause menu; leaving the app auto-pauses.
* **Settings** (menu or pause): language (English / العربية), sound effects on/off + volume, music on/off + volume, choice of 3 tunes (Calm Drive, Rush Beat, Night Shift), finger offset, cinematic look (lighting/shadows) on/off, FPS counter, reset progress.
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
scripts/main.gd          root: menu <-> game switching, Android back / pause handling
scripts/core/            data.gd (constants, stages) and sim.gd (pure simulation, no rendering; emits message keys)
scripts/game/            game.gd (stage controller: input, zoom/pan, phases, modals), terrain_layer.gd (cached static map:
                         grass, water, trees, roads), world_view.gd (dynamic layer: buildings, cars, lights, fx),
                         art.gd (shared car/house/garage/tree drawing, soft glows)
scripts/ui/              ui.gd (theme/helpers), icons.gd (vector icons), widgets.gd (chips, tool buttons), hud.gd,
                         menu.gd (stage cards, night-city backdrop), help_view.gd (animated how-to-play), settings_view.gd
scripts/systems/         i18n.gd (EN/AR strings), save.gd (progress + settings), audio.gd (autoload),
                         snd.gd (safe facade), sfx.gd (procedural effects), music.gd (procedural tunes)
fonts/                   Noto Sans Arabic
tools/                   headless QA: bot.gd, bot_test.gd, demand.gd, fuzz.gd, input_test.gd, shots.gd
export_presets.cfg       Windows / Linux / Android presets
```
To add a language: add a dictionary to `scripts/systems/i18n.gd` and a button in `settings_view.gd`.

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
xvfb-run godot --path . --rendering-driver opengl3 -s tools/real_input_test.gd   # touch/mouse/zoom through the real input pipeline
LANG_SET=ar xvfb-run godot --path . --rendering-driver opengl3 -s tools/shots.gd -- /tmp/out   # screenshots
```

## Credits
Arabic title font: Noto Sans Arabic (SIL Open Font License 1.1). Everything else (art, sounds) is generated in code.
