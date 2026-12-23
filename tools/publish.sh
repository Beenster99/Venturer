#!/bin/bash
# Lead only. Publish main for every thread.
set -e
cd "$(dirname "$0")/.."; d=/mnt/project-files/venturer; mkdir -p "$d/"
git bundle create /tmp/main.bundle main 2>/dev/null
cp /tmp/main.bundle "$d/main.bundle"; cp INTERFACES.md "$d/INTERFACES.md"
cmp /tmp/main.bundle "$d/main.bundle" && echo "Published $(git rev-parse --short main)"
