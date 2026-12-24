// Какие значки есть в игре и какой рисунок у каждого.
// Рисунок — имя с game-icons.net (через дефис) или «@имя» из OWN. Имена в игре — через подчёркивание.
// После правки: node tools/icons/build.js. Занятые ячейки не сдвигаются (cells.json), новые дописываются в конец.

// ---------------------------------------------------------------- собственные рисунки (поле 512×512)
const S = (w, extra = '') => `fill="none" stroke="currentColor" stroke-width="${w}" ${extra}`
const PLUS = 'M200 40h112v160h160v112H312v160H200V312H40V200h160z'
const UP = 'M256 36 464 254H334v222H178V254H48z'
const CHEV = 'M84 344 256 172l172 172'
const SHIELD = 'M256 14 472 80v182c0 122-98 194-216 236C138 456 40 384 40 262V80z'
const star = (r1, r2, cx = 256, cy = 272, n = 5) => {
	let d = ''
	for (let i = 0; i < n * 2; i++) {
		const r = i % 2 ? r2 : r1, a = -Math.PI / 2 + (i * Math.PI) / n
		d += `${i ? 'L' : 'M'}${(cx + r * Math.cos(a)).toFixed(1)} ${(cy + r * Math.sin(a)).toFixed(1)}`
	}
	return d + 'z'
}
const turn = (a, body) => `<g transform="rotate(${a} 256 256)">${body}</g>`
const flip = body => `<g transform="translate(512 0) scale(-1 1)">${body}</g>`
const p = d => `<path fill="currentColor" d="${d}"/>`
// {{имя|x|y|масштаб}} — вставка рисунка game-icons центром в точку x, y; масштаб 1 = 512
// CUT(основа, вырез) — вырез белым по чёрному вычитается из основы
const CUT = (base, cut) => `<mask id="m" maskUnits="userSpaceOnUse" x="-64" y="-64" width="640" height="640"><rect x="-64" y="-64" width="640" height="640" fill="#fff"/><g color="#000">${cut}</g></mask><g mask="url(#m)">${base}</g>`
const RES = glyph => `<path fill="currentColor" fill-rule="evenodd" d="${SHIELD}M256 58 80 112v150c0 98 78 156 176 192 98-36 176-94 176-192V112z"/>${glyph}`
const MOUSE = (fill = '') => `<rect x="112" y="30" width="288" height="452" rx="144" ${S(40)}/><path d="M256 30v190M112 220h288" ${S(32)}/>${fill}`
const LMB = p('M240 30v174H120v-30C120 94 172 34 240 30z')

