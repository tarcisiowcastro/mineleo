-- Mundo que se constroi sozinho (sem ninguem digitar comando):
--   * galeoes piratas ancoram no mar perto de quem esta explorando (um a
--     cada 400 blocos, ate 25 no mundo), cada um com o Capitao Barba-Ruiva e
--     um barco que navega amarrado ao lado;
--   * um lago com cais e farol perto do ponto onde todo mundo nasce;
--   * cada vila visitada que nao tem agua por perto ganha o seu lago.
--
-- REGRA: so constroi onde nao ha construcao nenhuma (folga de 15 blocos no
-- lago; o navio so ocupa ar e agua), nem gente dentro da area. A area e
-- carregada inteira antes de conferir, para nada passar despercebido.
--
-- Desliga com mundo_vivo.automatico = false no minetest.conf.

local S = mundo_vivo.storage
local LIGADO = minetest.settings:get_bool("mundo_vivo.automatico", true)
local DIST_NAVIOS = tonumber(minetest.settings:get("mundo_vivo.distancia_navios")) or 400
local MAX_NAVIOS = tonumber(minetest.settings:get("mundo_vivo.max_navios")) or 25
local NIVEL_MAR = tonumber(minetest.settings:get("water_level")) or 1
local RAIO_LAGO = 11

local ocupado, ocupado_desde = false, 0

local function liberar()
	ocupado = false
end

-- Tenta os candidatos um por um: carrega a area de cada um e chama
-- testar(c), que devolve true quando construiu. fim(feito) no final.
local function tentar_em_ordem(candidatos, testar, fim)
	ocupado, ocupado_desde = true, os.time()
	local i = 0
	local function proximo()
		i = i + 1
		local c = candidatos[i]
		if not c then
			liberar()
			if fim then fim(false) end
			return
		end
		local respondeu = false
		minetest.emerge_area(c.p1, c.p2, function(_, _, faltam)
			if faltam > 0 or respondeu then
				return
			end
			respondeu = true
			local ok, feito = pcall(testar, c)
			if not ok then
				minetest.log("error", "[mundo_vivo] obra automatica: " .. tostring(feito))
				feito = false
			end
			if feito then
				liberar()
				if fim then fim(true) end
			else
				minetest.after(0.5, proximo)
			end
		end)
	end
	proximo()
end

local function gente_na_caixa(p1, p2, folga)
	folga = folga or 4
	for _, p in ipairs(minetest.get_connected_players()) do
		local q = p:get_pos()
		if q.x >= p1.x - folga and q.x <= p2.x + folga and q.y >= p1.y - folga and q.y <= p2.y + folga
				and q.z >= p1.z - folga and q.z <= p2.z + folga then
			return true
		end
	end
	return false
end

local function avisar_direcao(centro, raio, texto)
	for _, p in ipairs(minetest.get_connected_players()) do
		local q = p:get_pos()
		local d = vector.distance(q, centro)
		if d <= raio then
			minetest.chat_send_player(p:get_player_name(), (texto:gsub("{direcao}",
				mundo_vivo.direcao(centro.x - q.x, centro.z - q.z)):gsub("{passos}", tostring(math.floor(d)))))
		end
	end
end

----------------------------------------------------------------------
-- Navios piratas
----------------------------------------------------------------------
local function navio_perto(pos, dist)
	for _, reg in ipairs(mundo_vivo.navios()) do
		local dx, dz = reg.c.x - pos.x, reg.c.z - pos.z
		if dx * dx + dz * dz < dist * dist then
			return true
		end
	end
	return false
end

local function agua_em(x, z)
	local n = minetest.get_node({ x = x, y = NIVEL_MAR, z = z }).name
	return n ~= "ignore" and minetest.get_item_group(n, "water") > 0
end

local function eixo(dx, dz)
	if math.abs(dx) >= math.abs(dz) then
		return { x = dx >= 0 and 1 or -1, y = 0, z = 0 }
	end
	return { x = 0, y = 0, z = dz >= 0 and 1 or -1 }
end

