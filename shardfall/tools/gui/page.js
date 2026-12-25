// Рисование дерева GUI на Canvas 2D так, как это делает Roblox. Координаты уже посчитаны раскладкой (tools/sim/layout.luau), здесь только краски.
let ui, Z = 1;
const IM = new Map(), VP = [];
const mk = (w, h) => { const c = document.createElement('canvas'); c.width = Math.max(1, Math.ceil(w)); c.height = Math.max(1, Math.ceil(h)); return c; };
const css = (c, a) => `rgba(${c[0]},${c[1]},${c[2]},${a})`;
const T0 = performance.now();
const list = x => Array.isArray(x) ? x : Object.values(x || {}); // пустая таблица Lua приходит как {}

// ---------------------------------------------------------------- загрузка
async function start() {
  ui = await (await fetch('/ui.json')).json(); Z = ui.zoom || 1;
  ui.scenes = list(ui.scenes);
  await Promise.all(Object.entries(ui.fonts || {}).map(async ([key, file]) => {
    try { const f = new FontFace('F' + key.replace(/\W/g, '_'), `url(/font/${encodeURIComponent(file)})`); await f.load(); document.fonts.add(f); } catch (e) { console.log('нет шрифта ' + file); }
  }));
  await Promise.all(Object.entries(ui.images || {}).map(async ([k, e]) => {
    const url = '/img?k=' + encodeURIComponent(k);
    try {
      if (e.raw) { const b = await (await fetch(url)).arrayBuffer(); const c = mk(e.w, e.h); c.getContext('2d').putImageData(new ImageData(new Uint8ClampedArray(b), e.w, e.h), 0, 0); IM.set(k, { i: c, w: e.w, h: e.h }); return; }
      if (k.startsWith('rbxthumb')) { IM.set(k, thumb(k)); return; }
      const im = new Image(); im.src = url; await im.decode(); let w = im.naturalWidth, h = im.naturalHeight; const x2 = /@2x/.test(e.url || ''); IM.set(k, { i: im, w: x2 ? w / 2 : w, h: x2 ? h / 2 : h, k: x2 ? 2 : 1 });
    } catch (x) { IM.set(k, null); }
  }));
  if (ui.back) { const im = new Image(); im.src = '/back'; try { await im.decode(); ui.backImg = im; } catch (e) { console.log('нет фоновой картинки ' + ui.back); } }
  if (ui.scenes.length) { const m = await import('/gui/scenes.js'); await m.render(ui.scenes, VP, Z, mk); }
  return `${ui.w}×${ui.h}, картинок ${IM.size}, 3D ${VP.length}, подготовка ${((performance.now() - T0) / 1000).toFixed(1)} с`;
}
function thumb() { // портрет игрока: силуэт
  const c = mk(150, 150), x = c.getContext('2d'); x.fillStyle = '#6b7484'; x.beginPath(); x.arc(75, 58, 30, 0, 7); x.fill(); x.beginPath(); x.ellipse(75, 140, 52, 46, 0, 0, 7); x.fill(); return { i: c, w: 150, h: 150 };
}