const OWN = {
	plus: p(PLUS),
	minus: p('M40 200h432v112H40z'),
	cross: turn(45, p('M206 6h100v200h200v100H306v200H206V306H6V206h200z')),
	check: `<path d="M58 270 200 408 454 112" ${S(96)}/>`,
	up: p(UP), down: turn(180, p(UP)), left: turn(-90, p(UP)), right: turn(90, p(UP)),
	chev_up: `<path d="${CHEV}" ${S(92)}/>`, chev_down: turn(180, `<path d="${CHEV}" ${S(92)}/>`),
	chev_left: turn(-90, `<path d="${CHEV}" ${S(92)}/>`), chev_right: turn(90, `<path d="${CHEV}" ${S(92)}/>`),
	search: `<circle cx="204" cy="204" r="140" ${S(66)}/><path d="M308 308 462 462" ${S(98)}/>`,
	sort: p('M236 56h236v64H236zM236 168h184v64H236zM236 280h132v64H236zM236 392h80v64h-80zM88 56h64v268h72L120 460 16 324h72z'),
	menu: p('M40 84h432v84H40zM40 214h432v84H40zM40 344h432v84H40z'),
	dots: '<g fill="currentColor"><circle cx="86" cy="256" r="58"/><circle cx="256" cy="256" r="58"/><circle cx="426" cy="256" r="58"/></g>',
	swap: p('M40 120h260V44l172 120-172 120v-76H40zM472 392H212v76L40 348l172-120v76h260z'),
	info: `<path fill="currentColor" fill-rule="evenodd" d="M256 24a232 232 0 1 0 0 464 232 232 0 1 0 0-464zm0 84a42 42 0 1 1 0 84 42 42 0 1 1 0-84zm-38 116h76v176h-76z"/>`,
	help: CUT('<circle cx="256" cy="256" r="232" fill="currentColor"/>', `<path d="M172 206a84 84 0 1 1 128 70c-32 20-44 36-44 62" ${S(58)}/><circle cx="256" cy="392" r="36" fill="currentColor"/>`),
	exclaim: p('M184 24h144l-28 296h-88zM256 356a68 68 0 1 1 0 136 68 68 0 1 1 0-136z'),
	question: `<path d="M136 176a120 120 0 1 1 184 100c-48 30-64 48-64 86" ${S(92)}/><circle cx="256" cy="438" r="58" fill="currentColor"/>`,
	dot: '<circle cx="256" cy="256" r="170" fill="currentColor"/>',
	ring: `<circle cx="256" cy="256" r="196" ${S(64)}/>`,
	diamond: p('M256 24 488 256 256 488 24 256z'),
	diamond_empty: `<path fill="currentColor" fill-rule="evenodd" d="M256 24 488 256 256 488 24 256zm0 92L116 256l140 140 140-140z"/>`,
	star: p(star(252, 104)),
	star_empty: `<path fill="currentColor" fill-rule="evenodd" d="${star(252, 104)}${star(158, 65)}"/>`,
	clock: `<circle cx="256" cy="256" r="204" ${S(56)}/><path d="M256 128v136l84 56" ${S(52)}/>`,
	mouse: MOUSE(), mouse_left: MOUSE(LMB), mouse_right: MOUSE(flip(LMB)),
	mouse_wheel: `<rect x="112" y="30" width="288" height="452" rx="144" ${S(40)}/><rect x="214" y="104" width="84" height="150" rx="42" fill="currentColor"/>`,
	pointer: p('M256 20 452 484 256 384 60 484z'), // стрелка игрока на карте
	socket: `<circle cx="256" cy="256" r="212" ${S(48)}/><circle cx="256" cy="256" r="120" ${S(30, 'stroke-dasharray="62 32"')}/>`,
	socket_add: `<circle cx="256" cy="256" r="212" ${S(48)}/><g transform="translate(256 256) scale(.46) translate(-256 -256)">${p(PLUS)}</g>`,
	socket_gem: `<circle cx="256" cy="256" r="212" ${S(48)}/>{{cut-diamond|256|264|.56}}`,
	xp: `<path d="M34 118 226 394M226 118 34 394M306 414V148h72a80 80 0 0 1 0 160h-72" ${S(66)}/>`,
	person_add: CUT('{{character|214|256|1}}', '<circle cx="400" cy="122" r="136" fill="currentColor"/>') + p('M372 14h56v80h80v56h-80v80h-56v-80h-80V94h80z'),
	person_remove: CUT('{{character|214|256|1}}', '<circle cx="400" cy="122" r="136" fill="currentColor"/>') + p('M292 94h216v56H292z'),
	elements: '{{flame|256|126|.5}}{{snowflake-2|122|382|.5}}{{electric|392|382|.62}}',
	res_phys: RES('{{crossed-swords|256|250|.6}}'),
	res_fire: RES('{{flame|256|246|.6}}'),
	res_cold: RES('{{snowflake-2|256|250|.6}}'),
	res_light: RES('{{electric|256|250|.86}}'),
	res_void: RES('{{vortex|256|250|.52}}'),
	res_elem: RES('{{flame|256|160|.32}}{{snowflake-2|180|290|.32}}{{electric|334|290|.42}}'),
	res_all: RES(p(star(150, 62, 256, 262))),
	list: p('M36 72h72v72H36zM160 72h316v72H160zM36 220h72v72H36zM160 220h316v72H160zM36 368h72v72H36zM160 368h316v72H160z'),
	grid: p('M36 36h196v196H36zM280 36h196v196H280zM36 280h196v196H36zM280 280h196v196H280z'),
	zoom_in: `<circle cx="212" cy="212" r="150" ${S(52)}/><path d="M322 322 464 464" ${S(72, 'stroke-linecap="round"')}/><path d="M134 212h156M212 134v156" ${S(48)}/>`,
	zoom_out: `<circle cx="212" cy="212" r="150" ${S(52)}/><path d="M322 322 464 464" ${S(72, 'stroke-linecap="round"')}/><path d="M134 212h156" ${S(48)}/>`,
	ban: `<circle cx="256" cy="256" r="200" ${S(60)}/><path d="M116 116 396 396" ${S(60)}/>`,
	eye: `<path d="M24 256C90 150 170 100 256 100s166 50 232 156c-66 106-146 156-232 156S90 362 24 256z" ${S(44, 'stroke-linejoin="round"')}/><circle cx="256" cy="256" r="84" fill="currentColor"/>`,
	aspd: '{{broadsword|300|256|.92}}<path d="M24 196h120M40 286h150M24 376h100" ' + S(40, 'stroke-linecap="round"') + '/>',
	drop_item: p('M200 24h112v168h88L256 340 112 192h88z') + `<path d="M48 318v150h416V318" ${S(52)}/>`,
	staff: `<path d="M60 452 316 196" ${S(52, 'stroke-linecap="round"')}/><circle cx="374" cy="138" r="72" fill="currentColor"/><path d="M262 118a116 116 0 0 1 56-86M394 250a116 116 0 0 0 86-56" ${S(30, 'stroke-linecap="round"')}/>`,
	clover: ['', 90, 180, 270].map(a => turn(a || 0, p('M256 240C210 200 130 170 130 106c0-40 30-66 62-66 30 0 54 22 64 50 10-28 34-50 64-50 32 0 62 26 62 66 0 64-80 94-126 134z'))).join('') ,
	mana_down: CUT('{{water-drop|256|256|1}}', p('M212 190h88v130h70L256 440 142 320h70z')),
	abyss_tear: CUT('{{water-drop|256|256|1}}', '{{vortex|256|322|.5}}'),
}
// рисуются как есть, без растягивания до краёв ячейки (чтобы плюс и минус были одной толщины)
const RAW = new Set(['plus', 'minus', 'cross', 'check', 'up', 'down', 'left', 'right', 'chev_up', 'chev_down', 'chev_left', 'chev_right', 'menu', 'dots', 'dot', 'ring', 'diamond', 'diamond_empty', 'exclaim', 'question', 'clock', 'info', 'help', 'socket', 'socket_add', 'socket_gem', 'xp', 'list', 'grid', 'zoom_in', 'zoom_out', 'ban', 'eye', 'drop_item'])

