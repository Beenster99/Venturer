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
# With a real renderer the export prepares every shader in advance, which cuts the first loading to about a quarter.
# The editor also rewrites project.godot in its own style, so that is put back.
cp project.godot /tmp/venturer_project.godot
xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy --export-release Windows "$d/Venturer-v$v.exe" >/tmp/venturer_export.log 2>&1 || true
cp /tmp/venturer_project.godot project.godot
grep -q 'baking_shaders' /tmp/venturer_export.log || { echo "Shaders were not prepared"; exit 1; }
test -s "$d/Venturer-v$v.exe"
# Start the packed game itself from cold, with Vulkan, and make it draw a patrol.
rm -rf /tmp/venturer_cold; mkdir /tmp/venturer_cold
(exe=$(realpath "$d/Venturer-v$v.exe"); cd /tmp/venturer_cold; XDG_DATA_HOME=/tmp/venturer_cold timeout 300 xvfb-run -a -s "-screen 0 640x360x24" \
  godot --main-pack "$exe" --windowed --resolution 320x180 --audio-driver Dummy -- --quick --shot=/tmp/venturer_cold/patrol.png --after=1 >log.txt 2>&1) || true
test -s /tmp/venturer_cold/patrol.png && ! grep -q 'SCRIPT ERROR' /tmp/venturer_cold/log.txt || { echo "The packed game did not draw a patrol"; exit 1; }
cp README_PLAYERS.txt "$d/README.txt"
(cd build && rm -f "Venturer-v$v-windows.zip" && zip -qr9 "Venturer-v$v-windows.zip" "Venturer-v$v")
ls -la build/*.zip