// ---------------------------------------------------------------- краски
const lerp = (L, t, n) => { // значение последовательности в момент t
  if (t <= L[0][0]) return L[0].slice(1); for (let i = 1; i < L.length; i++) if (t <= L[i][0]) { const a = L[i - 1], b = L[i], k = b[0] > a[0] ? (t - a[0]) / (b[0] - a[0]) : 1; return a.slice(1).map((v, j) => v + (b[j + 1] - v) * k); } return L[L.length - 1].slice(1);
};
// заливка: цвет элемента, умноженный на UIGradient; mode 'a' — только прозрачность, 'c' — только цвет
function paint(ctx, c, a, g, x, y, w, h, mode) {
  if (!g) return css(c, a);
  const eps = 1e-6, ts = [...new Set([...g.c.map(k => k[0]), ...g.a.map(k => k[0])])].sort((p, q) => p - q);
  const at = t => { const q = lerp(g.c, t), o = lerp(g.a, t)[0]; return mode === 'a' ? css([0, 0, 0], o) : css(q.map((v, i) => Math.round(v * c[i] / 255)), mode === 'c' ? 1 : a * o); };
  const cx = x + w / 2 + g.x * w, cy = y + h / 2 + g.y * h, s = Math.max(.001, g.s || 1), r = g.r * Math.PI / 180;
  let G, n = 1, lo = 0; const tile = g.m !== 'Clamp' && s < 1;
  if (g.t === 'Radial' || g.t === 'Elliptical') {
    const R = (w + h) / 4 * s; if (tile) n = Math.ceil(Math.hypot(w, h) / R);
    G = ctx.createRadialGradient(cx, cy, 0, cx, cy, R * n);
  } else if (g.t === 'Conical') G = ctx.createConicGradient(r, cx, cy);
  else {
    const dx = Math.cos(r), dy = Math.sin(r), len = (Math.abs(w * dx) + Math.abs(h * dy)) * s;
    if (tile) { const m = Math.ceil(.5 / s + .5); lo = -m; n = 2 * m + 1; }
    const p0 = lo === 0 ? -.5 : lo - .5; G = ctx.createLinearGradient(cx + dx * len * p0, cy + dy * len * p0, cx + dx * len * (p0 + n), cy + dy * len * (p0 + n));
  }
  for (let i = 0; i < n; i++) { const rev = g.m === 'Mirror' && ((i + lo) % 2 + 2) % 2 === 1; for (const t of (rev ? ts.slice().reverse() : ts)) G.addColorStop(Math.min(1, Math.max(0, (i + (rev ? 1 - t : t)) / n)), at(t)); }
  return G;
}
const rr = (ctx, x, y, w, h, o) => { if (o && (o[0] || o[1] || o[2] || o[3])) { const m = Math.max(0, Math.min(w, h) / 2); ctx.roundRect(x, y, w, h, o.map(v => Math.max(0, Math.min(v, m)))); } else ctx.rect(x, y, w, h); };
let turned = 0;
const R = v => turned ? v : Math.round(v);
const box = q => { const x = R(q.x), y = R(q.y); return [x, y, R(q.x + q.w) - x, R(q.y + q.h) - y]; };
// временный холст под область x, y, w, h; f рисует в тех же координатах
function layer(x, y, w, h, f) {
  const x0 = Math.floor(x), y0 = Math.floor(y), c = mk((Math.ceil(x + w) - x0) * Z, (Math.ceil(y + h) - y0) * Z), k = c.getContext('2d');
  k.imageSmoothingQuality = 'high'; k.setTransform(Z, 0, 0, Z, -x0 * Z, -y0 * Z); f(k); return { c, x: x0, y: y0, w: c.width / Z, h: c.height / Z };
}
const put = (ctx, l, a) => { const o = ctx.globalAlpha; ctx.globalAlpha = o * (a ?? 1); ctx.drawImage(l.c, l.x, l.y, l.w, l.h); ctx.globalAlpha = o; };

