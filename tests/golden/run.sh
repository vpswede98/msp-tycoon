#!/bin/sh
# The golden test, its seven parts side by side, at most five at once.
#
#   sh tests/golden/run.sh path/to/godot            compares, and exits with 1 on a difference
#   sh tests/golden/run.sh path/to/godot write      what happens now becomes what is right
#   sh tests/golden/run.sh path/to/godot without=save.a,state.b   leaves these fields out first
#
# Errors from the engine while it runs are part of the test: spoiled saves give some.
cd "$(dirname "$0")/../.." || exit 1
GODOT="$1"
OUT="$(mktemp -d)"
run() {
	for part in "$@"; do
		"$GODOT" --headless --audio-driver Dummy --path . --script res://tests/golden/golden.gd -- "$part" $MODE > "$OUT/$part.txt" 2>/dev/null < /dev/null \
			|| echo "$part" >> "$OUT/failed"
		grep -avE "^Godot Engine|godot_ai|^$" "$OUT/$part.txt"
	done
}
MODE="$2"
run random_0 &
run random_1 &
run random_2 &
run random_3 &
run story_a story_b story_c &
wait
FAILED=0
[ -f "$OUT/failed" ] && FAILED=1
rm -r "$OUT"
[ $FAILED = 0 ] && echo "golden: all the same" || echo "golden: NOT the same"
exit $FAILED
