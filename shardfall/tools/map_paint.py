#!/usr/bin/env python3
"""Рисует карту мира по полям из tools/map_fields.luau: python3 tools/map_paint.py <папка с f0…f3.bin и things.txt> <картинка.png> <Image.luau>
Рабочий размер вдвое больше итогового — так линии выходят гладкими. Порядок слоёв — сверху вниз по файлу.
Image.luau — встроенная копия для игры: обычный JPEG, записанный печатными знаками (92 знака, пара — 13 бит), и грубая сетка цветов на случай, если картинки недоступны."""
import io
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

DIR, OUT, CODE = sys.argv[1:4]
W, H = 2048, 1366          # рабочий холст, итог — 1024×683
K = W / 3072               # точек на студ
rng = np.random.default_rng(11)

raw = np.concatenate([np.fromfile(f"{DIR}/f{i}.bin", dtype=[("h", "<u2"), ("r", "u1"), ("m", "u1"), ("d", "u1"), ("f", "u1")]) for i in range(4)]).reshape(H, W)
void = raw["h"] == 0
h = raw["h"].astype("f4") / 64 - 100
bridge = (raw["f"] & 2) > 0
isle = (raw["f"] & 4) > 0
road = raw["d"].astype("f4") / 4
mat = raw["m"]
Y, X = np.mgrid[0:H, 0:W].astype("f4")


# ---------------------------------------------------------------- подручное
def box(a, r, ax):
    n = 2 * r + 1
    pad = [(0, 0)] * a.ndim
    pad[ax] = (r + 1, r)
    c = np.cumsum(np.pad(a, pad, mode="edge"), ax, dtype="f8")
    return ((np.take(c, range(n, c.shape[ax]), ax) - np.take(c, range(0, c.shape[ax] - n), ax)) / n).astype("f4")


def blur(a, s):
    r = max(1, round(((4 * s * s + 1) ** 0.5 - 1) / 2))
    a = a.astype("f4")
    for _ in range(3):
        a = box(box(a, r, 0), r, 1)
    return a


def noise(cell, octaves=3):
    out, amp, tot = 0, 1.0, 0
    for _ in range(octaves):
        gw, gh = int(W / cell) + 4, int(H / cell) + 4
        g = Image.fromarray((rng.random((gh, gw)) * 2 - 1).astype("f4")).resize((int(gw * cell), int(gh * cell)), Image.BICUBIC)
        out = out + np.asarray(g)[int(cell) : int(cell) + H, int(cell) : int(cell) + W] * amp
        tot += amp
        amp *= 0.5
        cell = max(3, cell / 2)
    return out / tot * 1.6


