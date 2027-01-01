#!/bin/bash
# Бот-новичок всеми классами: tools/newbies.sh [раз на класс] ["warrior mage …"]. Одна строка на проход:
# время игры, уровень, победы, гибели, урон, золото. Дневники — в папке, которую печатает последняя строка.
cd "$(dirname "$0")/.." || exit 1
export PATH="$PATH:$HOME/.cargo/bin"
out=$(mktemp -d "${TMPDIR:-/tmp}/newbies.XXXX")
for i in $(seq 1 "${1:-1}"); do for c in ${2:-warrior paladin mage assassin ranger blademaster wanderer}; do echo "$c $i"; done; done |
	OUT=$out xargs -P 4 -L 1 bash -c 'timeout 170 lune run tests/start $0 </dev/null >"$OUT/$0_$1.txt" 2>&1'
for f in "$out"/*.txt; do
	echo "$(basename "$f" .txt): $(grep -a '^итог' "$f" || echo 'не дошёл до конца') $(grep -a 'FAIL' "$f" | grep -v 'путь новичка' | head -3 | cut -c1-150 | tr '\n' ';')"
done
echo "дневники: $out"
