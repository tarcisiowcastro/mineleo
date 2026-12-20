-- Caca ao tesouro: um mapa aponta para um lugar a 60-200 passos. Segurando
-- o mapa, a tela diz se esta quente ou frio e para onde virar. Chegando
-- perto, o bau aparece no chao (ou no fundo da agua) brilhando.
-- O bau so e colocado em espaco vazio ou agua, longe de construcoes.

local A = mundo_vivo.dados.aventura.tesouro or {}
local sortear, preencher = mundo_vivo.sortear, mundo_vivo.preencher

local function terreno_de(pos)
	local ok, dados = pcall(minetest.get_biome_data, pos)
	local nome = ok and dados and minetest.get_biome_name(dados.biome) or ""
	nome = nome:lower()
	if nome:find("desert") or nome:find("sandstone") then
		return "na areia do deserto"
	elseif nome:find("snow") or nome:find("taiga") or nome:find("tundra") or nome:find("ice") then
		return "na neve"
	elseif nome:find("ocean") or nome:find("shore") or nome:find("beach") or nome:find("dunes") then
		return "perto da água"
	elseif nome:find("forest") then
		return "no meio da floresta"
	elseif nome:find("grassland") or nome:find("savanna") then
		return "num campo aberto"
	end
	return "num lugar misterioso"
end

function mundo_vivo.criar_mapa(jogador, origem)
	local ang = math.random() * math.pi * 2
	local dist = math.random(60, 200)
	local alvo = { x = math.floor(origem.x + math.sin(ang) * dist), y = math.floor(origem.y),
		z = math.floor(origem.z + math.cos(ang) * dist) }
	local nome = sortear(A.nomes_mapa) or "Mapa do Tesouro"
	local pista = preencher(sortear(A.pistas) or "Ande {distancia} passos para o {direcao}...", {
		direcao = mundo_vivo.direcao(alvo.x - origem.x, alvo.z - origem.z),
		distancia = dist, terreno = terreno_de(alvo), jogador = jogador,
	})
	local item = ItemStack("mundo_vivo:mapa_tesouro")
	local meta = item:get_meta()
	meta:set_string("alvo", minetest.pos_to_string(alvo))
	meta:set_string("nome", nome)
	meta:set_string("pista", pista)
	meta:set_int("inicio", dist)
	meta:set_string("description", nome .. "\n" .. minetest.colorize("#C8A060", "Clique para ler a pista"))
	return item
end

-- Entrega um mapa ao jogador (com limite de tempo por jogador).
function mundo_vivo.dar_mapa(jogador, origem, sem_espera)
	local k = "mapa_cd:" .. jogador
	local falta = mundo_vivo.storage:get_int(k) - os.time()
	if not sem_espera and falta > 0 then
		return false, math.ceil(falta / 60)
	end
	local player = minetest.get_player_by_name(jogador)
	if not player then
		return false, 0
	end
	local sobra = player:get_inventory():add_item("main", mundo_vivo.criar_mapa(jogador, origem))
	if not sobra:is_empty() then
		minetest.add_item(player:get_pos(), sobra)
	end
	mundo_vivo.storage:set_int(k, os.time() + 15 * 60)
	return true
end

local function ler_mapa(itemstack, user)
	if not user or not user:is_player() then
		return
	end
	local meta = itemstack:get_meta()
	local alvo = minetest.string_to_pos(meta:get_string("alvo"))
	if not alvo then
		return
	end
	local p = user:get_pos()
	local dist = math.floor(math.sqrt((alvo.x - p.x) ^ 2 + (alvo.z - p.z) ^ 2))
	local texto = meta:get_string("pista") .. "\n\n" ..
		("A bússola do mapa aponta para o %s, a uns %d passos.")
			:format(mundo_vivo.direcao(alvo.x - p.x, alvo.z - p.z), dist) ..
		"\n\nSegure o mapa na mão enquanto anda: a tela diz se está quente ou frio!"
	mundo_vivo.menu_npc(user:get_player_name(), "mundo_vivo:mapa", meta:get_string("nome"),
		texto, { { "fechar", "Partiu aventura!" } })
end

minetest.register_craftitem("mundo_vivo:mapa_tesouro", {
	description = "Mapa do Tesouro",
	inventory_image = "mundo_vivo_mapa.png",
	stack_max = 1,
	groups = { not_in_creative_inventory = 1 },
	on_use = ler_mapa,
	on_secondary_use = ler_mapa,
	on_place = function(itemstack, placer)
		ler_mapa(itemstack, placer)
		return itemstack
	end,
})

