#!/bin/bash
# Восстановление рабочих инструментов на чистой машине (Linux): tools/setup.sh [рабочая папка]
# Ставит lune, rojo, stylua, selene; скачивает анализатор Luau, шрифты и текстуры Studio, меши набора и значки. Повторный запуск докачивает недостающее.
S=${1:-${SCRATCH:-/tmp/claude-0/s/437515310123/scratchpad}}
cd "$(dirname "$0")/.." || exit 1
R=$PWD
export PATH="$PATH:$HOME/.cargo/bin"
mkdir -p "$S"/{logs,tools,vsix,rbx,meshes,textures,preview/mat,out,icons}
say() { echo "[$(date +%H:%M:%S)] $*"; }

# 1. программы (сборка из исходников — около 10–15 минут, идёт параллельно остальному)
(
	command -v lune >/dev/null || { say "lune…"; cargo install lune --locked >"$S/logs/lune.log" 2>&1; }
	command -v rojo >/dev/null || { say "rojo…"; cargo install rojo --locked >"$S/logs/rojo.log" 2>&1; }
	command -v stylua >/dev/null || cargo install stylua --locked --features luau >"$S/logs/stylua.log" 2>&1
	command -v selene >/dev/null || cargo install selene --locked >"$S/logs/selene.log" 2>&1
	say "программы: $(for t in lune rojo stylua selene; do command -v $t >/dev/null && printf '%s ' $t; done)"
) &

# 2. анализатор типов
if [ ! -x "$S/tools/luau-lsp" ]; then
	curl -sL -o "$S/vsix/l.vsix" "https://open-vsx.org/api/JohnnyMorganz/luau-lsp/linux-x64/1.71.0/file/JohnnyMorganz.luau-lsp-1.71.0@linux-x64.vsix"
	unzip -qo "$S/vsix/l.vsix" -d "$S/vsix/x" && cp "$S/vsix/x/extension/bin/server" "$S/tools/luau-lsp" && chmod +x "$S/tools/luau-lsp"
fi
[ -s "$S/rbx/globalTypes.d.luau" ] || curl -sL -o "$S/rbx/globalTypes.d.luau" https://luau-lsp.pages.dev/type-definitions/globalTypes.None.d.luau

# 3. содержимое Studio (шрифты, звуки, текстуры) — только для проверок, в игру не входит
if [ ! -d "$S/rbx/content-fonts" ]; then
	V=$(curl -s https://clientsettingscdn.roblox.com/v2/client-version/WindowsStudio64 | python3 -I -c "import json,sys;print(json.load(sys.stdin)['clientVersionUpload'])")
	echo "$V" >"$S/rbx/VERSION"
	for f in API-Dump Full-API-Dump; do curl -s -o "$S/rbx/$f.json" "https://setup.rbxcdn.com/$V-$f.json"; done
	mv "$S/rbx/Full-API-Dump.json" "$S/rbx/api-dump-full.json"
	for p in content-fonts content-sounds content-textures2 content-textures3 content-avatar content-models extracontent-textures; do
		(curl -s -o "$S/rbx/$p.zip" "https://setup.rbxcdn.com/$V-$p.zip"; mkdir -p "$S/rbx/$p"; unzip -qo "$S/rbx/$p.zip" -d "$S/rbx/$p" >/dev/null 2>&1; rm -f "$S/rbx/$p.zip") &
	done
	wait $(jobs -p | tail -n +2) 2>/dev/null
fi
if ! ls "$S"/preview/mat/*.png >/dev/null 2>&1; then
	for d in "$S"/rbx/content-textures3/*/; do
		m=$(basename "$d")
		[ -f "$d/diffuse.dds" ] && convert "$d/diffuse.dds[0]" -resize 256x256 "$S/preview/mat/$m.png" 2>/dev/null
	done
fi

# шрифты, которых нет в поставке Studio целиком (Merriweather 700/900 и другие) — только для картинок окон
if [ ! -d "$S/fonts2/cloud" ]; then
	mkdir -p "$S/fonts2/cloud"
	for u in "merriweather@5/files/merriweather-latin-700-normal.woff2" "merriweather@5/files/merriweather-latin-900-normal.woff2" "merriweather@5/files/merriweather-cyrillic-700-normal.woff2" "merriweather@5/files/merriweather-cyrillic-900-normal.woff2"; do
		curl -sfL -o "$S/fonts2/cloud/$(basename "$u")" "https://cdn.jsdelivr.net/npm/@fontsource/$u" || true
	done
fi

# 4. рендер картинок
cp tools/preview/{viewer.html,render.js,package.json} "$S/preview/" 2>/dev/null
[ -d "$S/preview/node_modules/three" ] || (cd "$S/preview" && npm i three@0.170.0 >/dev/null 2>&1)
[ -d "$S/icons/node_modules/@iconify-json" ] || (cd "$S/icons" && npm init -y >/dev/null 2>&1; npm i @iconify-json/game-icons >/dev/null 2>&1)
python3 -c "import numpy, PIL, fontTools" 2>/dev/null || pip install -q numpy pillow fonttools >/dev/null 2>&1

# 5. меши и текстуры набора (открытые материалы Roblox)
get() { [ -s "$2" ] || curl -s -L --compressed --retry 3 -o "$2" "https://assetdelivery.roblox.com/v1/asset/?id=$1"; }
export -f get
sed -n 1p tools/assets/ids.txt | tr ' ' '\n' | grep . | xargs -P 12 -I{} bash -c "get {} '$S/meshes/{}.mesh'"
sed -n 2p tools/assets/ids.txt | tr ' ' '\n' | grep . | xargs -P 8 -I{} bash -c "get {} '$S/textures/{}'"
say "меши: $(ls "$S/meshes" | wc -l), текстуры: $(ls "$S/textures" | wc -l)"
wait
say "готово: S=$S"