// ---------------------------------------------------------------- тени
function shadows(ctx, q, B, inset) {
  for (const s of q.sh || []) {
    if (!!s.i !== inset || (s.m === 'Text')) continue;
    const [x, y, w, h] = B, sd = s.b / 2;
    if (!inset) {
      const X = x + s.x - s.sx, Y = y + s.y - s.sy, W = w + 2 * s.sx, H = h + 2 * s.sy; if (W <= 0 || H <= 0) continue;
      const o = (q.o || [0, 0, 0, 0]).map(v => v > 0 ? Math.max(0, v + Math.min(s.sx, s.sy)) : 0), m = s.b * 1.6 + 2;
      const l = layer(X - m, Y - m, W + 2 * m, H + 2 * m, k => { if (sd > .1) k.filter = `blur(${sd * Z}px)`; k.fillStyle = paint(k, s.c, 1, s.g, X, Y, W, H); k.beginPath(); rr(k, X, Y, W, H, o); k.fill(); });
      ctx.save();
      if (!s.bp) { ctx.beginPath(); ctx.rect(l.x, l.y, l.w, l.h); rr(ctx, x, y, w, h, q.o); ctx.clip('evenodd'); }
      put(ctx, l, s.a); ctx.restore();
    } else {
      const X = x + s.x + s.sx, Y = y + s.y + s.sy, W = w - 2 * s.sx, H = h - 2 * s.sy, m = s.b * 2 + 4 + Math.abs(s.x) + Math.abs(s.y);
      const l = layer(x, y, w, h, k => { if (sd > .1) k.filter = `blur(${sd * Z}px)`; k.fillStyle = css(s.c, 1); k.beginPath(); k.rect(x - m, y - m, w + 2 * m, h + 2 * m); if (W > 0 && H > 0) rr(k, X, Y, W, H, q.o); k.fill('evenodd'); });
      ctx.save(); ctx.beginPath(); rr(ctx, x, y, w, h, q.o); ctx.clip(); put(ctx, l, s.a); ctx.restore();
    }
  }
}

// ---------------------------------------------------------------- обводка рамки
function ring(ctx, x, y, w, h, o, a, b, j) { // кольцо от отступа a до b наружу от края
  ctx.beginPath();
  const grow = (d, sharp) => { const X = x - d, Y = y - d, W = w + 2 * d, H = h + 2 * d; if (W <= 0 || H <= 0) return;
    const e = (o || [0, 0, 0, 0]).map(v => v > 0 ? Math.max(0, v + d) : (sharp && j === 'Round' ? Math.max(0, d) : 0));
    if (sharp && j === 'Bevel' && !(o && o.some(v => v > 0)) && d > 0) { ctx.moveTo(X + d, Y); ctx.lineTo(X + W - d, Y); ctx.lineTo(X + W, Y + d); ctx.lineTo(X + W, Y + H - d); ctx.lineTo(X + W - d, Y + H); ctx.lineTo(X + d, Y + H); ctx.lineTo(X, Y + H - d); ctx.lineTo(X, Y + d); ctx.closePath(); return; }
    rr(ctx, X, Y, W, H, e); };
  grow(b, true); grow(a, false); ctx.fill('evenodd');
}
function strokes(ctx, q, B) {
  for (const s of q.st || []) {
    const t = turned ? s.t : Math.max(1, Math.round(s.t)); // без поворота толщина ложится на целые пиксели
    const k = s.t < 1 && !turned ? s.t : 1; // тоньше пикселя — бледнее
    const a = s.o + (s.p === 'Outer' ? 0 : s.p === 'Center' ? -t / 2 : -t);
    ctx.fillStyle = paint(ctx, s.c, s.a * k, s.g, B[0] - a - t, B[1] - a - t, B[2] + 2 * (a + t), B[3] + 2 * (a + t)); ring(ctx, ...B, q.o, a, a + t, s.j);
  }
}

