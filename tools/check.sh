#!/bin/bash
# Import, then unit tests by file and a short headless patrol side by side. Pass a word to run matching tests only.
cd "$(dirname "$0")/.." || exit 1
godot --headless --import >/tmp/venturer_import.log 2>&1
grep -E 'SCRIPT ERROR|Parse Error|ERROR:' /tmp/venturer_import.log | head -20
if [ -z "$1" ]; then godot --headless -- --smoke >/tmp/venturer_smoke_check.log 2>&1 & fi
rc=0
if [ -n "$1" ]; then
  timeout 150 godot --headless --script res://tools/test.gd -- "$@" >/tmp/venturer_tests.log 2>&1 || rc=1
else
  # Each test file on its own, a few at a time. A test that never finishes is named and counts as a failure.
  rm -rf /tmp/venturer_areas; mkdir /tmp/venturer_areas
  one() {
    a=${1%%/*}/$(basename "$1"); log=/tmp/venturer_areas/${a//\//_}.log
    TEST_NAMES=1 timeout 170 stdbuf -o0 godot --headless --script res://tools/test.gd -- "$a:" >"$log" 2>&1 || {
      grep -q '^TESTS' "$log" || echo "FAIL never finished: $a $(grep '^> ' "$log" | tail -1)" >>"$log"; }
  }
  export -f one
  ls -S */tests/test_*.gd | xargs -P $(($(nproc) + 2)) -I{} bash -c 'one {}'
  cat /tmp/venturer_areas/*.log >/tmp/venturer_tests.log
  grep -q '^FAIL' /tmp/venturer_tests.log && rc=1
fi
wait
grep -E -A4 'FAIL|SCRIPT ERROR|^ERROR' /tmp/venturer_tests.log | grep -v '^> ' | head -60
awk -F'[= ]' '/^TESTS/{p+=$3;f+=$5}END{print "TESTS passed=" p " failed=" f}' /tmp/venturer_tests.log
# A test that errors part way returns nothing, so any script error counts as a failure.
[ $rc -eq 0 ] && ! grep -q 'SCRIPT ERROR' /tmp/venturer_tests.log || { echo "CHECK FAILED"; exit 1; }
[ -n "$1" ] && exit 0
grep -E 'SMOKE|SCRIPT ERROR|Stand-in' /tmp/venturer_smoke_check.log | sort | uniq -c
grep -q 'SMOKE OK' /tmp/venturer_smoke_check.log && ! grep -q 'SCRIPT ERROR' /tmp/venturer_smoke_check.log || { echo "CHECK FAILED"; exit 1; }
