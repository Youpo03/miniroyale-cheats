--!nonstrict
-- Заглушка: расстановка построек будет описана на этапе мира.
local Layout = {}
function Layout.place(_id: string) return { items = {}, solids = {} } end
return Layout
