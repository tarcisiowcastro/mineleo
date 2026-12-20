-- O GUARDA: regra fixa do servidor.
--
--   Morador NUNCA destroi construcao ja existente e NUNCA corta arvore
--   perto de construcao ja existente.
--
-- Toda escavacao de morador (qualquer profissao, inclusive as do
-- working_villages como lenhador e construtor) passa por
-- cerebro.pode_cavar(). Se ele disser nao, o morador nao mexe.
--
-- O que conta como construcao:
--   * qualquer bloco que nao seja natural (tabua, tijolo, vidro, cerca,
--     porta, movel, la, trilho, tocha...);
--   * qualquer bloco num pedaco do mapa (16x16x16) onde um jogador ja
--     colocou algo (anotado em register_on_placenode), mesmo que seja terra;
--   * tudo dentro de areas protegidas (mod areas) e dentro das vilas.
-- Arvore (tronco, folha, muda, fruta) so pode ser cortada se nao houver
-- nenhuma construcao num raio de RAIO_ARVORE blocos.

local RAIO_ARVORE = 15
local RAIO_GERAL = 4

-- Blocos naturais por nome (alem dos grupos abaixo).
local NATURAIS_NOME = {
	"default:stone", "default:desert_stone", "default:sandstone",
	"default:desert_sandstone", "default:silver_sandstone",
	"default:dirt", "default:dirt_with_grass", "default:dirt_with_dry_grass",
	"default:dirt_with_snow", "default:dirt_with_rainforest_litter",
	"default:dirt_with_coniferous_litter", "default:dry_dirt",
	"default:dry_dirt_with_dry_grass", "default:permafrost",
	"default:permafrost_with_stones", "default:permafrost_with_moss",
	"default:sand", "default:desert_sand", "default:silver_sand",
	"default:gravel", "default:clay", "default:snow", "default:ice",
	"default:cave_ice", "default:mossycobble",
	"default:stone_with_coal", "default:stone_with_iron",
	"default:stone_with_copper", "default:stone_with_tin",
	"default:stone_with_gold", "default:stone_with_mese",
	"default:stone_with_diamond",
	"default:snowblock", "default:papyrus", "default:cactus", "default:large_cactus_seedling",
	"default:dry_shrub", "default:obsidian", "default:sand_with_kelp",
	"default:coral_brown", "default:coral_orange", "default:coral_skeleton",
	"default:coral_green", "default:coral_pink", "default:coral_cyan",
	"default:marram_grass_1", "default:marram_grass_2", "default:marram_grass_3",
	"default:bush_stem", "default:acacia_bush_stem", "default:pine_bush_stem",
	"flowers:waterlily", "flowers:waterlily_waving",
}
local GRUPOS_NATURAIS = { "soil", "sand", "tree", "leaves", "sapling", "flora",
	"grass", "dry_grass", "leafdecay", "mushroom" }
local GRUPOS_ARVORE = { "tree", "leaves", "sapling", "leafdecay", "fruit" }

local natural_cid = {}   -- content id -> true
local arvore_nome = {}   -- nome -> true

local function tem_grupo(name, grupos)
	for _, g in ipairs(grupos) do
		if minetest.get_item_group(name, g) > 0 then
			return true
		end
	end
	return false
end

minetest.register_on_mods_loaded(function()
	local nomes = {}
	for _, n in ipairs(NATURAIS_NOME) do nomes[n] = true end
	for name, def in pairs(minetest.registered_nodes) do
		local natural = nomes[name] or tem_grupo(name, GRUPOS_NATURAIS)
		-- madeira trabalhada, la, tijolo etc. nunca sao naturais
		if minetest.get_item_group(name, "wood") > 0 or name:find("planks") then
			natural = false
		end
		-- ar e liquidos nao contam como construcao
		if name == "air" or def.liquidtype == "source" or def.liquidtype == "flowing" then
			natural = true
		end
		if natural then
			natural_cid[minetest.get_content_id(name)] = true
		end
		if tem_grupo(name, GRUPOS_ARVORE) then
			arvore_nome[name] = true
		end
	end
	natural_cid[minetest.get_content_id("ignore")] = true
end)

-- Anota os pedacos do mapa (mapblocks) onde jogadores colocaram blocos.
local function chave_bloco(pos)
	return ("c:%d,%d,%d"):format(math.floor(pos.x / 16), math.floor(pos.y / 16),
		math.floor(pos.z / 16))
end

minetest.register_on_placenode(function(pos, _, placer)
	if placer and placer.is_player and placer:is_player() then
		cerebro.storage:set_int(chave_bloco(pos), 1)
	end
end)

local function bloco_construido(pos)
	return cerebro.storage:get_int(chave_bloco(pos)) == 1
end

