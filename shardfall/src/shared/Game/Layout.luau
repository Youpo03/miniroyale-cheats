--!nonstrict
--[[ Обстановка мест открытого мира. Layout.place(id) -> { items = предметы для сборки мира, solids = непроходимые круги для сервера }.
Layout.spot(id, name) — точки, важные для игры: wp (путевой камень), secret, touch, altar, portal, rest, start.
Координаты точек — сдвиг от центра места; k — доля радиуса площадки. ]]
local Data = require(script.Parent.Parent.Data)
local Layout = {}

-- вид места -> { точка = {x, z} } в студах; если число меньше 1.5 по модулю — это доля радиуса
local SPOTS = {
	town = { wp = { -22, 20 }, start = { 0, 27 } },
	outpost = { wp = { -10, 3 } },
	shrine = { secret = { 0, -9 } },
	hut = { wp = { -13, 11 } },
	ruin = { secret = { 0.34, -0.38 }, touch = { -0.36, -0.3 } },
	entrance = { portal = { 0, -11 }, wp = { 17, 12 } },
	arena = { altar = { 0, 0.74 }, wp = { 0.42, 0.78 } },
	village_ruin = { secret = { 0.42, -0.34 }, touch = { 0, 2 } },
	shipwreck = { secret = { 4, -13 } },
	oasis = { secret = { 12, -15 }, wp = { -0.55, 0.4 } },
	lake = { secret = { 8, -8 } },
	den = { secret = { 0, -17 } },
	springs = { rest = { 0, -7 }, wp = { -17, 14 } },
	tower = { touch = { 9, 9 } },
	cult_camp = { secret = { 0, -20 } },
	garden = { secret = { 0, -12 }, wp = { -11, 10 } },
}
Layout.SPOTS = SPOTS
--- Мировые координаты точки места: x, z или nil.
function Layout.spot(id: string, name: string): (number?, number?)
	local p = Data.places[id]
	local s = p and SPOTS[p.kind] and SPOTS[p.kind][name]
	if not s then return nil, nil end
	local function at(v: number): number return if math.abs(v) < 1.5 then v * p.r else v end
	return p.x + at(s[1]), p.z + at(s[2])
end

function Layout.place(_id: string) return { items = {}, solids = {} } end
return Layout
