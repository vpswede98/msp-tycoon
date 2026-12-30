#!/bin/sh
# The long games of tests/save_player.gd, with a save read back after every command. The same seed always plays the same game.
#
#   sh tests/save_long.sh path/to/godot play "storm,all" 100 8 150    these starts, 8 seeds from 100 on, 150 commands each ("" is every start)
#   sh tests/save_long.sh path/to/godot old path/to/saves             every save there and in tests/saves, with the new parts off and on in every way
#   sh tests/save_long.sh path/to/godot by_hand two                   one place of each kind in a save, changed in five ways (two or hired)
cd "$(dirname "$0")/.." || exit 1
GODOT="$1"
case "$2" in
	play) TEST=test_save_random; [ -n "$3" ] && export SAVE_ONLY="$3"; export SAVE_FIRST="${4:-1}" SAVE_SEEDS="${5:-5}" SAVE_COMMANDS="${6:-100}" ;;
	old) TEST=test_save_old; export SAVE_DIR="$3" ;;
	by_hand) TEST=test_save_old; export SAVE_SEEDS=1 SAVE_ONLY="${3:-two}" ;;
	*) sed -n 2,6p "$0"; exit 2 ;;
esac
"$GODOT" --headless --audio-driver Dummy --path . --script res://tests/run_tests.gd -- "$TEST"
