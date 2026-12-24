// Сборка значков одной командой (из папки shardfall):  node tools/icons/build.js [--sheet картинка.png]
// Пишет assets/icons/icons_N.png (атлас 1024×1024, ячейка 64), src/client/UI/IconData/*.luau и docs/CREDITS_ICONS.md.
// Нужны lune, npm-пакеты @resvg/resvg-js и @iconify-json/game-icons (папка с node_modules — в ICONS_MODULES или $S/icons).
// Занятые ячейки не сдвигаются (tools/icons/cells.json), новые дописываются в конец.
const fs = require('fs'), path = require('path'), zlib = require('zlib'), cp = require('child_process')
const ROOT = path.resolve(__dirname, '../..')
const MOD = process.env.ICONS_MODULES || path.join(process.env.S || '.', 'icons')
const dep = n => require(require.resolve(n, { paths: [MOD, ROOT] }))
const { Resvg } = dep('@resvg/resvg-js')
const GI = dep('@iconify-json/game-icons/icons.json')
const L = require('./list.js')
const CELL = 64, COLS = 16, PER = COLS * COLS, PAD = 4, SIZE = CELL * COLS
const rel = (...a) => path.join(ROOT, ...a)

// ---------------------------------------------------------------- рисунок → картинка ячейки (только прозрачность)
function body(art) {
	if (art.startsWith('@')) {
		const own = L.OWN[art.slice(1)]
		if (own === undefined) return null
		return own.replace(/\{\{([^|}]+)\|([\d.]+)\|([\d.]+)\|([\d.]+)\}\}/g, (_, n, x, y, k) => `<g transform="translate(${x} ${y}) scale(${k}) translate(-256 -256)">${body(n)}</g>`)
	}
	let name = art
	while (!GI.icons[name] && GI.aliases?.[name]) name = GI.aliases[name].parent
	const ic = GI.icons[name]
	if (!ic) return null
	const b = L.BOLD[art]
	return b ? `<g stroke="currentColor" stroke-width="${b}" stroke-linejoin="round">${ic.body}</g>` : ic.body
}
const render = (inner, vb, px) => new Resvg(`<svg xmlns="http://www.w3.org/2000/svg" width="${px}" height="${px}" viewBox="${vb}" color="#fff">${inner}</svg>`, { font: { loadSystemFonts: false } }).render().pixels
function cell(art) {
	const inner = body(art)
	const k = CELL / (CELL - 2 * PAD)
	let cx = 256, cy = 256, side = 512
	if (!(art.startsWith('@') && L.RAW.has(art.slice(1)))) {
		// границы рисунка по непрозрачным точкам — все значки получают одинаковые поля
		const N = 576, px = render(inner, '-32 -32 576 576', N)
		let x0 = N, y0 = N, x1 = -1, y1 = -1
		for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) if (px[(y * N + x) * 4 + 3] > 24) { x0 = Math.min(x0, x); x1 = Math.max(x1, x + 1); y0 = Math.min(y0, y); y1 = Math.max(y1, y + 1) }
		if (x1 < 0) throw new Error('пустой рисунок ' + art)
		cx = (x0 + x1) / 2 - 32; cy = (y0 + y1) / 2 - 32; side = Math.max(x1 - x0, y1 - y0)
	}
	const s = side * k
	const px = render(inner, `${cx - s / 2} ${cy - s / 2} ${s} ${s}`, CELL)
	const a = Buffer.alloc(CELL * CELL)
	for (let i = 0; i < a.length; i++) a[i] = px[i * 4 + 3]
	return a
}