// ---------------------------------------------------------------- картинки
const tints = new Map();
function tinted(im, key, r, c) { // кусок картинки, умноженный на цвет
  if (c[0] === 255 && c[1] === 255 && c[2] === 255) return { i: im.i, r: [r[0] * (im.k || 1), r[1] * (im.k || 1), r[2] * (im.k || 1), r[3] * (im.k || 1)] };
  const id = key + '|' + r + '|' + c; let t = tints.get(id);
  if (!t) { const m = im.k || 1, w = r[2] * m, h = r[3] * m; const cv = mk(w, h), k = cv.getContext('2d'); k.drawImage(im.i, r[0] * m, r[1] * m, w, h, 0, 0, w, h); k.globalCompositeOperation = 'multiply'; k.fillStyle = css(c, 1); k.fillRect(0, 0, w, h); k.globalCompositeOperation = 'destination-in'; k.drawImage(im.i, r[0] * m, r[1] * m, w, h, 0, 0, w, h); t = { i: cv, r: [0, 0, w, h] }; tints.set(id, t); }
  return t;
}
function place(ctx, i, im, x, y, w, h, c) {
  const full = i.r || [0, 0, im.w, im.h], [rx, ry, rw, rh] = full, t = tinted(im, i.s, full, c), f = t.r[2] / rw;
  const dr = (sx, sy, sw, sh, dx, dy, dw, dh) => { if (sw > 0 && sh > 0 && dw > 0 && dh > 0) ctx.drawImage(t.i, t.r[0] + sx * f, t.r[1] + sy * f, sw * f, sh * f, dx, dy, dw, dh); };
  ctx.imageSmoothingEnabled = !i.px; ctx.imageSmoothingQuality = 'high';
  if (i.m === 'Fit') { const k = Math.min(w / rw, h / rh), W = rw * k, H = rh * k; dr(0, 0, rw, rh, x + (w - W) / 2, y + (h - H) / 2, W, H); }
  else if (i.m === 'Crop') { const k = Math.max(w / rw, h / rh), sw = w / k, sh = h / k; dr((rw - sw) / 2, (rh - sh) / 2, sw, sh, x, y, w, h); }
  else if (i.m === 'Slice') {
    const [a, b, c1, d] = i.sl, s = i.ss; let l = a * s, u = b * s, r = (rw - c1) * s, o = (rh - d) * s; const kx = Math.min(1, w / Math.max(1e-6, l + r)), ky = Math.min(1, h / Math.max(1e-6, u + o)); l *= kx; r *= kx; u *= ky; o *= ky;
    const X = [x, R(x + l), R(x + w - r), x + w], Y = [y, R(y + u), R(y + h - o), y + h], SX = [0, a, c1, rw], SY = [0, b, d, rh];
    for (let m = 0; m < 3; m++) for (let n = 0; n < 3; n++) dr(SX[m], SY[n], SX[m + 1] - SX[m], SY[n + 1] - SY[n], X[m], Y[n], X[m + 1] - X[m], Y[n + 1] - Y[n]);
  } else if (i.m === 'Tile') { const [tw, th] = i.t; if (tw > .5 && th > .5) { ctx.save(); ctx.beginPath(); ctx.rect(x, y, w, h); ctx.clip(); for (let Y = 0; Y < h; Y += th) for (let X = 0; X < w; X += tw) dr(0, 0, rw, rh, x + X, y + Y, tw, th); ctx.restore(); } }
  else dr(0, 0, rw, rh, x, y, w, h);
  ctx.imageSmoothingEnabled = true;
}
function image(ctx, q, B, draw, a, g) {
  const [x, y, w, h] = B; if (w <= 0 || h <= 0) return;
  ctx.save(); if (q.o) { ctx.beginPath(); rr(ctx, x, y, w, h, q.o); ctx.clip(); }
  if (g) {
    const l = layer(x, y, w, h, k => draw(k)), k = l.c.getContext('2d'), src = mk(l.c.width, l.c.height); src.getContext('2d').drawImage(l.c, 0, 0);
    k.globalCompositeOperation = 'multiply'; k.fillStyle = paint(k, [255, 255, 255], 1, g, x, y, w, h, 'c'); k.fillRect(x - 1, y - 1, w + 2, h + 2);
    k.globalCompositeOperation = 'destination-in'; k.fillStyle = paint(k, [0, 0, 0], 1, g, x, y, w, h, 'a'); k.fillRect(x - 1, y - 1, w + 2, h + 2);
    k.setTransform(1, 0, 0, 1, 0, 0); k.drawImage(src, 0, 0); put(ctx, l, a);
  } else { ctx.globalAlpha *= a; draw(ctx); }
  ctx.restore();
}

