--!nonstrict
--[[ Объёмная кукла героя для окон: Doll.new(parent, {s, p, a, look, class, uid, turn, fov, far, high}) → { frame, set(look), spin(угол) }
look — JSON атрибута Look или таблица; без него показывает своего героя и следит за сменой вещей. ]]
local HttpService = game:GetService("HttpService")
local Ctl = require(script.Parent.Parent.Ctl)
local Comp = require(script.Parent.Comp)
local Armor = require(Ctl.Shared.Models.Armor)

local Doll = {}
local live = {}
local function decode(look)
	if type(look) ~= "string" then return look end
	local ok, t = pcall(HttpService.JSONDecode, HttpService, look)
	return if ok then t else nil
end
function Doll.new(parent, o)
	o = o or {}
	local st = Comp.stage(parent, { s = o.s, p = o.p, a = o.a, z = o.z, o = o.o, turn = o.turn ~= false })
	local api: any = { frame = st.frame, stage = st, yaw = 0 }
	local token = 0
	local target = Vector3.new(0, o.high or 2.75, 0)
	local view = { target = target, pos = target + Vector3.new(0, 0.9, -(o.far or 13.5)), fov = o.fov or 27 }
	function api.set(look)
		token += 1
		local my = token
		local t = decode(look) or { c = o.class }
		task.spawn(function()
			local d
			if Ctl.Avatars and Ctl.Avatars.doll then
				Ctl.guard("Doll", function() d = Ctl.Avatars.doll(t, { uid = o.uid or Ctl.uid, class = o.class or t.c }) end)
			end
			if not d then d = Armor.dummy(t, { fx = true }) end
			local model = if typeof(d) == "Instance" then d else d.model
			if my ~= token or not st.frame.Parent then
				model:Destroy()
				return
			end
			api.doll = d
			st.set(model, view)
		end)
	end
	function api.spin(a: number) st.spin(a) end
	if o.look then api.set(o.look)
	else
		local p = Ctl.player
		local function own() api.set(p:GetAttribute("Look")) end
		local c = p:GetAttributeChangedSignal("Look"):Connect(own)
		st.frame.Destroying:Connect(function() c:Disconnect() end)
		own()
	end
	live[api] = true
	st.frame.Destroying:Connect(function() live[api] = nil end)
	return api
end
function Doll.step()
	local t = os.clock()
	for d in live do
		if d.doll and typeof(d.doll) ~= "Instance" and d.doll.step then d.doll.step(t) end
	end
end
return Doll
