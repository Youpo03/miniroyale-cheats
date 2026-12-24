// ViewportFrame → картинки с прозрачным фоном: все сцены по очереди в одном контексте WebGL. Меши, материалы и текстуры — из tools/preview/viewer.html.
import { THREE, mesh, material, geos, key } from '/scene.js';
export async function render(list, out, Z, mk) {
  const r = new THREE.WebGLRenderer({ antialias: true, alpha: true, preserveDrawingBuffer: true }); r.setClearColor(0, 0); r.toneMapping = THREE.NoToneMapping; r.outputColorSpace = THREE.SRGBColorSpace;
  const col = a => new THREE.Color().setRGB(a[0] / 255, a[1] / 255, a[2] / 255, THREE.SRGBColorSpace), col1 = a => new THREE.Color().setRGB(a[0], a[1], a[2], THREE.SRGBColorSpace);
  const mats = new Map(), M = new THREE.Matrix4(), Sm = new THREE.Matrix4();
  const mat = async p => { const k = key(p); if (!mats.has(k)) { const m = await material(p); m.metalness = Math.min(m.metalness, .2); m.roughness = Math.max(m.roughness, .45); if (p.mat === 'Neon') m.emissiveIntensity = 1; mats.set(k, m); } return mats.get(k); };
  const order = list.map((s, i) => i).sort((a, b) => list[a].w - list[b].w || list[a].h - list[b].h); let W = 0, H = 0;
  for (const i of order) {
    const s = list[i], w = Math.min(2048, Math.ceil(s.w * Z)), h = Math.min(2048, Math.ceil(s.h * Z)); if (w !== W || h !== H) { r.setSize(w, h, false); W = w; H = h; }
    const sc = new THREE.Scene(), groups = new Map(), mine = [];
    for (const p of s.parts) { if ((p.tr || 0) >= .99) continue; const k = key(p); (groups.get(k) || groups.set(k, []).get(k)).push(p); }
    for (const g of groups.values()) {
      const p0 = g[0], geo = p0.mesh ? await mesh(p0.mesh) : geos[p0.shape || 'Block']; if (!geo) continue;
      const im = new THREE.InstancedMesh(geo, await mat(p0), g.length); im.frustumCulled = false; mine.push(im); sc.add(im);
      g.forEach((p, j) => { const c = p.cf; M.set(c[3], c[4], c[5], c[0], c[6], c[7], c[8], c[1], c[9], c[10], c[11], c[2], 0, 0, 0, 1); Sm.makeScale(...p.size); M.multiply(Sm); im.setMatrixAt(j, M); im.setColorAt(j, col1(p.mesh && p.tex ? (p.tint || [1, 1, 1]) : p.color)); });
    }
    sc.add(new THREE.AmbientLight(col(s.amb), Math.PI)); const d = new THREE.DirectionalLight(col(s.light), Math.PI); d.position.set(-s.dir[0], -s.dir[1], -s.dir[2]).normalize().multiplyScalar(100); sc.add(d); sc.add(d.target);
    const cam = new THREE.PerspectiveCamera(s.fov, w / h, .05, 5000), c = s.cam; M.set(c[3], c[4], c[5], c[0], c[6], c[7], c[8], c[1], c[9], c[10], c[11], c[2], 0, 0, 0, 1); cam.matrixAutoUpdate = false; cam.matrix.copy(M); cam.matrixWorld.copy(M); cam.matrixWorldInverse.copy(M).invert(); cam.matrixWorldAutoUpdate = false;
    r.render(sc, cam); const o = mk(w, h); o.getContext('2d').drawImage(r.domElement, 0, 0); out[i] = o; for (const m of mine) m.dispose();
  }
}