// ---------------------------------------------------------------- имена для интерфейса
const own = {}
for (const k in OWN) own[k] = '@' + k

const NAMES = {
	'Знаки': own,
	'Разделы и окна': {
		bag: 'knapsack', hero: 'visored-helm', equip: 'battle-gear', tree: 'oak', skills: 'spell-book', quests: 'scroll-unfurled', map: 'treasure-map',
		guild: 'castle', party: 'three-friends', trade: 'trade', deal: 'shaking-hands', pets: 'paw', ach: 'trophy', bestiary: 'evil-book', settings: 'cog',
		shop: 'shop', stash: 'chest', craft: 'anvil-impact', gem: 'cut-diamond', gems: 'gems', alchemy: 'cauldron', library: 'bookshelf', inn: 'person-in-bed',
		board: 'stabbed-note', abyss: 'magic-portal', rift: 'portal', dungeon: 'dungeon-gate', daily: 'calendar', codes: 'ticket', mail: 'envelope', gift: 'present',
		stats: 'histogram', seals: 'wax-seal', runes: 'rune-stone', resonance: 'vibrating-ball', asc: 'winged-emblem', keystone: 'crystal-shine', lore: 'stone-tablet',
		story: 'book-cover', event: 'falling-star', leaders: 'podium', friends: 'meeple-group', journal: 'notebook', emote: 'thumb-up', home: 'campfire', teleport: 'teleport',
		market: 'price-tag', npc: 'talk', wardrobe: 'cape', power: 'polar-star', set: 'armor-upgrade', upgrade_item: 'anvil', reroll: 'cycle',
	},
	'Общие': {
		trophy: 'trophy', anvil: 'anvil', hammer: 'claw-hammer', scales: 'scales', book: 'book-cover', scroll: 'tied-scroll', dice: 'rolling-dices', laurel: 'laurels',
		warning: 'hazard-sign', interact: 'click', friend: 'meeple-group',
	},
	'Характеристики': {
		str: 'biceps', dex: 'acrobatic', int: 'brain', vit: 'heart-beats', evasion: 'feather', block: 'shield-bounces', crit: 'bullseye', aspd: '@aspd', cspd: 'bolt-spell-cast',
		walk: 'walk', regen: 'heart-plus', leech: 'fangs', cdr: 'backward-time', phys: 'punch-blast', fire: 'flame', cold: 'snowflake-2', light: 'electric', void: 'vortex',
	},
	'Виды мест': {
		poi_town: 'village', poi_outpost: 'watchtower', poi_dungeon: 'dungeon-gate', poi_shrine: 'star-altar', poi_boss: 'crowned-skull', poi_camp: 'camping-tent', poi_ruin: 'castle-ruins', poi_secret: 'locked-chest',
		poi_waypoint: 'obelisk', poi_quest: '@exclaim', poi_shop: 'shop', poi_event: 'falling-star', poi_portal: 'magic-portal',
	},
	'Действия и состояния': {
		lock: 'padlock', unlock: 'padlock-open', trash: 'trash-can', salvage: 'hammer-break', filter: 'funnel', refresh: 'clockwise-rotation', undo: 'anticlockwise-rotation',
		edit: 'quill', save: 'save-arrow', exit: 'exit-door', enter: 'entry-door', off: 'power-button', play: 'play-button', pause: 'pause-button', next: 'next-button', prev: 'previous-button',
		warn: 'hazard-sign', eye: '@eye', eye_off: 'sight-disabled', hidden: 'hidden', pin: 'position-marker', flag: 'flying-flag', target: 'archery-target', path: 'path-distance',
		sign: 'direction-sign', compass: 'compass', timer: 'stopwatch', hourglass: 'hourglass', cooldown: 'backward-time', bell: 'ringing-bell', music: 'musical-notes',
		sound: 'speaker', sound_off: 'speaker-off', language: 'world', graphics: 'photo-camera', brightness: 'sun', gamepad: 'gamepad', touch: 'smartphone', keyboard: 'keyboard', signal: 'network-bars',
		hand: 'hand', click: 'click', grab: 'grab', chat: 'chat-bubble', talk: 'talk', say: 'megaphone', person: 'character', leader: 'crown', leave: 'exit-door', like: 'thumb-up', dislike: 'thumb-down',
		link: 'linked-rings', bound: 'chained-heart', compare: 'scales', put_on: 'armor-upgrade', take_off: 'armor-downgrade', drop_item: '@drop_item', move: 'move', resize: 'resize', stack: 'stack',
		sealed: 'wax-seal', corrupt: '@abyss_tear', quality: 'stone-block', magnet: 'magnet', attack: 'crossed-swords', dodge: 'dodging', sprint: 'sprint', jump: 'jump-across', auto: 'cycle',
		sparkle: 'sparkles', dead: 'tombstone', revive: 'angel-wings', key: 'key', door_locked: 'locked-door', secret: 'locked-chest', stairs: 'stairs', progress: 'progression',
	},
	'Ресурсы и герой': {
		gold: 'two-coins', gold_pile: 'coins-pile', level: 'upgrade', point: 'polar-star', life: 'hearts', heart: 'hearts', mana: 'water-drop', barrier: 'shieldcomb', shield: 'shield', sword: 'broadsword',
		armour: 'breastplate', damage: 'crossed-swords', speed: 'run', luck: '@clover', fury: 'enrage', food: 'meal', potion: 'potion-ball', crown: 'crown', laurels: 'laurels', laurel_crown: 'laurel-crown',
		medal: 'medal', ribbon: 'ribbon-medal', place_1: 'podium-winner', place_2: 'podium-second', place_3: 'podium-third', rank_leader: 'crown', rank_officer: 'rank-3', rank_member: 'rank-1',
		skull: 'death-skull', skull_elite: 'horned-skull', skull_boss: 'crowned-skull', skull_many: 'triple-skulls', tier: 'stack',
	},
	'Урон, недуги': {
		dmg_phys: 'punch-blast', dmg_fire: 'flame', dmg_cold: 'snowflake-2', dmg_light: 'electric', dmg_void: 'vortex', dmg_elem: '@elements',
		pen_fire: 'flaming-arrow', pen_cold: 'frozen-arrow', pen_light: 'charged-arrow', pen_void: 'barbed-arrow', pen_elem: 'energy-arrow', pen_arm: 'broken-shield',
		ail_ignite: 'small-fire', ail_chill: 'snowing', ail_freeze: 'ice-cube', ail_shock: 'lightning-arc', ail_bleed: 'bleeding-wound', ail_poison: 'poison-bottle', ail_stun: 'knocked-out-stars',
	},
	'Ячейки снаряжения': {
		slot_main: 'broadsword', slot_off: 'round-shield', slot_helm: 'barbute', slot_chest: 'chest-armor', slot_gloves: 'gloves', slot_boots: 'boots', slot_belt: 'belt', slot_cloak: 'cape',
		slot_amulet: 'gem-pendant', slot_ring: 'diamond-ring', slot_ring1: 'diamond-ring', slot_ring2: 'big-diamond-ring', slot_relic: 'jeweled-chalice', slot_flask: 'potion-ball', slot_jewel: 'emerald', slot_skill: 'magic-swirl', slot_pet: 'paw', slot_rune: 'rune-stone',
	},
	'Виды предметов': {
		kind_sword: 'broadsword', kind_axe: 'wood-axe', kind_greataxe: 'battle-axe', kind_greatsword: 'two-handed-sword', kind_mace: 'flanged-mace', kind_hammer: 'thor-hammer', kind_dagger: 'plain-dagger',
		kind_bow: 'high-shot', kind_staff: '@staff', kind_wand: 'crystal-wand', kind_spear: 'barbed-spear', kind_scythe: 'scythe', kind_quiver: 'quiver', kind_shield: 'viking-shield', kind_tome: 'secret-book',
		kind_plate: 'breastplate', kind_leather: 'leather-armor', kind_cloth: 'robe', kind_scale: 'scale-mail', kind_shadow: 'hood', kind_templar: 'crested-helmet',
		kind_amulet: 'gem-pendant', kind_belt: 'belt', kind_cloak: 'cape', kind_jewel: 'emerald', kind_relic: 'jeweled-chalice', kind_ring: 'diamond-ring',
		cat_all: 'cubes', cat_weapon: 'crossed-swords', cat_armor: 'breastplate', cat_jewelry: 'diamond-ring', cat_gem: 'cut-diamond', cat_rune: 'rune-stone', cat_mat: 'ore', cat_orb: 'concentration-orb', cat_use: 'potion-ball', cat_key: 'key', cat_pet: 'paw', cat_quest: 'scroll-unfurled',
		gem_ruby: 'rupee', gem_sapphire: 'saphir', gem_topaz: 'checkered-diamond', gem_emerald: 'amethyst', gem_amethyst: 'emerald', gem_diamond: 'cut-diamond', gem_onyx: 'floating-crystal', gem_opal: 'crystal-shine', gem_moonstone: 'moon', gem_amber: 'topaz',
	},
	'Регионы, подземелья, места, события': {
		reg_town: 'village', reg_forest: 'forest', reg_swamp: 'swamp', reg_canyon: 'desert', reg_ice: 'mountains', reg_ash: 'smoking-volcano', reg_isles: 'floating-platforms',
		dg_burrows: 'goblin-head', dg_mine: 'mine-wagon', dg_crypt: 'coffin', dg_tomb: 'egyptian-temple', dg_citadel: 'elven-castle', dg_forge: 'furnace', dg_voidcitadel: 'evil-tower', dg_abyss: 'magic-portal', dg_trial: 'sword-in-stone',
		place_town: 'village', place_outpost: 'watchtower', place_shrine: 'star-altar', place_goblin_camp: 'goblin-camp', place_hut: 'hut', place_ruin: 'castle-ruins', place_webs: 'spider-web', place_entrance: 'dungeon-gate',
		place_arena: 'daemon-skull', place_village_ruin: 'damaged-house', place_shipwreck: 'ship-wreck', place_raider_camp: 'barracks-tent', place_oasis: 'oasis', place_arch: 'arch-bridge', place_lake: 'waves', place_den: 'cave-entrance',
		place_springs: 'steam', place_tower: 'stone-tower', place_lava_bridge: 'stone-bridge', place_cult_camp: 'cultist', place_garden: 'flowers', place_palm: 'palm-tree',
		event_boss: 'crowned-skull', event_rift: 'portal', event_eclipse: 'eclipse', event_festival: 'party-popper',
	},
	'Задания, услуги, лавки': {
		goal_talk: 'talk', goal_visit: 'position-marker', goal_kill: 'crossed-swords', goal_collect: 'swap-bag', goal_dungeon: 'dungeon-gate', goal_boss: 'crowned-skull', goal_act: 'gear-hammer', goal_secret: 'locked-chest', goal_touch: 'click', goal_abyss: 'magic-portal', goal_asc: 'winged-emblem',
		act_alloc: 'oak', act_socket: '@socket_gem', act_resonance: 'vibrating-ball', act_plus5: 'anvil-impact', act_rune: 'rune-stone', act_dummy: 'target-dummy', act_salvage: 'hammer-break', act_craft: 'anvil', act_rift: 'portal',
		quest_new: '@exclaim', quest_ready: '@question', quest_story: 'book-cover', quest_side: 'scroll-unfurled', quest_daily: 'calendar',
		d_kill: 'crossed-swords', d_elite: 'horned-skull', d_dungeon: 'dungeon-gate', d_salvage: 'hammer-break', d_craft: 'anvil', d_rift: 'portal', d_boss: 'crowned-skull', d_abyss: 'magic-portal',
		gtask_kills: 'crossed-swords', gtask_elites: 'horned-skull', gtask_dungeons: 'dungeon-gate', gtask_bosses: 'crowned-skull', gtask_quests: 'scroll-unfurled', gtask_donate: 'two-coins',
		svc_asc: 'winged-emblem', svc_smith: 'anvil-impact', svc_jewel: 'cut-diamond', svc_alchemy: 'cauldron', svc_skills: 'spell-book', svc_stash: 'chest', svc_guild: 'castle', svc_party: 'three-friends', svc_board: 'stabbed-note', svc_inn: 'person-in-bed', svc_market: 'price-tag', svc_pets: 'paw', svc_abyss: 'magic-portal', svc_shop: 'shop',
		shop_smith: 'anvil-impact', shop_jeweller: 'cut-diamond', shop_alchemist: 'cauldron', shop_scholar: 'bookshelf', shop_inn: 'meal', shop_market: 'price-tag', shop_traveller: 'knapsack', shop_witch: 'magic-hat', shop_caravan: 'camel', shop_north: 'mountains', shop_sky: 'floating-platforms', shop_abyss: 'magic-portal',
	},
	'Монстры и питомцы': {
		fam_goblin: 'goblin-head', fam_beast: 'wolf-head', fam_vermin: 'spider-alt', fam_slime: 'slime', fam_undead: 'half-dead', fam_spirit: 'spectre', fam_construct: 'golem-head', fam_demon: 'devil-mask', fam_human: 'bandit', fam_cult: 'cultist', fam_plant: 'evil-tree', fam_crystal: 'crystal-growth', fam_void: 'eyestalk', fam_boss: 'crowned-skull', fam_ally: 'three-friends', fam_object: 'barrel',
		elite_swift: 'sprint', elite_vampiric: 'fangs', elite_molten: 'burning-skull', elite_frozen: 'ice-cube', elite_charged: 'thunder-skull', elite_shielded: 'shield', elite_giant: 'giant', elite_venomous: 'snake-bite', elite_teleporting: 'teleport', elite_commander: 'flying-flag', elite_thorny: 'porcupine', elite_volatile: 'unlit-bomb', elite_regenerating: 'heart-plus', elite_splitting: 'two-shadows', elite_golden: 'gold-bar',
		pet_ember_fox: 'fox-head', pet_moss_slime: 'slime', pet_copper_owl: 'owl', pet_gold_scarab: 'scarab-beetle', pet_frost_pup: 'sitting-dog', pet_storm_ray_pup: 'electric', pet_lantern_moth: 'butterfly', pet_mini_golem: 'golem-head', pet_shade_cat: 'cat', pet_bone_imp: 'crossed-bones', pet_tide_spirit: 'water-splash', pet_sun_sphinx: 'egyptian-sphinx', pet_void_eye: 'eyeball', pet_ash_drake: 'dragon-head', pet_heart_sprite: 'spark-spirit', pet_guild_banner: 'knight-banner',
	},
	'Легендарные силы и наборы': {
		pw_ember_wake: 'small-fire', pw_storm_echo: 'lightning-storm', pw_frost_nova: 'snowflake-2', pw_void_seekers: 'eyestalk', pw_blood_feast: 'fangs', pw_frenzy: 'enrage', pw_bulwark: 'stone-tower', pw_second_wind: 'heart-wings', pw_blink_strike: 'teleport', pw_arcane_surge: 'magic-swirl', pw_chrono: 'backward-time', pw_grave_call: 'raise-skeleton',
		pw_titan: 'weight-crush', pw_venom_burst: 'poison-cloud', pw_alchemy: 'bubbling-flask', pw_mirror: 'mirror-mirror', pw_double_strike: 'crossed-sabres', pw_glass: 'glass-heart', pw_colossus: 'giant', pw_windrunner: 'windy-stripes', pw_iron_soul: 'metal-skirt', pw_deadeye: 'dead-eye', pw_splinter: 'shatter', pw_lingering: 'sands-of-time',
		pw_warden: '@elements', pw_legion: 'minions', pw_battery: 'bottled-bolt', pw_executioner: 'guillotine', pw_aurabearer: 'aura', pw_treasure: 'open-treasure-chest', pw_phoenix: 'feathered-wing', pw_hourglass: 'hourglass', pw_king_edge: 'crown', pw_meteor: 'burning-meteor', pw_tidecaller: 'wave-crest', pw_sun_judgement: 'sunbeams',
		set_hearthguard: 'campfire', set_mistwalker: 'hood', set_tidebound: 'wave-crest', set_sunforged: 'sun', set_plaguebringer: 'plague-doctor-profile', set_bonelord: 'crossed-bones', set_stormlords: 'lightning-storm', set_voidsworn: 'vortex',
	},
	'Метки навыков': {
		tag_attack: 'broadsword', tag_spell: 'magic-swirl', tag_melee: 'saber-slash', tag_proj: 'arrow-flights', tag_area: 'explosion-rays', tag_buff: 'armor-upgrade', tag_aura: 'aura', tag_curse: 'cursed-star', tag_dot: 'death-juice', tag_guard: 'shield', tag_heal: 'healing', tag_minion: 'minions', tag_move: 'run',
		tag_shout: 'shouting', tag_totem: 'totem', tag_trap: 'wolf-trap', tag_ultimate: 'round-star', tag_channel: 'energy-breath', tag_basic: 'fist', tag_phys: 'punch-blast', tag_fire: 'flame', tag_cold: 'snowflake-2', tag_light: 'electric', tag_void: 'vortex',
	},
}

