#!/usr/bin/env bash
# One-command quality gate: compile everything, then run the headless and windowed test suites.
# Usage: GODOT=/path/to/godot tools/run_checks.sh        (needs xvfb-run for the windowed tests)
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
fail=0
# Tests write a save file: give them a private user-data folder so a real save is never touched (Linux/macOS-style XDG).
export XDG_DATA_HOME="$(mktemp -d)"
trap 'rm -rf "$XDG_DATA_HOME"' EXIT
run() {  # name, expected-pattern, command...
	local name="$1" pat="$2"; shift 2
	local out; out=$("$@" 2>&1)
	if echo "$out" | grep -qE "$pat"; then echo "PASS  $name"; else echo "FAIL  $name"; echo "$out" | tail -15; fail=1; fi
}
run "compile all scripts"   "0 failed"  "$G" --headless --path . -s tools/check_all.gd
run "save hardening"        "fails: 0"  "$G" --headless --path . -s tools/tests/save_test.gd
run "backup code"           "fails: 0"  "$G" --headless --path . -s tools/tests/backup_test.gd
run "mechanics"             "fails: 0"  "$G" --headless --path . -s tools/tests/mech_test.gd
run "construction crews"    "fails: 0"  "$G" --headless --path . -s tools/tests/dig_test.gd
run "input (headless)"      "garage placed: true" "$G" --headless --path . -s tools/tests/input_test.gd
if command -v xvfb-run >/dev/null; then
	X=(xvfb-run -a -s "-screen 0 1280x720x24" "$G" --path . --rendering-driver opengl3 --resolution 1280x720)
	run "menu/stage navigation" "fails: 0"  "${X[@]}" -s tools/tests/nav_test.gd
	run "city sound + cash"     "fails: 0"  "${X[@]}" -s tools/tests/audio_test.gd
	run "backup dialog"         "fails: 0"  "${X[@]}" -s tools/tests/backup_ui_test.gd
	run "planned buildings"     "fails: 0"  "${X[@]}" -s tools/tests/place_test.gd
	run "coins + skill tree"    "fails: 0"  "${X[@]}" -s tools/tests/skills_test.gd
	run "real touch + mouse"    "garage placed: true tool released: true" "${X[@]}" -s tools/tests/real_input_test.gd
fi
exit $fail