// ---------------------------------------------------------------- PNG (белый + прозрачность)
const CRC = new Int32Array(256).map((_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1; return n })
function chunk(type, data) {
	const t = Buffer.concat([Buffer.from(type), data])
	let c = -1
	for (const b of t) c = CRC[(c ^ b) & 255] ^ (c >>> 8)
	const out = Buffer.alloc(8 + t.length)
	out.writeUInt32BE(data.length); t.copy(out, 4); out.writeUInt32BE((c ^ -1) >>> 0, 4 + t.length)
	return out
}
function png(alpha) {
	const raw = Buffer.alloc((SIZE * 4 + 1) * SIZE, 255)
	for (let y = 0; y < SIZE; y++) {
		const o = y * (SIZE * 4 + 1)
		raw[o] = 0
		for (let x = 0; x < SIZE; x++) raw[o + 4 + x * 4] = alpha[y * SIZE + x]
	}
	const h = Buffer.alloc(13)
	h.writeUInt32BE(SIZE, 0); h.writeUInt32BE(SIZE, 4); h[8] = 8; h[9] = 6
	return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', h), chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))])
}

// ---------------------------------------------------------------- 4 бита + повторы → печатные знаки (без " и \)
const ABC = []
for (let c = 33; c < 127; c++) if (c !== 34 && c !== 92) ABC.push(String.fromCharCode(c))
function encode(a) {
	let s = ''
	for (let i = 0; i < a.length;) {
		const v = Math.round(a[i] / 17)
		let n = 1
		if (v === 0 || v === 15) while (n < 39 && i + n < a.length && Math.round(a[i + n] / 17) === v) n++
		s += n === 1 ? ABC[v] : ABC[(v ? 54 : 16) + n - 2]
		i += n
	}
	return s
}

// ---------------------------------------------------------------- имена
const scan = cp.execFileSync('lune', ['run', 'tools/icons/scan'], { cwd: ROOT, encoding: 'utf8', input: '', env: { ...process.env, PATH: `${process.env.PATH}:${process.env.HOME}/.cargo/bin` } })
const data = [], extra = { stat: [], region: [], kind: [] }
for (const line of scan.split('\n')) {
	const [n, w] = line.split('\t')
	if (!w) continue
	if (n[0] === '@') extra[n.slice(1)].push(w)
	else data.push([n, w.split(' ')])
}
const names = new Map(), ui = [], errors = []
const put = (name, art) => { if (body(art) === null) errors.push(`${name}: нет рисунка ${art}`); else names.set(name, art) }
for (const [n, where] of data) {
	put(n, L.FIX[n] || n)
	for (const w of where) {
		const m = w.match(/^(classes|ascendancies)\.(\w+)/)
		if (m) put((m[1] === 'classes' ? 'class_' : 'asc_') + m[2], L.FIX[n] || n)
	}
}
const fromData = new Set(data.map(d => d[0]))
for (const g in L.NAMES) for (const [n, art] of Object.entries(L.NAMES[g])) {
	if (fromData.has(n)) continue // имя из данных важнее
	put(n, art); ui.push(n)
}
for (const id of extra.stat) { const art = L.statArt(id); if (art) put('stat_' + id, art); else errors.push('нет значка характеристики ' + id) }
for (const id of extra.region) put('region_' + id, L.NAMES['Регионы, подземелья, места, события']['reg_' + id] || 'compass')
for (const k of extra.kind) put('poi_' + k, names.get('poi_' + k) || names.get('place_' + k) || 'position-marker')
if (errors.length) { console.error(errors.join('\n')); process.exit(1) }

// ---------------------------------------------------------------- ячейки
const cellsFile = rel('tools/icons/cells.json')
const cells = fs.existsSync(cellsFile) ? JSON.parse(fs.readFileSync(cellsFile, 'utf8')) : []
const at = new Map(cells.map((a, i) => [a, i]))
for (const art of names.values()) if (!at.has(art)) { at.set(art, cells.length); cells.push(art) }
fs.writeFileSync(cellsFile, '[\n' + cells.map(a => JSON.stringify(a)).join(',\n') + '\n]\n')

