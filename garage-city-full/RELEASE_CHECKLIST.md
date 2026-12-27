# Release checklist — Google Play (free, optional ads)

Status of each item is honest: "done" means done and tested in this repo, "todo" needs you or an account.

## Done
- [x] Separate package id `com.garagecity.main`, current version 1.8.1 (code 181).
- [x] Debug-signed APK builds and verifies (`apksigner verify`).
- [x] No network permission, no analytics, no ad SDK in the app. It stores only the save file and settings on the device.
- [x] English + Arabic UI, RTL layout.
- [x] Landscape only, back button handled (pause / back).

## Todo (needs you)
1. **Google Play developer account** (one-time fee).
2. **Release keystore** — create it once and keep it OUTSIDE the repo, with a backup:
   `keytool -genkeypair -v -keystore garagecity-upload.keystore -alias upload -keyalg RSA -keysize 2048 -validity 10000`
   Enrol in *Play App Signing* so a lost upload key can be reset.
3. **Android App Bundle (.aab)** — Play requires AAB for new apps. In the Godot editor: Project > Install Android Build Template,
   enable *Use Gradle Build*, set Export Format = AAB, point the preset to your keystore, then export release.
   (The command-line APK path used here does not produce an AAB.)
4. **Target API level** — Play currently requires a recent target SDK; set `gradle_build/target_sdk` in the preset to the required value.
5. **Store listing** — texts are in `STORE_LISTING.md`; you need screenshots (phone 16:9 landscape), a 512x512 icon (`store/play_icon_512.png`) and a 1024x500 feature graphic (`store/play_feature_graphic_1024x500.png`, ready).
6. **Privacy policy URL** — host `PRIVACY_POLICY.md` as a web page and paste the link in the Play Console. Data safety form: "no data collected".
7. **Content rating questionnaire** — the game has no violence beyond cartoon car crashes.
8. **Optional ads** — when you decide: add an ad network plugin (e.g. AdMob), show an interstitial only on the result screen
   (`scripts/game/game.gd: _show_result`) and a rewarded ad as "double the cash" in a perk or retry flow. Update the privacy policy and the Data safety form first.
9. **Real-device testing** — performance on low-end phones and multi-touch zoom have only been tested in an emulated pipeline here. Test on at least one low-end Android phone; the *Cinematic look* switch disables the heavy effects.

## Security notes (audited — see SECURITY.md)
- Never publish the debug APK: it is `debuggable` and signed with a throw-away key. Publish a **release** build signed with your own keystore.
- Keep the keystore and its passwords outside the repo (`.gitignore` already blocks `*.keystore`, `*.jks`, `export_credentials.cfg`).
  Give the passwords to the exporter through the environment (`GODOT_ANDROID_KEYSTORE_RELEASE_PATH/_USER/_PASSWORD`), not in `export_presets.cfg`.
- Run `tools/run_checks.sh` and `tools/dev/draws.gd` before every release, and look at the game once with `--rendering-driver opengl3_es` (the driver family phones use; on Linux it needs libegl1 + libegl-mesa0); rebuild and re-verify with `apksigner verify --print-certs`.
