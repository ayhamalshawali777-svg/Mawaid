# Pit Stop City — Main version (v1.2.0)

A road-building traffic puzzle for phone and PC (Godot 4.3, GDScript, everything drawn in code).
Houses send out cars; each car needs a garage of the same colour. Draw roads, place signals / roundabouts / bridges /
one-way streets, upgrade garages, and keep the city moving before drivers get angry or cars crash.

This is the **main version**. The earlier prototype lives untouched in `../garage-city`.

## What is new compared with the prototype
| Area | Prototype | Main version |
|---|---|---|
| Levels | 6 fixed stages + endless | **30 campaign levels in 5 regions** (maps generated from fixed seeds), **Endless** (new random city each run), **Daily Challenge** (same map for everyone, one rule modifier, best score per day) |
| Maps | hand-placed | `scripts/core/mapgen.gd`: rivers (vertical / horizontal / diagonal), lakes, moat + island, rocks, balanced banks, pre-built old-town loops with one-way streets, pre-built avenue highway with bridges |
| New mechanics | — | **One-way streets** (tool + pre-built), **VIP cars** (3x pay, little patience, 2 strikes), **Combo cars** (two garages in a row, 1.6x bonus), **Power cuts** (signals go dark), **Festivals** (double traffic), new weather (snow, storm, sandstorm) |
| Roguelite layer | — | **Perk cards**: pick 1 of 3 several times per level (11 perks) |
| Look | one palette | 5 region themes (meadow, autumn, old town, desert, snow) |
| Accessibility | — | Symbols on cars (colour-blind), vibration toggle, EN/AR with RTL |
| Help | 6 pages | 8 illustrated pages |

## Project layout
```
scripts/core/    sim.gd (headless simulation), data.gd, levels.gd (campaign/endless/daily), mapgen.gd, goals.gd (tuned goals)
scripts/game/    game.gd (input, camera, modals), terrain_layer.gd, world_view.gd, art.gd
scripts/ui/      menu.gd, hud.gd, help_view.gd, settings_view.gd, widgets.gd, icons.gd, ui.gd
scripts/systems/ i18n.gd + i18n_extra.gd (EN/AR), save.gd, audio/music/sfx
tools/           bot.gd, bot_test.gd, tune.gd, mech_test.gd, fuzz.gd, dump.gd, *_shots.gd, input tests
```

## Run / test
```
godot --path .                                           # run
godot --headless --path . -s tools/mech_test.gd          # mechanics checks
godot --headless --path . -s tools/bot_test.gd -- all 1.0 3   # bot win-rate per level
godot --headless --path . -s tools/tune.gd               # regenerate scripts/core/goals.gd
godot --headless --path . -s tools/fuzz.gd               # random-input invariant soak
godot --headless --path . -s tools/dump.gd -- 17 60      # ASCII map of a level after the bot plays 60s
```

## Export
```
godot --headless --path . --export-release "Windows Desktop" build/windows/GarageCityMain.exe
godot --headless --path . --export-debug   "Android"         build/android/GarageCity-Main.apk
```
The Android package id is `com.garagecity.main` (different from the prototype, so both can be installed together).
See `RELEASE_CHECKLIST.md` for what is still needed to publish on Google Play.
