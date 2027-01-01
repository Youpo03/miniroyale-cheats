# SHARDFALL — клиент: устройство, договорённости, протокол

Читай после `DEV.md`. Здесь: кто за что отвечает, как модули зовут друг друга, что присылает сервер, как делать окна.

## 1. Устройство
`src/client/Main.client.luau` загружает модули по списку `ORDER` в общую таблицу `Ctl` (`Ctl.State`, `Ctl.Win` …), затем: `init()` у всех (подписки, без ожиданий) → `start()` (в отдельном потоке, можно ждать) → каждый кадр `step(dt)`, 10 раз в секунду `slow(0.1)`, `Ctl.Cam.late(dt)` после камеры. Все функции необязательны; каждый вызов защищён `Ctl.guard`. Окна — модули `UI/Windows/*.luau`, возвращают описание для `Win.def`.

Правила:
- Соседей звать **только через `Ctl.Имя` внутри функций** (не `require` в начале файла) и терпеть отсутствие необязательных: `if Ctl.Vfx then …`. Напрямую можно `require` только `Ctl`, `Theme`, `Ui`, `Comp` и общие модули `Shared`.
- Хранить экземпляры в `Ctl.folder("Имя")` (Workspace.Local), соединения чистить (`Trove`). Ничего не создавать в `StarterGui`.
- Кадровый код без лишних таблиц; тяжёлое (модели, окна) — по очереди с ограничением 2–4 мс на кадр. Настройка `State.setting("quality","auto")`: `low` / `auto` / `high` — на `low` вдвое меньше частиц, без теней и лишнего света.
- Ничего не решать за сервер: клиент показывает и предсказывает, сервер подтверждает.

### Ctl
`Ctl.now()` серверное время (сек) · `Ctl.dt` · `Ctl.player`, `Ctl.uid` · `Ctl.Shared`, `Ctl.Data`, `Ctl.Net`, `Ctl.Loc` · `Ctl.ask(имя, …) → ok, данные` (ошибку показывает сам) · `Ctl.quiet(имя, …)` (молча) · `Ctl.Net.send(команда, …)` · `Ctl.Net.on(событие, fn)` · `Ctl.ev(вид, fn)` — боевые события (раздел 5) · `Ctl.emit(вид, …)` — разослать местным подписчикам · `Ctl.folder(имя)` · `Ctl.guard(где, f, …)`.

### State — зеркало профиля
`State.acc`, `State.char`, `State.guild`, `State.party`, `State.boot` · `State.on("char/inv", fn(пути)) → отписка` (пути `acc/…`, `char/…`, `guild`, `party`; не чаще раза в кадр) · `State.get(путь)` · `State.item(ссылка)` · `State.have(стопка)` · `State.gold()` · `State.freeInv()` · `State.setting(ключ, по умолчанию)` / `State.setSetting(ключ, значение)` · `State.sheet(замены?)` — лист характеристик без временных эффектов; `State.sheet({equip=…})` — «что будет, если» · `State.calc(умение, уровень?, лист?)` — расчёт умения · `State.barSkill(0..6)` · `State.sets()` · `State.playing` (Signal: герой вошёл / nil вышел).
Ссылки на предметы: `inv/3`, `equip/main`, `stash/2/15`, `jewel/<узел>`, `gbank/<ключ>` (хранилище гильдии).

