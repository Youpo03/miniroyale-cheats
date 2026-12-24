#!/bin/bash
# Картинка интерфейса без Studio: tools/gui.sh <сценарий из tools/gui или путь к .luau> <выход.png> [ширина высота] [аргументы сценария]
# Перед командой можно задать: ZOOM=3 — крупнее, CROP=x,y,w,h — вырезать кусок экрана, BACK=мир.png — картинка под интерфейсом.
# Подробности — в начале tools/gui.luau. Рабочая папка с файлами Studio — SCRATCH (как в tools/setup.sh). LOUD=1 — весь вывод игры, KEEP=1 — оставить ui.json.
cd "$(dirname "$0")/.." || exit 1
export PATH="$PATH:$HOME/.cargo/bin"
S=${SCRATCH:-/tmp/claude-0/s/437515310123/scratchpad}
[ $# -ge 2 ] || { sed -n 2,4p "$0"; exit 1; }
N=$1; OUT=$2; shift 2
W=- H=-
if [[ $1 =~ ^[0-9]+$ && $2 =~ ^[0-9]+$ ]]; then W=$1; H=$2; shift 2; fi
[ -f "$N" ] || N=tools/gui/$N.luau
[ -f "$N" ] || { echo "нет сценария $N; есть: $(cd tools/gui && ls *.luau | sed 's/\.luau//' | tr '\n' ' ')"; exit 1; }
D=$(mktemp -d)
lune run tools/gui "$N" "$D" "$W" "$H" "$@" </dev/null; code=$?
[ -s "$D/ui.json" ] && { node tools/gui/render.js "$S" "$D" "$OUT" || code=1; }
if [ -n "$KEEP" ]; then echo "данные: $D"; else rm -rf "$D"; fi
exit $code
