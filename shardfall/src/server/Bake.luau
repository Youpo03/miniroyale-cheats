--!nonstrict
--[[ Запекание рельефа в файл места — один раз, руками владельца. Открой место в Studio (игра не запущена), внизу в командной строке (View → Command Bar) выполни:
	require(game.ServerScriptService.Server.Bake)()
Дождись строки «Готово», затем сохрани и опубликуй место (File → Save, File → Publish to Roblox). Сервер увидит отпечаток и перестанет строить рельеф при каждом запуске.
Повторный запуск очищает рельеф и строит заново: делай так после каждого обновления карты. Службы игры для этого не нужны. ]]
local RS = game:GetService("ReplicatedStorage")
local function say(ru: string, en: string) print(`[Bake] {ru} | {en}`) end
-- точка в истории правок Studio: одно «Отменить» возвращает прежний рельеф
local function mark(name: string) pcall(function() game:GetService("ChangeHistoryService"):SetWaypoint(name) end) end

return function(): boolean
	if game:GetService("RunService"):IsRunning() then
		warn("[Bake] Останови игру: рельеф сохраняется только в режиме правки | Stop the game first: terrain is saved only in edit mode")
		return false
	end
	-- Studio помнит загруженные модули до закрытия места; копия папки даёт свежий код после обновления
	local Ground = require(RS.Shared:Clone().Game.Ground)
	local ter = workspace.Terrain
	mark("Shardfall: до запекания")
	say("Строю рельеф, это займёт до минуты. Не закрывай Studio…", "Building the terrain, up to a minute. Keep Studio open…")
	local t, shown = os.clock(), 0
	Ground.paint()
	Ground.begin()
	local ready = Ground.run(60, nil, function(k: number)
		if k >= shown + 0.1 and k < 1 then
			shown = math.floor(k * 10) / 10
			say(`{shown * 100}%`, `{shown * 100}%`)
		end
	end)
	local _, _, areas, failed = Ground.progress()
	if not ready or failed > 0 then
		warn(`[Bake] Не получилось, участков с ошибкой: {failed}. Отпечаток не поставлен, сервер построит рельеф сам | Failed areas: {failed}. The terrain is not stamped, the server will build it itself`)
		return false
	end
	Ground.seal()
	mark("Shardfall: рельеф запечён")
	local cells, sec = ter:CountCells(), math.floor(os.clock() - t + 0.5)
	say(`Готово: {areas} участков, {cells} клеток, {sec} с. Теперь сохрани и опубликуй место.`, `Done: {areas} areas, {cells} cells, {sec} s. Now save and publish the place.`)
	if not workspace:FindFirstChild("World") then
		say("Папки Workspace.World нет — постройки сервер соберёт сам при запуске.", "Workspace.World is missing — the server will assemble the buildings on start.")
	end
	return true
end