### Кто что даёт соседям
| Модуль | Что даёт |
|---|---|
| `Input` | `on(действие, fn(нажато)) → отписка`, `isDown(действие)`, `press(действие, нажато)` (для кнопок на экране), `keyName(действие)` («Q», «ЛКМ»), `mode` `"kbm"|"touch"|"pad"` + `modeChanged`, `aim() → x, z, существо?` точка под курсором или ближайшая цель, `ACTIONS`, `bind(действие, клавиша)`, `reset()` |
| `Cam` | `shake(сила 0..1, сек)`, `focus(CFrame|nil, {fov,time})` — съёмочная камера, `late(dt)` |
| `Hero` | свой герой: `model, root, hum, alive, hp, maxHp, mp, maxMp, barrier, maxBarrier, reserve, buffs{id→{t=до,n,v,t0}}`, `pos()`, `spawned` Signal(model), `changed` Signal("vitals"|"buffs"|"dead") |
| `Skill` | `hold(ячейка 0..6, нажато)`, `cd(ячейка|"dodge") → осталось, всего`, `state(ячейка) → {id, sk, left, total, ok, why, on}`, `flask(i)`, `flaskState(i) → {id, ch, max, left, total}`, `dodge()` |
| `Avatars` | тела всех игроков: `get(player) → av{player, model, root, hum, look, main, off}`, `cast(player, умение, время, x, z)`, `act(player, анимация, время, {x,z})`, `hand(player, "main"|"off") → CFrame`, `tip(player, сторона) → Vector3`, `doll(look, {uid}) → model` (кукла для окон, ждёт загрузку), `ready` Signal(av) |
| `Entities` | существа: `list{id→e}`, `get(id)`, `near(x,z,r) → враг, расстояние`, `pick(луч) → враг`, `head(e) → Vector3`, `flash(id)`, `outline(id|nil)`, `added/removed/died` Signal(e). `e{id, def, lvl, x, y, z, yaw, hp 0..1, size, radius, team 1 свой/2 враг, traits, owner, tag, boss, elite, state, model}` |
| `Plates` | полоски и имена над существами и игроками (BillboardGui из запаса) |
| `Drops` | добыча на земле: `list{id→d}`, подбор сам |
| `Vfx` | `play(эффект, {x,y,z,r,yaw,dt,color,len,w})`, `swing(uid, эффект, x, z, yaw, reach, arc, i)`, `burst(pos, {color,n,size,speed,life})`, `ring(x,z,r,color,сек)`, `level(player)` |
| `Floaters` | `number(pos, величина, вид)`, `text(pos, текст, цвет, размер)` |
| `World` | `region`, `place`, `ground(x, z, y?) → y` (высота земли здесь и сейчас, и в подземелье тоже), `npc(id) → {model, pos}`, `mood(таблица|nil)` временная замена света |
| `Interact` | `add{id, pos=Vector3|fn, r=9, text=строка|fn, icon, hold=сек?, can=fn?, run=fn} → убрать()`, `cur` — точка, которая сейчас предлагается; клавиша T |
| `Dungeon` | `info`, `plan`, `view`, `room` (комната, где герой), `changed` Signal, `height(x,z)`, `time()` |
| `Flow` | `state` `"load"|"title"|"play"`, `changed`, `play(ячейка)`, `menu()` (выйти к героям), `go(окно, довод)`, `back()`, `heroes()`, `podium(parent, {s,p,a,z,mark}) → {frame, set(класс, облик)}`, `medal(parent, класс, n)`, `dead`, `screen` (заставка, затемнение: `stage`, `dip`, `goal`, `note`) |
| `Audio` | `ui(имя)`, `play(имя, где?, {vol,pitch,fade,loop}) → ручка`, `stop(ручка, fade)`, `music(ключ|nil, "region"|"dungeon"|"boss"|"event")`, `ambience(ключ|nil)`, `duck(сек)`, `preload`. Имена — `Data/Sounds.luau` |
| `Hud` | `show(да)`, `shown`, `note(текст, цвет)` строка над панелью, `deny(ячейка 0..6 / "dodge" / "flask1".., причина "mana"/"weapon"/"cd"/"stun"/"empty")` — отказ умения, `rebuild()` (сменился экран или способ ввода), `slots.mini` и `slots.track` — места под миникарту и список целей; кирпичики для других панелей: `cell(parent, i, n, o) → {frame, look(id, icon, color), state(осталось, всего, ok, on), deny()}`, `stepCell(c)`, `flask(parent, i, ш, в, o) → {frame, step()}` |
| `Touch` | кнопки для пальцев: `build()`, `show(да)`, `wanted()`; шлёт `Input.press(действие, нажато)` |
| `Feed` | вести: уровень, умения, резонанс, питомцы, достижения, новости сервера; `claims()` — сколько наград за достижения ждёт, `unlocks(ур)` — что открывает уровень, `chat(текст)` |
| `Map` | `draw(parent, {…}) → api` карта мира и `plan(parent, {…}) → api` план подземелья (поля и методы — в шапке `UI/Map.luau`), `gather({…})` значки мира, `mini(рамка, телефон)` — зовёт Hud при сборке, `mark(x, z, подпись)`, `canTravel()`, `mates()`, `party`, `portal`. Картинка — `assets/map/world.png`, вшита в `UI/MapData` |
| `Guide` | `target() → x, z, подпись, метка` — куда ведёт отслеживаемое задание (или своя метка), `pin(x, z, подпись)` / `pin()` — поставить и снять свою метку, `quest() → задание, ход`, `lines(задание, ход) → {{текст, счёт, готово, цель}…}`, `tracker(рамка, телефон)`; обучение (настройки `help`, `tut`) |

