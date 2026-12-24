#!/bin/bash
# Lead only. Push main, and keep the shared copy of the working rules current.
set -e
cd "$(dirname "$0")/.."; d=/mnt/project-files/venturer
git push -q origin main
cp INTERFACES.md "$d/INTERFACES.md"
echo "Published $(git rev-parse --short main)"
