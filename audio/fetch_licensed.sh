#!/bin/bash
# Copies the sounds that the game may contain but the public repository may not. Run before a build.
cd "$(dirname "$0")" || exit 1
from=/mnt/project-files/venturer/audio-licensed
[ -d "$from/" ] || { echo "Missing $from"; exit 1; }
mkdir -p licensed && cp "$from/"*.ogg "$from/voices/crew_voices_2.res" licensed/ && rm -f licensed/crew_voices.res && echo "$(ls licensed/*.ogg | wc -l) licensed sounds and the crew's voices in place"
