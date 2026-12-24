#!/bin/bash
# Картинка по сценарию: tools/shot.sh <папка с meshes/textures/preview> <сценарий без .luau> <выход.png> [аргументы]
cd "$(dirname "$0")/.." || exit 1
export PATH="$PATH:$HOME/.cargo/bin"
W=$1; N=$2; OUT=$3; shift 3
J=$(mktemp --suffix=.json)
lune run tools/shot "tools/shots/$N.luau" "$J" "$@" || exit 1
(cd "$W/preview" && node render.js "$J" "$OUT")
rm -f "$J"
