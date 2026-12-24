// Рисует ui.json (из tools/gui.luau) в PNG: node tools/gui/render.js <рабочая папка S> <папка с ui.json> <выход.png>
const http = require('http'), fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const [S, D, OUT] = process.argv.slice(2);
const HERE = __dirname, ROOT = path.resolve(HERE, '../..');
const ui = JSON.parse(fs.readFileSync(path.join(D, 'ui.json'), 'utf8'));
const FONTS = ['rbx/content-fonts', 'fonts2/assets', 'fonts2/cloud'].map(d => path.join(S, d));
const TEX = ['rbx/content-textures2', 'rbx/content-textures3', 'rbx/extracontent-textures', 'rbx/content-avatar', 'rbx/content-models'].map(d => path.join(S, d));
const first = list => list.find(f => fs.existsSync(f) && fs.statSync(f).isFile());
const missing = new Set();
function imageFile(e) { // запись таблицы images → файл на диске
  if (e.raw) return path.join(D, e.raw);
  if (e.file) return path.resolve(ROOT, e.file);
  const u = String(e.url || '');
  let m = u.match(/^rbxasset:\/\/(.+)$/);
  if (m) { const p = m[1].replace(/^textures\//, ''); const x2 = p.replace(/(\.\w+)$/, '@2x$1'); return first(TEX.flatMap(d => [path.join(d, p), path.join(d, x2), path.join(d, m[1])])); }
  m = u.match(/^file:\/\/(.+)$/); if (m) return first([m[1], path.resolve(ROOT, m[1])]);
  m = u.match(/(\d{4,})\D*$/); if (m && !u.startsWith('rbxthumb')) return first([path.join(S, 'textures', m[1]), path.join(S, 'textures', m[1] + '.png'), path.join(S, 'images', m[1] + '.png')]);
  return null;
}
const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.png': 'image/png', '.json': 'application/json', '.svg': 'image/svg+xml' };
const PAGE = `<!doctype html><meta charset="utf-8"><style>html,body{margin:0;background:#000;overflow:hidden}canvas{display:block}</style>
<script type="importmap">{"imports":{"three":"/s/preview/node_modules/three/build/three.module.js","three/addons/":"/s/preview/node_modules/three/examples/jsm/"}}</script><script src="/gui/page.js"></script>`;
// модули сцены берём из общего просмотрщика tools/preview: разбор мешей, материалы, текстуры
function sceneModule() {
  const h = fs.readFileSync(path.join(ROOT, 'tools/preview/viewer.html'), 'utf8');
  const m = h.match(/<script type="module">([\s\S]*?)window\.renderScene\s*=/);
  return m[1].replace(/'\/(preview|meshes|textures)\//g, "'/s/$1/") + '\nexport { THREE, mesh, material, geos, key, tex };';
}
const srv = http.createServer((q, s) => {
  const u = decodeURIComponent(q.url.split('?')[0]);
  const send = (f, type) => { if (!f || !fs.existsSync(f) || !fs.statSync(f).isFile()) { s.writeHead(404); return s.end(); } s.writeHead(200, { 'content-type': type || MIME[path.extname(f)] || 'application/octet-stream' }); fs.createReadStream(f).pipe(s); };
  if (u === '/') { s.writeHead(200, { 'content-type': 'text/html' }); return s.end(PAGE); }
  if (u === '/ui.json') return send(path.join(D, 'ui.json'));
  if (u === '/scene.js') { s.writeHead(200, { 'content-type': 'text/javascript' }); return s.end(sceneModule()); }
  if (u.startsWith('/gui/')) return send(path.join(HERE, path.basename(u)));
  if (u.startsWith('/s/')) { const f = path.resolve(S, u.slice(3)); return f.startsWith(path.resolve(S)) ? send(f) : send(null); }
  if (u.startsWith('/font/')) return send(first(FONTS.map(d => path.join(d, path.basename(u)))));
  if (u === '/back') return send(first([ui.back, path.resolve(ROOT, ui.back)]), 'image/png');
  if (u === '/img') { const k = new URL(q.url, 'http://x').searchParams.get('k'); const f = imageFile(ui.images[k] || {}); if (!f && !/^rbxthumb/.test(k) && !missing.has(k)) { missing.add(k); console.log('нет картинки: ' + k); } return send(f, ui.images[k] && ui.images[k].raw ? 'application/octet-stream' : 'image/png'); }
  s.writeHead(404); s.end();
});
(async () => {
  await new Promise(r => srv.listen(0, '127.0.0.1', r));
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--font-render-hinting=none', '--disable-lcd-text', '--force-color-profile=srgb'] });
  const pg = await b.newPage({ viewport: { width: 400, height: 300 } });
  let bad = 0;
  pg.on('console', m => { const t = m.text(); if (!/GPU stall|GL Driver|Failed to load resource/.test(t)) console.log('[страница]', t.slice(0, 400)); });
  pg.on('pageerror', e => { bad = 1; console.log('[ошибка страницы]', String(e.stack || e).slice(0, 700)); });
  await pg.goto(`http://127.0.0.1:${srv.address().port}/`);
  const info = await pg.evaluate(() => window.start());
  const ext = path.extname(OUT) || '.png', base = OUT.slice(0, OUT.length - path.extname(OUT).length);
  fs.mkdirSync(path.dirname(path.resolve(OUT)), { recursive: true });
  for (let i = 0; i < ui.shots.length; i++) {
    const url = await pg.evaluate(i => window.draw(i), i);
    const f = base + (ui.shots[i].name ? '_' + ui.shots[i].name : '') + ext;
    fs.writeFileSync(f, Buffer.from(url.slice(url.indexOf(',') + 1), 'base64'));
    console.log(f + (i ? '' : '  ' + info));
  }
  await b.close(); srv.close(); process.exit(bad);
})().catch(e => { console.error(e); process.exit(1); });
