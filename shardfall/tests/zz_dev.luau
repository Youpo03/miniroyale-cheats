--!nocheck
local T = require("./lib")
local M = T.M
T.start()
local WS = M.game:GetService("Workspace")
local c = T.client("Tester", 501, "warrior", { lvl = 30, x = 900, z = 900 })
local E = c.Ctl.Entities
c:admin("god")
T.run(0.5)
c:admin("spawn wolf 5")
c:admin("spawn goblin_archer 3")
c:admin("spawn goblin_brute 3")
local worstNow, worstPast, jump, sum, cnt = 0, 0, 0, 0, 0
local hist, last = {}, {}
local ty = {}
for f = 1, 60 * 12 do
	M.step(1 / 60)
	local hh = {}
	for id, m in T.Svc.Mobs.list do hh[id] = { m.x, m.z, m.y } end
	table.insert(hist, { M.now, hh })
	if #hist > 60 then table.remove(hist, 1) end
	if f > 30 then
		for id, e in E.list do
			local m = T.Svc.Mobs.list[id]
			if m and not e.hidden then
				local d = math.sqrt((m.x - e.x) ^ 2 + (m.z - e.z) ^ 2)
				if d > worstNow then worstNow = d ty.now = m.def.id .. " " .. tostring(e.act) .. " tk" .. tostring(e.tk) end
				local p = hist[math.max(1, #hist - 8)][2][id]
				if p then local q = math.sqrt((p[1] - e.x) ^ 2 + (p[2] - e.z) ^ 2) if q > worstPast then worstPast = q ty.past = m.def.id .. " " .. tostring(e.act) .. " tk" .. tostring(e.tk) end end
				sum += d cnt += 1
				local l = last[id]
				if l then
					local j = math.sqrt((l[1] - e.x) ^ 2 + (l[2] - e.z) ^ 2)
					if j > jump and not e.tk then jump = j ty.jump = m.def.id .. " " .. tostring(e.act) end
				end
				last[id] = { e.x, e.z }
			end
		end
	end
end
print(string.format("наибольшее расхождение сейчас %.2f (%s), с прошлым 0.13 с %.2f (%s), скачок за кадр %.2f (%s), среднее %.2f", worstNow, ty.now or "", worstPast, ty.past or "", jump, ty.jump or "", sum / cnt))
local st = {}
for id, e in E.list do table.insert(st, `{e.def.id}:{e.act or "-"}:{string.format("%.1f", e.v)}:{string.format("%.2f", e.y - T.Svc.Mobs.list[id].y)}`) end
print(table.concat(st, " "))
local inst = #WS.Local:GetDescendants()
c:admin("kill")
T.run(0.3)
print("тел", #E.bodies)
T.run(3)
print("тел", #E.bodies, "экземпляров", inst, #WS.Local:GetDescendants())
local k = 0
for _ in E.list do k += 1 end
print("осталось", k)
T.finish("dev")