Действия `Input`: `attack`(ЛКМ) `skill1`…`skill5`(Q E R F C) `ult`(X) `flask1`…`flask4`(1–4) `dodge`(левый Shift) `interact`(T) `bag`(B, I) `skills`(K) `tree`(P) `craft`(U) `pets`(Y) `quests`(J) `map`(M) `party`(O) `guild`(G) `codex`(L) `settings`(N) `names`(левый Alt — подписи добычи) `admin`(F8).

## 2. Интерфейс: Ui, Comp, Tip, Slot, Toast, Win
Подробности и все параметры — в комментарии в начале каждого файла; ниже главное.

**Ui** — короткие свойства: `Ui.frame(parent, {s=U(1,0,0,40), p=, a="tr", bg="bg2", tr=0.2, corner=6, stroke={"line",1}, pad=10, list="y", gap=6, ax="c", ay="c", grow=1, auto="y", z=, o=, clip=true})`, `Ui.text(parent, t, {size=14, font="bold", color="dim", x="c", wrap=true, rich=true, trunc=true})`, `Ui.press`, `Ui.image`, `Ui.new(класс, parent, o, свойства)`, `Ui.tween(inst, сек, {…})`, `Ui.pop`, `Ui.count`, `Ui.clear`, `Ui.screen(имя, порядок, {full}) → root`, `Ui.scale`, `Ui.compact`, `Ui.size`, `Ui.touch`, `Ui.changed`, `Ui.typing()`. Слои: 0 подсказки мира, 5 HUD, 20 окна, 40 уведомления, 50 диалоги, 55 меню предмета, 60 подсказки, 80 перенос, 100 затемнение.
**Theme** — цвета по именам (`gold goldHi text dim faint good bad warn hp mana barrier xp phys fire cold light void bg0…bg4 line`), шрифты (`body bold black head title lore mono`), `Theme.color(имя|hex)`, `Theme.shade(c, ±k)`, `Theme.rich(t, цвет, жирно)`, `Theme.esc(t)`.
**Icons** — `Comp.icon(parent, "имя", {size, color, a, p, o})`; имена: разделы, действия, характеристики (`stat_<id>`), `class_<id>`, `asc_<id>`, `slot_<ячейка>`, `gem_<камень>`, `poi_*`, значки из данных как есть; проверить — `Icons.has(имя)`, весь список — `UI/IconData/Index.luau`.
**Comp** — `panel card well head divider button iconButton enable label tabs scroll empty stat bar input slider toggle pick number gold cost rewards tag badge stage modal confirm prompt amount lively`.
**Tip** — `Tip.text(gui, t|fn)`, `Tip.item(gui, fn)`, `Tip.stack(gui, id)`, `Tip.skill(gui, id)`, `Tip.custom(gui, function(box) … end, {w})`, `Tip.fill.{item,stack,skill,diff}(рамка со списком, …)`.
**Slot** — `Slot.new(parent, {ref, size, empty, click, quick, accept}) → api{frame, item, ref, set, refresh, mark(да), off(да)}`, `Slot.grid(parent, "inv", 1, 48, {size, cols})`, `Slot.stack(parent, id, n, {size, click, on})`, `Slot.icon(parent, что, {s})`, `Slot.push{id, quick, actions, stack}` / `Slot.pop(id)` — что делают быстрый щелчок и меню предмета или стопки, пока открыто ваше окно; `Slot.popup(рамка, описание(box), {{текст, значок, fn, вид?}…})` — такое же меню рядом с чем угодно; `Slot.matches(предмет, текст)` — поиск.
**Pack** — рюкзак со вкладками (вещи, материалы, самоцветы, руны) для любого окна: `Pack.new(parent, {w, s, p, size, cols, tabs, dim=fn(item)→тускло?, slot=fn(api), stack=fn(id)→действие, want=fn(id)→bool, search}) → {frame, slots, redim(), tab(id)}`; `Pack.stacks(вид, want)` — отсортированные стопки.
**Doll** — герой в окне: `Doll.new(parent, {s, p, look, class, uid, far, high}) → {frame, set(look), spin(угол)}` (вращается мышью; без `look` — свой герой).
**Stats** — характеристики: `Stats.rows("attack"|"defence"|"other", лист)`, `Stats.sources(стат, герой)`, `Stats.tip(box, строка)`.
**Toast** — `show err big loot gold xp ask unask`.
**Win** — описание окна и методы `w:on w:tabs w:title w:close`, поля `w.body w.size w.compact w.mem w.side w.arg`.