// ---------------------------------------------------------------- текст
const JOIN = { Round: 'round', Bevel: 'bevel', Miter: 'miter', round: 'round', bevel: 'bevel', miter: 'miter' };
function text(ctx, q, B) {
  const t = q.tx; if (!t.l || !t.l.length) return; const X0 = q.x, Y0 = q.y;
  const each = (k, f) => { k.fontKerning = 'none'; k.textBaseline = 'alphabetic'; for (const ln of t.l) { const y = R(Y0 + ln.y); for (const e of ln.r || []) { k.font = `${e.e}px F${e.f.replace(/\W/g, '_')}`; let x = R(X0 + e.x); f(e, x, y, ln, k); } } };
  const glyphs = (e, x, f) => { for (let i = 0; i < e.s.length; i++) { if (e.s[i] !== ' ') f(e.s[i], x); x += e.w[i]; } return x; };
  let x1 = 1e9, y1 = 1e9, x2 = -1e9, y2 = -1e9; for (const ln of t.l) for (const e of ln.r || []) { const w = e.w.reduce((p, v) => p + v, 0); x1 = Math.min(x1, X0 + e.x); x2 = Math.max(x2, X0 + e.x + w); y1 = Math.min(y1, Y0 + ln.t); y2 = Math.max(y2, Y0 + ln.t + ln.h); }
  if (x2 < x1) return;
  const outline = (test, s, dy = 0, blur = 0, dx = 0) => { // обводка всех букв одним слоем, чтобы прозрачность не складывалась на стыках
    const m = s.t * 2 + 4 + blur * 3; const l = layer(x1 - m + dx, y1 - m + dy, x2 - x1 + 2 * m, y2 - y1 + 2 * m, k => { if (blur) k.filter = `blur(${blur * Z}px)`; const st = paint(k, s.c, 1, s.g, ...B); k.strokeStyle = st; k.fillStyle = st; k.lineJoin = JOIN[s.j] || 'round'; k.miterLimit = 4; k.lineWidth = s.t * 2; each(k, (e, x, y) => { if (test(e)) glyphs(e, x + dx, (c, gx) => { if (s.t > 0) k.strokeText(c, gx, y + dy); if (blur || !s.t) k.fillText(c, gx, y + dy); }); }); }); put(ctx, l, s.a);
  };
  for (const s of q.sh || []) if (s.m === 'Text') outline(() => true, { t: 0, c: s.c, a: s.a, g: s.g }, s.y, s.b / 2, s.x);
  for (const s of t.st || []) outline(e => !e.k, s);
  const own = new Map(); for (const ln of t.l) for (const e of ln.r || []) if (e.k) own.set(JSON.stringify(e.k), e.k);
  for (const [id, s] of own) outline(e => e.k && JSON.stringify(e.k) === id, s);
  if (t.sa) each(ctx, (e, x, y) => { ctx.fillStyle = css(t.sc, t.sa * .55); for (const [i, j] of [[-1, -1], [1, -1], [-1, 1], [1, 1]]) glyphs(e, x + i * t.sw, (c, gx) => ctx.fillText(c, gx, y + j * t.sw)); });
  if (t.a <= 0) return;
  const fills = new Map();
  each(ctx, (e, x, y, ln) => {
    const c = e.c || t.c, a = t.a * (e.a ?? 1), id = c + '|' + a; let f = fills.get(id); if (!f) { f = paint(ctx, c, a, q.g, ...B); fills.set(id, f); }
    const w = e.w.reduce((p, v) => p + v, 0);
    if (e.m) { ctx.fillStyle = css(e.m[0], e.m[1] * t.a); ctx.fillRect(x, R(Y0 + ln.t), w, ln.h); }
    ctx.fillStyle = f; glyphs(e, x, (g, gx) => ctx.fillText(g, gx, y));
    const th = Math.max(1, Math.round(e.e / 15)); if (e.u) ctx.fillRect(x, y + Math.max(1, Math.round(e.e * .1)), w, th); if (e.d) ctx.fillRect(x, y - Math.round(e.e * .3), w, th);
  });
}

