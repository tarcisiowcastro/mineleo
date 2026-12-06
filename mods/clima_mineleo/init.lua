-- Ajustes do clima para o MineLeo.
--
-- O Climate API regrava o ceu (nuvens, cor, sol, lua, estrelas) de cada
-- jogador a cada ciclo, em qualquer altura. Nos planetas e camadas
-- (other_worlds, planetas) isso brigava com o ceu do planeta: o ceu sumia a
-- cada poucos segundos e voltava. Aqui o clima so mexe no ceu de quem esta
-- na Terra, entre mineleo.clima_y_min e mineleo.clima_y_max (vale na hora).

local settings = minetest.settings
local water_level = tonumber(minetest.get_mapgen_setting("water_level")) or 1

local function num(key, default)
	return tonumber(settings:get(key)) or default
end

local function na_terra(player)
	local pos = player and player:get_pos()
	if not pos then return false end
	return pos.y <= water_level + num("mineleo.clima_y_max", 1000)
		and pos.y >= num("mineleo.clima_y_min", -31000)
end

if climate_api and climate_api.skybox and climate_api.skybox.update then
	local update = climate_api.skybox.update
	climate_api.skybox.update = function(playername, ...)
		if settings:get_bool("mineleo.clima_ceu", true) == false then return end
		if not na_terra(minetest.get_player_by_name(playername)) then return end
		return update(playername, ...)
	end
end

mineleo_clima = { na_terra = na_terra }