// ---------------------------------------------------------------- характеристики: stat_<id>
const STAT = {
	str: 'biceps', dex: 'acrobatic', int: 'brain', vit: 'heart-beats', attr_all: 'star-formation', life: 'hearts', mana: 'water-drop', barrier: 'shieldcomb', armour: 'breastplate', evasion: 'feather', def_inc: 'armor-upgrade', block: 'shield-bounces', block_eff: 'shield-bounces',
	res_fire: '@res_fire', res_cold: '@res_cold', res_light: '@res_light', res_void: '@res_void', res_elem: '@res_elem', resmax_all: '@res_all', dr: 'bordered-shield', dr_dot: 'heart-shield', dmg_taken: 'cracked-shield', thorns: 'porcupine', ail_avoid: 'healing-shield', stun_res: 'rock',
	life_regen: 'heart-plus', mana_regen: 'droplets', barrier_rate: 'shield-echoes', barrier_delay: 'shield-echoes', leech: 'fangs', mana_leech: 'droplet-splash', loh: 'heart-drop', moh: 'bolt-drop', lok: 'death-juice', mok: 'soul', heal_inc: 'healing', potion_eff: 'potion-ball', potion_gain: 'round-potion',
	dmg: 'crossed-swords', attack: 'broadsword', spell: 'magic-swirl', melee: 'saber-slash', proj: 'arrow-flights', area: 'explosion-rays', dot: 'death-juice', phys: 'punch-blast', fire: 'flame', cold: 'snowflake-2', light: 'electric', void: 'vortex', elem: '@elements', trap: 'wolf-trap',
	w_sword: 'broadsword', w_axe: 'wood-axe', w_mace: 'flanged-mace', w_dagger: 'plain-dagger', w_bow: 'high-shot', w_staff: '@staff', w_spear: 'barbed-spear', w_2h: 'two-handed-sword', w_dual: 'crossed-sabres', w_shield: 'shield-bash',
	l_aspd: '@aspd', l_crit: 'bullseye', l_def: 'armor-upgrade', aspd: '@aspd', cspd: 'bolt-spell-cast', speed_more: 'fast-forward-button', mspd: 'run', cdr: 'backward-time', dodge_cd: 'dodging', crit_inc: 'bullseye', crit_flat: 'bullseye', crit_mult: 'deadly-strike',
	aoe: 'expand', proj_n: 'arrow-cluster', proj_spd: 'supersonic-arrow', pierce: 'arrowhead', chain: 'chain-lightning', dur: 'duration', mana_cost: '@mana_down',
	ignite: 'small-fire', freeze: 'ice-cube', shock: 'lightning-arc', bleed: 'bleeding-wound', poison: 'poison-bottle', stun: 'knocked-out-stars', chill_eff: 'snowing', ail_dur: 'sands-of-time',
	pen_fire: 'flaming-arrow', pen_cold: 'frozen-arrow', pen_light: 'charged-arrow', pen_void: 'barbed-arrow', pen_elem: 'energy-arrow', pen_arm: 'broken-shield',
	c_full: 'shining-heart', c_low: 'broken-heart', c_boss: 'crowned-skull', c_burn: 'burning-skull', c_chill: 'frozen-body', c_shock: 'thunder-skull', c_bleed: 'bloody-sword', c_poison: 'snake-bite', c_close: 'convergence-target', c_far: 'spyglass', c_kill: 'skull-crossed-bones', c_blocked: 'shield-reflect', c_potion: 'drink-me', c_barrier: 'shieldcomb', c_stun: 'star-struck',
	cv_phys_fire: 'flame', cv_phys_cold: 'snowflake-2', cv_phys_light: 'electric', cv_phys_void: 'vortex', gx_fire: 'flame', gx_cold: 'snowflake-2', gx_light: 'electric', gx_void: 'vortex',
	minion_dmg: 'evil-minion', minion_life: 'raise-skeleton', minion_spd: 'raise-skeleton', minion_n: 'minions', totem_n: 'totem', lvl_all: 'book-aura', lvl_attack: 'book-aura', lvl_spell: 'book-aura', lvl_phys: 'book-aura', lvl_fire: 'burning-book', lvl_cold: 'book-aura', lvl_light: 'book-storm', lvl_void: 'evil-book', lvl_minion: 'skull-staff',
	rarity: 'crystal-shine', quantity: 'swap-bag', gold: 'two-coins', xp: '@xp', skill_xp: 'spell-book', pickup: 'magnet',
	x_str_dmg: 'biceps', x_dex_dmg: 'acrobatic', x_int_dmg: 'brain', x_arm_dmg: 'breastplate', x_eva_crit: 'feather', x_bar_dmg: 'shieldcomb', x_mana_dmg: 'water-drop', x_mspd_dmg: 'run', x_life_arm: 'hearts', x_mana_bar: 'water-drop', aura_eff: 'aura', charge_max: 'enrage',
}
// правило для семейств: res/resmax, *_inc, *_more, add_*, l_*, *_ch, *_dmg, *_eff
function statArt(id) {
	if (STAT[id]) return STAT[id]
	const t = [id.replace(/^resmax_/, 'res_'), id.replace(/_(inc|more|pct)$/, ''), id.replace(/_(ch|dmg|eff)$/, ''), id.replace(/^(add|l)_/, ''), id.replace(/^(add|l)_/, '').replace(/_(inc|more)$/, '')]
	for (const k of t) if (STAT[k]) return STAT[k]
	return null
}