// ---------------------------------------------------------------- линии Path2D
function paths(ctx, q, B) {
  for (const p of q.pa || []) {
    ctx.beginPath(); let last = null; for (const s of p.s) { const X = q.x, Y = q.y; if (!last || last[0] !== s[0] || last[1] !== s[1]) ctx.moveTo(X + s[0], Y + s[1]); ctx.bezierCurveTo(X + s[2], Y + s[3], X + s[4], Y + s[5], X + s[6], Y + s[7]); last = [s[6], s[7]]; }
    if (p.z) ctx.closePath(); ctx.lineWidth = p.t; ctx.lineCap = 'butt'; ctx.lineJoin = 'round'; ctx.strokeStyle = paint(ctx, p.c, p.a, p.g, ...B); ctx.stroke();
  }
}
function bars(ctx, sb) {
  const im = sb.i.map(k => IM.get(k));
  for (const [x, y, w, h, vert] of sb.b) {
    ctx.save(); ctx.globalAlpha *= sb.a; const X = R(x), Y = R(y), W = R(x + w) - X, H = R(y + h) - Y;
    if (!im[0] || !im[1] || !im[2]) { ctx.fillStyle = css(sb.c, 1); ctx.fillRect(X, Y, W, H); ctx.restore(); continue; }
    const seg = (i, dx, dy, dw, dh) => { const m = im[i]; if (dw > 0 && dh > 0) place(ctx, { s: sb.i[i], m: 'Stretch' }, m, dx, dy, dw, dh, sb.c); };
    if (!vert) { ctx.translate(X, Y + H); ctx.rotate(-Math.PI / 2); ctx.translate(-X, -Y); } // горизонтальная полоса — те же картинки, повёрнутые
    const w1 = vert ? W : H, h1 = vert ? H : W, cap = Math.min(w1, h1 / 2); seg(0, X, Y, w1, cap); seg(1, X, Y + cap, w1, h1 - 2 * cap); seg(2, X, Y + h1 - cap, w1, cap); ctx.restore();
  }
}

