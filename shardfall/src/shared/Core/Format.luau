--!strict
local Format = {}

--- 1234567 -> "1 234 567"
function Format.int(n: number): string
	local neg = n < 0
	local s = tostring(math.floor(math.abs(n) + 0.5))
	local out = string.gsub(string.reverse((string.gsub(string.reverse(s), "(%d%d%d)", "%1 "))), "^ ", "")
	return (neg and "-" or "") .. out
end

--- 12345 -> "12.3K"
function Format.short(n: number): string
	local a = math.abs(n)
	if a < 10000 then return Format.int(n) end
	for _, u in { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } } do
		local d, name = u[1] :: number, u[2] :: string
		if a >= d then
			local v = n / d
			return (if math.abs(v) >= 100 then string.format("%d", math.floor(v)) else (string.gsub(string.format("%.1f", v), "%.0$", ""))) .. name
		end
	end
	return Format.int(n)
end

--- число без лишних нулей: 1.50 -> "1.5"
function Format.num(n: number, digits: number?): string
	local s = string.format("%." .. (digits or 1) .. "f", n)
	if string.find(s, "%.") then s = string.gsub(string.gsub(s, "0+$", ""), "%.$", "") end
	return s
end

function Format.time(sec: number): string
	sec = math.max(0, math.floor(sec))
	local h, m, s = sec // 3600, (sec % 3600) // 60, sec % 60
	if h > 0 then return string.format("%d:%02d:%02d", h, m, s) end
	return string.format("%d:%02d", m, s)
end

return Format
