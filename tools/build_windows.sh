#!/bin/bash
# Lead only. Makes build/Venturer-v<version>-windows.zip holding Venturer-v<version>.exe
set -e
cd "$(dirname "$0")/.."
bash audio/fetch_licensed.sh || { echo "Licensed sounds are missing"; exit 1; }
cp /mnt/project-files/venturer/pictures/tribune_control_room.jpg help/pictures/ || { echo "The handbook photograph is missing"; exit 1; }
godot --headless --import >/dev/null 2>&1
if [ "$1" != "--allow-stand-ins" ]; then
  godot --headless -- --smoke >/tmp/venturer_smoke.log 2>&1 || { echo "Smoke test failed"; exit 1; }
  ! grep -E 'Stand-in|SCRIPT ERROR' /tmp/venturer_smoke.log || { echo "Not ready to release"; exit 1; }
fi
v=$(cat version.txt); d=build/Venturer-v$v; rm -rf "$d"; mkdir -p "$d"
sed -i "s|^config/version=.*|config/version=\"$v\"|" project.godot
sed -i -E "s|(application/(file\|product)_version=).*|\1\"$v.0\"|" export_presets.cfg
godot --headless --import >/dev/null 2>&1
godot --headless --export-release Windows "$d/Venturer-v$v.exe" 2>&1 | grep -E 'ERROR|WARNING|error' || true
test -s "$d/Venturer-v$v.exe"
cp README_PLAYERS.txt "$d/README.txt"
(cd build && rm -f "Venturer-v$v-windows.zip" && zip -qr9 "Venturer-v$v-windows.zip" "Venturer-v$v")
ls -la build/*.zip
