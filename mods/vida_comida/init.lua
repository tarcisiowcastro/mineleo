-- Vida e comida.
--
-- 1) A vida volta aos poucos: depois de alguns segundos sem levar dano, cura
--    um pouco a cada intervalo, ate encher.
-- 2) Toque para usar: no celular, um toque rapido com o item na mao apontando
--    para o chao e "colocar" (nao "usar"), entao comida, livros, enxadas etc.
--    so funcionavam segurando o dedo ou apontando para o ceu. Aqui, para os
--    itens que tem "usar" mas nao tem "colocar" proprio, colocar passa a usar.
--    Blocos com acao propria (bau, porta, fornalha...) continuam abrindo
--    primeiro; segurando Agachar, o comportamento antigo volta.
--
-- Configuracoes (minetest.conf ou painel; valem na hora):
--   mineleo.regen = true             vida volta sozinha
--   mineleo.regen_intervalo = 3      segundos entre cada cura
--   mineleo.regen_quantidade = 1     vida por cura (2 = um coracao)
--   mineleo.regen_espera = 6         segundos sem dano antes de comecar
--   mineleo.toque_usa = true         toque para usar (precisa reiniciar)

local settings = minetest.settings

local function num(key, default)
	return tonumber(settings:get(key)) or default
end

---------------------------------------------------------------------------
-- Vida volta sozinha
---------------------------------------------------------------------------

local clock = 0
local last_hit = {}
local timer = 0

minetest.register_on_player_hpchange(function(player, change)
	if change < 0 then
		last_hit[player:get_player_name()] = clock
	end
end, false)

minetest.register_on_leaveplayer(function(player)
	last_hit[player:get_player_name()] = nil
end)

minetest.register_globalstep(function(dtime)
	clock = clock + dtime
	timer = timer + dtime
	local intervalo = math.max(0.5, num("mineleo.regen_intervalo", 3))
	if timer < intervalo then return end
	timer = 0
	if not settings:get_bool("mineleo.regen", true) then return end
	local quantidade = math.max(1, math.floor(num("mineleo.regen_quantidade", 1)))
	local espera = math.max(0, num("mineleo.regen_espera", 6))
	for _, player in ipairs(minetest.get_connected_players()) do
		local hp = player:get_hp()
		local max = player:get_properties().hp_max or minetest.PLAYER_MAX_HP_DEFAULT or 20
		local name = player:get_player_name()
		if hp > 0 and hp < max and clock - (last_hit[name] or -1e9) >= espera then
			player:set_hp(math.min(max, hp + quantidade), { type = "set_hp", from = "mod" })
		end
	end
end)

---------------------------------------------------------------------------
-- Toque para usar
---------------------------------------------------------------------------

if not settings:get_bool("mineleo.toque_usa", true) then
	return
end

-- Funcao padrao do Luanti (definida no builtin), e nao de um mod?
local function is_builtin(fn)
	if not fn then return true end
	local info = debug and debug.getinfo and debug.getinfo(fn, "S")
	return info ~= nil and info.source ~= nil and info.source:find("builtin", 1, true) ~= nil
end

local function is_food(def)
	local g = def.groups or {}
	if g.food or g.eatable then return true end
	for k in pairs(g) do
		if k:sub(1, 5) == "food_" then return true end
	end
	-- on_use = minetest.item_eat(...) e uma funcao do builtin
	return def.on_use ~= nil and is_builtin(def.on_use)
end

minetest.register_on_mods_loaded(function()
	local count, foods = 0, 0
	for name, def in pairs(minetest.registered_items) do
		local on_use = def.on_use
		if name ~= "" and on_use and is_builtin(def.on_place)
				and (def.type ~= "node" or is_food(def)) then
			local old_place = def.on_place
			local function place(itemstack, user, pointed_thing)
				if not (user and user:is_player()) then
					return (old_place or minetest.item_place)(itemstack, user, pointed_thing)
				end
				if user:get_player_control().sneak then
					return (old_place or minetest.item_place)(itemstack, user, pointed_thing)
				end
				if pointed_thing and pointed_thing.type == "node" then
					local node = minetest.get_node(pointed_thing.under)
					local ndef = minetest.registered_nodes[node.name]
					if ndef and ndef.on_rightclick then
						return (old_place or minetest.item_place)(itemstack, user, pointed_thing)
					end
				end
				return on_use(itemstack, user, pointed_thing)
			end
			local override = { on_place = place }
			if is_builtin(def.on_secondary_use) then
				override.on_secondary_use = function(itemstack, user, pointed_thing)
					return on_use(itemstack, user, pointed_thing)
				end
			end
			minetest.override_item(name, override)
			count = count + 1
			if is_food(def) then foods = foods + 1 end
		end
	end
	minetest.log("action", ("[vida_comida] toque para usar em %d itens (%d comidas)"):format(count, foods))
end)
