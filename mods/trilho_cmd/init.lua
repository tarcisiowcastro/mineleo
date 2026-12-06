local MAX_LEN = 200
local MAX_HEIGHT = 5
local MAX_UNDO = 20
local MAX_WIDTH = 9
local MAX_FILL = 32
local RAIL = "advtrains:dtrack_st"

-- Historico por jogador pro /desfazer: cada entrada e uma lista de
-- { pos, node, meta } com o estado ANTES da alteracao, ou (no /aplainar)
-- { kind = "vm", minp, maxp, idx, old_c, old_p2 } com os blocos trocados
local history = {}

local function push_history(name, changes)
	if #changes == 0 and not changes.kind then
		return
	end
	local h = history[name] or {}
	h[#h + 1] = changes
	if #h > MAX_UNDO then
		table.remove(h, 1)
	end
	history[name] = h
end

local function snapshot(pos)
	return {
		pos = vector.new(pos),
		node = core.get_node(pos),
		meta = core.get_meta(pos):to_table(),
	}
end

-- Direcao cardinal pelo olhar horizontal
local function look_dir(player)
	local look = core.yaw_to_dir(player:get_look_horizontal())
	if math.abs(look.x) > math.abs(look.z) then
		return { x = look.x > 0 and 1 or -1, y = 0, z = 0 }
	end
	return { x = 0, y = 0, z = look.z > 0 and 1 or -1 }
end

local function parse_count(param)
	local count = param and tonumber(param)
	if not count or count < 1 then
		return nil
	end
	return math.min(math.floor(count), MAX_LEN)
end

-- /trilho <quantidade>: linha reta de trilhos a partir do bloco a frente de quem digitou
core.register_chatcommand("trilho", {
	params = "<quantidade>",
	description = "Assenta uma linha reta de trilhos na direcao em que voce olha",
	privs = { server = true },
	func = function(name, param)
		local player = core.get_player_by_name(name)
		if not player then
			return false, "Jogador nao encontrado"
		end
		local count = parse_count(param)
		if not count then
			return false, "Uso: /trilho <quantidade> (1 a " .. MAX_LEN .. ")"
		end

		local dir = look_dir(player)
		-- param2 0/2 = eixo Z (norte-sul), 1/3 = eixo X (leste-oeste)
		local param2 = (dir.x ~= 0) and 1 or 0

		local pos = vector.add(vector.round(player:get_pos()), dir)
		local changes = {}
		local skipped = 0
		for _ = 1, count do
			local def = core.registered_nodes[core.get_node(pos).name]
			if def and def.buildable_to then
				changes[#changes + 1] = snapshot(pos)
				core.set_node(pos, { name = RAIL, param2 = param2 })
			else
				skipped = skipped + 1
			end
			pos = vector.add(pos, dir)
		end
		push_history(name, changes)
		return true, ("Trilhos colocados: %d (pulados por bloco ocupado: %d)"):format(#changes, skipped)
	end,
})

-- /cavar <quantidade> [altura]: tunel reto na direcao do olhar (altura padrao 2)
core.register_chatcommand("cavar", {
	params = "<quantidade> [altura]",
	description = "Quebra uma linha reta de blocos na direcao em que voce olha (tunel)",
	privs = { server = true },
	func = function(name, param)
		local player = core.get_player_by_name(name)
		if not player then
			return false, "Jogador nao encontrado"
		end
		local count_s, height_s = param:match("^(%S+)%s*(%S*)$")
		local count = parse_count(count_s)
		if not count then
			return false, "Uso: /cavar <quantidade> [altura] (1 a " .. MAX_LEN .. ", altura 1 a " .. MAX_HEIGHT .. ")"
		end
		local height = math.max(1, math.min(tonumber(height_s or "") or 2, MAX_HEIGHT))

		local dir = look_dir(player)
		local base = vector.add(vector.round(player:get_pos()), dir)
		local changes = {}
		for _ = 1, count do
			for dy = 0, height - 1 do
				local pos = { x = base.x, y = base.y + dy, z = base.z }
				local nname = core.get_node(pos).name
				if nname ~= "air" and nname ~= "ignore" then
					changes[#changes + 1] = snapshot(pos)
					core.remove_node(pos)
				end
			end
			base = vector.add(base, dir)
		end
		push_history(name, changes)
		return true, ("Blocos quebrados: %d"):format(#changes)
	end,
})

-- Itens que nao sao bloco mas colocam um bloco (ex.: trilho do advtrains)
local PLACER_TO_NODE = {
	["advtrains:dtrack_placer"] = RAIL,
}

-- /replicar <quantidade>: repete o bloco da mao numa reta pra frente,
-- substituindo o que estiver no caminho (o item da mao nao e consumido)
core.register_chatcommand("replicar", {
	params = "<quantidade>",
	description = "Coloca o bloco da sua mao numa linha reta na direcao em que voce olha, substituindo o que estiver no caminho",
	privs = { server = true },
	func = function(name, param)
		local player = core.get_player_by_name(name)
		if not player then
			return false, "Jogador nao encontrado"
		end
		local count = parse_count(param)
		if not count then
			return false, "Uso: /replicar <quantidade> (1 a " .. MAX_LEN .. ")"
		end

		local item = player:get_wielded_item():get_name()
		if item == "" then
			return false, "Segure na mao o bloco que quer replicar"
		end
		local node_name = PLACER_TO_NODE[item] or item
		local def = core.registered_nodes[node_name]
		if not def then
			return false, ("'%s' nao e um bloco que da pra colocar"):format(item)
		end

		local dir = look_dir(player)
		local param2 = 0
		if node_name == RAIL then
			-- param2 0/2 = eixo Z (norte-sul), 1/3 = eixo X (leste-oeste)
			param2 = (dir.x ~= 0) and 1 or 0
		elseif def.paramtype2 == "facedir" or def.paramtype2 == "4dir" then
			-- vira a face do bloco pra quem esta colocando, como no clique normal
			param2 = core.dir_to_facedir(vector.multiply(dir, -1))
		end

		local pos = vector.add(vector.round(player:get_pos()), dir)
		local changes = {}
		for _ = 1, count do
			if core.get_node(pos).name ~= "ignore" then
				changes[#changes + 1] = snapshot(pos)
				core.set_node(pos, { name = node_name, param2 = param2 })
			end
			pos = vector.add(pos, dir)
		end
		push_history(name, changes)
		return true, ("Colocados %d x %s"):format(#changes, node_name)
	end,
})

-- Bloco inclinado do More Blocks equivalente ao da mao; nil se nao houver
local function slope_of(node_name)
	local mod, sub = node_name:match("^([^:]+):(.+)$")
	if not mod then
		return nil
	end
	for _, candidate in ipairs({ "moreblocks:slope_" .. sub, mod .. ":slope_" .. sub }) do
		if core.registered_nodes[candidate] then
			return candidate
		end
	end
	return nil
end

-- So ocupa espaco livre, pra nunca sobrescrever construcao existente
local function is_free(pos)
	local nname = core.get_node(pos).name
	local def = core.registered_nodes[nname]
	return nname ~= "ignore" and def and def.buildable_to
end

-- /ladeira <quantidade> [largura]: rampa subindo na direcao do olhar, com o
-- bloco da mao. Preenche por baixo ate o chao e pula o que ja estiver ocupado
core.register_chatcommand("ladeira", {
	params = "<quantidade> [largura]",
	description = "Constroi uma ladeira com o bloco da sua mao, subindo na direcao em que voce olha",
	privs = { server = true },
	func = function(name, param)
		local player = core.get_player_by_name(name)
		if not player then
			return false, "Jogador nao encontrado"
		end
		local count_s, width_s = param:match("^(%S+)%s*(%S*)$")
		local count = parse_count(count_s)
		if not count then
			return false, "Uso: /ladeira <quantidade> [largura] (1 a " .. MAX_LEN .. ", largura 1 a " .. MAX_WIDTH .. ")"
		end
		local width = math.max(1, math.min(math.floor(tonumber(width_s or "") or 1), MAX_WIDTH))

		local item = player:get_wielded_item():get_name()
		if not core.registered_nodes[item] then
			return false, "Segure na mao o bloco da ladeira"
		end
		local slope = slope_of(item)

		local dir = look_dir(player)
		local side = { x = dir.z, y = 0, z = -dir.x }
		local param2 = core.dir_to_facedir(dir)
		local base = vector.add(vector.round(player:get_pos()), dir)
		local first = -math.floor((width - 1) / 2)
		local changes = {}
		local skipped = 0
		for step = 0, count - 1 do
			for offset = first, first + width - 1 do
				local pos = vector.add(base, vector.multiply(side, offset))
				if is_free(pos) then
					changes[#changes + 1] = snapshot(pos)
					core.set_node(pos, { name = slope or item, param2 = slope and param2 or 0 })
					local below = { x = pos.x, y = pos.y - 1, z = pos.z }
					for _ = 1, MAX_FILL do
						if not is_free(below) then
							break
						end
						changes[#changes + 1] = snapshot(below)
						core.set_node(below, { name = item })
						below.y = below.y - 1
					end
				else
					skipped = skipped + 1
				end
			end
			base = vector.add(base, { x = dir.x, y = 1, z = dir.z })
		end
		push_history(name, changes)
		return true, ("Ladeira pronta: %d blocos (pulados por bloco ocupado: %d)%s"):format(
			#changes, skipped, slope and "" or " - sem rampa pra esse bloco, ficou em degraus")
	end,
})

-- /aplainar <raio> [altura]: deixa plano um quadrado em volta de quem digitou,
-- na altura do bloco em que a pessoa esta pisando. Acima desse nivel tira o
-- terreno natural (morro, pedra, arvore, mato, agua); no nivel e abaixo tapa
-- buracos com o bloco de superficie, terra e pedra.
-- Nunca mexe em construcao: a coluna inteira e pulada se tiver qualquer bloco
-- que nao seja terreno natural, se estiver protegida ou se encostar numa casa
-- registrada (garrafa_tesouro).
-- Limites (painel ou minetest.conf; valem na hora):
--   mineleo.aplainar_raio_max = 40     (no maximo 100)
--   mineleo.aplainar_altura_max = 80   (no maximo 200)
--   mineleo.aplainar_aterro = 24       profundidade padrao do aterro (no maximo 64)
local function cfg_int(key, default, lo, hi)
	local n = tonumber(core.settings:get(key))
	n = n and math.floor(n) or default
	return math.max(lo, math.min(hi, n))
end
local function FLAT_MAX_RADIUS() return cfg_int("mineleo.aplainar_raio_max", 40, 1, 100) end
local FLAT_DEFAULT_HEIGHT = 40
local function FLAT_MAX_HEIGHT() return cfg_int("mineleo.aplainar_altura_max", 80, 1, 200) end
local function FLAT_FILL_DEPTH() return cfg_int("mineleo.aplainar_aterro", 24, 0, 64) end
-- Desfazer de /aplainar guarda muitos blocos: so as ultimas 3 ficam na memoria.
local FLAT_MAX_UNDO = 3

local C_AIR = core.CONTENT_AIR
local C_IGNORE = core.CONTENT_IGNORE
local natural -- content_id -> true
local liquid  -- content_id -> true (agua natural; tapada quando fica abaixo do nivel)

local NATURAL_GROUPS = { "tree", "leaves", "leafdecay", "flora", "sapling", "grass",
	"dry_grass", "flower", "mushroom", "snowy", "sand" }

local function build_natural()
	natural, liquid = {}, {}
	local function add(name, is_liquid)
		if type(name) == "table" then
			for _, n in ipairs(name) do add(n, is_liquid) end
			return
		end
		local def = name and core.registered_nodes[name]
		if not def then return end
		local id = core.get_content_id(name)
		natural[id] = true
		if is_liquid or def.liquidtype ~= "none" then
			liquid[id] = true
			local alt = def.liquid_alternative_flowing
			if alt and alt ~= "" and core.registered_nodes[alt] then
				natural[core.get_content_id(alt)] = true
				liquid[core.get_content_id(alt)] = true
			end
		end
	end
	for _, b in pairs(core.registered_biomes) do
		for _, field in ipairs({ "node_top", "node_filler", "node_stone", "node_dust",
				"node_riverbed" }) do
			add(b[field])
		end
		add(b.node_water_top, true)
		add(b.node_water, true)
		add(b.node_river_water, true)
	end
	for _, o in pairs(core.registered_ores) do
		add(o.ore)
		add(o.wherein)
	end
	for _, d in pairs(core.registered_decorations) do
		if d.deco_type == "simple" then add(d.decoration) end
	end
	for name, def in pairs(core.registered_nodes) do
		local g = def.groups or {}
		for _, group in ipairs(NATURAL_GROUPS) do
			if (g[group] or 0) ~= 0 then
				add(name)
				break
			end
		end
	end
	for _, name in ipairs({ "default:stone", "default:dirt", "default:dirt_with_grass",
			"default:gravel", "default:clay", "default:snow", "default:snowblock",
			"default:ice", "default:water_source", "default:river_water_source" }) do
		add(name)
	end
end

local function flat_area_free_of_houses(p1, p2)
	local api = rawget(_G, "garrafa_tesouro")
	if not (api and api.casas_na_area) then
		return {}
	end
	return api.casas_na_area(p1, p2)
end

local function inside(boxes, x, z)
	for _, b in ipairs(boxes) do
		if x >= b[1].x and x <= b[2].x and z >= b[1].z and z <= b[2].z then
			return true
		end
	end
	return false
end

local function do_flatten(name, center, radius, height, depth)
	if not natural then build_natural() end
	local y0 = center.y
	local minp = { x = center.x - radius, y = y0 - depth, z = center.z - radius }
	local maxp = { x = center.x + radius, y = y0 + height, z = center.z + radius }

	-- Superficie: o bloco em que a pessoa pisa, se for chao natural; senao grama.
	local top_name = core.get_node(center).name
	local top_def = core.registered_nodes[top_name]
	local top_ok = top_def and natural[core.get_content_id(top_name)]
		and top_def.walkable ~= false and (top_def.drawtype or "normal") == "normal"
		and not liquid[core.get_content_id(top_name)]
	if not top_ok then
		top_name = core.registered_nodes["default:dirt_with_grass"] and "default:dirt_with_grass"
			or top_name
	end
	local c_top = core.get_content_id(top_name)
	local sandy = core.get_item_group(top_name, "sand") ~= 0
	local c_filler = sandy and c_top
		or core.get_content_id(core.registered_nodes["default:dirt"] and "default:dirt" or top_name)
	local c_stone = core.get_content_id(core.registered_nodes["default:stone"] and "default:stone"
		or top_name)

	local houses = flat_area_free_of_houses(minp, maxp)

	local vm = core.get_voxel_manip()
	local e1, e2 = vm:read_from_map(minp, maxp)
	local area = VoxelArea:new({ MinEdge = e1, MaxEdge = e2 })
	local data = vm:get_data()
	local p2data = vm:get_param2_data()

	local idx, old_c, old_p2 = {}, {}, {}
	local function set(i, c)
		if data[i] ~= c then
			idx[#idx + 1], old_c[#old_c + 1], old_p2[#old_p2 + 1] = i, data[i], p2data[i]
			data[i] = c
			p2data[i] = 0
		end
	end

	local done, skipped = 0, 0
	for z = minp.z, maxp.z do
		for x = minp.x, maxp.x do
			local ok = not inside(houses, x, z)
				and not core.is_protected({ x = x, y = y0, z = z }, name)
				and not core.is_protected({ x = x, y = y0 + 5, z = z }, name)
			if ok then
				-- coluna inteira tem que ser terreno natural (ou ar)
				for y = minp.y, maxp.y do
					local c = data[area:index(x, y, z)]
					if c == C_IGNORE or (c ~= C_AIR and not natural[c]) then
						ok = false
						break
					end
				end
			end
			if ok then
				for y = y0 + 1, maxp.y do
					set(area:index(x, y, z), C_AIR)
				end
				set(area:index(x, y0, z), c_top)
				for y = y0 - 1, minp.y, -1 do
					local i = area:index(x, y, z)
					local c = data[i]
					local def = core.registered_nodes[core.get_name_from_content_id(c)]
					local hole = c == C_AIR or liquid[c] or (def and def.buildable_to)
					if not hole then break end
					set(i, (y0 - y) <= 3 and c_filler or c_stone)
				end
				done = done + 1
			else
				skipped = skipped + 1
			end
		end
	end

	if #idx > 0 then
		vm:set_data(data)
		vm:set_param2_data(p2data)
		vm:calc_lighting()
		vm:write_to_map(true)
		vm:update_liquids()
		-- tira a entrada /aplainar mais antiga se ja houver FLAT_MAX_UNDO
		local h = history[name] or {}
		local count = 0
		for i = #h, 1, -1 do
			if h[i].kind == "vm" then
				count = count + 1
				if count >= FLAT_MAX_UNDO then table.remove(h, i) end
			end
		end
		history[name] = h
		push_history(name, { kind = "vm", minp = minp, maxp = maxp,
			idx = idx, old_c = old_c, old_p2 = old_p2 })
	end
	return done, skipped, #idx
end

core.register_chatcommand("aplainar", {
	params = "<raio> [altura] [aterro]",
	description = "Deixa plano o terreno natural em volta de voce, na altura do bloco em que voce pisa",
	privs = { server = true },
	func = function(name, param)
		local player = core.get_player_by_name(name)
		if not player then
			return false, "Jogador nao encontrado"
		end
		local r_s, h_s, d_s = (param or ""):match("^(%S+)%s*(%S*)%s*(%S*)$")
		local radius = tonumber(r_s or "")
		if not radius or radius < 1 then
			return false, "Uso: /aplainar <raio> [altura] [aterro] (raio 1 a " .. FLAT_MAX_RADIUS() ..
				", altura 1 a " .. FLAT_MAX_HEIGHT() .. ", padrao " .. FLAT_DEFAULT_HEIGHT ..
				"; aterro 0 a 64, padrao " .. FLAT_FILL_DEPTH() .. ")"
		end
		radius = math.min(math.floor(radius), FLAT_MAX_RADIUS())
		local height = math.max(1, math.min(math.floor(tonumber(h_s or "") or FLAT_DEFAULT_HEIGHT),
			FLAT_MAX_HEIGHT()))
		local depth = math.max(0, math.min(64, math.floor(tonumber(d_s or "") or FLAT_FILL_DEPTH())))

		local pos = player:get_pos()
		local center = { x = math.floor(pos.x + 0.5), y = math.floor(pos.y + 0.5) - 1,
			z = math.floor(pos.z + 0.5) }
		local under = core.registered_nodes[core.get_node(center).name]
		if not under or under.walkable == false then
			return false, "Fique em pe no chao (sem voar), na altura que quer deixar plana"
		end

		local minp = { x = center.x - radius, y = center.y - depth, z = center.z - radius }
		local maxp = { x = center.x + radius, y = center.y + height, z = center.z + radius }
		core.emerge_area(minp, maxp, function(_, action, remaining)
			if remaining > 0 then return end
			if action == core.EMERGE_CANCELLED or action == core.EMERGE_ERRORED then
				core.chat_send_player(name, "Aplainar: nao consegui carregar a area")
				return
			end
			local done, skipped, changed = do_flatten(name, center, radius, height, depth)
			core.chat_send_player(name, ("Aplainado: %d colunas, %d blocos alterados%s. /desfazer volta."):format(
				done, changed, skipped > 0
					and (" (%d colunas puladas: construcao, casa ou area protegida)"):format(skipped)
					or ""))
		end)
		return true, ("Aplainando %dx%d em volta de voce..."):format(2 * radius + 1, 2 * radius + 1)
	end,
})

-- /desfazer: volta a ultima acao de /trilho, /cavar, /replicar, /ladeira ou /aplainar (ate MAX_UNDO por jogador)
core.register_chatcommand("desfazer", {
	description = "Desfaz o ultimo /trilho, /cavar, /replicar, /ladeira ou /aplainar",
	privs = { server = true },
	func = function(name)
		local h = history[name]
		if not h or #h == 0 then
			return false, "Nada para desfazer"
		end
		local changes = table.remove(h)
		if changes.kind == "vm" then
			local vm = core.get_voxel_manip()
			vm:read_from_map(changes.minp, changes.maxp)
			local data = vm:get_data()
			local p2data = vm:get_param2_data()
			for i = #changes.idx, 1, -1 do
				local k = changes.idx[i]
				data[k] = changes.old_c[i]
				p2data[k] = changes.old_p2[i]
			end
			vm:set_data(data)
			vm:set_param2_data(p2data)
			vm:calc_lighting()
			vm:write_to_map(true)
			vm:update_liquids()
			return true, ("Desfeito: %d blocos restaurados (restam %d acoes)"):format(#changes.idx, #h)
		end
		-- ordem inversa: restaura do ultimo alterado pro primeiro
		for i = #changes, 1, -1 do
			local c = changes[i]
			core.set_node(c.pos, c.node)
			core.get_meta(c.pos):from_table(c.meta)
		end
		return true, ("Desfeito: %d blocos restaurados (restam %d acoes)"):format(#changes, #h)
	end,
})

dofile(minetest.get_modpath("trilho_cmd") .. "/vagao.lua")
