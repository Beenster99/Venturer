#!/bin/bash
# Which parts of a patrol cost the most to draw. See tools/frame_cost.gd
cd "$(dirname "$0")/.." || exit 1
xvfb-run -a -s "-screen 0 1280x720x24" godot --windowed --resolution ${SIZE:-320x180} --audio-driver Dummy res://tools/frame_cost.tscn 2>&1 | grep --line-buffered -E 'COST|SCRIPT ERROR|at:.*frame_cost'
