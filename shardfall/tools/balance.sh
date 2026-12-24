#!/bin/bash
# Таблица баланса по всем классам (в 4 потока): tools/balance.sh [уровни] [качество] [подкласс 0|1] [классы через пробел]
cd "$(dirname "$0")/.."
export PATH=$PATH:~/.cargo/bin
D=$(mktemp -d)
L=${1:-3,8,16,30,45,60,80,100}; Q=${2:-0.5}; A=${3:-1}
C=${4:-warrior paladin mage assassin ranger blademaster wanderer}
for c in $C; do
	timeout 170 lune run tools/balance "$c" "$L" "$Q" "$A" $DBG </dev/null > "$D/$c.txt" 2>&1 &
	while [ "$(jobs -r | wc -l)" -ge 4 ]; do wait -n; done
done
wait
head -1 "$D/$(echo $C | cut -d' ' -f1).txt"
for c in $C; do grep -v "^класс" "$D/$c.txt"; done
rm -r "$D"
