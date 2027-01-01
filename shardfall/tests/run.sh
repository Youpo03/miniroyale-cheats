#!/bin/bash
# Все проверки, параллельно. Запуск из папки shardfall: tests/run.sh [имя …]
cd "$(dirname "$0")/.." || exit 1
export PATH="$PATH:$HOME/.cargo/bin"
tests=("$@")
if [ ${#tests[@]} -eq 0 ]; then for f in tests/*.luau; do n=$(basename "$f" .luau); case $n in lib|hero|_*) ;; *) tests+=("$n") ;; esac; done; fi
out=$(mktemp -d)
printf '%s\n' "${tests[@]}" | xargs -P 4 -I{} sh -c "timeout 170 lune run tests/{} > $out/{} 2>&1; echo \$? > $out/{}.code"
bad=0
for t in "${tests[@]}"; do
  if [ "$(cat "$out/$t.code")" = 0 ]; then tail -1 "$out/$t"; else bad=1; echo "=== $t"; tail -${LINES_MAX:-45} "$out/$t"; fi
done
rm -rf "$out"
exit $bad