minetest.register_on_player_receive_fields(function(player, formname)
	if formname == "mundo_vivo:mapa" then
		minetest.close_formspec(player:get_player_name(), formname)
		return true
	end
end)

----------------------------------------------------------------------
-- O bau do tesouro
----------------------------------------------------------------------
local OURO = "^[colorize:#D4A017:90"
local PREMIOS = {
	"default:diamond 3", "default:gold_ingot 5", "default:mese_crystal 3", "default:goldblock 1",
	"pescaria:peixe_dourado 1", "pescaria:peixe_lendario 1", "garrafa_tesouro:garrafa 1",
	"mundo_vivo:fogos 5", "mundo_vivo:luneta 1", "default:diamondblock 1", "default:meselamp 4",
}

local function abrir_bau(pos, clicker)
	if not clicker or not clicker:is_player() then
		return
	end
	local j = clicker:get_player_name()
	minetest.remove_node(pos)
	mundo_vivo.brilho(pos, 80, 1.5)
	local premios = mundo_vivo.filtrar(PREMIOS)
	local dar = {}
	for _ = 1, 2 do
		dar[#dar + 1] = premios[math.random(#premios)]
	end
	local ganhou = cerebro.dar_itens(clicker, dar)
	local moedas = math.random(15, 30)
	mundo_vivo.dar_moedas(j, moedas, "tesouro!")
	mundo_vivo.contar(j, "tesouros")
	-- o mapa que levava ate aqui some
	local inv = clicker:get_inventory()
	for i, st in ipairs(inv:get_list("main")) do
		if st:get_name() == "mundo_vivo:mapa_tesouro" then
			local alvo = minetest.string_to_pos(st:get_meta():get_string("bau"))
			if alvo and vector.equals(alvo, pos) then
				inv:set_stack("main", i, ItemStack(""))
			end
		end
	end
	minetest.chat_send_player(j, minetest.colorize("#FFD54A", "🏴‍☠️ " ..
		(mundo_vivo.texto(A.achou, { jogador = j }) or "Tesouro encontrado!") ..
		(#ganhou > 0 and (" Dentro tinha: " .. table.concat(ganhou, ", ") .. ".") or "")))
	local v = cerebro.vila_de(pos)
	cerebro.noticia(v.id, nil, nil, j .. " encontrou um baú de tesouro perto de " .. v.nome .. "!")
	-- as vezes dentro do bau tem outro mapa
	if math.random() < 0.3 then
		mundo_vivo.dar_mapa(j, pos, true)
		minetest.chat_send_player(j, "Embaixo das moedas tinha... OUTRO MAPA! A aventura continua!")
	end
end

minetest.register_node("mundo_vivo:bau_tesouro", {
	description = "Baú do Tesouro",
	tiles = {
		"default_chest_top.png" .. OURO, "default_chest_top.png" .. OURO,
		"default_chest_side.png" .. OURO, "default_chest_side.png" .. OURO,
		"default_chest_side.png" .. OURO, "default_chest_front.png" .. OURO,
	},
	paramtype = "light", paramtype2 = "facedir", light_source = 6,
	groups = { oddly_breakable_by_hand = 1, not_in_creative_inventory = 1 },
	drop = "",
	can_dig = function() return false end,
	on_rightclick = function(pos, _, clicker) abrir_bau(pos, clicker) end,
	on_punch = function(pos, _, puncher) abrir_bau(pos, puncher) end,
})

-- Escolhe onde por o bau perto do alvo: chao natural, espaco vazio/agua,
-- sem construcao a menos de 8 blocos.
local function lugar_do_bau(alvo, y_ref)
	for tentativa = 0, 6 do
		local p = { x = alvo.x + tentativa * 5, y = y_ref, z = alvo.z - tentativa * 3 }
		local cima, chao = mundo_vivo.chao(p, 40, 60)
		if cima and cerebro.e_natural(chao) then
			local tem = cerebro.area_tem_construcao(vector.subtract(cima, 8), vector.add(cima, 8))
			if not tem then
				return cima
			end
		end
	end
	return nil
end

----------------------------------------------------------------------
-- Quente ou frio (segurando o mapa)
----------------------------------------------------------------------
local huds = {}
local ultima_cat = {}

local function categoria(dist, meta)
	if dist < 8 then return "pelando" end
	if dist < 30 then return "quente" end
	if dist < 80 then return "morno" end
	if dist > meta:get_int("inicio") + 40 then return "congelando" end
	return "frio"
end

local ROTULO = { pelando = "TÁ PELANDO!!", quente = "Quente!", morno = "Morno...",
	frio = "Frio", congelando = "Congelando! Volte!" }
local COR = { pelando = 0xFF3030, quente = 0xFF8C1A, morno = 0xFFD54A, frio = 0x7FC8FF,
	congelando = 0x4060FF }

local function hud(player, texto, cor)
	local j = player:get_player_name()
	if not texto then
		if huds[j] then
			player:hud_remove(huds[j])
			huds[j] = nil
		end
		return
	end
	if huds[j] then
		player:hud_change(huds[j], "text", texto)
		player:hud_change(huds[j], "number", cor)
	else
		huds[j] = player:hud_add({
			type = "text",
			position = { x = 0.5, y = 0.78 }, text = texto, number = cor,
			alignment = { x = 0, y = 0 }, size = { x = 2, y = 2 },
		})
	end
end

local relogio = 0
minetest.register_globalstep(function(dtime)
	relogio = relogio + dtime
	if relogio < 1 then
		return
	end
	relogio = 0
	for _, player in ipairs(minetest.get_connected_players()) do
		local j = player:get_player_name()
		local st = player:get_wielded_item()
		if st:get_name() ~= "mundo_vivo:mapa_tesouro" then
			hud(player, nil)
			ultima_cat[j] = nil
		else
			local meta = st:get_meta()
			local alvo = minetest.string_to_pos(meta:get_string("alvo"))
			if alvo then
				local p = player:get_pos()
				local bau = minetest.string_to_pos(meta:get_string("bau"))
				local mira = bau or alvo
				local dist = math.floor(math.sqrt((mira.x - p.x) ^ 2 + (mira.z - p.z) ^ 2))
				-- chegou perto: o bau aparece
				if not bau and dist < 40 then
					local lugar = lugar_do_bau(alvo, math.floor(p.y))
					if lugar then
						minetest.set_node(lugar, { name = "mundo_vivo:bau_tesouro", param2 = math.random(0, 3) })
						meta:set_string("bau", minetest.pos_to_string(lugar))
						player:set_wielded_item(st)
						bau = lugar
					end
				end
				if bau and dist < 25 then
					mundo_vivo.brilho({ x = bau.x, y = bau.y + 0.6, z = bau.z }, 12, 1)
				end
				local cat = categoria(dist, meta)
				hud(player, ("%s  %s  (~%d passos)"):format(ROTULO[cat], mundo_vivo.virar(player, mira), dist),
					COR[cat])
				if ultima_cat[j] ~= cat then
					ultima_cat[j] = cat
					local fala = mundo_vivo.texto(A[cat], { jogador = j })
					if fala then
						minetest.chat_send_player(j, minetest.colorize("#C8A060", "🧭 " .. fala))
					end
				end
			end
		end
	end
end)

minetest.register_on_leaveplayer(function(player)
	huds[player:get_player_name()] = nil
	ultima_cat[player:get_player_name()] = nil
end)

----------------------------------------------------------------------
-- Moradores dao mapas
----------------------------------------------------------------------
local QUEM_DA = { explorador = true, pescador = true, contador_de_historias = true, mercador = true }

cerebro.registrar_botao({
	campo = "mapa", rotulo = "Mapa do tesouro?",
	mostrar = function(ent, j)
		local m = ent.cerebro
		return QUEM_DA[m.prof] or cerebro.amizade(m, j) >= 15
	end,
	acao = function(ent, j)
		local ok, minutos = mundo_vivo.dar_mapa(j, ent.object:get_pos())
		if not ok then
			return ("Já te dei um mapa agorinha! Volte daqui a %d minutos que eu procuro outro."):format(minutos)
		end
		return preencher(sortear(A.entrega) or "Tome este mapa, {jogador}! Boa sorte!",
			{ jogador = j, nome = ent.cerebro.nome }) .. " (Segure o mapa na mão e clique para ler.)"
	end,
})

cerebro.registrar_intencao("tesouro", {
	{ "tesouro", 4 }, { "mapa do tesouro", 5 }, { "caca ao tesouro", 5 }, { "mapa", 3 },
	{ "bau", 2 }, { "pirata", 2 },
}, function(ent, j)
	local ok, minutos = mundo_vivo.dar_mapa(j, ent.object:get_pos())
	if not ok then
		return ("Calma, aventureiro! Outro mapa só daqui a %d minutos."):format(minutos)
	end
	return preencher(sortear(A.entrega) or "Tome este mapa, {jogador}!", { jogador = j, nome = ent.cerebro.nome })
end)
