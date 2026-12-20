-- Utilidades do mundo_vivo.

local sortear = cerebro.sortear
mundo_vivo.sortear = sortear
mundo_vivo.preencher = cerebro.preencher

-- Sorteia um texto da lista e preenche {jogador}, {vila} etc. nil se vazia.
function mundo_vivo.texto(lista, vars)
	local t = sortear(lista)
	if type(t) ~= "string" then
		return nil
	end
	return cerebro.preencher(t, vars or {})
end

function mundo_vivo.nome_vila(pos)
	if not pos then
		return "vila"
	end
	local v = cerebro.vila_de(pos)
	return v and v.nome or "vila"
end

-- Data e hora do Brasil (o servidor roda em UTC).
function mundo_vivo.data()
	return os.date("!*t", os.time() - 3 * 3600)
end

function mundo_vivo.dia_id()
	local d = mundo_vivo.data()
	return d.year * 1000 + d.yday
end

-- Item existe neste servidor?
function mundo_vivo.existe(nome)
	return minetest.registered_items[(nome or ""):match("^(%S+)") or ""] ~= nil
end

function mundo_vivo.filtrar(lista)
	local r = {}
	for _, s in ipairs(lista) do
		if mundo_vivo.existe(s) then
			r[#r + 1] = s
		end
	end
	return r
end

-- Direcao em palavras (norte = +z, leste = +x).
local DIRS = { "norte", "nordeste", "leste", "sudeste", "sul", "sudoeste", "oeste", "noroeste" }
function mundo_vivo.direcao(dx, dz)
	local ang = math.deg(math.atan2(dx, dz)) % 360
	return DIRS[math.floor(((ang + 22.5) % 360) / 45) + 1]
end

-- Para onde virar, olhando para onde o jogador esta olhando.
local VIRAR = { "siga em frente", "um pouco para a direita", "vire à direita",
	"para trás, pela direita", "dê meia-volta", "para trás, pela esquerda",
	"vire à esquerda", "um pouco para a esquerda" }
function mundo_vivo.virar(player, alvo)
	local p = player:get_pos()
	local ang_alvo = math.deg(math.atan2(alvo.x - p.x, alvo.z - p.z))
	local ang_olhar = -math.deg(player:get_look_horizontal())
	local rel = (ang_alvo - ang_olhar) % 360
	return VIRAR[math.floor(((rel + 22.5) % 360) / 45) + 1]
end

local function solido(nome)
	local def = minetest.registered_nodes[nome]
	if not def or nome == "air" or nome == "ignore" then
		return false
	end
	if def.liquidtype == "source" or def.liquidtype == "flowing" then
		return false
	end
	return def.walkable ~= false
end
mundo_vivo.solido = solido

-- Primeiro chao solido descendo a partir de pos.y+cima. Devolve a posicao
-- logo acima do chao, o nome do chao e o nome do que esta acima (ar/agua).
function mundo_vivo.chao(pos, cima, baixo)
	cima, baixo = cima or 20, baixo or 30
	local x, z = math.floor(pos.x + 0.5), math.floor(pos.z + 0.5)
	local y0 = math.floor(pos.y + 0.5)
	for y = y0 + cima, y0 - baixo, -1 do
		local n = minetest.get_node({ x = x, y = y, z = z }).name
		if n == "ignore" then
			return nil
		end
		if solido(n) then
			local acima = minetest.get_node({ x = x, y = y + 1, z = z }).name
			return { x = x, y = y + 1, z = z }, n, acima
		end
	end
	return nil
end

-- Superficie da agua (o bloco de agua mais alto com ar em cima).
function mundo_vivo.superficie_agua(pos, cima, baixo)
	local x, z = math.floor(pos.x + 0.5), math.floor(pos.z + 0.5)
	local y0 = math.floor(pos.y + 0.5)
	for y = y0 + (cima or 5), y0 - (baixo or 20), -1 do
		local n = minetest.get_node({ x = x, y = y, z = z }).name
		if minetest.get_item_group(n, "water") > 0 then
			return y
		end
		if solido(n) then
			return nil
		end
	end
	return nil
end

function mundo_vivo.profundidade(x, y, z)
	local d = 0
	while d < 12 and minetest.get_item_group(minetest.get_node({ x = x, y = y - d, z = z }).name, "water") > 0 do
		d = d + 1
	end
	return d
end

-- Mensagem para quem esta perto.
function mundo_vivo.avisar(pos, raio, texto, cor)
	for _, p in ipairs(minetest.get_connected_players()) do
		if vector.distance(p:get_pos(), pos) <= raio then
			minetest.chat_send_player(p:get_player_name(), cor and minetest.colorize(cor, texto) or texto)
		end
	end
end

-- Faiscas douradas num lugar.
function mundo_vivo.brilho(pos, quantos, tempo, cor)
	minetest.add_particlespawner({
		amount = quantos or 20, time = tempo or 1,
		minpos = vector.subtract(pos, 0.5), maxpos = vector.add(pos, 0.5),
		minvel = { x = -0.5, y = 0.5, z = -0.5 }, maxvel = { x = 0.5, y = 2, z = 0.5 },
		minexptime = 1, maxexptime = 2, minsize = 1, maxsize = 2.5, glow = 14,
		texture = "default_cloud.png^[colorize:" .. (cor or "#FFD700") .. ":255",
	})
end

-- Obra: junta os blocos e coloca de uma vez. So substitui ar e agua, nunca
-- um bloco solido que ja existia (a nao ser que pode_solido = true, usado
-- pelo lago, que so roda depois de conferir que a area nao tem construcao).
function mundo_vivo.obra(pode_solido)
	local o = { lista = {}, n = 0 }
	function o.por(pos, nome, param2)
		if not minetest.registered_nodes[nome] then
			return
		end
		o.lista[minetest.hash_node_position(pos)] = { pos = pos, node = { name = nome, param2 = param2 or 0 } }
	end
	function o.fazer()
		local por_nome = {}
		local feitos = 0
		for _, x in pairs(o.lista) do
			local atual = minetest.get_node(x.pos).name
			local pode = atual == "air" or not solido(atual) or pode_solido
			if atual ~= "ignore" and pode then
				if (x.node.param2 or 0) == 0 then
					local l = por_nome[x.node.name] or {}
					l[#l + 1] = x.pos
					por_nome[x.node.name] = l
				else
					minetest.set_node(x.pos, x.node)
				end
				feitos = feitos + 1
			end
		end
		for nome, l in pairs(por_nome) do
			minetest.bulk_set_node(l, { name = nome })
		end
		o.n = feitos
		return feitos
	end
	return o
end

-- Primeiro nome existente de uma lista.
function mundo_vivo.qual(...)
	for _, n in ipairs({ ... }) do
		if minetest.registered_nodes[n] or minetest.registered_items[n] then
			return n
		end
	end
	return nil
end