// ---------------------------------------------------------------- имена из данных, чей рисунок читается плохо, → другой рисунок
const FIX = {
	'clover': '@clover',
	'wizard-staff': 'wizard-face', // Маг: посох на значке не читается
	'nothing-to-say': 'ink-swirl', // Сфера забвения: пустой круг вместо облачка речи
	'back-forth': 'anticlockwise-rotation', // Сфера сожаления: «отменить»
	'fluffy-swirl': 'rolling-energy', // Эссенция
	'abstract-010': 'unstable-orb', // Ядро Бездны
	'ancient-ruins': 'magic-gate', // Печать Бездны
	'summits': 'skull-signet', // Знак павших
	'evil-moon': '@abyss_tear', // Слеза Бездны
	'metal-scales': 'shattered-sword', // Лом
	'decapitation': 'broken-skull', // руна Тлен
	'triple-corn': 'split-arrows', // руна Залп
	'battery-pack': 'bottled-bolt', // руна Перегрузка
	'flag-objective': 'flying-flag', // руна Приказ
	'energy-breath': '@mana_down', // печать Жажда: мана восстанавливается медленнее
	'eye-target': 'sight-disabled', // печать Мрак
	'robin-hood-hat': 'bowman', // Следопыт
	'fire-axe': 'burning-book', // Инквизитор
	'fire-ray': '@elements', // Элементалист
}
// тонкие рисунки: добавить обводку (в единицах поля 512), чтобы читались на 24 px
const BOLD = { crosshair: 14, compass: 6, 'diamond-ring': 10, 'big-diamond-ring': 8, scythe: 8, 'spider-web': 6, 'high-shot': 6, belt: 6, 'laurels': 6, 'path-distance': 8, 'chain-lightning': 6, 'crossed-sabres': 6, 'two-handed-sword': 10, 'ink-swirl': 10, 'chained-heart': 6, 'body-balance': 6, 'quick-slash': 14, obelisk: 18, watchtower: 8, 'network-bars': 6 }

