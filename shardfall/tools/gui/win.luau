-- Окно настоящего клиента: tools/gui.sh win out.png [ш в] <окно|-> [класс] [уровень] [команды админа через ;]
return function(env)
	local id = env.args[1] or "-"
	for cmd in string.gmatch(env.args[4] or "", "[^;]+") do env.c:admin(cmd) end
	if id ~= "-" then env.open(id) end
end, function(args)
	return { full = { class = args[2] or "mage", lvl = tonumber(args[3]) or 30 } }
end
