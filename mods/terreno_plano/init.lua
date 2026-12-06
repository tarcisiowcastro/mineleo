-- Terreno plano: muda os ruidos do gerador de mapa v7 para que o terreno
-- NOVO (o que ainda nao foi gerado) tenha grandes planicies, morros mais
-- baixos e montanhas mais raras e mais baixas. Rios e cavernas continuam.
--
-- O que ja foi gerado nunca muda. Na divisa entre o mapa velho e o novo pode
-- aparecer um degrau ou paredao (as alturas mudam de um chunk pro outro).
--
-- Os valores ficam gravados no map_meta.txt do mundo. Para voltar ao padrao
-- do Luanti nas areas que ainda vao ser geradas, ponha no minetest.conf:
--     terreno_plano.ativo = false
-- (o mod regrava os valores padrao). Nao basta tirar o mod.

local ativo = minetest.settings:get_bool("terreno_plano.ativo", true)
local mg_name = minetest.get_mapgen_setting("mg_name")

local function np(offset, scale, spread, seed, octaves, persistence, flags)
	if type(spread) == "number" then
		spread = { x = spread, y = spread, z = spread }
	end
	return {
		offset = offset, scale = scale, spread = spread,
		seed = seed, octaves = octaves, persistence = persistence,
		lacunarity = 2.0, flags = flags or "eased",
	}
end
local MOUNTAIN_SPREAD = { x = 250, y = 350, z = 250 }

-- Padrao do Luanti 5.6.1 (minetest.conf.example) para os ruidos que mexemos.
local PADRAO = {
	mgv7_np_terrain_base    = np(4, 70, 600, 82341, 5, 0.6),
	mgv7_np_terrain_alt     = np(4, 25, 600, 5934, 5, 0.6),
	mgv7_np_terrain_persist = np(0.6, 0.1, 2000, 539, 3, 0.6),
	mgv7_np_height_select   = np(-8, 16, 500, 4213, 6, 0.7),
	mgv7_np_mount_height    = np(256, 112, 1000, 72449, 3, 0.6),
	mgv7_np_mountain        = np(-0.6, 1, MOUNTAIN_SPREAD, 5333, 5, 0.63, ""),
}

-- Mais plano. As sementes (seed) sao as mesmas do padrao: o desenho do mapa
-- continua parecido, so muda a altura.
local PLANO = {
	-- terreno baixo (planicie): bem mais liso, um pouco acima do mar.
	-- Ainda sobra bastante mar e lago (testado: 20% a 40% de agua).
	mgv7_np_terrain_alt     = np(7, 12, 600, 5934, 5, 0.6),
	-- terreno alto (morros): metade da altura
	mgv7_np_terrain_base    = np(7, 32, 600, 82341, 5, 0.6),
	-- menos aspereza nos dois
	mgv7_np_terrain_persist = np(0.45, 0.08, 2000, 539, 3, 0.6),
	-- quase todo lugar usa o terreno baixo; morros ficam em manchas
	mgv7_np_height_select   = np(-14, 16, 500, 4213, 6, 0.7),
	-- montanhas mais baixas...
	mgv7_np_mount_height    = np(120, 50, 1000, 72449, 3, 0.6),
	-- ...e mais raras
	mgv7_np_mountain        = np(-0.75, 1, MOUNTAIN_SPREAD, 5333, 5, 0.63, ""),
}

if mg_name ~= "v7" then
	minetest.log("action", ("[terreno_plano] mapgen %s: nada alterado (so ajusta o v7)"):format(
		tostring(mg_name)))
	return
end

local valores = ativo and PLANO or PADRAO
for name, value in pairs(valores) do
	minetest.set_mapgen_setting_noiseparams(name, value, true)
end
minetest.log("action", ("[terreno_plano] mapgen v7: valores %s aplicados ao terreno novo"):format(
	ativo and "planos" or "padrao"))