### Окна: имена, доводы, кто открывает
`Ctl.Win.open(id, доводы)`: `bag{pack=вкладка?}` · `skills{rune=стопка | book=свиток}` · `tree{jewel=ссылка | tab="asc"}` · `craft{ref=ссылка | orb=стопка | tab="gems"|…, gem=стопка, npc}` · `pets{npc}` · `quests{id?}` · `map{travel=да}` (выбор путевого камня) · `party` · `guild{npc}` · `codex{tab?}` · `settings` · `stash{npc}` · `shop{id=лавка, npc}` · `trade` · `dialog{npc}` · `dungeon{id}` · `result{итог}` · `inspect{uid}` · `admin` · `title` `chars` `create` `login` `death` (ведёт `Flow`). `npc` — имя жителя: окно само закроется, если герой отошёл.
Образец устройства и вида — `UI/Windows/Bag.luau`: большой размер — ряд карточек с шириной от `w.size`, телефон — отдельная раскладка через `w.compact`, списки перерисовываются по `w:on`.

### Что доступно только рядом с жителем (22 студа, проверяет сервер)
Улучшение и облик вещей — у кузнеца (Борин, Дорн); объединение камней — у Лиры, у неё же бесплатно вынимать камни (в других местах — за `Costs.pull`); объединение рун и обучение умениям — у Орсина; улучшение фляг — у Фенника; сундук, потерянные вещи — у Гризнака; продажа и выкуп — в любой лавке или у Зафиры, азартная покупка — у Зафиры; яйцо питомца — у Твиг; создание гильдии и её хранилище — у Каэлена; отдых — у Марты. Сферы, вставка камней, дробление рун, разбор работают везде. Окно, открытое без нужного жителя, показывает такую кнопку выключенной с подсказкой, к кому идти (имя и место — `Data.npcs[id]`, отметка на карте).

