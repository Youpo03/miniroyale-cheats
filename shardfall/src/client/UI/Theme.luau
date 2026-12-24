--!nonstrict
-- Единый вид интерфейса: цвета, шрифты, размеры, скорости. Меняешь здесь — меняется везде.
local C = Color3.fromHex
local F = Enum.FontWeight
local function font(name: string, w, italic: boolean?) return Font.new("rbxasset://fonts/families/" .. name .. ".json", w, if italic then Enum.FontStyle.Italic else Enum.FontStyle.Normal) end

local Theme = {
	-- фоны: от самого глубокого к приподнятому
	bg0 = C("090b11"), bg1 = C("11141d"), bg2 = C("191d29"), bg3 = C("232939"), bg4 = C("303850"),
	line = C("2f3547"), lineSoft = C("222736"),
	-- золото рамок и заголовков
	gold = C("c9a064"), goldHi = C("f4d79a"), goldLo = C("73552f"), goldDim = C("8d7148"),
	-- текст
	text = C("ece6d8"), dim = C("a3a3b2"), faint = C("6d7082"), dark = C("1a130a"),
	-- смысловые
	good = C("7fd884"), bad = C("ff6b5a"), warn = C("ffbf5e"), info = C("7ab8ff"),
	hp = C("d9343f"), hpHi = C("ff7a70"), mana = C("3577e6"), manaHi = C("7fb4ff"), barrier = C("86dcff"), xp = C("a77bff"), rage = C("ff9a3c"),
	-- стихии
	phys = C("d8d0c4"), fire = C("ff7a3a"), cold = C("78c8ff"), light = C("ffe25a"), void = C("b46aff"),
	-- роли в подземелье, отряд, гильдия
	ally = C("7fd884"), party = C("8ad0ff"), guild = C("9be08a"), foe = C("ff6b5a"),
}
Theme.font = {
	body = font("GothamSSm", F.Medium),
	reg = font("GothamSSm", F.Regular),
	bold = font("GothamSSm", F.Bold),
	black = font("GothamSSm", F.Heavy),
	head = font("Merriweather", F.Bold),
	title = font("Merriweather", F.Heavy),
	lore = font("Merriweather", F.Regular, true),
	mono = font("RobotoMono", F.Medium),
}
-- размеры текста (до общего масштаба)
Theme.size = { tiny = 12, small = 13, body = 15, big = 18, head = 20, title = 28, huge = 44 }
Theme.pad = 12
Theme.gap = 8
Theme.corner = 6
Theme.slot = 54 -- ячейка предмета
Theme.time = { fast = 0.12, norm = 0.2, slow = 0.35 }

--- Осветлить (k > 0) или затемнить (k < 0) цвет.
function Theme.shade(c: Color3, k: number): Color3
	return if k >= 0 then c:Lerp(Color3.new(1, 1, 1), k) else c:Lerp(Color3.new(0, 0, 0), -k)
end
--- Color3 из строки hex, имени темы или самого Color3.
function Theme.color(c): Color3
	if typeof(c) == "Color3" then return c end
	return Theme[c] or C(c)
end
--- Обернуть текст цветом для RichText.
function Theme.rich(t: string, c, bold: boolean?): string
	local s = `<font color="#{Theme.color(c):ToHex()}">{t}</font>`
	return if bold then "<b>" .. s .. "</b>" else s
end
--- Экранирование пользовательского текста внутри RichText.
function Theme.esc(t: string): string
	return (string.gsub(string.gsub(string.gsub(t, "&", "&amp;"), "<", "&lt;"), ">", "&gt;"))
end
return Theme
