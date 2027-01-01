-- Проверка связей между службами: каждая функция Svc.X.y, которую кто-то вызывает, должна существовать. Так же для Ctl на клиенте и запросов Net.
local fs = require("@lune/fs")
local process = require("@lune/process")
local bad = 0
local function files(dir: string, out)
	for _, n in fs.readDir(dir) do
		local p = dir .. "/" .. n
		if fs.isDir(p) then files(p, out) elseif string.match(n, "%.luau$") then table.insert(out, p) end
	end
	return out
end
local function strip(s: string): string
	s = string.gsub(s, "%-%-%[%[.-%]%]", "")
	return (string.gsub(s, "%-%-[^\n]*", ""))
end
-- что объявлено в модуле: Name.x = / function Name.x / Name.x, Name.y =
local function exports(src: string, name: string)
	local e = {}
	for k in string.gmatch(src, "function " .. name .. "[%.:]([%w_]+)") do e[k] = true end
	for line in string.gmatch(src, "[^\n]+") do
		local left = string.match(line, "^%s*(" .. name .. "%.[%w_%.,%s]-)=[^=]")
		if left then for k in string.gmatch(left, name .. "%.([%w_]+)") do e[k] = true end end
	end
	for k in string.gmatch(src, name .. "%.([%w_]+)%s*=[^=]") do e[k] = true end
	-- поля в конструкторе local Name = { ... }
	local head = string.match(src, "local " .. name .. "[^=\n]*= (%b{})")
	if head then for k in string.gmatch(head, "([%w_]+)%s*=") do e[k] = true end end
	return e
end
local function check(kind: string, dir: string, tbl: string)
	if not fs.isDir(dir) then return end
	local ex, src = {}, {}
	for _, p in files(dir, {}) do
		local name = string.match(p, "([%w_]+)%.luau$")
		src[p] = strip(fs.readFile(p))
		-- окна (UI/Windows) в Ctl не попадают, а зовутся иногда так же, как модули
		if not string.find(p, "/Windows/") then ex[name] = exports(src[p], name) end
	end
	local n = 0
	-- поля самой общей таблицы (Ctl.Net, Ctl.Data …) — не модули
	local own = {}
	local at = `{string.match(dir, "^src/%w+")}/{tbl}.luau`
	if fs.isFile(at) then for k in string.gmatch(strip(fs.readFile(at)), "[\n%s,{]" .. "(%u%w*) = ") do own[k] = true end for k in string.gmatch(strip(fs.readFile(at)), tbl .. "%.(%u%w*) = ") do own[k] = true end end
	for p, s in src do
		for a, b in string.gmatch(s, tbl .. "%.(%u[%w_]*)%.([%w_]+)") do
			n += 1
			if own[a] then continue end
			if not ex[a] then
				print(`{p}: нет модуля {tbl}.{a}`)
				bad += 1
			elseif not ex[a][b] then
				print(`{p}: нет {tbl}.{a}.{b}`)
				bad += 1
			end
		end
	end
	print(`{kind}: проверено обращений {n}`)
end
check("сервер", "src/server/Services", "Svc")
check("клиент", "src/client", "Ctl")
-- запросы и события: клиент вызывает только то, что сервер объявил, и слушает то, что сервер шлёт
local srv, cli = "", ""
for _, p in files("src/server", {}) do srv ..= strip(fs.readFile(p)) end
if fs.isDir("src/client") then for _, p in files("src/client", {}) do cli ..= strip(fs.readFile(p)) end end
local handled, fired = {}, {}
for n in string.gmatch(srv, 'Net%.handle%("([%w%.]+)"') do
	if handled[n] then print("запрос объявлен дважды: " .. n) bad += 1 end
	handled[n] = true
end
for n in string.gmatch(srv, 'Net%.on%("([%w%.]+)"') do handled[n] = true end
for n in string.gmatch(srv, 'Net%.fire%w*%([^"\n]-"([%w%.]+)"') do fired[n] = true end
local used, heard = {}, {}
for n in string.gmatch(cli, 'Net%.call%("([%w%.]+)"') do used[n] = true end
for n in string.gmatch(cli, 'Net%.send%("([%w%.]+)"') do used[n] = true end
for n in string.gmatch(cli, 'act%("([%w%.]+)"') do used[n] = true end
for n in string.gmatch(cli, 'Net%.on%("([%w%.]+)"') do heard[n] = true end
if next(used) then
	for n in used do if not handled[n] then print("клиент вызывает неизвестное: " .. n) bad += 1 end end
	for n in handled do if not used[n] then print("  не используется клиентом: " .. n) end end
	for n in heard do if not fired[n] then print("клиент ждёт событие, которого нет: " .. n) bad += 1 end end
	for n in fired do if not heard[n] then print("  событие никто не слушает: " .. n) end end
end
print(if bad == 0 then "PASS static" else "FAIL static: " .. bad)
process.exit(if bad == 0 then 0 else 1)
