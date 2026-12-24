--!nonstrict
--[[ Рельеф и постройки открытого мира на сервере.
Если владелец запёк рельеф (Studio, командная строка: require(game.ServerScriptService.Server.Bake)()), служба только сверяет отпечаток. Иначе init строит город
с окрестностями сразу, а start — остальной мир фоном, в первую очередь вокруг героев. Папка Workspace.World приходит из assets/World.rbxm (tools/bake_world);
если её нет, служба собирает постройки сама тем же кодом. need(x, z, r) — рельеф вокруг точки немедленно: перед появлением и телепортом героя. ]]
local RS = game:GetService("ReplicatedStorage")
local Data = require(RS.Shared.Data)
local Relief = require(RS.Shared.Game.Ground)
local Svc = require(script.Parent.Parent.Svc)

local Ground = {}
local TOWN = Data.places.hearth
local off = false -- проверки и картинки без рельефа: атрибут Workspace.NoGround
local bare = false -- построек в файле места нет

function Ground.need(x: number, z: number, r: number) if not off then Relief.need(x, z, r) end end
--- Рельеф готов целиком?
function Ground.done(): boolean return off or Relief.done() end

-- точки, вокруг которых мир нужен в первую очередь
local function near()
	local out = {}
	for _, h in Svc.Space.world.heroes do table.insert(out, { h.x, h.z }) end
	return out
end
-- пока в мире никого нет, можно занять почти весь кадр
local function budget(): number return if next(Svc.Space.world.heroes) then 9 else 28 end

--- Собирает постройки порциями: место целиком появляется в мире, когда готово; сначала ближние к героям.
local function structures()
	local root = Instance.new("Folder")
	root.Name = "World"
	root.Parent = workspace
	local list = require(RS.Shared.Models.Landmarks).sections()
	local stop = os.clock() + budget() / 1000
	while #list > 0 do
		local pts = near()
		table.insert(pts, { TOWN.x, TOWN.z })
		local best, bd = 1, math.huge
		for i, s in list do
			for _, p in pts do
				local d = (s.x - p[1]) ^ 2 + (s.z - p[2]) ^ 2
				if d < bd then best, bd = i, d end
			end
		end
		local s = table.remove(list, best)
		local f = Instance.new("Folder")
		f.Name = s.name
		for _, job in s.jobs do
			local ok, err = pcall(job, f)
			if not ok then warn(`[Ground] {s.name}: {err}`) end
			if os.clock() >= stop then
				task.wait()
				stop = os.clock() + budget() / 1000
			end
		end
		f.Parent = root
	end
	root:SetAttribute("Ready", true)
end

function Ground.init()
	if workspace:GetAttribute("NoGround") then
		off = true
		return
	end
	bare = workspace:FindFirstChild("World") == nil
	Relief.paint()
	local ok, why = Relief.baked()
	if ok then return end
	if why then warn(if why == "old" then "[Ground] запечённый рельеф сделан по старой карте — строю новый; запеки заново: require(game.ServerScriptService.Server.Bake)()" else "[Ground] в Terrain лежит чужой рельеф — на время игры заменяю") end
	Relief.begin()
	Relief.need(TOWN.x, TOWN.z, 230)
end
function Ground.start()
	if off then return end
	if bare then structures() end
	if Relief.done() then return end
	local t = os.clock()
	if Relief.run(budget, near) then
		local _, cells, _, failed = Relief.progress()
		print(string.format("[Ground] рельеф построен за %.1f с: %d клеток%s", os.clock() - t, cells, if failed > 0 then `, участков с ошибкой: {failed}` else ""))
	end
end
return Ground