-- Algum mapblock marcado como construido dentro do raio?
local function construido_perto(pos, raio)
	for x = math.floor((pos.x - raio) / 16), math.floor((pos.x + raio) / 16) do
		for y = math.floor((pos.y - raio) / 16), math.floor((pos.y + raio) / 16) do
			for z = math.floor((pos.z - raio) / 16), math.floor((pos.z + raio) / 16) do
				if cerebro.storage:get_int(("c:%d,%d,%d"):format(x, y, z)) == 1 then
					return true
				end
			end
		end
	end
	return false
end

-- Algum bloco nao natural dentro do raio? (le o mapa de uma vez)
-- Sem cache de proposito: o jogador pode ter acabado de construir ali.
local function bloco_feito_perto(pos, raio)
	local p1 = vector.subtract(pos, raio)
	local p2 = vector.add(pos, raio)
	local vm = minetest.get_voxel_manip()
	local e1, e2 = vm:read_from_map(p1, p2)
	local area = VoxelArea:new({ MinEdge = e1, MaxEdge = e2 })
	local data = vm:get_data()
	local achou = false
	for i in area:iterp(p1, p2) do
		if not natural_cid[data[i]] then
			achou = true
			break
		end
	end
	return achou
end

-- Para obras automaticas (lago, navio): existe construcao nesta caixa?
-- Devolve true e a posicao do primeiro bloco feito, ou false.
function cerebro.area_tem_construcao(p1, p2)
	local a, b = p1, p2
	p1 = { x = math.min(a.x, b.x), y = math.min(a.y, b.y), z = math.min(a.z, b.z) }
	p2 = { x = math.max(a.x, b.x), y = math.max(a.y, b.y), z = math.max(a.z, b.z) }
	local centro = vector.round({ x = (p1.x + p2.x) / 2, y = (p1.y + p2.y) / 2, z = (p1.z + p2.z) / 2 })
	local raio = math.max(p2.x - p1.x, p2.y - p1.y, p2.z - p1.z) / 2
	if construido_perto(centro, raio) then
		return true, centro, "bloco colocado por jogador"
	end
	local vm = minetest.get_voxel_manip()
	local e1, e2 = vm:read_from_map(p1, p2)
	local area = VoxelArea:new({ MinEdge = e1, MaxEdge = e2 })
	local data = vm:get_data()
	for i in area:iterp(p1, p2) do
		if not natural_cid[data[i]] then
			return true, area:position(i), minetest.get_name_from_content_id(data[i])
		end
	end
	return false
end

function cerebro.e_natural(name)
	local ok, cid = pcall(minetest.get_content_id, name)
	return ok and natural_cid[cid] == true
end

-- A decisao central. Devolve true ou false, motivo.
function cerebro.pode_cavar(pos)
	pos = vector.round(pos)
	if minetest.is_protected(pos, "") then
		return false, "area protegida"
	end
	if cerebro.dentro_de_vila and cerebro.dentro_de_vila(pos) then
		return false, "dentro da vila"
	end
	local node = minetest.get_node(pos)
	if node.name == "ignore" then
		return false, "mapa nao carregado"
	end
	if not cerebro.e_natural(node.name) then
		return false, "construcao"
	end
	if bloco_construido(pos) then
		return false, "lugar onde jogador construiu"
	end
	if arvore_nome[node.name] then
		if construido_perto(pos, RAIO_ARVORE) or bloco_feito_perto(pos, RAIO_ARVORE) then
			return false, "arvore perto de construcao"
		end
	elseif bloco_feito_perto(pos, RAIO_GERAL) then
		return false, "encostado em construcao"
	end
	return true
end

-- Colocar bloco: so em espaco vazio (ar) ou em planta rasteira natural.
function cerebro.pode_colocar(pos)
	pos = vector.round(pos)
	if minetest.is_protected(pos, "") then
		return false, "area protegida"
	end
	local node = minetest.get_node(pos)
	if node.name == "air" then
		return true
	end
	local def = minetest.registered_nodes[node.name]
	if def and def.buildable_to and cerebro.e_natural(node.name)
			and def.liquidtype ~= "source" and not bloco_construido(pos) then
		return true
	end
	return false, "lugar ocupado"
end

-- Aplica o guarda em TODOS os moradores do working_villages.
local V = working_villages.villager
local dig_original = V.dig
function V:dig(pos, collect_drops)
	local ok, motivo = cerebro.pode_cavar(pos)
	if not ok then
		minetest.log("verbose", "[cerebro_npc] guarda impediu escavacao em " ..
			minetest.pos_to_string(pos) .. ": " .. motivo)
		return false, "protegido: " .. motivo
	end
	return dig_original(self, pos, collect_drops)
end

local place_original = V.place
function V:place(item, pos)
	if type(pos) == "table" then
		local ok, motivo = cerebro.pode_colocar(pos)
		if not ok then
			return false, "protegido: " .. motivo
		end
	end
	return place_original(self, item, pos)
end