### Как должно выглядеть окно
- Тёмный сланец с золотом, спокойно и дорого. Заголовки разделов — `Comp.head`; карточки — `Comp.card`; списки и сетки — внутри `Comp.well` или `Comp.scroll`. Цвет — по смыслу (редкость, стихия, хорошо/плохо), не для украшения.
- Два размера: **большой** (`w.size` от 1052×520 до 1552×800; расчётный экран 1600×900) и **телефон** (`w.compact`, экран не меньше 880×480, под содержимое ≈ 812×410). Оба обязаны выглядеть собранно: ничего не вылезает, не обрезается, не пустует. Считай ширины от `w.size` или долями, не жёсткими числами. На телефоне кнопки не ниже 32, текст не мельче 12.
- Каждое действие показывает цену, условие и результат; недоступное — приглушено с объяснением (подсказка или строка), а не просто молчит. Опасное — через `Comp.confirm`.
- Пока ждёшь сервер — кнопка выключена (`Comp.enable`), повторные нажатия не уходят. Обновление — по `w:on(...)`, а не по ответу запроса.
- Тексты — рядом с кодом: `local function L(en, ru) return if Loc.lang == "ru" then ru else en end`. Русский длиннее — проверяй на нём. Без смайликов. Числа — через `Format`.
- Общие строки и ошибки (`err_*`, `slot_*`, `kind_*`, `dt_*`) — `Loc.t(ключ)`; своих строк в `Strings.luau` без нужды не добавлять.

## 3. Запросы (`Ctl.ask`) — всё, что принимает сервер
Возвращают `ok, данные|ключ ошибки`. Изменения профиля приходят отдельно правками (`State.on`).
- **Вход**: `Boot` · `Char.create(имя 2–16, класс) → {slot, chars}` · `Char.play(slot)` · `Char.delete(slot, имя) → {chars}` · `Char.menu → {chars, cur, acc}` · `Login.claim → {i, got}` · `Code.use(код) → got`. Краткий вид героя в списках: `{name, class, lvl, asc, played, power, look(JSON), chapter, abyss}`.
- **Герой**: `Char.attr(стат, n)`, `Char.respecAttr`, `Tree.alloc({узлы})`, `Tree.refund(узел)`, `Tree.jewel(узел, ссылка?)`, `Asc.choose(id)`, `Asc.alloc("ветка_номер")`, `Asc.reset`, `Skill.learn(id)` (учитель Орсин или свиток), `Skill.bar(ячейка, id?)`, `Skill.rune(id, гнездо, стопка?)`, `Flask.up(id)`, `Flask.set(ячейка, id?)`, `Pet.set(id?)`, `Pet.egg → id`, `Pet.feed(id, корм, n)`, `Ach.claim(id)`, `Set.title(id?)`, `Set.set(ключ, значение)`.
- **Вещи**: `Inv.equip(ссылка, ячейка?)`, `Inv.unequip(ячейка, куда?)`, `Inv.move(откуда, куда)` (сундук — только рядом с Гризнаком), `Inv.lock(ссылка)`, `Inv.sort(вкладка сундука?)`, `Inv.salvage({ссылки ≤60}) → {bag, n}`, `Inv.sell({ссылки}) → {gold, n, buyback}`, `Inv.sellStack(id, n)`, `Inv.use(id, арг?)`, `Stash.quick(откуда, вкладка?)`, `Stash.buy`, `Stash.name(вкладка, имя)`, `Lost.take(ключ)` (потерянное, у Гризнака).
- **Ремесло**: `Craft.orb(сфера, ссылка, арг) → {item, res}`, `Craft.upgrade(ссылка) → {ok, item}`, `Craft.gem(ссылка, гнездо, камень?)`, `Craft.gemCombine(id, раз)`, `Craft.runeCombine(id)`, `Craft.runeGrind(id, n)`, `Craft.look(ссылка, образец?)`. Все цены и шансы — `Game/Costs`.
- **Лавки**: `Shop.open(id) → {gear{{item,price}}, gems, runes, fixed{["i"]={id,price}}, special, next, cur, bought, lvl, buyback}`, `Shop.buy(id, ключ g<i>|s|j<i>|r<i>|f<i>, n?)`, `Shop.gamble(вид)`, `Shop.buyback(uid)`.
- **Задания**: `Quest.talk(житель)`, `Quest.accept(id)`, `Quest.turnin(id)`, `Quest.abandon(id)`, `Quest.track(id?)`, `Quest.daily(i)`.
- **Мир**: `World.travel(место)`, `World.back`, `World.join(uid)`, `World.use(вид, id)` — `node` (жила, трава) → `{stack, n, till}`; `secret` → `{kind, id}`; `touch`; `altar`; `rest("inn"|место)`.
- **Подземелья**: `Dungeon.start(id, сложность, ступень?)`, `Dungeon.next`, `Dungeon.answer(uid вожака, да)`, `Dungeon.go`, `Dungeon.cancel`, `Dungeon.leave`, `Dungeon.back`, `Dungeon.use(объект, арг?)` (объекты плана; `"gate<N>"` — запертая сокровищница, нужен ключ; `"reward"`, `"home"`).
- **Люди**: `Party.invite(uid|имя) join(id) leave kick(uid) lead(uid) open(да, заметка?) list`, `Guild.create(имя, тег, значок, цвет, девиз?) invite join(id) leave kick(uid) rank(uid, ранг) edit(таблица) donate(n) put(ссылка) take(ключ) disband list decline(id)`, `Trade.ask(uid) item(ссылка) stack(id,n) gold(n) ready(да) confirm cancel`, `Inspect(uid)`, `Board.get("level"|"power"|"abyss")`, `Admin(текст)`.

