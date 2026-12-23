#!/bin/bash
# Import, unit tests, then a short headless patrol. Pass a word to run matching tests only.
cd "$(dirname "$0")/.." || exit 1
godot --headless --import >/tmp/venturer_import.log 2>&1
grep -E 'SCRIPT ERROR|Parse Error|ERROR:' /tmp/venturer_import.log | head -20
godot --headless --script res://tools/test.gd -- "$@" 2>&1 | grep -E 'FAIL|TESTS|SCRIPT ERROR|^ERROR'
[ ${PIPESTATUS[0]} -eq 0 ] || exit 1
[ -n "$1" ] || godot --headless -- --smoke 2>&1 | grep -E 'SMOKE|SCRIPT ERROR|Stand-in' | sort | uniq -c