const atlases = Math.ceil(cells.length / PER)
const pix = Array.from({ length: atlases }, () => Buffer.alloc(SIZE * SIZE))
const enc = cells.map((art, i) => {
	const a = body(art) === null ? Buffer.alloc(CELL * CELL) : cell(art) // убранный из набора рисунок оставляет ячейку пустой
	const s = i % PER, x = (s % COLS) * CELL, y = Math.floor(s / COLS) * CELL
	for (let r = 0; r < CELL; r++) a.copy(pix[Math.floor(i / PER)], (y + r) * SIZE + x, r * CELL, (r + 1) * CELL)
	return encode(a)
})
fs.mkdirSync(rel('assets/icons'), { recursive: true })
for (let i = 0; i < atlases; i++) fs.writeFileSync(rel(`assets/icons/icons_${i + 1}.png`), png(pix[i]))

// ---------------------------------------------------------------- модули Luau
const dir = rel('src/client/UI/IconData')
fs.rmSync(dir, { recursive: true, force: true }); fs.mkdirSync(dir, { recursive: true })
const HEAD = '-- Создано tools/icons/build.js — руками не править.\n'
const parts = [[]]
let len = 0
for (const s of enc) {
	if (len + s.length > 180000) { parts.push([]); len = 0 }
	parts[parts.length - 1].push(s); len += s.length + 4
}
parts.forEach((p, i) => fs.writeFileSync(path.join(dir, `Cells${i + 1}.luau`), HEAD + '-- Картинки ячеек по порядку: 4-битная прозрачность + повторы (см. Icons.decode).\nreturn {\n' + p.map(s => `"${s}",`).join('\n') + '\n}\n'))
const emoji = cells.map(a => (L.EMOJI.find(([re]) => re.test(a)) || [])[1] || '')
const sorted = [...names.keys()].sort()
fs.writeFileSync(path.join(dir, 'Index.luau'), HEAD + '-- Имя значка → номер ячейки (с нуля); emoji — запасные знаки ячеек; ui — имена не из данных.\nreturn {\n'
	+ `\tcell = ${CELL}, cols = ${COLS}, count = ${cells.length}, parts = ${parts.length},\n\tnames = {\n`
	+ sorted.map(n => `\t\t[${JSON.stringify(n)}] = ${at.get(names.get(n))},`).join('\n')
	+ '\n\t},\n\temoji = {' + emoji.map(e => JSON.stringify(e)).join(',') + '},\n'
	+ '\tui = {' + [...new Set(ui)].sort().map(n => JSON.stringify(n)).join(',') + '},\n}\n')

