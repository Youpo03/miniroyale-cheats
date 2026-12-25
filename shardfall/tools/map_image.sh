#!/bin/bash
# Картинка карты мира: assets/map/world.png (1024×683) и встроенная копия src/client/UI/MapData/Image.luau. Запускать после правок рельефа, дорог или мест.
# После загрузки world.png в Roblox впиши её id в Config.MAP_IMAGE — тогда встроенная копия не нужна.
set -e
cd "$(dirname "$0")/.."
export PATH="$PATH:$HOME/.cargo/bin"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
for i in 0 1 2 3; do lune run tools/map_fields "$T/f$i.bin" 2048 1366 $i 4 </dev/null & done
lune run tools/map_fields "$T/things.txt" things </dev/null &
wait
mkdir -p assets/map src/client/UI/MapData
python3 tools/map_paint.py "$T" assets/map/world.png src/client/UI/MapData/Image.luau
