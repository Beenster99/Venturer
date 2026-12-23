#!/bin/bash
# Lead only. Push main, and keep the shared copies current for threads without repository access.
set -e
cd "$(dirname "$0")/.."; d=/mnt/project-files/venturer
git push -q origin main
git bundle create /tmp/main.bundle main 2>/dev/null; cp /tmp/main.bundle "$d/main.bundle"; cp INTERFACES.md "$d/INTERFACES.md"
cmp /tmp/main.bundle "$d/main.bundle" && echo "Published $(git rev-parse --short main)"
