-- Navios piratas.
--
-- /navio_pirata (admin): um galeao grande ancorado na agua a sua frente, de
--   lado para voce: casco escuro com faixa vermelha, 8 canhoes que fazem BUM
--   (so barulho e fumaca), castelo de popa com a cabine do capitao, porao com
--   barris e um bau de tesouro escondido, 3 mastros com velas pretas (a vela
--   grande tem caveira), velas brancas de lado, cesto da gavea com escada,
--   bandeira pirata no alto, gurupes e lanternas. O Capitao Barba-Ruiva mora
--   no convés: conta lendas, da mapas do tesouro e chama um barco para navegar.
-- /barco_pirata (admin): um barco pequeno (menos de 100 blocos) que navega de
--   verdade com o mod plutoniumships (timao + motor a mese + bancos).
--
-- REGRA: so coloca blocos no lugar de ar ou agua, e so depois de conferir
-- que a area nao tem nenhuma construcao.

local A = mundo_vivo.dados.aventura.piratas or {}
local S = mundo_vivo.storage
local sortear = mundo_vivo.sortear
local qual = mundo_vivo.qual
local TEM_NAVIOS = minetest.get_modpath("plutoniumships") ~= nil

----------------------------------------------------------------------
-- Blocos do navio
----------------------------------------------------------------------
local ESCURO = "^[colorize:#151515:200"
local recarga = {}

local FALAS_CANHAO = { "BUUUM!", "Fogo!!", "KABUUUM!", "Bum! Errou de propósito!",
	"Pá-bum! Só fumaça, ninguém se machuca!", "BOOOOM! Que barulhão!" }

