#!/bin/bash
# tools/deliver.sh <area> : after committing, send your commits to the lead. Then message the lead thread.
set -e
area=$1; dest=/mnt/project-files/venturer/inbox/$area; mkdir -p "$dest/"
name=$area-$(date -u +%m%d-%H%M%S).bundle
git branch -f "deliver-$area" HEAD
git bundle create "/tmp/$name" "deliver-$area" ^lead/main
cp "/tmp/$name" "$dest/$name" && cmp "/tmp/$name" "$dest/$name" && echo "Delivered $dest/$name"
