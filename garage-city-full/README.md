# Pit Stop City — Main version (v1.8.2)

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
| Speed cameras, city tram | — | From stage 10 **speed cameras** ($30, on any road or bridge) fine the odd speeder $10. From stage 19 a **city tram**: grass track ($5), stations ($10, 9 tiles across), trams ($80), level crossings, houses that ask for a station (`scripts/core/tram.gd`, art in `scripts/game/tram_art.gd`) |
| Ambulance, rush hours | — | From stage 11 an **ambulance** sometimes sets off with a countdown; cars from every direction pull over when they hear the siren, and a patient not reached in time costs a star. From stage 6 private cars fill the roads in the **morning and evening rush**, with a warning before. |
| Challenges, album, film | — | Two optional **challenges** per stage pay coins. The **album** holds 23 stickers, a postcard of every finished town and new paints for trams, cars and garages. After a win a ten-second **film** shows the town growing (`scripts/game/replay.gd`). The **traffic view** button in the top bar colours the roads green, yellow or red. |
| Lessons | — | Whatever is new in a stage is taught once before it starts; its help page stays locked until the player gets there (`scripts/core/lessons.gd`). |
| Third star | — | Lost only when more than three customers get angry; waiting for the tram never costs a star. |
| Roguelite layer | — | **Perk cards**: pick 1 of 3 several times per level, five rarity colours (white to gold), free roads / bridges / signals / garages or boosts |
| Progression | — | **Coins** for every stage finished with at least one star, scaled by its length and difficulty (each star is paid once; a replay pays only new stars), spent in a big **skill tree** (5 branches, 29 skills, 112 levels) opened from the world / stage screens |
| Look | one palette | 5 region themes (meadow, autumn, old town, desert, snow) |
| Accessibility | — | Symbols on cars (colour-blind), vibration toggle, EN/AR with RTL |
| Help | 6 pages | 8 illustrated pages |

## Project layout
```
scripts/main.gd  screen manager (menu <-> stage, loading veil, Android back button)
scripts/core/    sim.gd (headless simulation), data.gd, levels.gd (campaign/endless/daily), mapgen.gd, goals.gd, venues.gd
scripts/game/    game.gd (input, camera, modals), planner.gd (smart road planning, undo), static_map.gd (the map baked into tiles, one redrawn per frame),
                 *_layer.gd (ground, water, trees, scenery, bridges, void), construction*.gd (crews), sprites.gd / pics.gd (draw from the finished pictures in assets/pics), art helpers
scripts/ui/      menu.gd, menu_city.gd (town behind the menus), thumbs.gd (stage pictures), hud.gd, help_view.gd, settings_view.gd,
                 skill_tree_view.gd, backup_view.gd, widgets.gd, icons.gd, ui.gd
scripts/systems/ i18n.gd + i18n_extra.gd (EN/AR), save.gd (validated save file), backup.gd (progress code), audio + music (all sounds are files in audio/, made by tools/audio and tools/dev/render_music.gd)
audio/           finished music and sounds
assets/icons/    Android launcher icons;  icon.png = app icon;  store/ = Google Play graphics (not packed into the game)
tools/tests/     automated tests (mech, dig, input, nav, save, fuzz, bot) - never packed into the game
tools/art/       makes the finished pictures: make_pics.gd (assets/pics), town_picture.gd (assets/menu). Run both after changing the art or the stages
tools/splash/    the start-up picture (splash.html + make_splash.js)
tools/shots/     screenshot drivers for visual review;  tools/dev/ bot + balance/tuning tools;  tools/icon/ icon generator (Python)
tools/run_checks.sh   one-command quality gate (compile + all tests)
```

## Run / test
```
godot --path .                                   # run
GODOT=/path/to/godot tools/run_checks.sh         # compile every script + run every test (needs xvfb-run for the windowed ones)
godot --headless --path . -s tools/tests/bot_test.gd -- all 1.0 3   # bot win-rate per level
godot --headless --path . -s tools/dev/tune.gd                      # regenerate scripts/core/goals.gd
godot --headless --path . -s tools/tests/fuzz.gd                    # random-input invariant soak (~6 min; add "-- 1 5 8" for single stages, to run parts side by side)
godot --path . -s tools/dev/hitch.gd -- 18                          # finds slow frames: menu, loading, play, back
godot --path . -s tools/dev/draws.gd                                # draw calls per frame of every screen; too many in one frame can freeze a phone
godot --headless --path . -s tools/dev/dump.gd -- 17 60             # ASCII map of a level after the bot plays 60s
```

## Export
```
godot --headless --path . --export-release "Windows Desktop" build/windows/GarageCityMain.exe
godot --headless --path . --export-debug   "Android"         build/android/GarageCity-Main.apk
```
The Android package id is `com.garagecity.main` (different from the prototype, so both can be installed together).
See `RELEASE_CHECKLIST.md` for what is still needed to publish on Google Play.