local function procurar_navio(player)
	local p = vector.round(player:get_pos())
	if p.y < NIVEL_MAR - 25 or p.y > NIVEL_MAR + 120 then
		return false
	end
	if #mundo_vivo.navios() >= MAX_NAVIOS or navio_perto(p, DIST_NAVIOS) then
		return false
	end
	-- olhada rapida (so o que ja esta carregado): mar aberto a 50-95 passos
	local candidatos = {}
	local a0 = math.random() * math.pi * 2
	for i = 0, 15 do
		local a = a0 + i * math.pi / 8
		for _, d in ipairs({ 60, 80, 50, 95 }) do
			local c = { x = math.floor(p.x + math.sin(a) * d), y = NIVEL_MAR, z = math.floor(p.z + math.cos(a) * d) }
			-- de lado para quem esta olhando da praia
			local para_jogador = eixo(p.x - c.x, p.z - c.z)
			local dir = { x = -para_jogador.z, y = 0, z = para_jogador.x }
			local lado = para_jogador
			local ok = mundo_vivo.profundidade(c.x, NIVEL_MAR, c.z) >= 3
			for _, ponto in ipairs({ { 16, 0 }, { -16, 0 }, { 0, 6 }, { 0, -6 }, { 9, 5 }, { -9, -5 } }) do
				if ok then
					ok = agua_em(c.x + dir.x * ponto[1] + lado.x * ponto[2], c.z + dir.z * ponto[1] + lado.z * ponto[2])
				end
			end
			if ok then
				local p1, p2 = mundo_vivo.caixa_galeao(c, NIVEL_MAR, dir)
				candidatos[#candidatos + 1] = { c = c, dir = dir, p1 = p1, p2 = p2 }
				break
			end
		end
		if #candidatos >= 3 then
			break
		end
	end
	if #candidatos == 0 then
		return false
	end
	tentar_em_ordem(candidatos, function(cand)
		if gente_na_caixa(cand.p1, cand.p2) or navio_perto(cand.c, DIST_NAVIOS) then
			return false
		end
		local ok, _, idx, nome = mundo_vivo.galeao_em(cand.c, cand.dir, false)
		if not ok then
			return false
		end
		if idx and mundo_vivo.barco_do_capitao then
			mundo_vivo.barco_do_capitao(idx)
		end
		avisar_direcao(cand.c, 300, minetest.colorize("#FF9A4A", "🏴‍☠️ Olhe para o {direcao}! Um navio pirata, o " ..
			nome .. ", acabou de ancorar a uns {passos} passos daqui. O Capitão Barba-Ruiva tem mapas do " ..
			"tesouro e um barco para emprestar!"))
		return true
	end)
	return true
end

----------------------------------------------------------------------
-- Lagos
----------------------------------------------------------------------
local function lago_perto(pos, dist)
	for _, l in ipairs(mundo_vivo.lagos()) do
		local dx, dz = l.x - pos.x, l.z - pos.z
		if dx * dx + dz * dz < dist * dist then
			return true
		end
	end
	return false
end

-- Pontos em volta de um centro, do mais perto para o mais longe.
local function aneis(centro, distancias, n)
	local l = {}
	local a0 = math.random() * math.pi * 2
	for _, d in ipairs(distancias) do
		for i = 0, n - 1 do
			local a = a0 + i * 2 * math.pi / n
			l[#l + 1] = { x = math.floor(centro.x + math.sin(a) * d), z = math.floor(centro.z + math.cos(a) * d) }
		end
	end
	return l
end

-- Procura lugar e faz o lago. "de" e de onde as pessoas vem (o cais aponta
-- para la). anuncio(c) recebe o centro do lago pronto.
local function procurar_lago(de, distancias, anuncio, fim)
	local candidatos = {}
	for _, p in ipairs(aneis(de, distancias, 8)) do
		local M = RAIO_LAGO + 16
		candidatos[#candidatos + 1] = {
			x = p.x, z = p.z,
			p1 = { x = p.x - M, y = de.y - 30, z = p.z - M },
			p2 = { x = p.x + M, y = de.y + 30, z = p.z + M },
		}
	end
	tentar_em_ordem(candidatos, function(c)
		if lago_perto(c, 120) then
			return false
		end
		for _, pl in ipairs(minetest.get_connected_players()) do
			local q = pl:get_pos()
			if math.abs(q.x - c.x) <= RAIO_LAGO + 6 and math.abs(q.z - c.z) <= RAIO_LAGO + 6 then
				return false
			end
		end
		local y0 = mundo_vivo.lugar_de_lago(c.x, c.z, de.y, RAIO_LAGO)
		if not y0 then
			return false
		end
		local ok = mundo_vivo.lago_em(c.x, c.z, y0, RAIO_LAGO, de.x, de.z, true)
		if ok and anuncio then
			anuncio({ x = c.x, y = y0, z = c.z })
		end
		return ok
	end, fim)
end

-- Onde as pessoas nascem.
local function ponto_de_nascimento()
	local s = minetest.settings:get("static_spawnpoint")
	local p = s and minetest.string_to_pos(s)
	if p then
		return vector.round(p)
	end
	p = minetest.string_to_pos(S:get_string("spawn_visto"))
	if p then
		return p
	end
	if minetest.get_spawn_level then
		for r = 0, 512, 32 do
			for i = 0, (r == 0 and 0 or 7) do
				local x = math.floor(math.sin(i * math.pi / 4) * r)
				local z = math.floor(math.cos(i * math.pi / 4) * r)
				local y = minetest.get_spawn_level(x, z)
				if y then
					return { x = x, y = y, z = z }
				end
			end
		end
	end
	return nil
end

local function lembrar_nascimento(player)
	minetest.after(1, function()
		if player and player:get_pos() and minetest.settings:get("static_spawnpoint") == nil then
			S:set_string("spawn_visto", minetest.pos_to_string(vector.round(player:get_pos())))
		end
	end)
end
minetest.register_on_newplayer(lembrar_nascimento)
minetest.register_on_respawnplayer(function(player)
	lembrar_nascimento(player)
	return false
end)

local function tarefa_lago_spawn()
	if S:get_int("auto_lago_spawn") == 1 or S:get_int("auto_lago_spawn_espera") > os.time() then
		return false
	end
	local base = ponto_de_nascimento()
	if not base then
		return false
	end
	if lago_perto(base, 150) then
		S:set_int("auto_lago_spawn", 1)
		return false
	end
	procurar_lago(base, { 30, 42, 56, 72, 90 }, function(c)
		minetest.chat_send_all(minetest.colorize("#7FC8FF",
			("🌊 Um lago com cais, barquinhos e um farol listrado apareceu perto de onde todo mundo nasce (%d %d %d)!")
				:format(c.x, c.y, c.z)))
	end, function(feito)
		if feito then
			S:set_int("auto_lago_spawn", 1)
		else
			S:set_int("auto_lago_spawn_espera", os.time() + 6 * 3600)
		end
	end)
	return true
end

local function vila_tem_agua(v)
	local r = (tonumber(v.vs) or 30)
	for _, p in ipairs(aneis({ x = v.vx, z = v.vz }, { r * 0.6, r + 15, r + 40, r + 70 }, 8)) do
		local chao, _, acima = mundo_vivo.chao({ x = p.x, y = tonumber(v.vh) or NIVEL_MAR, z = p.z }, 25, 30)
		if chao and acima and minetest.get_item_group(acima, "water") > 0 then
			return true
		end
	end
	return false
end

local function tarefa_lago_vila()
	local mg = rawget(_G, "mg_villages")
	if not mg or type(mg.all_villages) ~= "table" then
		return false
	end
	for _, v in pairs(mg.all_villages) do
		if v.vx and v.vz then
			local centro = { x = v.vx, y = tonumber(v.vh) or NIVEL_MAR, z = v.vz }
			local id = tostring(v.vx) .. "_" .. tostring(v.vz)
			local k = "auto_lago_vila:" .. id
			local perto = false
			for _, p in ipairs(minetest.get_connected_players()) do
				if vector.distance(p:get_pos(), centro) < 160 then
					perto = true
					break
				end
			end
			if perto and S:get_int(k) < os.time() and S:get_int(k) ~= -1 then
				local carregado = minetest.get_node(centro).name ~= "ignore"
				if carregado then
					if vila_tem_agua(v) or lago_perto(centro, 150) then
						S:set_int(k, -1)
					else
						local r = (tonumber(v.vs) or 30)
						local nome = cerebro.vila_de(centro).nome
						procurar_lago(centro, { r + 30, r + 45, r + 60 }, function(c)
							avisar_direcao(c, 400, minetest.colorize("#7FC8FF",
								"🌊 Os moradores de " .. nome .. " cavaram um lago novo, com cais, barquinhos e " ..
								"farol! Fica para o {direcao}, a uns {passos} passos."))
						end, function(feito)
							S:set_int(k, feito and -1 or (os.time() + 3 * 3600))
						end)
						return true
					end
				end
			end
		end
	end
	return false
end

----------------------------------------------------------------------
-- O relogio do mundo: uma obra por vez, sem pressa
----------------------------------------------------------------------
local function ciclo()
	if ocupado and os.time() - ocupado_desde > 180 then
		ocupado = false    -- alguma area nunca carregou; tenta outra coisa
	end
	if LIGADO and not ocupado and #minetest.get_connected_players() > 0 then
		local ok, e = pcall(function()
			if tarefa_lago_spawn() or tarefa_lago_vila() then
				return
			end
			local jogadores = minetest.get_connected_players()
			local p = jogadores[math.random(#jogadores)]
			procurar_navio(p)
		end)
		if not ok then
			minetest.log("error", "[mundo_vivo] ciclo automatico: " .. tostring(e))
			ocupado = false
		end
	end
	minetest.after(40, ciclo)
end
minetest.after(25, ciclo)

mundo_vivo.auto = { ciclo = ciclo, procurar_navio = procurar_navio, tarefa_lago_spawn = tarefa_lago_spawn,
	tarefa_lago_vila = tarefa_lago_vila }
