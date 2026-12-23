#!/bin/bash
# Lead only. Makes build/Venturer-v<version>-windows.zip holding Venturer-v<version>.exe
set -e
cd "$(dirname "$0")/.."
v=$(cat version.txt); d=build/Venturer-v$v; rm -rf "$d"; mkdir -p "$d"
sed -i "s|^config/version=.*|config/version=\"$v\"|" project.godot
sed -i -E "s|(application/(file\|product)_version=).*|\1\"$v.0\"|" export_presets.cfg
godot --headless --import >/dev/null 2>&1
godot --headless --export-release Windows "$d/Venturer-v$v.exe" 2>&1 | grep -E 'ERROR|WARNING|error' || true
test -s "$d/Venturer-v$v.exe"
cp README_PLAYERS.txt "$d/README.txt"
(cd build && rm -f "Venturer-v$v-windows.zip" && zip -qr9 "Venturer-v$v-windows.zip" "Venturer-v$v")
ls -la build/*.zip
