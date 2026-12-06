-- Blocos de mods que foram tirados do servidor viram ar (no mapa e nos
-- inventarios), em vez de aparecer como "bloco desconhecido".
-- Lista em blocos_removidos.txt (um nome por linha). Hoje: My Boardgames
-- (xadrez, damas, Uno...), removido a pedido em 06/12/2026.
-- Se um desses mods voltar a ser ativado, o bloco dele vale (o alias so e
-- registrado para nomes que nao existem).

local path = minetest.get_modpath("mods_removidos") .. "/blocos_removidos.txt"
local f = io.open(path, "r")
if not f then return end
local count = 0
for line in f:lines() do
	local name = line:match("^%s*(%S+)%s*$")
	if name and not minetest.registered_items[name] and not minetest.registered_aliases[name] then
		minetest.register_alias(name, "air")
		count = count + 1
	end
end
f:close()
minetest.log("action", ("[mods_removidos] %d blocos antigos viram ar"):format(count))
