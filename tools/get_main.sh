#!/bin/bash
# Bring the latest integrated project into this clone and rebase your work on it.
cp /mnt/project-files/venturer/main.bundle /tmp/venturer_main.bundle && git bundle verify -q /tmp/venturer_main.bundle || exit 1
git fetch -q /tmp/venturer_main.bundle +main:refs/remotes/lead/main && git rebase lead/main
