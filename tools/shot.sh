#!/bin/bash
# tools/shot.sh out.png [seconds] [extra game args]. Forward+ on software Vulkan: slow but true to the real look.
# SIZE=640x360 tools/shot.sh ... is quicker for a rough look.
# Needs once: apt-get update && apt-get install -y mesa-vulkan-drivers
cd "$(dirname "$0")/.." || exit 1
out=$(realpath -m "$1"); after=${2:-3}; shift 2
xvfb-run -a -s "-screen 0 1280x720x24" godot --windowed --resolution ${SIZE:-1280x720} --audio-driver Dummy -- --shot="$out" --after="$after" "$@"
