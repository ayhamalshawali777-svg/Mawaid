# Security review — Pit Stop City

Audit of the whole project (scripts, resources, export configuration). Result: no known vulnerabilities; the app has a very small attack surface by design.

## Attack surface
| Area | Finding |
|---|---|
| Network | **None.** No HTTP/socket/multiplayer code; the Android build requests **zero permissions** (checked with `aapt dump permissions`). Nothing is sent off the device, so there is nothing to intercept. |
| Code execution | No `OS.execute`, `Expression`, `str_to_var`/`bytes_to_var`, dynamic `load()` of user paths or plugins. All `load()` calls point at bundled `res://` files. The only `OS.shell_open` is the optional backup e-mail draft (`mailto:`): the address must pass a strict check (no `?`, `&`, commas, line breaks) and subject/body are URL-encoded, so nothing can be injected into the link (`tools/tests/backup_test.gd`). |
| Local data | Only `user://garage_city_save.json` (stars, best score, settings). Reading it is now **hardened** (see below). |
| Backups | Android auto-backup is disabled (`user_data_backup/allow=false`), so the save is not copied to cloud storage. |
| Third-party code | None besides the Godot engine templates; no ad/analytics SDK (add one only after updating the privacy policy). |

## Progress backup (no account, no server)
Instead of a cloud login (which would need a server, network permission and stored e-mail addresses) progress can be backed up as a short code
(`scripts/systems/backup.gd`). The code has a version and checksum, decoding is strict, restoring only ever *raises* progress, and pasted text is length-limited.
The optional e-mail address stays on the device and is validated on load as well.

## Fixes made in this audit
- `scripts/systems/save.gd` previously merged whatever JSON it found into memory. A corrupted or hand-edited file could crash the game (wrong types) or store arbitrary values. Now:
  file size is capped, only known keys are accepted, every value is forced to its type and range (stars 0-3, volumes 0-1, language whitelist, ...),
  unknown settings are ignored, writes are atomic (temp file + swap) with a `.bak` fallback, so a crash while saving cannot wipe progress.
  Covered by `tools/tests/save_test.gd`.
- Binary builds (`builds/*.apk`, `*.zip`, 80+ MB) were committed to git; they are now untracked and ignored.
- `.gitignore` now blocks keystores, certificates and credential files; export filters keep tools, store art and Python helpers out of the shipped package.

## For publishing
- Ship only a **release** build signed with your own key (the debug APK is debuggable). Details in `RELEASE_CHECKLIST.md`.
- The Windows `.exe` is unsigned, so SmartScreen may warn; sign it with a code-signing certificate if you distribute it widely.
- Target API level: Google Play requires a recent target SDK; the current Godot 4.3 template targets API 34, so raise it (Godot 4.4+ or a Gradle build) before submitting.
