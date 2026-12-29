#!/usr/bin/env bash
# One-command quality gate: compile everything, then run the test suites (a few at a time).
# Usage: GODOT=/path/to/godot tools/run_checks.sh        (JOBS=n: number in parallel)
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT
JOBS="${JOBS:-$(( $(nproc 2>/dev/null || echo 2) > 3 ? 3 : 1 ))}"
n=0
run() {  # name, expected-pattern, command...
	local name="$1" pat="$2"; shift 2
	n=$((n + 1))
	local id; id=$(printf '%02d' "$n")
	while [ "$(jobs -rp | wc -l)" -ge "$JOBS" ]; do wait -n; done
	(
		# every test gets its own private user-data folder so a real save is never touched
		export XDG_DATA_HOME="$OUT/data$id"; mkdir -p "$XDG_DATA_HOME"
		"$@" >"$OUT/$id.log" 2>&1
		if grep -qE "$pat" "$OUT/$id.log" && ! grep -q "^SCRIPT ERROR" "$OUT/$id.log"; then echo "PASS  $name" >"$OUT/$id.res"
		else { echo "FAIL  $name"; grep -E "^FAIL|SCRIPT ERROR|^fails" "$OUT/$id.log" | head -12; tail -5 "$OUT/$id.log"; } >"$OUT/$id.res"; fi
	) &
}
run "compile all scripts"   "0 failed"  "$G" --headless --path . -s tools/check_all.gd
wait
run "save hardening"        "fails: 0"  "$G" --headless --path . -s tools/tests/save_test.gd
run "backup code"           "fails: 0"  "$G" --headless --path . -s tools/tests/backup_test.gd
run "mechanics"             "fails: 0"  "$G" --headless --path . -s tools/tests/mech_test.gd
run "construction crews"    "fails: 0"  "$G" --headless --path . -s tools/tests/dig_test.gd
run "tram + speed camera"   "fails: 0"  "$G" --headless --path . -s tools/tests/tram_test.gd -- rules
run "tram soak"             "fails: 0"  "$G" --headless --path . -s tools/tests/tram_test.gd -- 3
run "road planner"          "fails: 0"  "$G" --headless --path . -s tools/tests/plan_test.gd
W=("$G" --headless --path . --resolution 1280x720)
run "mouse, keys, touch"     "fails: 0"  "${W[@]}" -s tools/tests/mouse_test.gd
run "menu/stage navigation"  "fails: 0"  "${W[@]}" -s tools/tests/nav_test.gd
run "city sound + cash"      "fails: 0"  "${W[@]}" -s tools/tests/audio_test.gd
run "backup dialog"          "fails: 0"  "${W[@]}" -s tools/tests/backup_ui_test.gd
run "planned buildings"      "fails: 0"  "${W[@]}" -s tools/tests/place_test.gd
run "tram on the screen"     "fails: 0"  "${W[@]}" -s tools/tests/tram_ui_test.gd
run "ambulance, album, film" "fails: 0"  "${W[@]}" -s tools/tests/town_test.gd
run "look: IK, light, shadows" "fails: 0"  "${W[@]}" -s tools/tests/look_test.gd
run "coins + skill tree"     "fails: 0"  "${W[@]}" -s tools/tests/skills_test.gd
run "whole game, stages 4 15 26"  "fails: 0"  "${W[@]}" -s tools/tests/soak_test.gd -- 4 15 26
run "whole game, stages 9 20 30"  "fails: 0"  "${W[@]}" -s tools/tests/soak_test.gd -- 9 20 30
wait
cat "$OUT"/*.res
! grep -q "^FAIL" "$OUT"/*.res
