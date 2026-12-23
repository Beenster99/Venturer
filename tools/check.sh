#!/bin/bash
# Import, unit tests, then a short headless patrol. Pass a word to run matching tests only.
cd "$(dirname "$0")/.." || exit 1
godot --headless --import >/tmp/venturer_import.log 2>&1
grep -E 'SCRIPT ERROR|Parse Error|ERROR:' /tmp/venturer_import.log | head -20
godot --headless --script res://tools/test.gd -- "$@" >/tmp/venturer_tests.log 2>&1; rc=$?
grep -E -A4 'FAIL|TESTS|SCRIPT ERROR|^ERROR' /tmp/venturer_tests.log | head -60
# A test that errors part way returns nothing, so any script error counts as a failure.
[ $rc -eq 0 ] && ! grep -q 'SCRIPT ERROR' /tmp/venturer_tests.log || { echo "CHECK FAILED"; exit 1; }
[ -n "$1" ] || godot --headless -- --smoke 2>&1 | grep -E 'SMOKE|SCRIPT ERROR|Stand-in' | sort | uniq -c
