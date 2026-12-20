-- Natal (15/12 a 06/01, horario do Brasil):
--   * Papai Noel aparece na praca das vilas onde tem jogador por perto e da
--     um presente por dia para cada um;
--   * neve caindo em volta de quem esta ao ar livre;
--   * moradores falam de Natal e contam quantos dias faltam;
--   * dia 24 a noite tem ceia (festa) nas vilas;
--   * na virada do ano: fogos para todo lado e FELIZ ANO NOVO.

local N = mundo_vivo.dados.natal or {}
local S = mundo_vivo.storage
local sortear, preencher = mundo_vivo.sortear, mundo_vivo.preencher

function mundo_vivo.e_natal()
	if minetest.settings:get_bool("mundo_vivo.natal", true) == false then
		return false
	end
	local d = mundo_vivo.data()
	return (d.month == 12 and d.day >= 15) or (d.month == 1 and d.day <= 6)
end

local function dias_para_natal()
	local d = mundo_vivo.data()
	if d.month == 12 and d.day < 25 then
		return 25 - d.day
	end
	return nil
end

----------------------------------------------------------------------
-- Papai Noel
----------------------------------------------------------------------
local PRESENTES = {
	"default:diamond 5", "default:mese_crystal 5", "default:goldblock 2", "mundo_vivo:fogos 6",
	"mundo_vivo:luneta 1", "pescaria:peixe_dourado 2", "garrafa_tesouro:garrafa 1",
	"default:meselamp 6", "mundo_vivo:estrela 2", "default:diamondblock 1",
}

local function menu_noel(self, clicker, texto)
	local j = clicker:get_player_name()
	self._ultimo = self._ultimo or {}
	self._ultimo[j] = self
	mundo_vivo._noel_aberto = mundo_vivo._noel_aberto or {}
	mundo_vivo._noel_aberto[j] = self
	local fs = {
		"formspec_version[4]size[13,8.6]",
		"label[0.5,0.6;Papai Noel — Ho ho ho!]",
		"box[0.4,1;12.2,3;#00000066]",
		"textarea[0.6,1.1;11.8,2.8;;;", minetest.formspec_escape(texto or
			preencher(sortear(N.noel_chegada) or "Ho ho ho! Feliz Natal, {jogador}!", { jogador = j })), "]",
		"button[0.4,4.3;3.9,0.9;presente;Meu presente!]",
		"button[4.5,4.3;3.9,0.9;conversar;Conversar]",
		"button[8.6,4.3;3.9,0.9;historia;História de Natal]",
		"field[0.4,5.8;8.1,0.9;pedido;O que você quer de Natal?;]",
		"button[8.6,5.8;3.9,0.9;pedir;Pedir!]",
		"button_exit[4.5,7.2;3.9,0.9;tchau;Tchau, Noel!]",
	}
	minetest.show_formspec(j, "mundo_vivo:noel", table.concat(fs))
end

mundo_vivo.registrar_npc("mundo_vivo:papai_noel", {
	titulo = "Papai Noel", cor = "#FF6A6A", textura = "mundo_vivo_papai_noel.png",
	raio = 7, velocidade = 1.0, salvar = false,
	manter = function(self)
		if not mundo_vivo.e_natal() then
			return false
		end
		if self.dados and self.dados.ate and os.time() > self.dados.ate then
			return false
		end
		return true
	end,
	falas = function(self, j)
		return mundo_vivo.texto(N.noel_conversa, { jogador = j, vila = mundo_vivo.nome_vila(self.object:get_pos()) })
	end,
	chegada = function(self)
		return mundo_vivo.texto(N.noel_chegada, { vila = mundo_vivo.nome_vila(self.object:get_pos()) })
	end,
	ai = function() return "Ho ho ho! Assim você vai para a lista dos travessos! Brincadeira!" end,
	menu = function(self, clicker) menu_noel(self, clicker) end,
})