local function disparar(pos, node, clicker)
	local h = minetest.hash_node_position(pos)
	local agora = os.clock()
	if recarga[h] and agora - recarga[h] < 2 then
		return
	end
	recarga[h] = agora
	local dir = minetest.facedir_to_dir(node.param2 or 0)
	local boca = vector.add(pos, vector.multiply(dir, 0.7))
	minetest.add_particlespawner({
		amount = 40, time = 0.4,
		minpos = vector.subtract(boca, 0.2), maxpos = vector.add(boca, 0.2),
		minvel = vector.add(vector.multiply(dir, 2), { x = -0.6, y = 0.2, z = -0.6 }),
		maxvel = vector.add(vector.multiply(dir, 5), { x = 0.6, y = 1.5, z = 0.6 }),
		minexptime = 1, maxexptime = 2.5, minsize = 3, maxsize = 7,
		texture = "default_cloud.png^[colorize:#909090:160",
	})
	minetest.add_particlespawner({
		amount = 12, time = 0.15,
		minpos = boca, maxpos = boca,
		minvel = vector.multiply(dir, 3), maxvel = vector.multiply(dir, 6),
		minexptime = 0.2, maxexptime = 0.4, minsize = 2, maxsize = 4, glow = 14,
		texture = "default_cloud.png^[colorize:#FF8C1A:255",
	})
	-- a bala sai voando e cai na agua (so efeito, nao quebra nada)
	minetest.add_particle({
		pos = boca, velocity = vector.add(vector.multiply(dir, 18), { x = 0, y = 4, z = 0 }),
		acceleration = { x = 0, y = -9.8, z = 0 }, expirationtime = 2.5, size = 4,
		collisiondetection = true, collision_removal = true,
		texture = "default_coal_block.png",
	})
	minetest.sound_play("tnt_explode", { pos = pos, gain = 0.6, max_hear_distance = 48 }, true)
	minetest.sound_play("default_place_node_hard", { pos = pos, gain = 1.0, max_hear_distance = 32 }, true)
	if clicker and clicker:is_player() then
		minetest.chat_send_player(clicker:get_player_name(),
			minetest.colorize("#FF8C1A", "💥 " .. FALAS_CANHAO[math.random(#FALAS_CANHAO)]))
	end
end

minetest.register_node("mundo_vivo:canhao", {
	description = "Canhão de Navio\n(clique: BUM! Só faz barulho e fumaça)",
	drawtype = "nodebox", paramtype = "light", paramtype2 = "facedir",
	tiles = { "default_steel_block.png" .. ESCURO },
	node_box = { type = "fixed", fixed = {
		{ -0.18, -0.12, -0.4, 0.18, 0.22, 0.5 },     -- cano
		{ -0.24, -0.18, -0.5, 0.24, 0.28, -0.3 },    -- culatra
		{ -0.22, -0.16, 0.38, 0.22, 0.26, 0.5 },     -- boca
		{ -0.34, -0.5, -0.38, 0.34, -0.12, 0.22 },   -- carreta
	} },
	selection_box = { type = "fixed", fixed = { -0.36, -0.5, -0.5, 0.36, 0.3, 0.5 } },
	groups = { cracky = 2, oddly_breakable_by_hand = 1 },
	sounds = default and default.node_sound_metal_defaults and default.node_sound_metal_defaults() or nil,
	on_rightclick = function(pos, node, clicker) disparar(pos, node, clicker) end,
	on_punch = function(pos, node, puncher) disparar(pos, node, puncher) end,
})

minetest.register_node("mundo_vivo:bandeira_pirata", {
	description = "Bandeira Pirata",
	drawtype = "nodebox", paramtype = "light", paramtype2 = "facedir",
	visual_scale = 2.0,
	tiles = { "mundo_vivo_bandeira_grande.png" },
	inventory_image = "mundo_vivo_bandeira.png", wield_image = "mundo_vivo_bandeira.png",
	node_box = { type = "fixed", fixed = { -0.5, -0.5, -0.03, 0.5, 0.5, 0.03 } },
	walkable = false, sunlight_propagates = true,
	groups = { choppy = 3, oddly_breakable_by_hand = 3 },
})

minetest.register_node("mundo_vivo:timao", {
	description = "Timão de Navio (enfeite)",
	drawtype = "nodebox", paramtype = "light", paramtype2 = "facedir",
	tiles = { "default_junglewood.png" },
	node_box = { type = "fixed", fixed = {
		{ -0.08, -0.5, -0.08, 0.08, -0.05, 0.08 },   -- pe
		{ -0.1, -0.1, -0.12, 0.1, 0.1, 0.12 },       -- eixo
		{ -0.48, -0.03, -0.03, 0.48, 0.03, 0.03 },   -- raios
		{ -0.03, -0.48, -0.03, 0.03, 0.48, 0.03 },
		{ -0.3, 0.28, -0.05, 0.3, 0.36, 0.05 },      -- roda
		{ -0.3, -0.36, -0.05, 0.3, -0.28, 0.05 },
		{ -0.36, -0.3, -0.05, -0.28, 0.3, 0.05 },
		{ 0.28, -0.3, -0.05, 0.36, 0.3, 0.05 },
	} },
	selection_box = { type = "fixed", fixed = { -0.5, -0.5, -0.15, 0.5, 0.5, 0.15 } },
	groups = { choppy = 2, oddly_breakable_by_hand = 2 },
	on_rightclick = function(_, _, clicker)
		if clicker and clicker:is_player() then
			minetest.chat_send_player(clicker:get_player_name(), minetest.colorize("#FF9A4A",
				"O timão gira, gira... mas este navio está ancorado! Para navegar de verdade, " ..
				"peça um barco ao Capitão Barba-Ruiva."))
		end
	end,
})

local BAU_ESCURO = "^[colorize:#3a1f0a:110"
minetest.register_node("mundo_vivo:bau_capitao", {
	description = "Baú do Capitão",
	tiles = {
		"default_chest_top.png" .. BAU_ESCURO, "default_chest_top.png" .. BAU_ESCURO,
		"default_chest_side.png" .. BAU_ESCURO, "default_chest_side.png" .. BAU_ESCURO,
		"default_chest_side.png" .. BAU_ESCURO, "default_chest_front.png" .. BAU_ESCURO,
	},
	paramtype2 = "facedir",
	groups = { choppy = 2, oddly_breakable_by_hand = 2, not_in_creative_inventory = 1 },
	on_rightclick = function(pos, _, clicker)
		if not clicker or not clicker:is_player() then
			return
		end
		local j = clicker:get_player_name()
		local k = "bau_cap:" .. j .. ":" .. mundo_vivo.dia_id()
		local txt = "Você abre o baú do capitão..."
		if S:get_int(k) == 0 then
			S:set_int(k, 1)
			mundo_vivo.dar_moedas(j, 10, "moedas do baú do capitão")
			txt = txt .. " tem moedas de ouro aqui dentro!"
		end
		local ok = mundo_vivo.dar_mapa(j, pos)
		if ok then
			txt = txt .. " E um MAPA DO TESOURO enrolado com fita vermelha! (está no seu inventário)"
		else
			txt = txt .. " Os mapas acabaram por agora. Volte daqui a pouco, marujo!"
		end
		minetest.chat_send_player(j, minetest.colorize("#FFD54A", "🏴‍☠️ " .. txt))
		mundo_vivo.brilho(vector.add(pos, { x = 0, y = 0.8, z = 0 }), 25, 1)
	end,
})

----------------------------------------------------------------------
-- Ajudas de construcao
----------------------------------------------------------------------
local function eixo(v)
	if math.abs(v.x) >= math.abs(v.z) then
		return { x = v.x >= 0 and 1 or -1, y = 0, z = 0 }
	end
	return { x = 0, y = 0, z = v.z >= 0 and 1 or -1 }
end

-- Coordenadas do navio: u = da popa para a proa, w = de lado, h = altura.
local function sistema(c, y0, dir)
	local lado = { x = -dir.z, y = 0, z = dir.x }
	return function(u, w, h)
		return { x = c.x + dir.x * u + lado.x * w, y = y0 + h, z = c.z + dir.z * u + lado.z * w }
	end, lado
end

local function fd(v)
	return minetest.dir_to_facedir(v)
end

local function wm(v)
	return minetest.dir_to_wallmounted(v)
end

local function neg(v)
	return { x = -v.x, y = -v.y, z = -v.z }
end

-- A caixa so tem ar e agua? (para o barco que navega nao grudar no chao)
local function so_agua_e_ar(p1, p2)
	local vm = minetest.get_voxel_manip()
	local e1, e2 = vm:read_from_map(p1, p2)
	local area = VoxelArea:new({ MinEdge = e1, MaxEdge = e2 })
	local data = vm:get_data()
	local ar = minetest.get_content_id("air")
	local a = { x = math.min(p1.x, p2.x), y = math.min(p1.y, p2.y), z = math.min(p1.z, p2.z) }
	local b = { x = math.max(p1.x, p2.x), y = math.max(p1.y, p2.y), z = math.max(p1.z, p2.z) }
	for i in area:iterp(a, b) do
		local cid = data[i]
		if cid ~= ar then
			local nome = minetest.get_name_from_content_id(cid)
			if minetest.get_item_group(nome, "water") == 0 then
				return false, nome
			end
		end
	end
	return true
end

-- Quanto do desenho (u,w) tem agua funda embaixo?
local function agua_boa(P, celulas, fundo)
	local ok = 0
	for _, c in ipairs(celulas) do
		local p = P(c[1], c[2], 0)
		if mundo_vivo.profundidade(p.x, p.y, p.z) >= fundo then
			ok = ok + 1
		end
	end
	return ok / math.max(1, #celulas)
end

local CORES_OK = {}
local function la(cor, reserva)
	if CORES_OK[cor] == nil then
		CORES_OK[cor] = minetest.registered_nodes["wool:" .. cor] ~= nil
	end
	return CORES_OK[cor] and ("wool:" .. cor) or reserva
end

----------------------------------------------------------------------
-- O galeao
----------------------------------------------------------------------
local HW = {}
for u = -15, 15 do
	if u <= -13 then HW[u] = 3
	elseif u <= 8 then HW[u] = 4
	elseif u <= 10 then HW[u] = 3
	elseif u <= 12 then HW[u] = 2
	elseif u <= 14 then HW[u] = 1
	else HW[u] = 0 end
end

local function casco(u, w, h)
	local hw = HW[u]
	if not hw then return false end
	if h == -2 then
		return u >= -14 and u <= 13 and math.abs(w) <= hw - 2
	elseif h == -1 then
		return u <= 14 and math.abs(w) <= hw - 1
	elseif h >= 0 and h <= 2 then
		return math.abs(w) <= hw
	end
	return false
end

local function borda(u, w, h)
	return not casco(u + 1, w, h) or not casco(u - 1, w, h) or not casco(u, w + 1, h)
		or not casco(u, w - 1, h)
end

-- Caveira na vela grande (9 x 6), de cima para baixo.
local CAVEIRA = {
	".........",
	"..WWWWW..",
	"..W.W.W..",
	"..WWWWW..",
	"...W.W...",
	".W.....W.",
}

local NOMES_NAVIO = { "Pérola do Sul", "Tubarão Dourado", "Corvo do Mar", "Sereia Risonha",
	"Trovão dos Sete Mares", "Gaivota Valente", "Polvo Sorridente", "Estrela do Norte",
	"Baleia Corajosa", "Caravela da Lua" }

local function desenhar_galeao(P, dir, lado)
	local o = mundo_vivo.obra(false)
	local casco_m = qual("default:junglewood") or "default:wood"
	local faixa = qual("default:acacia_wood") or casco_m
	local piso = qual("default:pine_wood") or "default:wood"
	local mastro = qual("default:jungletree", "default:tree")
	local cerca = qual("default:fence_junglewood", "default:fence_wood") or "default:wood"
	local vela = la("black", "default:coalblock")
	local branca = la("white", "default:snowblock")
	local lampada = "default:meselamp"
	local escada = "default:ladder_wood"

	-- casco, porao e conves
	for h = -2, 2 do
		for u = -15, 15 do
			for w = -4, 4 do
				if casco(u, w, h) then
					local pos = P(u, w, h)
					local b = borda(u, w, h) or h == -2 or not casco(u, w, h - 1)
					if h == 2 then
						o.por(pos, borda(u, w, h) and casco_m or piso)
					elseif b then
						o.por(pos, h == 1 and faixa or casco_m)
					else
						o.por(pos, "air")
					end
				end
			end
		end
	end
	-- alcapao com escada para o porao, lampadas no teto do porao
	o.por(P(5, 0, 2), "air")
	for h = -1, 1 do
		o.por(P(6, 0, h), casco_m)
	end
	for h = -1, 2 do
		o.por(P(5, 0, h), escada, wm(dir))
	end
	o.por(P(-3, 0, 2), lampada)
	o.por(P(3, 0, 2), lampada)
	o.por(P(10, 0, 2), lampada)
	-- porao: barris e um tesouro escondido la no fundo
	local barril = qual("xdecor:barrel") or casco_m
	for _, b in ipairs({ { -8, 2 }, { -8, -2 }, { -7, 2 }, { 9, 1 }, { 9, -1 }, { -2, -2 } }) do
		o.por(P(b[1], b[2], -1), barril)
	end
	o.por(P(-12, 0, -1), "mundo_vivo:bau_tesouro", fd(dir))

	-- canhoes saindo do casco (dos dois lados)
	for _, u in ipairs({ -7, -3, 1, 5 }) do
		for _, s in ipairs({ -1, 1 }) do
			o.por(P(u, s * HW[u], 1), "mundo_vivo:canhao", fd(vector.multiply(lado, s)))
		end
	end

	-- amurada do conves principal
	for u = -8, 9 do
		for _, s in ipairs({ -1, 1 }) do
			o.por(P(u, s * HW[u], 3), cerca)
		end
	end

	-- castelo de proa (um degrau acima), com escadinha
	for u = 10, 15 do
		for w = -HW[u], HW[u] do
			local b = math.abs(w) == HW[u] or u == 15
			o.por(P(u, w, 3), b and casco_m or piso)
			if b then
				o.por(P(u, w, 4), cerca)
			end
		end
	end
	local degrau = qual("stairs:stair_pine_wood", "stairs:stair_wood")
	if degrau then
		for w = -1, 1 do
			o.por(P(9, w, 3), degrau, fd(dir))
		end
	end
	for _, s in ipairs({ -1, 1 }) do
		o.por(P(13, s, 4), "mundo_vivo:canhao", fd(dir))
	end
	o.por(P(15, 0, 5), lampada)
	-- gurupes
	for _, g in ipairs({ { 16, 4 }, { 17, 4 }, { 18, 5 }, { 19, 5 } }) do
		o.por(P(g[1], 0, g[2]), cerca)
	end

	-- castelo de popa: cabine do capitao com janelas, tombadilho em cima
	for u = -15, -9 do
		for w = -HW[u], HW[u] do
			local parede = math.abs(w) == HW[u] or u == -15 or u == -9
			for h = 3, 5 do
				o.por(P(u, w, h), parede and casco_m or "air")
			end
			o.por(P(u, w, 6), parede and casco_m or piso)
			if parede then
				o.por(P(u, w, 7), cerca)
			end
		end
	end
	o.por(P(-9, 0, 3), "air")                      -- porta
	o.por(P(-9, 0, 4), "air")
	for w = -1, 1 do
		o.por(P(-15, w, 4), "default:glass")        -- janelas de popa
	end
	for _, s in ipairs({ -1, 1 }) do
		o.por(P(-12, s * HW[-12], 4), "default:glass")
		o.por(P(-15, s * HW[-15], 8), lampada)      -- lanternas de popa
		-- escada de mao para subir no tombadilho
		o.por(P(-9, s * 2, 7), "air")
		for h = 3, 6 do
			o.por(P(-8, s * 2, h), escada, wm(neg(dir)))
		end
	end
	o.por(P(-12, 0, 6), lampada)
	o.por(P(-14, 0, 3), "mundo_vivo:bau_capitao", fd(neg(dir)))
	for _, s in ipairs({ -1, 1 }) do
		o.por(P(-14, s * 2, 3), "default:bookshelf")
		o.por(P(-14, s * 2, 4), "default:bookshelf")
	end
	o.por(P(-12, -1, 3), qual("xdecor:table") or cerca)
	o.por(P(-11, 0, 7), "mundo_vivo:timao", fd(dir))

	-- mastros: { u, topo, {vela baixa: largura, h1, h2}, {vela alta: largura, h1, h2} }
	local MASTROS = {
		{ -6, 14, { 3, 5, 9 }, { 2, 11, 12 } },
		{ 0, 19, { 4, 5, 10 }, { 3, 12, 15 } },
		{ 7, 16, { 3, 5, 9 }, { 2, 11, 13 } },
	}
	for i, m in ipairs(MASTROS) do
		local um = m[1]
		for h = -1, m[2] do
			o.por(P(um, 0, h), mastro)
		end
		for _, v in ipairs({ m[3], m[4] }) do
			local sw, h1, h2 = v[1], v[2], v[3]
			for h = h1, h2 do
				for w = -sw, sw do
					local cor = vela
					if i == 2 and v == m[3] then
						local linha = CAVEIRA[h2 - h + 1]
						if linha and linha:sub(w + 5, w + 5) == "W" then
							cor = branca
						end
					end
					o.por(P(um + 1, w, h), cor)
				end
			end
			for w = -sw - 1, sw + 1 do
				o.por(P(um + 1, w, h2 + 1), cerca)      -- verga
			end
		end
	end
	-- vela de ré (branca, vista de lado) atras do mastro da mezena
	for _, c in ipairs({ { -7, 13 }, { -8, 13 }, { -9, 12 }, { -10, 12 }, { -11, 11 } }) do
		for h = 9, c[2] do
			o.por(P(c[1], 0, h), branca)
		end
	end
	-- bujarrona (branca) da proa ate o mastro da frente
	for u = 9, 16 do
		local topo = math.floor(15 - (u - 7) * 10 / 12) - 1
		for h = 6, topo do
			o.por(P(u, 0, h), branca)
		end
	end
	-- cesto da gavea no mastro grande, com escada pelo lado de tras
	for u = -2, 2 do
		for w = -2, 2 do
			if not (u == 0 and w == 0) and not (u == -1 and w == 0) then
				o.por(P(u, w, 17), piso)
			end
			if math.abs(u) == 2 or math.abs(w) == 2 then
				o.por(P(u, w, 18), cerca)
			end
		end
	end
	for h = 3, 17 do
		o.por(P(-1, 0, h), escada, wm(dir))
	end
	-- bandeira pirata no topo
	o.por(P(0, 0, 20), cerca)
	o.por(P(0, 0, 21), cerca)
	o.por(P(-1, 0, 21), "mundo_vivo:bandeira_pirata", dir.x ~= 0 and 0 or 1)
	return o
end

local function salvar_navio(reg)
	local lista = minetest.deserialize(S:get_string("navios")) or {}
	lista[#lista + 1] = reg
	S:set_string("navios", minetest.serialize(lista))
	return #lista
end

local function navios()
	return minetest.deserialize(S:get_string("navios")) or {}
end
mundo_vivo.navios = navios

-- Cabe um galeao aqui (centro c, proa para dir)? Devolve y0 ou nil, motivo.
function mundo_vivo.lugar_de_galeao(c, dir)
	local y0 = mundo_vivo.superficie_agua(c, 8, 25)
	if not y0 then
		return nil, "Não achei água ali na frente. Olhe para o mar (ou um lago bem grande)."
	end
	local P = sistema(c, y0, dir)
	local celulas = {}
	for u = -15, 15 do
		for w = -HW[u], HW[u] do
			celulas[#celulas + 1] = { u, w }
		end
	end
	if agua_boa(P, celulas, 3) < 0.85 then
		return nil, "A água ali é rasa demais para um galeão (precisa de 3 blocos de fundo)."
	end
	local tem, onde, oque = cerebro.area_tem_construcao(P(-18, -8, -3), P(21, 8, 23))
	if tem then
		return nil, "Tem construção perto (" .. tostring(oque) .. " em " ..
			minetest.pos_to_string(onde) .. "). O navio não pode encostar em nada construído."
	end
	return y0
end

-- Caixa ocupada pelo galeao (para conferir se tem gente nadando ali).
function mundo_vivo.caixa_galeao(c, y0, dir)
	local P = sistema(c, y0, dir)
	local a, b = P(-18, -8, -3), P(21, 8, 23)
	return { x = math.min(a.x, b.x), y = math.min(a.y, b.y), z = math.min(a.z, b.z) },
		{ x = math.max(a.x, b.x), y = math.max(a.y, b.y), z = math.max(a.z, b.z) }
end

-- Constroi o galeao (confere de novo a regra antes). Devolve ok, texto, idx.
function mundo_vivo.galeao_em(c, dir, aviso)
	local y0, motivo = mundo_vivo.lugar_de_galeao(c, dir)
	if not y0 then
		return false, motivo
	end
	local P, lado = sistema(c, y0, dir)
	local o = desenhar_galeao(P, dir, lado)
	local n = o.fazer()
	local nome_navio = sortear(NOMES_NAVIO)
	local casa = P(-3, 1, 3)
	local idx = salvar_navio({ c = c, y0 = y0, dir = dir, nome = nome_navio, casa = casa, t = os.time() })
	mundo_vivo.criar_npc("mundo_vivo:capitao", casa, { navio = idx })
	local v = cerebro.vila_de(c)
	cerebro.noticia(v.id, nil, nil, "Um galeão pirata, o " .. nome_navio ..
		", ancorou perto de " .. v.nome .. "! Dizem que o capitão tem mapas do tesouro...")
	if aviso ~= false then
		minetest.chat_send_all(minetest.colorize("#FF9A4A", "🏴‍☠️ Um navio pirata apareceu: o " ..
			nome_navio .. "! " .. (sortear(A.lendas) or "")))
	end
	return true, ("Galeão pronto: %d blocos, em %d %d %d."):format(n, c.x, y0, c.z), idx, nome_navio
end

function mundo_vivo.fazer_galeao(nome)
	local player = minetest.get_player_by_name(nome)
	if not player then
		return false, "Só dentro do jogo."
	end
	local pp = player:get_pos()
	local olhar = eixo(player:get_look_dir())
	local dir = { x = -olhar.z, y = 0, z = olhar.x }   -- navio de lado para o jogador
	local motivo = "Não achei água ali na frente. Olhe para o mar (ou um lago bem grande)."
	for _, dist in ipairs({ 14, 20, 26, 32 }) do
		local c = vector.round({ x = pp.x + olhar.x * dist, y = pp.y, z = pp.z + olhar.z * dist })
		local y0, m = mundo_vivo.lugar_de_galeao(c, dir)
		if y0 then
			return mundo_vivo.galeao_em(c, dir)
		end
		motivo = m
	end
	return false, motivo
end

----------------------------------------------------------------------
-- O barco que navega (plutoniumships)
----------------------------------------------------------------------
local HWB = { [-4] = 1, [-3] = 1, [-2] = 1, [-1] = 1, [0] = 1, [1] = 1, [2] = 1, [3] = 1, [4] = 0 }

local function desenhar_barco(P, dir, lado)
	local o = mundo_vivo.obra(false)
	local madeira = qual("default:junglewood") or "default:wood"
	local cerca = qual("default:fence_junglewood", "default:fence_wood") or madeira
	local vela = la("black", "default:coalblock")
	local branca = la("white", "default:snowblock")
	for u = -4, 4 do
		for w = -HWB[u], HWB[u] do
			o.por(P(u, w, 0), madeira)
			if math.abs(w) == HWB[u] or u == 4 then
				o.por(P(u, w, 1), madeira)
			end
		end
	end
	o.por(P(5, 0, 1), cerca)                                     -- gurupes
	if TEM_NAVIOS then
		o.por(P(-4, 0, 1), "plutoniumships:engine_mese", fd(neg(dir)))
		o.por(P(-3, 0, 1), "plutoniumships:barre", fd(dir))
		o.por(P(-1, 0, 1), "plutoniumships:seat", fd(dir))
		o.por(P(2, 0, 1), "plutoniumships:seat", fd(dir))
	else
		o.por(P(-4, 0, 1), madeira)
		o.por(P(-3, 0, 1), "mundo_vivo:timao", fd(dir))
	end
	for h = 1, 7 do
		o.por(P(0, 0, h), qual("default:jungletree", "default:tree"))
	end
	local CAV = { [6] = "WWW", [5] = "W.W", [4] = ".W." }
	for h = 3, 6 do
		for w = -2, 2 do
			local linha = CAV[h]
			local cor = vela
			if linha and math.abs(w) <= 1 and linha:sub(w + 2, w + 2) == "W" then
				cor = branca
			end
			o.por(P(1, w, h), cor)
		end
	end
	for w = -2, 2 do
		o.por(P(1, w, 7), cerca)
	end
	o.por(P(0, 0, 8), cerca)
	o.por(P(-1, 0, 8), "mundo_vivo:bandeira_pirata", dir.x ~= 0 and 0 or 1)
	for _, s in ipairs({ -1, 1 }) do
		o.por(P(1, s, 2), "mundo_vivo:canhao", fd(vector.multiply(lado, s)))
	end
	return o
end

local COMO_NAVEGAR = "Para navegar: 1) clique com o botão direito no TIMÃO (atrás) para o barco ganhar vida; " ..
	"2) coloque um cristal de mese no MOTOR; 3) aperte a tecla especial (E) para ligar o motor e use " ..
	"frente/trás/esquerda/direita. Clique no timão de novo para descer. Cuidado: o barco não pode " ..
	"encostar na areia nem nas pedras!"

-- Tenta por o barco em volta de um ponto (c, y0), virado para dir.
local function barco_em(c, y0, dir)
	local P, lado = sistema(c, y0, dir)
	local celulas = {}
	for u = -4, 4 do
		for w = -HWB[u], HWB[u] do
			celulas[#celulas + 1] = { u, w }
		end
	end
	if agua_boa(P, celulas, 3) < 1 then
		return false, "água rasa"
	end
	local livre, oque = so_agua_e_ar(P(-6, -3, -1), P(7, 3, 9))
	if not livre then
		return false, "tem " .. tostring(oque) .. " no caminho"
	end
	local tem = cerebro.area_tem_construcao(P(-7, -5, -2), P(8, 5, 10))
	if tem then
		return false, "tem construção perto"
	end
	local o = desenhar_barco(P, dir, lado)
	o.fazer()
	if not TEM_NAVIOS and minetest.registered_entities["boats:boat"] then
		minetest.add_entity(vector.add(P(0, 3, 0), { x = 0, y = 0.5, z = 0 }), "boats:boat")
	end
	return true, P(0, 0, 1)
end

function mundo_vivo.fazer_barco(nome)
	local player = minetest.get_player_by_name(nome)
	if not player then
		return false, "Só dentro do jogo."
	end
	local pp = player:get_pos()
	local olhar = eixo(player:get_look_dir())
	local motivo = "não achei água funda"
	for _, dist in ipairs({ 8, 12, 16, 22 }) do
		local c = vector.round({ x = pp.x + olhar.x * dist, y = pp.y, z = pp.z + olhar.z * dist })
		local y0 = mundo_vivo.superficie_agua(c, 6, 20)
		if y0 then
			local ok, r = barco_em(c, y0, { x = -olhar.z, y = 0, z = olhar.x })
			if ok then
				return true, "Barco pronto! " .. (TEM_NAVIOS and COMO_NAVEGAR or
					"(O mod plutoniumships não está instalado: o barco é só enfeite, mas deixei um barquinho do lado.)")
			end
			motivo = r
		end
	end
	return false, "Não consegui pôr o barco aí: " .. motivo .. ". Olhe para água aberta e funda."
end

-- Barco ao lado de um galeao (pedido ao capitao).
local function barco_do_capitao(idx)
	local reg = navios()[idx]
	if not reg then
		return false, "Arrr, perdi o mapa do meu próprio navio!"
	end
	local lado = { x = -reg.dir.z, y = 0, z = reg.dir.x }
	for _, s in ipairs({ 1, -1 }) do
		for _, d in ipairs({ 12, 16 }) do
			local c = vector.add(reg.c, vector.multiply(lado, s * d))
			local ok = barco_em(c, reg.y0, reg.dir)
			if ok then
				return true
			end
		end
	end
	return false, "Arrr, não tem lugar na água aqui do lado para mais um barco. " ..
		"Use o que já está esperando, ou navegue com ele para longe!"
end
mundo_vivo.barco_do_capitao = barco_do_capitao

----------------------------------------------------------------------
-- Capitao Barba-Ruiva
----------------------------------------------------------------------
local abertos = {}

local function menu_capitao(self, clicker, texto)
	local j = clicker:get_player_name()
	abertos[j] = self
	mundo_vivo.menu_npc(j, "mundo_vivo:capitao", "Capitão Barba-Ruiva",
		texto or ("Arrr! Bem-vindo a bordo, marujo " .. j .. "! O que vai ser?"), {
			{ "lenda", "Conte uma lenda pirata" },
			{ "mapa", "Quero um mapa do tesouro!" },
			{ "navegar", "Quero um barco para navegar!" },
			{ "conversa", "Como é a vida de pirata?" },
			{ "canhao", "Posso disparar um canhão?" },
			{ "tchau", "Tchau, capitão!" },
		})
end

mundo_vivo.registrar_npc("mundo_vivo:capitao", {
	titulo = "Capitão Barba-Ruiva", cor = "#FF9A4A", textura = "mundo_vivo_capitao.png",
	raio = 3, velocidade = 0.8, salvar = false,
	falas = function(_, j) return mundo_vivo.texto(A.falas_marujo, { jogador = j }) end,
	chegada = function() return "Arrr! Terra à vista! Quem quer ouvir uma história de pirata?" end,
	ai = function() return "Arrr! Isso faz cócegas, marujo! Quer um mapa do tesouro? Clique em mim!" end,
	menu = function(self, clicker) menu_capitao(self, clicker) end,
})

minetest.register_on_player_receive_fields(function(player, formname, fields)
	if formname ~= "mundo_vivo:capitao" then
		return false
	end
	local j = player:get_player_name()
	local cap = abertos[j]
	if fields.quit or fields.tchau or not cap or not cap.object:get_pos() then
		abertos[j] = nil
		if fields.tchau then
			minetest.close_formspec(j, formname)
		end
		return true
	end
	local texto
	if fields.lenda then
		texto = mundo_vivo.texto(A.lendas, { jogador = j }) or "Era uma vez um tesouro..."
	elseif fields.conversa then
		texto = mundo_vivo.texto(A.falas_marujo, { jogador = j }) or "Arrr!"
	elseif fields.mapa then
		local ok, minutos = mundo_vivo.dar_mapa(j, cap.object:get_pos())
		texto = ok and "Tome, marujo! Este mapa eu ganhei de um papagaio que falava sete línguas. " ..
			"Segure o mapa na mão e siga o calor!"
			or ("Arrr, calma! Mapa novo só daqui a %d minutos. Encontre o tesouro do primeiro!"):format(minutos)
	elseif fields.canhao then
		texto = "Claro! Os canhões ficam nos lados do navio e na proa. Clique neles: BUM! " ..
			"Não se preocupe: são canhões de festa, só fazem fumaça e barulho."
	elseif fields.navegar then
		local k = "barco_cd:" .. j
		local falta = S:get_int(k) - os.time()
		if falta > 0 then
			texto = ("Seu barco já está na água! Outro só daqui a %d minutos, marujo."):format(math.ceil(falta / 60))
		else
			local ok, erro = barco_do_capitao(cap.dados and cap.dados.navio or 0)
			if ok then
				S:set_int(k, os.time() + 10 * 60)
				texto = "Arrr! Mandei preparar um barco aqui do lado do galeão! " ..
					(TEM_NAVIOS and COMO_NAVEGAR or "Pegue também o barquinho a remo que deixei na água.")
			else
				texto = erro
			end
		end
	end
	if texto then
		mundo_vivo.npc_falar(cap, texto, 12)
		menu_capitao(cap, player, texto)
	end
	return true
end)

-- O capitao volta para o navio quando tem gente perto.
local function vigiar_navios()
	local lista = navios()
	for idx, reg in ipairs(lista) do
		local perto = false
		for _, p in ipairs(minetest.get_connected_players()) do
			if vector.distance(p:get_pos(), reg.casa) < 70 then
				perto = true
				break
			end
		end
		if perto then
			local tem = false
			for _, obj in ipairs(minetest.get_objects_inside_radius(reg.casa, 30)) do
				local e = obj:get_luaentity()
				if e and e.name == "mundo_vivo:capitao" then
					tem = true
					break
				end
			end
			-- so volta se o conves ainda existe (o navio pode ter sido desmontado)
			local piso = minetest.get_node({ x = reg.casa.x, y = reg.casa.y - 1, z = reg.casa.z }).name
			if not tem and piso ~= "air" and piso ~= "ignore" and minetest.get_item_group(piso, "water") == 0 then
				mundo_vivo.criar_npc("mundo_vivo:capitao", reg.casa, { navio = idx })
			end
		end
	end
	minetest.after(20, vigiar_navios)
end
minetest.after(15, vigiar_navios)

----------------------------------------------------------------------
-- Comandos
----------------------------------------------------------------------
minetest.register_chatcommand("navio_pirata", {
	description = "Admin: cria um galeão pirata ancorado na água à sua frente (olhe para o mar)",
	privs = { server = true },
	func = function(name)
		return mundo_vivo.fazer_galeao(name)
	end,
})

minetest.register_chatcommand("barco_pirata", {
	description = "Admin: cria um barco pirata pequeno que navega (olhe para água funda)",
	privs = { server = true },
	func = function(name)
		return mundo_vivo.fazer_barco(name)
	end,
})

minetest.register_chatcommand("navios", {
	description = "Lista os navios piratas do mundo",
	func = function()
		local l = {}
		for _, reg in ipairs(navios()) do
			l[#l + 1] = ("%s em %d %d %d"):format(reg.nome or "?", reg.c.x, reg.y0, reg.c.z)
		end
		if #l == 0 then
			return true, "Nenhum navio pirata ainda. Um admin pode criar com /navio_pirata olhando para o mar."
		end
		return true, "Navios piratas: " .. table.concat(l, "; ")
	end,
})