Команды (`Ctl.Net.send`): `Cast(ячейка 0..6, x, z)`, `Aim(x,z)`, `Release()`, `Dodge(dx,dz)`, `Flask(ячейка)`, `Revive()`, `Unstuck()`, `Pick(добыча)`, `DungeonReady(заход)`.

## 4. Отдельные события (`Ctl.Net.on`)
`Toast(ключ)` · `Learned({умения})` · `SkillUp(id, ур)` · `Dead{killer, wait=3, where, loss, lives?}` · `Alive` · `Place(x,y,z,yaw)` сервер переставил героя · `QuestStep(id, шаг)` · `Studied(монстр)` бестиарий · `Resonance({id})` новый резонанс самоцветов · `PetNew(id)` · `PetUp(id, ур)` · `Spawned` · `Fade` затемнить на миг · `Found(место)` · `Waypoint(место)` · `RiftDone(ур)` · `Portal{x,z,till}|nil` · `Event(ключ, событие|nil)`: `boss{k,place,mob,lvl,t0|live,t1,by,id}`, `rift{k,x,z,lvl,wave,t1}`, `eclipse{k,t1}`, `festival{k}` · `News{k=found|plus|pet|abyss|worldboss, name, uid, …}`.
Отряд и гильдия: `Party(вид|nil)`, `PartyInvite{id,from,uid,n}`, `PartyPos({uid,x,z,пространство}…)`, `Guild(вид|nil)`, `GuildUp(ур)`, `GuildInvite{id,name,tag,icon,color,lvl,from}`. Обмен: `Trade{mine,his,wait}`, `TradeEnd(причина|"done")`, `TradeAsk{uid,name}`.
Подземелья: `DgAsk{id,diff,tier,lead,list{{uid,name,true|"wait"|false}},till}|nil` сбор отряда · `DgBack{id,diff,tier}` можно вернуться · `Dg(вид, …)`:
`load(info)` построить уровень и ответить `Net.send("DungeonReady", info.inst)` · `state(info)` · `room(id, зачищена)` · `gate(id)` открылись · `obj(id, состояние, арг)` · `lives(n, uid)` · `boss({id}, вид)` · `done(итог{id,diff,tier,trial,time,kills,list{{uid,name,class,kills,deaths}},inTime,limit,asc,first,record,bag})` · `fail(причина)` · `out(причина)` вышли · `simon(комната, порядок, 0.65)` · `press(комната, i, верно)` · `curse(комната, волна, из, до)` (0,0,1 — победа, 0 — провал) · `secret(gate)` · `puzzle(комната)` · `reward(x,z, порталX,порталZ)` (в координатах плана) · `hunter()`.
`info = {inst, id, seed, opts, ox,oy,oz, diff, tier, trial, seals, lvl, lives, t0, limit, rooms{зачищенные}, open{ворота}, objs{id→состояние}, state run|done|fail, solo, deaths}`. План — `DungeonGen.build(id, seed, opts)`; координаты мира = `ox + план.x`, `oz + план.z`, пол на `oy`. Состояния: сундук shut|locked|ready|open; святилище ready|used(эффект); жаровня ready|lit(сек, 0 — навсегда)|off; проклятый сундук ready|live|open.
Атрибуты игрока (видны всем): `Level Class CharName Title Asc Power HP(%) Dead Pet("вид:ур") Party GuildTag GuildColor GuildGold Look(JSON) Region Space Dungeon Loaded`.

