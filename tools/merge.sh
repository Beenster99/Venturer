#!/bin/bash
# Lead only. tools/merge.sh <area> : merge that area's newest delivery, listing any file outside its folders.
cd "$(dirname "$0")/.."; area=$1
b=$(ls -t /mnt/project-files/venturer/inbox/$area/*.bundle | head -1); echo "$b"; cp "$b" /tmp/in.bundle
git bundle verify -q /tmp/in.bundle || exit 1
git fetch -q /tmp/in.bundle "+refs/heads/*:refs/remotes/in/$area/*" || exit 1
r=$(git for-each-ref --sort=-committerdate --format='%(refname)' "refs/remotes/in/$area/" | head -1)
git log --oneline main.."$r"; git diff --stat main..."$r" | tail -25
git merge --no-edit -q "$r" && echo MERGED