local function presente(j, player)
	local k = "noel:" .. j .. ":" .. mundo_vivo.dia_id()
	if S:get_int(k) == 1 then
		return preencher(sortear(N.noel_ja_ganhou) or "Você já ganhou seu presente hoje! Volte amanhã, {jogador}!",
			{ jogador = j })
	end
	S:set_int(k, 1)
	local lista = mundo_vivo.filtrar(PRESENTES)
	local escolhidos = { lista[math.random(#lista)], lista[math.random(#lista)] }
	local ganhou = cerebro.dar_itens(player, escolhidos)
	mundo_vivo.dar_moedas(j, 20, "presente do Papai Noel")
	if math.random() < 0.5 then
		mundo_vivo.dar_mapa(j, player:get_pos(), true)
		ganhou[#ganhou + 1] = "um Mapa do Tesouro"
	end
	mundo_vivo.brilho(vector.add(player:get_pos(), { x = 0, y = 1, z = 0 }), 60, 1.5, "#FF4040")
	return preencher(sortear(N.noel_presente) or "Aqui está seu presente, {jogador}: {item}!",
		{ jogador = j, item = table.concat(ganhou, ", ") })
end

minetest.register_on_player_receive_fields(function(player, formname, fields)
	if formname ~= "mundo_vivo:noel" then
		return false
	end
	local j = player:get_player_name()
	local noel = mundo_vivo._noel_aberto and mundo_vivo._noel_aberto[j]
	if fields.quit or not noel or not noel.object:get_pos() then
		if mundo_vivo._noel_aberto then mundo_vivo._noel_aberto[j] = nil end
		return true
	end
	local texto
	if fields.presente then
		texto = presente(j, player)
	elseif fields.conversar then
		texto = mundo_vivo.texto(N.noel_conversa, { jogador = j, vila = mundo_vivo.nome_vila(player:get_pos()) })
	elseif fields.historia then
		texto = mundo_vivo.texto(N.historias, { jogador = j, vila = mundo_vivo.nome_vila(player:get_pos()) })
	elseif fields.pedir or fields.key_enter_field == "pedido" then
		local pedido = (fields.pedido or ""):gsub("[%c]", ""):sub(1, 60)
		texto = (mundo_vivo.texto(N.noel_pedido, { jogador = j, item = pedido }) or "Ho ho ho! Anotado!") ..
			(pedido ~= "" and ("\n(Na lista do Papai Noel: \"" .. pedido .. "\")") or "")
	end
	if texto then
		mundo_vivo.npc_falar(noel, texto, 10)
		menu_noel(noel, player, texto)
	end
	return true
end)

-- Faz o Noel aparecer na praca das vilas com jogador por perto; longe de
-- vila, ele visita o jogador uma vez por dia por alguns minutos.
local function noel_perto(pos, raio)
	for _, obj in ipairs(minetest.get_objects_inside_radius(pos, raio)) do
		local e = obj:get_luaentity()
		if e and e.name == "mundo_vivo:papai_noel" then
			return true
		end
	end
	return false
end

local function aparecer()
	if mundo_vivo.e_natal() then
		for _, player in ipairs(minetest.get_connected_players()) do
			local p = player:get_pos()
			local v = cerebro.vila_de(p)
			if not v.sem_vila and vector.distance(p, v.centro) < 120 then
				if not noel_perto(v.centro, 60) then
					local chao = mundo_vivo.chao(v.centro, 25, 25)
					if chao then
						mundo_vivo.criar_npc("mundo_vivo:papai_noel", chao)
					end
				end
			elseif p.y > -10 then
				local k = "noel_visita:" .. player:get_player_name() .. ":" .. mundo_vivo.dia_id()
				if S:get_int(k) == 0 and not noel_perto(p, 40) then
					local perto = { x = p.x + math.random(-6, 6), y = p.y, z = p.z + math.random(-6, 6) }
					local chao = mundo_vivo.chao(perto, 10, 15)
					if chao then
						S:set_int(k, 1)
						mundo_vivo.criar_npc("mundo_vivo:papai_noel", chao, { ate = os.time() + 300 })
					end
				end
			end
		end
	end
	minetest.after(45, aparecer)
end
minetest.after(20, aparecer)

----------------------------------------------------------------------
-- Neve ao ar livre
----------------------------------------------------------------------
local relogio = 0
minetest.register_globalstep(function(dtime)
	relogio = relogio + dtime
	if relogio < 3 then
		return
	end
	relogio = 0
	if not mundo_vivo.e_natal() or minetest.settings:get_bool("mundo_vivo.neve_natal", true) == false then
		return
	end
	for _, player in ipairs(minetest.get_connected_players()) do
		local p = vector.round(player:get_pos())
		local luz = minetest.get_natural_light and minetest.get_natural_light({ x = p.x, y = p.y + 1, z = p.z }, 0.5) or 15
		if p.y > -10 and luz >= 14 then
			minetest.add_particlespawner({
				amount = 60, time = 3,
				minpos = { x = p.x - 14, y = p.y + 9, z = p.z - 14 },
				maxpos = { x = p.x + 14, y = p.y + 13, z = p.z + 14 },
				minvel = { x = -0.4, y = -1.2, z = -0.4 }, maxvel = { x = 0.4, y = -2.2, z = 0.4 },
				minexptime = 5, maxexptime = 7, minsize = 0.8, maxsize = 1.6,
				collisiondetection = true, collision_removal = true,
				texture = "default_snowball.png",
				playername = player:get_player_name(),
			})
		end
	end
end)

----------------------------------------------------------------------
-- Moradores no clima de Natal
----------------------------------------------------------------------
table.insert(cerebro.ganchos.saudacao, function(ent, j)
	if not mundo_vivo.e_natal() or math.random() > 0.5 then
		return nil
	end
	local dias = dias_para_natal()
	if dias and dias > 1 and math.random() < 0.35 then
		return mundo_vivo.texto(N.contagem, { jogador = j, dias = dias, nome = ent.cerebro.nome,
			vila = ent.cerebro.vila_nome })
	end
	return mundo_vivo.texto(N.saudacoes, { jogador = j, nome = ent.cerebro.nome, vila = ent.cerebro.vila_nome })
end)

table.insert(cerebro.ganchos.ambiente, function(_, sit, vars)
	if not mundo_vivo.e_natal() or math.random() > 0.5 then
		return nil
	end
	if sit == "festa" then
		return mundo_vivo.texto(N.ceia, vars)
	end
	return mundo_vivo.texto(N.moradores, vars)
end)

----------------------------------------------------------------------
-- Ceia (24/12 a noite) e Ano Novo (meia-noite de 01/01)
----------------------------------------------------------------------
local function vilas_com_jogador()
	local r, vistas = {}, {}
	for _, player in ipairs(minetest.get_connected_players()) do
		local v = cerebro.vila_de(player:get_pos())
		if not v.sem_vila and not vistas[v.id] and vector.distance(player:get_pos(), v.centro) < 150 then
			vistas[v.id] = true
			r[#r + 1] = v
		end
	end
	return r
end

local function fogos_em_volta(player, vezes)
	for i = 1, vezes do
		minetest.after(i * 0.7, function()
			local p = player:get_pos()
			if p then
				cerebro.fogos({ x = p.x + math.random(-15, 15), y = p.y, z = p.z + math.random(-15, 15) })
			end
		end)
	end
end

local function calendario()
	local d = mundo_vivo.data()
	-- Ceia: 24/12 a partir das 19h
	if d.month == 12 and d.day == 24 and d.hour >= 19 then
		for _, v in ipairs(vilas_com_jogador()) do
			local k = "ceia:" .. d.year .. ":" .. v.id
			if S:get_int(k) == 0 and cerebro.festa_na_vila(v, nil, "Ceia de Natal na praça") then
				S:set_int(k, 1)
				cerebro.noticia(v.id, nil, nil, preencher(sortear(N.jornal) or "Ceia de Natal em {vila}!",
					{ vila = v.nome }))
			end
		end
	end
	-- Ano Novo: primeiros 15 minutos de 01/01
	if d.month == 1 and d.day == 1 and d.hour == 0 and d.min < 15 then
		local k = "anonovo:" .. d.year
		if S:get_int(k) == 0 then
			S:set_int(k, 1)
			minetest.chat_send_all(minetest.colorize("#FFD54A", "🎆🎆🎆 FELIZ ANO NOVO, " .. d.year .. "! 🎆🎆🎆"))
			for _, player in ipairs(minetest.get_connected_players()) do
				fogos_em_volta(player, 40)
				local pj = player:get_player_name()
				local vars = { jogador = pj, vila = mundo_vivo.nome_vila(player:get_pos()) }
				for _, lista in ipairs({ N.ano_novo, N.desejos }) do
					local t = mundo_vivo.texto(lista, vars)
					if t then
						minetest.chat_send_player(pj, minetest.colorize("#FFF6A0", "✨ " .. t))
					end
				end
				mundo_vivo.dar_moedas(pj, 50, "Feliz Ano Novo!")
			end
			for _, v in ipairs(vilas_com_jogador()) do
				cerebro.festa_na_vila(v, nil, "Virada do Ano com fogos")
			end
		end
	end
	-- Jornal de Natal, uma notícia por dia em cada vila visitada
	if mundo_vivo.e_natal() then
		for _, v in ipairs(vilas_com_jogador()) do
			local k = "jornal_natal:" .. mundo_vivo.dia_id() .. ":" .. v.id
			if S:get_int(k) == 0 then
				S:set_int(k, 1)
				cerebro.noticia(v.id, nil, nil, preencher(sortear(N.jornal) or "Natal em {vila}!", { vila = v.nome }))
			end
		end
	end
	minetest.after(60, calendario)
end
minetest.after(30, calendario)

minetest.register_chatcommand("ano_novo_teste", {
	description = "Admin: testa os fogos da virada do ano em volta de você",
	privs = { server = true },
	func = function(name)
		local p = minetest.get_player_by_name(name)
		if p then fogos_em_volta(p, 15) end
		return true, "Fogos!"
	end,
})