// ---------------------------------------------------------------- авторы
const authorsFile = rel('tools/icons/authors.json')
const authors = JSON.parse(fs.readFileSync(authorsFile, 'utf8'))
const used = new Set()
for (const art of cells) {
	if (!art.startsWith('@')) used.add(art)
	else for (const m of (L.OWN[art.slice(1)] || '').matchAll(/\{\{([^|]+)\|/g)) used.add(m[1])
}
const by = {}
for (let n of [...used].sort()) {
	let a = authors[n]
	while (!a && GI.aliases?.[n]) { n = GI.aliases[n].parent; a = authors[n] }
	for (const who of (a || 'game-icons.net (автор не определён)').split('+')) (by[who] ||= []).push(n) // одноимённые рисунки разных авторов — указываем всех
}
const WHO = { lorc: 'Lorc — https://lorcblog.blogspot.com', delapouite: 'Delapouite — https://delapouite.com', skoll: 'Skoll', sbed: 'Sbed — https://opengameart.org/content/95-game-icons', 'john-colburn': 'John Colburn — https://ninmunanmu.com', 'carl-olsen': 'Carl Olsen', 'willdabeast': 'Willdabeast — http://wjbstories.blogspot.com', 'caro-asercion': 'Caro Asercion', 'john-redman': 'John Redman — http://www.uniquedicetowers.com', faithtoken: 'Faithtoken — http://fungustoken.deviantart.com', quoting: 'Quoting', 'pierre-leducq': 'Pierre Leducq', 'guard13007': 'Guard13007 — https://guard13007.com', 'darkzaitzev': 'DarkZaitzev — http://darkzaitzev.deviantart.com', 'priorblue': 'PriorBlue', 'catsu': 'Catsu', 'cathelineau': 'Cathelineau', 'various-artists': 'Various artists' }
fs.writeFileSync(rel('docs/CREDITS_ICONS.md'), `# Значки интерфейса

Рисунки — из набора [game-icons.net](https://game-icons.net), лицензия [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/).
Изменения: перекрашены в белый, растянуты под общую ячейку, часть объединена с простыми фигурами или обведена.
Служебные знаки (стрелки, крестики, мышь, сопротивления и т. п., см. OWN в tools/icons/list.js) нарисованы для игры.

Упоминание для описания игры: «Icons by game-icons.net authors (${Object.keys(by).filter(a => WHO[a]).map(a => WHO[a].split(' — ')[0]).join(', ')}), CC BY 3.0».

` + Object.keys(by).sort().map(a => `## ${WHO[a] || a}\n${by[a].join(', ')}\n`).join('\n'))

console.log(`имён ${names.size} (не из данных ${new Set(ui).size}), ячеек ${cells.length}, атласов ${atlases}, модулей ${parts.length}, знаков ${enc.reduce((s, e) => s + e.length, 0)}`)

// ---------------------------------------------------------------- контрольный лист: значки 48 и 24 px с подписями
const si = process.argv.indexOf('--sheet')
if (si > 0) {
	const art2n = new Map()
	for (const [n, art] of names) { if (!art2n.has(art)) art2n.set(art, []); art2n.get(art).push(n) }
	const W = 10, CW = 190, CH = 84, PG = 200
	const uri = a => { const rgba = png1(a); return 'data:image/png;base64,' + rgba.toString('base64') }
	function png1(a) {
		const raw = Buffer.alloc((CELL * 4 + 1) * CELL, 255)
		for (let y = 0; y < CELL; y++) { raw[y * (CELL * 4 + 1)] = 0; for (let x = 0; x < CELL; x++) raw[y * (CELL * 4 + 1) + 4 + x * 4] = a[y * CELL + x] }
		const h = Buffer.alloc(13); h.writeUInt32BE(CELL, 0); h.writeUInt32BE(CELL, 4); h[8] = 8; h[9] = 6
		return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', h), chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))])
	}
	const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;')
	const arts = cells.filter(a => art2n.has(a))
	for (let p = 0; p * PG < arts.length; p++) {
		const list = arts.slice(p * PG, (p + 1) * PG)
		const H = Math.ceil(list.length / W) * CH
		let s = `<svg xmlns="http://www.w3.org/2000/svg" width="${W * CW}" height="${H}"><rect width="100%" height="100%" fill="#191d29"/>`
		list.forEach((art, i) => {
			const x = (i % W) * CW, y = Math.floor(i / W) * CH, u = uri(cell(art)), ns = art2n.get(art)
			s += `<image x="${x + 40}" y="${y + 4}" width="48" height="48" href="${u}"/><image x="${x + 108}" y="${y + 16}" width="24" height="24" href="${u}"/>`
			s += `<text x="${x + CW / 2}" y="${y + 66}" fill="#ece6d8" font-size="13" text-anchor="middle" font-family="DejaVu Sans">${esc(ns.slice(0, 2).join(' '))}</text><text x="${x + CW / 2}" y="${y + 80}" fill="#8d90a0" font-size="11" text-anchor="middle" font-family="DejaVu Sans">${esc(art)}</text>`
		})
		fs.writeFileSync(process.argv[si + 1].replace(/\.png$/, `_${p + 1}.png`), new Resvg(s + '</svg>', { font: { loadSystemFonts: true } }).render().asPng())
	}
}