def step(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def dist(mask, R):
    """Расстояние до ближайшей точки маски, точнее — не дальше R."""
    g = np.full((H, W), 1e3, "f4")
    g[mask] = 0
    for x in range(1, W):
        np.minimum(g[:, x], g[:, x - 1] + 1, out=g[:, x])
    for x in range(W - 2, -1, -1):
        np.minimum(g[:, x], g[:, x + 1] + 1, out=g[:, x])
    g2 = np.minimum(g, 1e3) ** 2
    out = g2.copy()
    for d in range(1, R + 1):
        out[d:] = np.minimum(out[d:], g2[:-d] + d * d)
        out[:-d] = np.minimum(out[:-d], g2[d:] + d * d)
    return np.sqrt(out)


def C(*c):
    return np.array(c, "f4") / 255


def mix(img, col, a):
    a = np.clip(a, 0, 1)[..., None]
    return img * (1 - a) + (col if isinstance(col, np.ndarray) and col.ndim == 3 else np.asarray(col, "f4")) * a


def lin(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return a * (1 - t) + b * t


# ---------------------------------------------------------------- цвета регионов: 1 город, 2 лес, 3 топь, 4 каньон, 5 лёд, 6 пепел, 7 острова
GROUND = [None, C(112, 116, 70), C(70, 96, 56), C(84, 88, 54), C(176, 134, 80), C(172, 190, 208), C(82, 68, 66), C(116, 102, 162)]
ROCK = [None, C(118, 110, 92), C(98, 96, 80), C(74, 70, 52), C(142, 88, 56), C(104, 126, 152), C(50, 43, 45), C(82, 72, 116)]
LIGHTS = [None, C(196, 190, 126), C(140, 170, 100), C(140, 146, 92), C(236, 196, 132), C(236, 244, 252), C(136, 106, 96), C(186, 166, 236)]
wx, wy = noise(60, 3) * 16, noise(60, 3) * 16
reg = raw["r"][np.clip((Y + wy).astype(int), 0, H - 1), np.clip((X + wx).astype(int), 0, W - 1)]
land = ~void & (h >= 4)
wsum = np.zeros((H, W), "f4")
base = np.zeros((H, W, 3), "f4")
rock = base.copy()
hi = base.copy()
share = {}
for i in range(1, 8):
    ok = (reg == i) & ((i == 7) | ~isle)
    if i == 7:
        ok = ok & (isle | (raw["r"] == 7))
    v = blur(ok.astype("f4"), 9) + 1e-5
    share[i] = v
    wsum += v
    for t, q in ((base, GROUND), (rock, ROCK), (hi, LIGHTS)):
        t += v[..., None] * q[i]
for t in (base, rock, hi):
    t /= wsum[..., None]
for i in share:
    share[i] = share[i] / wsum

# ---------------------------------------------------------------- рельеф: свет слева сверху, тени холодные, гребни светлые
known = (~void).astype("f4")
filled = np.where(void, blur(np.where(void, 0, h), 5) / np.maximum(blur(known, 5), 1e-3), h)
filled = np.where(void & (blur(known, 5) < 1e-3), 20, filled)


def shade(s, z):
    f = blur(filled, s)
    gy, gx = np.gradient(f)
    gx, gy = gx * K * z, gy * K * z
    n = np.sqrt(gx * gx + gy * gy + 1)
    return (gx * 0.56 + gy * 0.6 + 0.62) / n / 0.62, np.sqrt(gx * gx + gy * gy) / z


fine, slope = shade(1.0, 1.5)
broad, _ = shade(7, 2.2)
tone = fine * 0.55 + broad * 0.45
m1, m2 = noise(46, 4), noise(10, 2)
img = base * (1 + 0.13 * m1 + 0.05 * m2)[..., None]
img = lin(img, rock * (1 + 0.10 * m2)[..., None], step(0.55, 1.15, slope + 0.1 * m2))
# снег на вершинах, полосы пород в каньоне
high = blur(filled, 2)
img = mix(img, C(222, 232, 244), step(70, 112, high + 10 * m1) * share[5] * 0.75)
img = img * (1 + 0.10 * np.sin(high * 0.85 + m1 * 2) * share[4] * step(0.25, 0.7, slope))[..., None]
hollow = np.clip((blur(filled, 13) - filled) / 16, 0, 1)
ridge = np.clip((filled - blur(filled, 9)) / 9, 0, 1)
dark = np.clip(1 - tone, 0, 1) * (1 - 0.42 * share[5] - 0.12 * share[4])
lite = np.clip(tone - 1, 0, 1)
img = img * (1 - 0.92 * dark)[..., None] + C(30, 32, 66) * (dark * 0.46)[..., None]
img = lin(img, hi, lite * 0.95 + ridge * 0.22)
img = img * (1 - (0.34 - 0.16 * share[5]) * hollow)[..., None]
# тонкие линии высот — как на гравюре
c = np.abs((high / 9) % 1 - 0.5) * 9 / np.maximum(slope, 0.02) * K
img = mix(img, img * 0.62, step(1.15, 0.35, c) * step(0.10, 0.4, slope) * 0.5)

# ---------------------------------------------------------------- лава, лёд, мостовая
lava = ((mat == 14) & land).astype("f4")
core = blur(lava, 1.2)
img = img + (blur(lava, 9) * 0.45)[..., None] * C(150, 44, 12) + (blur(lava, 3.5) * 0.35)[..., None] * C(190, 70, 20)
img = mix(img, C(178, 72, 32), step(0.25, 0.75, core) * 0.74)
img = mix(img, C(244, 160, 78), step(0.88, 1.0, core) * 0.45)
ice = blur((((mat == 10) | (mat == 11)) & land).astype("f4"), 1.5)
img = mix(img, C(132, 184, 214), step(0.3, 0.8, ice) * 0.65)
pave = blur(((mat == 16) | (mat == 17)).astype("f4"), 1.0)
img = mix(img, C(158, 146, 122), step(0.3, 0.8, pave) * 0.55 * (1 - share[5] * 0.5))

# ---------------------------------------------------------------- вода: глубина, прибойные линии, рябь
R = 64
wet = ~void & (h < 4)
dl = dist(land | void, R)
depth = np.clip((4 - blur(filled, 2)) / 22, 0, 1)
sea = lin(C(62, 112, 112), C(20, 44, 66), 1 - np.exp(-depth * 3.4))
sea = lin(sea, C(13, 26, 44), step(20, 64, dl) * 0.75)
sea = lin(sea, C(58, 76, 52), share[3] * step(0.5, 0.1, depth) * 0.45)
sea = sea * (1 + 0.07 * m1)[..., None]
brk = noise(34, 2)
for d, a in ((5, 0.5), (11.5, 0.36), (19, 0.26), (28, 0.18), (39, 0.12), (52, 0.08)):
    line = np.exp(-(((dl + brk * 1.6 - d) / 0.9) ** 2))
    sea = mix(sea, C(150, 196, 190), line * a * step(-0.55, 0.0, noise(26, 2)))
over = Image.new("L", (W, H), 0)
dr = ImageDraw.Draw(over)
for gy in range(0, H, 26):
    for gx in range(0, W, 44):
        x, y = gx + rng.random() * 26 + (gy // 26 % 2) * 20, gy + rng.random() * 14
        xi, yi = int(x), int(y)
        if 6 < xi < W - 6 and 6 < yi < H - 6 and wet[yi, xi] and dl[yi, xi] > 40:
            for q in (0, 9):
                dr.arc([x + q - 5, y - 3, x + q + 5, y + 6], 200, 340, fill=150, width=2)
sea = mix(sea, C(140, 180, 186), np.asarray(over, "f4") / 255 * 0.5)
img = np.where(wet[..., None], sea, img)
dw = dist(wet, 8)
img = mix(img, hi * 1.02, step(6, 2, dw) * land * 0.35)
img = mix(img, C(18, 20, 28), step(2.0, 0.7, dw) * land * 0.75)

# ---------------------------------------------------------------- бездна: туманности, звёзды, подбрюшье островов
nb1, nb2, nb3 = noise(230, 4), noise(150, 4), noise(300, 3)
sky = np.zeros((H, W, 3), "f4") + C(11, 9, 26)
sky = sky + step(-0.1, 0.9, nb1)[..., None] * C(66, 34, 122) + step(0.0, 0.9, nb2)[..., None] * C(20, 48, 104) + step(0.25, 1.0, nb3 * nb1 * 2)[..., None] * C(120, 44, 96)
sky = sky * (1 + 0.12 * noise(16, 2))[..., None]
star = np.zeros((H, W), "f4")
n = 2600
sx, sy, sb = rng.integers(2, W - 2, n), rng.integers(2, H - 2, n), rng.random(n) ** 3
for x, y, b in zip(sx, sy, sb):
    star[y, x] = max(star[y, x], 0.35 + b)
    if b > 0.35:
        star[y : y + 2, x : x + 2] = 0.55 + b * 0.5
star = np.maximum(star, blur((star > 0.95).astype("f4"), 2.5) * 2.2)
for i in range(46):
    x, y, r = int(rng.integers(20, W - 20)), int(rng.integers(20, H - 20)), int(rng.integers(4, 9))
    for q in range(-r, r + 1):
        v = (1 - abs(q) / (r + 1)) ** 1.5
        star[y + q, x] = max(star[y + q, x], v)
        star[y, x + q] = max(star[y, x + q], v)
sky = sky + np.clip(star, 0, 1)[..., None] * C(214, 214, 255) * 0.92
dn = dist(~void, 60)
sky = lin(sky, sky * 0.35 + C(5, 3, 14), step(46, 4, dn) * 0.55) * 0.88
# крошки земли у кромки
over = Image.new("RGB", (W, H), 0)
mask = Image.new("L", (W, H), 0)
dr, dm = ImageDraw.Draw(over), ImageDraw.Draw(mask)
for _ in range(1500):
    x, y = int(rng.integers(4, W - 4)), int(rng.integers(4, H - 4))
    if void[y, x] and 7 < dn[y, x] < 34 and rng.random() < 1.2 - dn[y, x] / 34:
        r = 1.2 + rng.random() * (3.4 if dn[y, x] < 20 else 2)
        a0 = rng.random() * 6.28
        pts = [(x + np.cos(a0 + a) * r * q, y + np.sin(a0 + a) * r * q) for a, q in ((0, 1), (1.3, 0.8), (2.6, 1.05), (3.9, 0.75), (5.1, 0.95))]
        dr.polygon([(px, py + r * 0.8) for px, py in pts], fill=(44, 36, 74))
        dr.polygon(pts, fill=(120, 106, 160))
        dm.polygon([(px, py + r * 0.8) for px, py in pts], fill=255)
        dm.polygon(pts, fill=255)
sky = lin(sky, np.asarray(over, "f4") / 255, np.asarray(mask, "f4") / 255)
solid = ~void & ~(bridge & ~isle & (road > 20))
gap = np.full((H, W), 1e3, "f4")
long = np.zeros((H, W), "f4")
run = np.zeros(W, "f4")
last = np.full(W, 1e3, "f4")
for y in range(H):
    s = solid[y]
    run = np.where(s, np.where(last > 0, 1, run + 1), run)
    last = np.where(s, 0, last + 1)
    gap[y], long[y] = last, run
teeth = np.interp(np.arange(W), np.arange(0, W + 7, 7), rng.random(len(np.arange(0, W + 7, 7)))) * 0.6 + rng.random(W) * 0.12
deep = np.minimum(long * 0.34, 34) * (0.62 + teeth)[None, :]
under = void & (gap <= deep) & (long > 5)
k = gap / np.maximum(deep, 1)
sky = np.where(under[..., None], lin(C(98, 82, 128), C(22, 15, 44), k ** 0.7) * (0.82 + 0.5 * teeth)[None, :, None], sky)
rim = np.exp(-(((dn - 1.5) / 1.6) ** 2)) * ~under + np.exp(-((dn / 9) ** 2)) * 0.28
sky = sky + (rim * 0.55)[..., None] * C(150, 104, 255)
img = np.where(void[..., None], sky, img)
de = dist(void, 5)
img = mix(img, C(22, 16, 40), step(2.6, 0.8, de) * ~void * 0.6)

# ---------------------------------------------------------------- дороги и мосты
wob = noise(12, 2) * 0.5
rd = road + wob
on = (~void) & (~wet) & ~isle
img = mix(img, img * 0.45 + C(20, 14, 10) * 0.2, step(8.6, 6.0, rd) * on * 0.75)
img = mix(img, C(224, 200, 150) * (0.92 + 0.08 * m2)[..., None], step(5.0, 3.4, rd) * on * 0.92)
span = bridge & (void | wet)
if span.any():
    db = dist(~bridge, 8)
    plank = 0.86 + 0.14 * np.sign(np.sin((X + Y) * 1.1))
    img = np.where(span[..., None], C(206, 184, 140) * plank[..., None], img)
    img = mix(img, C(40, 28, 40), step(2.6, 1.2, db) * span * 0.9)

# ---------------------------------------------------------------- деревья, камни, постройки
FLORA = {  # вид: (радиус в студах, цвет, форма)
    "tree_round": (6.4, (74, 108, 56), "ball"), "tree_birch": (5.2, (104, 128, 66), "ball"), "tree_pine": (5.8, (46, 82, 60), "pine"), "bush": (2.8, (62, 92, 50), "ball"),
    "tree_swamp": (6.4, (70, 78, 46), "ball"), "tree_willow": (7.4, (92, 100, 58), "ball"), "tree_dead": (3.4, (88, 72, 56), "bare"), "reeds": (2.4, (128, 122, 70), "ball"), "mushrooms": (2.0, (150, 96, 90), "ball"),
    "cactus": (2.8, (86, 116, 66), "ball"), "rock_red": (4.8, (150, 92, 60), "rock"), "spire": (7.0, (164, 104, 66), "rock"), "bones": (2.6, (214, 200, 170), "rock"), "bush_dry": (2.4, (146, 116, 66), "ball"),
    "tree_snow": (5.4, (112, 140, 152), "pine"), "rock_snow": (4.6, (138, 154, 174), "rock"), "ice_spike": (3.2, (150, 214, 240), "rock"), "bush_snow": (2.4, (150, 172, 182), "ball"),
    "tree_burnt": (3.8, (38, 30, 32), "bare"), "rock_ash": (4.6, (62, 54, 56), "rock"), "obsidian": (3.6, (44, 32, 58), "rock"), "vent": (2.6, (220, 104, 44), "ball"),
    "tree_crystal": (4.4, (176, 130, 250), "rock"), "crystal": (3.4, (196, 156, 255), "rock"), "rock_isle": (3.6, (92, 82, 128), "rock"), "rock": (4.4, (124, 120, 108), "rock"), "glowplant": (1.8, (128, 220, 214), "ball"),
}
ROOF, WOOD, STONE = (164, 92, 60), (134, 100, 66), (158, 150, 136)
BUILD = {k: ROOF for k in ("house", "inn", "guildhall", "smithy", "mill", "forgehut", "bank", "stilts")}
BUILD |= {k: WOOD for k in ("palisade", "fence", "tent", "bigtent", "wagon", "stall", "crates", "watchtower", "gobtent", "gobtower", "gobfence", "boat", "ship", "deck", "mast", "pen", "hay", "woodpile", "barrels")}
BUILD |= {"ribs": (214, 204, 180), "skullbig": (222, 212, 190), "tree": (78, 104, 58), "gianttree": (62, 98, 50), "palm": (96, 124, 70), "crystal": (196, 150, 255), "abyssgate": (120, 60, 200), "obsidian": (52, 38, 66), "obelisk": (120, 84, 170),
          "icespike": (164, 220, 244), "frozen": (150, 200, 226), "pool": (90, 170, 180), "fountain": (110, 170, 200), "dungeon": (92, 82, 84), "hearth": (255, 196, 96), "bonfire": (255, 160, 70), "flowerbed": (170, 110, 120), "trellis": (120, 150, 110)}
SKIP = {"lamp", "anvil", "weaponrack", "board", "table", "meat", "spikes", "cauldron", "bookshelf", "urns"}
things = []
for ln in open(f"{DIR}/things.txt"):
    p = ln.split()
    if p[0] == "flora":
        if p[1] in FLORA:
            r, col, form = FLORA[p[1]]
            things.append((float(p[3]), form, col, float(p[2]), r * float(p[4]) * 1.12, 0, 0))
    elif p[1] not in SKIP:
        col = BUILD.get(p[1], STONE)
        if p[0] == "dot":
            form = "ball" if p[1] in ("tree", "gianttree", "palm", "hearth", "bonfire", "pool", "fountain") else "rock"
            things.append((float(p[3]) + 0.1, form, col, float(p[2]), float(p[4]) * (4.2 if p[1] == "tree" else 1.7 if p[1] == "gianttree" else 1.15), 0, 0))
        else:
            things.append((float(p[3]) + 0.1, "box", col, float(p[2]), float(p[4]), float(p[5]), float(p[6])))
things.sort(key=lambda q: q[0])
layer = Image.fromarray((np.clip(img, 0, 1) * 255).astype("u1"))
shadow = Image.new("L", (W, H), 0)
ds = ImageDraw.Draw(shadow)


def quad(x, y, yaw, w, d):
    cs, sn = np.cos(yaw), np.sin(yaw)
    return [(x + (a * cs + b * sn) * K, y + (-a * sn + b * cs) * K) for a, b in ((-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2))]


for z, form, col, x, a, b, c in things:
    px, py = (x + 1536) * K, (z + 1024) * K
    if form == "box":
        q = quad(px, py, a, max(b, 2.6), max(c, 2.6))
        ds.polygon([(u + 2.6, v + 3.2) for u, v in q], fill=170)
    else:
        r = a * K
        ds.ellipse([px - r + r * 0.45 + 0.6, py - r * 0.7 + r * 0.55 + 0.6, px + r + r * 0.45 + 0.6, py + r * 0.9 + r * 0.55 + 0.6], fill=150)
sh = np.asarray(shadow.filter(ImageFilter.GaussianBlur(1.1)), "f4") / 255
layer = Image.fromarray((np.clip(mix(np.asarray(layer, "f4") / 255, C(14, 14, 28), sh * 0.62 * ~void), 0, 1) * 255).astype("u1"))
d = ImageDraw.Draw(layer)


def tint(c, k):
    return tuple(int(max(0, min(255, v * k))) for v in c)


for z, form, col, x, a, b, c in things:
    px, py = (x + 1536) * K, (z + 1024) * K
    col = tint(col, 0.88 + rng.random() * 0.24)
    if form == "box":
        w, dp = max(b, 2.6), max(c, 2.6)
        d.polygon(quad(px, py, a, w + 1.2, dp + 1.2), fill=tint(col, 0.42))
        d.polygon(quad(px, py, a, w, dp), fill=tint(col, 0.8))
        if min(w, dp) > 6:  # скат крыши посветлее и конёк
            cs, sn = np.cos(a), np.sin(a)
            d.polygon(quad(px - sn * dp / 4 * K, py - cs * dp / 4 * K, a, w, dp / 2), fill=tint(col, 1.16))
            d.line([(px - w / 2 * cs * K, py + w / 2 * sn * K), (px + w / 2 * cs * K, py - w / 2 * sn * K)], fill=tint(col, 1.5), width=1)
    elif form == "pine":
        r = a * K
        d.polygon([(px, py - r * 1.75), (px - r * 1.05, py + r * 0.65), (px + r * 1.05, py + r * 0.65)], fill=tint(col, 0.5))
        d.polygon([(px, py - r * 1.5), (px - r * 0.85, py + r * 0.5), (px + r * 0.85, py + r * 0.5)], fill=col)
        d.polygon([(px, py - r * 1.5), (px - r * 0.85, py + r * 0.5), (px - r * 0.1, py + r * 0.5)], fill=tint(col, 1.32))
    elif form == "bare":
        r = a * K
        d.line([(px, py + r), (px, py - r)], fill=col, width=2)
        d.line([(px, py + r * 0.1), (px - r * 0.8, py - r * 0.8)], fill=col, width=1)
        d.line([(px, py - r * 0.1), (px + r * 0.8, py - r * 0.9)], fill=col, width=1)
    else:
        r = a * K
        d.ellipse([px - r - 0.8, py - r * 0.9 - 0.8, px + r + 0.8, py + r * 0.9 + 0.8], fill=tint(col, 0.46))
        if form == "ball":
            d.ellipse([px - r, py - r * 0.9, px + r, py + r * 0.9], fill=col)
            if r > 2:
                d.ellipse([px - r * 0.75, py - r * 0.75, px + r * 0.25, py + r * 0.15], fill=tint(col, 1.34))
        else:
            q = [(px + np.cos(t) * r * s, py + np.sin(t) * r * s * 0.9) for t, s in ((0.3, 1), (1.4, 0.92), (2.5, 1.02), (3.7, 0.95), (4.9, 1.0), (5.7, 0.9))]
            d.polygon(q, fill=tint(col, 0.84))
            d.polygon([q[2], q[3], q[4], (px + r * 0.05, py + r * 0.05)], fill=tint(col, 1.3))
img = np.asarray(layer, "f4") / 255
# огонь Очага и костры
glow = np.zeros((H, W), "f4")
for z, form, col, x, a, b, c in things:
    if form == "ball" and col[0] == 255:
        glow[int((z + 1024) * K), int((x + 1536) * K)] += a * 10
img = img + blur(glow, 5)[..., None] * C(255, 170, 80) * 3 + blur(glow, 26)[..., None] * C(255, 140, 60) * 26

# ---------------------------------------------------------------- отделка: бумага, края в тумане, общий тон
paper = 1 + 0.035 * noise(5, 2) + 0.05 * noise(90, 3)
img = np.clip(img, 0, 1) * paper[..., None]
grey = img @ np.array([0.3, 0.59, 0.11], "f4")
img = lin(np.repeat(grey[..., None], 3, 2), img, np.full((H, W), 0.93, "f4"))
img = np.clip(img, 0, 1) ** 1.08
r2 = ((X / W - 0.5) / 0.72) ** 2 + ((Y / H - 0.5) / 0.72) ** 2
img = img * (1 - 0.30 * np.clip(r2, 0, 1) ** 1.6)[..., None]
edge = np.minimum(np.minimum(X, W - 1 - X), np.minimum(Y, H - 1 - Y))
img = lin(np.zeros_like(img) + C(10, 12, 19), img, step(1, 30, edge + noise(40, 3) * 11))
out = Image.fromarray((np.clip(img, 0, 1) * 255).astype("u1")).resize((1024, 683), Image.LANCZOS)
out.save(OUT)

# ---------------------------------------------------------------- встроенная копия: самый высокий сорт JPEG, который влезает в LIMIT знаков
LIMIT = 150_000
AZ = [chr(c) for c in range(33, 127) if chr(c) not in '"\\']
for q in range(85, 30, -1):
    b = io.BytesIO()
    out.save(b, "JPEG", quality=q, optimize=True, subsampling=2)
    if len(b.getvalue()) * 8 / 6.5 < LIMIT:
        break
data = b.getvalue()
text, acc, bits = [], 0, 0
for v in data + b"\0\0":
    acc |= v << bits
    bits += 8
    if bits >= 13:
        p = acc & 8191
        text.append(AZ[p % 92] + AZ[p // 92])
        acc >>= 13
        bits -= 13
text = "".join(text)
COLS, ROWS = 49, 36  # точки сетки по ширине и строки по высоте
small = out.resize((COLS, ROWS), Image.BOX)
grid = "".join("%02x%02x%02x" % small.getpixel((x, y)) for y in range(ROWS) for x in range(COLS))
with open(CODE, "w") as f:
    f.write("-- Карта мира, встроенная копия. Создано tools/map_image.sh, руками не править.\n")
    f.write(f"return {{ w = {out.width}, h = {out.height}, bytes = {len(data)}, cols = {COLS}, rows = {ROWS}, grid = \"{grid}\", data = {{\n")
    for i in range(0, len(text), 6000):
        f.write('\t"' + text[i : i + 6000] + '",\n')
    f.write("} }\n")
print(f"сорт {q}, {len(data)} байт, {len(text)} знаков")
