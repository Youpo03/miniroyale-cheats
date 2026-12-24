#!/usr/bin/env python3
"""Таблица ширин букв из шрифтов Roblox -> tools/sim/fonts.json (сами шрифты в репозиторий не кладём).

python3 -I tools/sim/gen_fonts.py <папка content-fonts из сборки Studio> [папка с облачными начертаниями] <выход.json>
Облачные начертания: файлы вида Семейство-вес-normal.ttf, скачанные с assetdelivery.roblox.com по id из families/*.json.
"""
import glob, json, os, sys
from fontTools.ttLib import TTFont

src, extra, out = sys.argv[1], (sys.argv[2] if len(sys.argv) > 3 else None), sys.argv[-1]
CHARS = [(0x20, 0x7E), (0xA0, 0xFF), (0x401, 0x401), (0x404, 0x407), (0x410, 0x44F), (0x451, 0x457), (0x490, 0x491),
         (0x2010, 0x2027), (0x2030, 0x203A), (0x2070, 0x2089), (0x20AC, 0x20AC), (0x20BD, 0x20BD), (0x2116, 0x2116), (0x2122, 0x2122), (0x2150, 0x215E),
         (0x2190, 0x21FF), (0x2200, 0x22FF), (0x2300, 0x23FF), (0x2460, 0x2473), (0x2500, 0x25FF), (0x2600, 0x27BF), (0x2B00, 0x2BFF)]
LOCAL_ONLY = {"RobloxEmoji", "gamecontrollerdb"}
files, families = {}, {}


def face(path):
    key = os.path.splitext(os.path.basename(path))[0]
    if key in files: return key
    t = TTFont(path, lazy=True)
    h, cm, hm = t["hhea"], t.getBestCmap() or {}, t["hmtx"]
    runs = {}
    emoji = key == "TwemojiMozilla"
    for a, b in (CHARS if not emoji else CHARS + [(0x1F000, 0x1FAFF)]):
        cur, prev = None, None
        for c in range(a, b + 1):
            if c in cm:
                if prev != c - 1 or cur is None:
                    cur = []
                    runs[c] = cur
                cur.append(hm[cm[c]][0])
                prev = c
    w = {}
    for k, v in runs.items():  # одинаковые подряд: 600*12
        s, i = [], 0
        while i < len(v):
            n = 1
            while i + n < len(v) and v[i + n] == v[i]: n += 1
            s.append(f"{v[i]}*{n}" if n > 2 else ",".join([str(v[i])] * n))
            i += n
        w[format(k, "x")] = ",".join(s)
    files[key] = {"f": os.path.basename(path), "u": t["head"].unitsPerEm, "a": h.ascent, "d": -h.descent, "w": w}
    return key


cloud = {}
if extra:
    for p in glob.glob(os.path.join(extra, "*.ttf")): cloud[os.path.splitext(os.path.basename(p))[0]] = p
for f in sorted(glob.glob(os.path.join(src, "families", "*.json"))):
    name = os.path.splitext(os.path.basename(f))[0]
    fam = {}
    for x in json.load(open(f, encoding="utf-8"))["faces"]:
        k = f"{x['weight']}{'i' if x['style'] == 'italic' else ''}"
        a = x["assetId"]
        p = os.path.join(src, a.rsplit("/", 1)[1]) if a.startswith("rbxasset://") else cloud.get(f"{name}-{x['weight']}-{x['style']}")
        if p and os.path.exists(p): fam[k] = face(p)
    if fam: families[name] = fam
for k in ("TwemojiMozilla", "RobloxEmoji"):
    p = os.path.join(src, k + ".ttf")
    if os.path.exists(p): face(p)
# Gotham из сборки убран, на его месте четыре местных начертания Montserrat
if "GothamSSm" not in families and "Montserrat" in families: families["GothamSSm"] = families["Montserrat"]
with open(out, "w", encoding="utf-8") as o:
    o.write('{"families":{\n' + ",\n".join(json.dumps(k) + ":" + json.dumps(v, separators=(",", ":")) for k, v in sorted(families.items())) + '\n},\n"files":{\n')
    o.write(",\n".join(json.dumps(k) + ":" + json.dumps(v, separators=(",", ":")) for k, v in sorted(files.items())) + "\n}}\n")
print(len(families), "семейств,", len(files), "начертаний,", os.path.getsize(out) // 1024, "КБ")
