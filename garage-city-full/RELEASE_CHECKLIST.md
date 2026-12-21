# Release checklist — Google Play (free, optional ads)

Status of each item is honest: "done" means done and tested in this repo, "todo" needs you or an account.

## Done
- [x] Separate package id `com.garagecity.main`, version 1.0.0 (code 100).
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
5. **Store listing** — texts are in `STORE_LISTING.md`; you need screenshots (phone 16:9 landscape), a 512x512 icon (export of `icon.svg`) and a 1024x500 feature graphic.
6. **Privacy policy URL** — host `PRIVACY_POLICY.md` as a web page and paste the link in the Play Console. Data safety form: "no data collected".
7. **Content rating questionnaire** — the game has no violence beyond cartoon car crashes.
8. **Optional ads** — when you decide: add an ad network plugin (e.g. AdMob), show an interstitial only on the result screen
   (`scripts/game/game.gd: _show_result`) and a rewarded ad as "double the cash" in a perk or retry flow. Update the privacy policy and the Data safety form first.
9. **Real-device testing** — performance on low-end phones and multi-touch zoom have only been tested in an emulated pipeline here. Test on at least one low-end Android phone; the *Cinematic look* switch disables the heavy effects.
