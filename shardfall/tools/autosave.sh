#!/bin/bash
# Автосохранение работы: раз в N минут отправляет изменения папки shardfall в рабочую ветку. tools/autosave.sh [минут] [раз]
cd "$(dirname "$0")/../.." || exit 1
B=claude/jolly-euler-jsuxm4
for ((i = 0; i < ${2:-11}; i++)); do
	sleep $((${1:-10} * 60))
	[ "$(git branch --show-current)" = "$B" ] || { echo "другая ветка — остановлено"; exit 1; }
	[ -e .git/index.lock ] && continue
	git add -A shardfall
	git diff --cached --quiet && continue
	git commit -q -m "Промежуточное сохранение

Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01PqaurGuc9Nw8adJF1hibyx" && git push -q -u origin "$B" 2>&1 | tail -1
	echo "$(date +%H:%M) сохранено: $(git log -1 --format=%h)"
done