// ---------------------------------------------------------------- запасные знаки, если картинки недоступны: первое подходящее правило
const EMOJI = [
	[/^@(plus|socket_add)/, '➕'], [/^@minus/, '➖'], [/^@cross/, '✖️'], [/^@check/, '✔️'], [/^@(chev_)?up/, '🔼'], [/^@(chev_)?down/, '🔽'], [/^@(chev_)?left/, '◀️'], [/^@(chev_)?right/, '▶️'], [/^@search/, '🔍'], [/^@(sort|swap)/, '🔃'], [/^@menu/, '☰'], [/^@dots/, '…'],
	[/^@info/, 'ℹ️'], [/^@(help|question)/, '❓'], [/^@exclaim/, '❗'], [/^@(dot|ring|socket)/, '⭕'], [/^@diamond/, '🔷'], [/^@star/, '⭐'], [/^@clock/, '🕒'], [/^@mouse/, '🖱️'], [/^@pointer/, '🔺'], [/^@xp/, '✨'], [/^@clover/, '🍀'], [/^@eye/, '👁️'], [/^@aspd/, '⚔️'], [/^@drop_item/, '📥'], [/^@staff/, '🪄'], [/^@person/, '👤'], [/^@elements/, '🌈'], [/^@res_/, '🛡️'], [/^@(mana|abyss)/, '💧'],
	[/crowned-skull|crown/, '👑'], [/burning-skull|flame|fire|burn|meteor|ember|heartburn|furnace/, '🔥'], [/skull|dead|death|bones|skelet|grim|half-dead/, '💀'], [/tombstone|coffin/, '🪦'], [/ice|snow|frozen|frost/, '❄️'], [/lightning|thunder|electric|charged|bolt/, '⚡'],
	[/broken-heart/, '💔'], [/heart|healing/, '❤️'], [/drop|water|wave|steam|swamp/, '💧'], [/poison|acid|snake/, '🐍'], [/potion|flask|bottle|drink|cauldron/, '🧪'], [/shield/, '🛡️'], [/bow|arrow|quiver|ballista/, '🏹'], [/sword|saber|sabre|blade|gladius|slash|battle-gear/, '⚔️'], [/dagger|knife|sickle|scythe/, '🔪'],
	[/evil-book|spell-book|book/, '📖'], [/scroll|note|quill/, '📜'], [/diamond|gem|crystal|emerald|saphir|topaz|amethyst|rupee|ore|jewel/, '💎'], [/coin|gold|price/, '💰'], [/star|sparkle|spark/, '⭐'], [/sun/, '☀️'], [/eclipse|moon/, '🌙'], [/wolf|dog/, '🐺'], [/paw|claw/, '🐾'], [/bear/, '🐻'], [/eagle|hawk|owl/, '🦅'], [/feather|wing/, '🪽'],
	[/sight-disabled/, '🙈'], [/eye|spyglass/, '👁️'], [/shaking-hands|trade/, '🤝'], [/fist|punch|biceps/, '👊'], [/hand|grab|click/, '✋'], [/totem/, '🗿'], [/trap/, '🪤'], [/bomb|explosion|shatter/, '💥'], [/hourglass|sands|duration/, '⏳'], [/watch|time|calendar/, '🕒'], [/padlock-open/, '🔓'], [/lock/, '🔒'], [/key/, '🔑'], [/chest|bag|knapsack/, '🎒'],
	[/anvil|hammer|mace|craft/, '🔨'], [/axe/, '🪓'], [/tree|oak|forest|leaf|herb|vine/, '🌳'], [/bread|pot|meal/, '🍞'], [/ghost|spect|soul|slime/, '👻'], [/wind|smoke|cloud/, '💨'], [/vortex|portal|teleport|gate|swirl|orb/, '🌀'], [/target|bullseye|crosshair/, '🎯'], [/castle|tower|village|house|hut|temple|ruin/, '🏰'], [/banner|flag/, '🚩'],
	[/friends|minions|meeple|team|shadows/, '👥'], [/character|person|bandit|cult|hood|mask|barbarian|assassin/, '👤'], [/boot|walk|run|sprint|dodg|jump|balance/, '👢'], [/volcano/, '🌋'], [/mountain|rock|stone|golem/, '⛰️'], [/bee|butterfly|spider|scarab/, '🕷️'], [/snail/, '🐌'], [/lion|cat|sphinx|fox/, '🦁'], [/dragon/, '🐉'], [/rose|flower/, '🌹'], [/puzzle/, '🧩'],
	[/cog|gear|clockwork/, '⚙️'], [/trophy|podium|medal|laurel|rank/, '🏆'], [/map|marker|compass|path|sign/, '🧭'], [/shop/, '🛒'], [/ring|pendant|chalice/, '💍'], [/helm|barbute|armor|breastplate|mail|robe|glove|belt|cape/, '🪖'], [/music/, '🎵'], [/speaker-off/, '🔇'], [/speaker|megaphone|bell|horn|shout|drum/, '🔊'], [/chat|talk|bubble/, '💬'], [/door|exit/, '🚪'], [/trash/, '🗑️'], [/present|party/, '🎁'], [/brain/, '🧠'], [/magnet/, '🧲'], [/upgrade|progress|histogram/, '📈'], [/camera/, '📷'], [/world/, '🌍'], [/gamepad/, '🎮'], [/keyboard/, '⌨️'],
]

module.exports = { OWN, RAW, NAMES, STAT, statArt, FIX, BOLD, EMOJI }