// ---------------------------------------------------------------- элемент
function node(ctx, q) {
  ctx.save(); const was = turned;
  if (q.r) { turned = 1; const cx = q.x + q.w / 2, cy = q.y + q.h / 2; ctx.translate(cx, cy); ctx.rotate(q.r * Math.PI / 180); ctx.translate(-cx, -cy); }
  const B = box(q);
  if (q.cg) group(ctx, q, B); else { shadows(ctx, q, B, false); self(ctx, q, B); strokes(ctx, q, B); kids(ctx, q, B); }
  turned = was; ctx.restore();
}
function self(ctx, q, B) {
  const [x, y, w, h] = B;
  if (q.bd) { const [t, c, m] = q.bd; ctx.fillStyle = css(c, q.a); ring(ctx, x, y, w, h, null, m === 'Outline' ? 0 : m === 'Middle' ? -t / 2 : -t, m === 'Outline' ? t : m === 'Middle' ? t / 2 : 0, 'Miter'); }
  if (q.b && w > 0 && h > 0) { ctx.fillStyle = paint(ctx, q.b, q.a, q.cg ? null : q.g, x, y, w, h); ctx.beginPath(); rr(ctx, x, y, w, h, q.o); ctx.fill(); }
  shadows(ctx, q, B, true);
  if (q.i) { const im = IM.get(q.i.s); if (im) image(ctx, q, B, k => place(k, q.i, im, x, y, w, h, q.i.c), q.i.a, q.g); }
  if (q.v) { const v = VP[q.v - 1]; if (v) image(ctx, q, B, k => { const s = '@v' + q.v; place(k, { s, m: 'Stretch' }, { i: v, w: v.width, h: v.height }, x, y, w, h, q.vc); }, q.va, null); }
  if (q.tx) text(ctx, q, B);
}
function kids(ctx, q, B) {
  if (q.k || q.pa) {
    const cut = q.c && !turned; // повёрнутый контейнер детей не обрезает
    if (cut) { ctx.save(); ctx.beginPath(); ctx.rect(...B); ctx.clip(); }
    paths(ctx, q, B); for (const c of q.k || []) node(ctx, c);
    if (cut) ctx.restore();
  }
  if (q.sb) bars(ctx, q.sb);
}
function group(ctx, q, B) { // CanvasGroup: содержимое на отдельном холсте, затем цвет, градиент, углы и прозрачность группы
  const [x, y, w, h] = B, [a, c] = q.cg; if (w <= 0 || h <= 0) return; const was = turned; turned = 0;
  ctx.save(); ctx.globalAlpha *= a; turned = was; shadows(ctx, q, B, false); turned = 0;
  const l = layer(x, y, w, h, k => { self(k, q, B); if (q.k || q.pa) { paths(k, q, B); for (const e of q.k || []) node(k, e); } }), k = l.c.getContext('2d');
  const white = c[0] === 255 && c[1] === 255 && c[2] === 255;
  if (!white || q.g) { const src = mk(l.c.width, l.c.height); src.getContext('2d').drawImage(l.c, 0, 0); k.globalCompositeOperation = 'multiply'; k.fillStyle = paint(k, c, 1, q.g, x, y, w, h, 'c'); k.fillRect(x - 1, y - 1, w + 2, h + 2); k.globalCompositeOperation = 'destination-in'; k.save(); k.setTransform(1, 0, 0, 1, 0, 0); k.drawImage(src, 0, 0); k.restore(); if (q.g) { k.fillStyle = paint(k, [0, 0, 0], 1, q.g, x, y, w, h, 'a'); k.fillRect(x - 1, y - 1, w + 2, h + 2); } }
  if (q.o) { k.globalCompositeOperation = 'destination-in'; k.fillStyle = '#000'; k.beginPath(); rr(k, x, y, w, h, q.o); k.fill(); }
  put(ctx, l); turned = was; strokes(ctx, q, B); ctx.restore();
}

// ---------------------------------------------------------------- кадр
function draw(i) {
  const c = mk(ui.w * Z, ui.h * Z), ctx = c.getContext('2d'); ctx.imageSmoothingQuality = 'high';
  if (ui.backImg) { const m = ui.backImg, k = Math.max(c.width / m.naturalWidth, c.height / m.naturalHeight), w = m.naturalWidth * k, h = m.naturalHeight * k; ctx.drawImage(m, (c.width - w) / 2, (c.height - h) / 2, w, h); }
  else { const g = ctx.createLinearGradient(0, 0, 0, c.height); if (ui.bg) { ctx.fillStyle = '#' + String(ui.bg).replace('#', ''); } else { g.addColorStop(0, '#5d7f9c'); g.addColorStop(1, '#4b6350'); ctx.fillStyle = g; } ctx.fillRect(0, 0, c.width, c.height); }
  ctx.setTransform(Z, 0, 0, Z, 0, 0);
  for (const s of list(ui.shots[i].screens)) { ctx.save(); if (s.c) { ctx.beginPath(); ctx.rect(...s.c); ctx.clip(); } for (const q of list(s.k)) node(ctx, q); ctx.restore(); }
  if (ui.crop) { const [x, y, w, h] = ui.crop.map(v => v * Z), o = mk(w, h); o.getContext('2d').drawImage(c, x, y, w, h, 0, 0, w, h); return o.toDataURL('image/png'); }
  return c.toDataURL('image/png');
}
window.start = start; window.draw = draw;
