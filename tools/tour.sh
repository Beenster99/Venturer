#!/bin/bash
# Photographs every compartment in a real patrol: tools/tour.sh <folder> [boat]
cd "$(dirname "$0")/.." || exit 1
mkdir -p "$1"
xvfb-run -a -s "-screen 0 1280x720x24" godot --windowed --resolution ${SIZE:-800x450} --audio-driver Dummy res://tools/tour.tscn -- "$(realpath "$1")" $2 2>&1 | grep --line-buffered -E 'TOUR|SCRIPT ERROR|at:.*tour'
