--!strict
-- Настройки проекта, которые владелец меняет чаще всего.
return {
	VERSION = "1.0.0",
	STORE = "Shardfall_v1", -- имя хранилища; смени для полного сброса прогресса
	-- id игроков, которым доступны команды /help_admin (владелец плейса добавляется сам)
	ADMINS = {} :: { number },
	-- после загрузки картинок assets/icons/icons_1.png, _2, _3 в Roblox впиши сюда их id через запятую по порядку:
	-- "rbxassetid://1,rbxassetid://2,rbxassetid://3" — значки загрузятся быстрее. Пусто — работает встроенная копия
	ICON_ATLAS = "",
	-- то же для карты мира: id картинки assets/map/world.png, "rbxassetid://4"
	MAP_IMAGE = "",
	-- геймпассы и продукты: 0 — выключено
	PASS_STASH = 0,
	-- темп игры
	RATE_XP = 1,
	RATE_GOLD = 1,
	RATE_LOOT = 1,
	WORLD_BOSS_EVERY = 1200, -- секунд между мировыми боссами
	RIFT_EVERY = 420,
	MAX_LEVEL = 100,
	-- промокоды: впиши свои; каждый срабатывает один раз на аккаунт. till — unix-время окончания (необязательно)
	CODES = {
		HEARTH = { gold = 300, bag = { elixir_xp = 1, orb_spark = 3 } },
		SHARDFALL = { gold = 200, bag = { ["ruby:1"] = 1, ["sapphire:1"] = 1, ["emerald:1"] = 1 } },
	} :: { [string]: any },
}
