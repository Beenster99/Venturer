#!/bin/bash
# Lead only. tools/merge.sh <area> : merge that area's branch, showing what it touches.
cd "$(dirname "$0")/.."; git fetch -q origin || exit 1; r=origin/area/$1
git log --oneline main.."$r"; git diff --stat main..."$r" | tail -25
git merge --no-edit -q "$r" && echo MERGED
