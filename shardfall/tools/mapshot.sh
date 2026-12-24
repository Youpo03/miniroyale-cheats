#!/bin/bash
# Карта мира сверху: четыре полосы параллельно. tools/mapshot.sh <куда.png> [шаг]
set -e
OUT=$1; STEP=${2:-6}; T=$(mktemp -d)
for i in 0 1 2 3; do lune run tools/bake_preview $T/$i.ppm $STEP $i 4 > $T/$i.log 2>&1 & done
wait
cat $T/*.log
python3 - "$T" "$OUT" <<'PY'
import sys
from PIL import Image
T,o=sys.argv[1:]
ims=[Image.open(f'{T}/{i}.ppm') for i in range(4)]
r=Image.new('RGB',(ims[0].width,sum(i.height for i in ims)));y=0
for i in ims: r.paste(i,(0,y)); y+=i.height
r.save(o)
PY
rm -rf "$T"
