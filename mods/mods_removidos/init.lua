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

-- Itens de mods tirados que tem nomes demais para listar (Clothing: cada
-- roupa em dezenas de cores) somem do inventario de quem entra.
local PREFIXOS = { "clothing:" }
minetest.register_on_joinplayer(function(player)
	local inv = player:get_inventory()
	if not inv then return end
	for listname, list in pairs(inv:get_lists()) do
		local mudou = false
		for i, stack in ipairs(list) do
			local name = stack:get_name()
			if name ~= "" and not minetest.registered_items[name] then
				for _, p in ipairs(PREFIXOS) do
					if name:sub(1, #p) == p then
						list[i] = ItemStack("")
						mudou = true
						break
					end
				end
			end
		end
		if mudou then inv:set_list(listname, list) end
	end
end)
