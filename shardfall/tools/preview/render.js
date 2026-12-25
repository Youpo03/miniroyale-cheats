// usage: node render.js scene.json out.png [scene2.json out2.png ...]
const http = require('http'), fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const ROOT = path.resolve(__dirname, '..');
const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.png': 'image/png', '.json': 'application/json' };
const srv = http.createServer((q, s) => {
  const f = path.join(ROOT, decodeURIComponent(q.url.split('?')[0]));
  const px = /^\/preview\/ptx\/(\w+)\.png$/.exec(q.url); // текстуры частиц: переводим из dds при первом обращении
  if (px && !fs.existsSync(f)) { const d = path.join(ROOT, 'rbx/content-textures2/particles', px[1] + '.dds'); fs.mkdirSync(path.dirname(f), { recursive: true }); if (fs.existsSync(d)) require('child_process').spawnSync('convert', [d + '[0]', 'PNG32:' + f]); }
  if (!f.startsWith(ROOT) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { s.writeHead(404); return s.end(); }
  s.writeHead(200, { 'content-type': MIME[path.extname(f)] || (f.includes('/textures/') ? 'image/png' : 'application/octet-stream') }); fs.createReadStream(f).pipe(s);
});
(async () => {
  await new Promise(r => srv.listen(0, '127.0.0.1', r)); const port = srv.address().port;
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const jobs = process.argv.slice(2); const pairs = []; for (let i = 0; i < jobs.length; i += 2) pairs.push([jobs[i], jobs[i + 1]]);
  await Promise.all(pairs.map(async ([inp, out]) => {
    const S = JSON.parse(fs.readFileSync(inp, 'utf8')); const pg = await b.newPage({ viewport: { width: S.w || 1280, height: S.h || 720 }, deviceScaleFactor: S.dpr || 1 });
    pg.on('console', m => { const t = m.text(); if (!/GPU stall|GL Driver/.test(t)) console.log('[page]', t.slice(0, 300)); }); pg.on('pageerror', e => console.log('[err]', String(e).slice(0, 500)));
    await pg.goto(`http://127.0.0.1:${port}/preview/viewer.html`); await pg.waitForFunction('window.ready', { timeout: 20000 });
    const info = await pg.evaluate(s => window.renderScene(s), S); await pg.screenshot({ path: out, timeout: 60000 }); console.log(path.basename(out), JSON.stringify(info)); await pg.close();
  }));
  await b.close(); srv.close();
})().catch(e => { console.error(e); process.exit(1); });