## 5. Боевые события (`Ctl.ev(вид, fn(…))`)
Приходят пачками 20 раз в секунду всем в 190 студах. Стихия `dt`: phys fire cold light void (иногда heal). Чего нет — `false`/`nil`. Углы — радианы, направление `(-sin yaw, -cos yaw)`.
**Существа**: `ents({id, вид, ур, x,y,z, yaw, доля hp, size, team, {черты}|false, uid хозяина|false, метка|false}, …)` — одно событие со списком `list`; `gone({id…})`; `clear()`; `die(id, uid убийцы|false, x, z)`; `dmg({id, величина, вид, …})` тройками: вид 0 обычный, 1 крит, 2 периодический, 3 по герою (id героя), 4 блок, 5 уклонение, 6 лечение, 7 иммунитет, плюс 10×стихия (0 phys, 1 fire, 2 cold, 3 light, 4 void).
Снимок положений — `Net.onSnap(fn(buffer))`: u32 время мс (`Ctl.now()*1000 % 2^32`), далее по 11 байт: u16 id, i16 x, y, z (1/16 студа от начала пространства: мир 0,0,0; подземелье ox,oy,oz), u8 поворот (0–255 = круг), u8 здоровье (0–255), u8 биты: 1 горит, 2 холод, 4 шок, 8 яд, 16 кровь, 32 оглушён, 64 щит, 128 ярость. 10 раз в секунду, канал ненадёжный — сглаживать с задержкой ≈0.12 с.
**Снаряды и зоны**: `proj(sid, fx, x,y,z, dx,dz, скорость, дальность, r, dt, id цели|false, цвет|false, uid|false)`; `pend(sid, x,z, попал)`; `pturn(sid, x,z, dx,dz)`; `zone(zid, fx, x,z, r, сек, dt, за кем|false, team)`; `zend(zid)`; `nova(fx, x,z, r, dt)`; `chain(fx, {x,z,x,z,…})`; `fall(fx, x,z, r, задержка)`; `blast(fx, x,z, r, dt, yaw|false, id|false)`; `linefx(fx, x,z, yaw, длина, ширина, dt)`; `rain(fx, x,z, r, задержка, сек)`; `push(dx,dz)` — сдвинуть своего героя.
**Игроки** (по uid): `swing(uid, fx, x,z, yaw, reach, arc, i, попаданий)`; `cast(uid, умение, время, x,z)` (не приходит самому); `dash(uid, fx, x1,z1, x2,z2, время)`; `leap(uid, x1,z1, x2,z2, время)`; `blink(uid, fx, x1,z1, x2,z2)`; `buff(uid, fx, умение, r)`; `gadget(gid, fx, x,z, сек, uid, r, n)`; `gend(gid, сработал)`; `gshot(gid, x,z)`; `flick(uid, x,z, id цели)`; `chan(uid, умение, yaw, r)`; `beam(uid, yaw, длина)`; `chend(uid)`; `dodge(uid, dx,dz)` (не самому); `drink(uid, фляга)`; `level(id, uid, ур)`; `revive(uid, x,z)`; `hdie(uid)`.
**Только своему герою**: `v(hp,maxHp,mp,maxMp,barrier,maxBarrier,walk,reserve)`; `buffs({{id, до, n, v, всего}…})` полный список; `cd(умение|"dodge", до, всего)` (0,0 — сброшена); `nocast(ячейка, причина)`; `xp(n)`; `gold(n, x|nil, z|nil)`; `drop(id, info, x,y,z, откуда x,z, предмет?)` (info предмета `{b,r,u|st|false,il}`, стопки `{стопка, n}`); `got(id)`; `dps(урон в сек, сек)` манекен.
**Монстры**: `act(id, умение, замах, yaw, tx,tz)`; `tele(вид, x,z, a,b, yaw, задержка, dt, fx|false, id)` предупреждение на земле: `c` круг a=r, `r` кольцо a=r b=внутр., `l` полоса a=длина b=ширина, `k` конус a=длина b=угол; `lob(id, x,z, сек, fx)`; `conefx(fx, x,z, yaw, длина, угол, dt, id)`; `ringfx(fx, x,z, r, внутр., dt)`; `mleap(id, x1,z1,x2,z2, сек)`; `mdash(id, x1,z1,x2,z2, сек, fx)`; `mbeam(id, x,z, yaw, лучей, длина, ширина, сек, поворот °/с, dt, t0)`; `mhide(id, x,z, fx)` / `mshow(id, x,z, fx)`; `mblink(id, x1,z1,x2,z2)`; `spot(id)` заметил; `stun(id, сек, вид)`; `phase(id, n)`.
Эффекты умений `fx`: slash arrow aura bolt slam heavy guard rain firezone summon shadowstep curse meteor raise sunlance crack whirl shout rush dance crescent throw orbit powerarrow firearrow icearrow poisoncloud poisonarrow spiketrap firetrap ballista vault knife smoke phantom fireball icelance lightning frostnova firenova blink blizzard stormorb thunder icearmor beam rift drain bonespear holy consecrate hammer heal divine shards totem cataclysm cuts resonance.
Эффекты монстров: void fire ice sun rock arrow spit acid lava icelance thunder shard burrow splash shadowstep knife web thorn fireball spark phantom bomb cart wave whirlpool hands sand sunfall meteor crescent rift root drum mheal boom spawn hit raise curse.
Анимации героя (`anim` умения): cast castup bow slam dash place sweep shout spin guard throw bowup nova swing leap bash flurry vault stab spinthrow beam.

