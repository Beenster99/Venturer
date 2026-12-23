#!/bin/bash
# Bring the latest integrated project into this clone and rebase your work on it.
git fetch -q origin && git rebase origin/main
