#!/bin/bash
# tools/deliver.sh <area> : after committing, push your work to branch area/<area>. Then message the lead thread.
set -e
git fetch -q origin; git rebase -q origin/main
git push -q --force-with-lease origin "HEAD:refs/heads/area/$1" && echo "Delivered area/$1 $(git rev-parse --short HEAD)"