### Предсказание своих умений
Сервер не примет приём, если герой оглушён или заморожен, занят (`busy`, допуск 0.13 с), перезарядка не прошла (допуск 0.12 с), не хватает маны или оружие не то. После приёма герой занят `c.cast` секунд. Удар происходит через: 0 — рывок, прыжок, скачок; `min(0.1, cast×0.3)` — усиления; иначе `cast×0.42`. Луч и вихрь — удержание: `chan` … `Release` → `chend`. Уклонение: перезарядка `sheet.dodgeCd`, неуязвимость 0.38 с, до 34 студов. Своему герою `cast` не приходит: анимацию и взмах (`Vfx.swing`) показывает `Skill` сразу, а пришедший `swing` со своим uid служит только для отдачи при попадании.

## 6. Мир и движение
- Движением своего героя управляет клиент (обычный Humanoid, `WalkSpeed` ставит сервер); сервер проверяет. `push`, `dash`, `leap`, `blink`, `flick`, `Place` клиент исполняет сам своему герою.
- Земля — Terrain; места запечены в `Workspace.World`; растения, жители, жилы, сундуки-секреты — местные, их ставит клиент (`WorldMap.scatter`, `Layout`, `Quests.npcPos`). Метка `Fade` — высокие постройки: прятать, если заслоняют героя; метка `Alive` — в модели есть подвижные детали (Float, Portal, Abyss, Lava, Pool, Cog, Flicker).
- Подземелье строит клиент: `Tiles.build(plan, Vector3.new(ox,oy,oz), папка, {…}) → view{zones, edges, gates, …}` и `Props.*`. Потолков нет, стены 16 — между камерой и героем их нужно гасить (`view.edges`), дальние зоны не показывать (`view.zones`).

## 7. Проверка картинкой
`tools/gui.sh <сценарий> <файл.png> [ширина высота] [аргументы]` рисует интерфейс так, как его покажет Roblox. Сценарии — `tools/gui/*.luau`; как писать свой — в начале `tools/gui.luau`. Каждое окно смотреть минимум так: 1600×900 по-русски, 812×375 (телефон) по-русски, 1280×720 по-английски.
