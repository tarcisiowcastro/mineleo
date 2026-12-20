-- Correnteza: toda agua corre e leva o que boia.
--
-- De onde vem a corrente:
-- * Agua escorrendo (blocos "flowing"): a agua desce do bloco mais cheio para
--   o mais vazio, entao a direcao sai do nivel de cada vizinho. Cachoeira
--   (agua caindo) puxa para baixo.
-- * Agua parada (fontes) tambem corre:
--   - num canal estreito (rio, canal cavado) a corrente segue o comprimento do
--     canal, rio abaixo onde a superficie desce em degrau, e puxa para o meio,
--     longe das margens;
--   - em agua aberta (mar, lagos, rio muito largo) ha uma deriva lenta, que
--     muda de lugar para lugar e devagar com o tempo.
--
-- O que a agua leva:
-- * itens soltos: agora boiam (pedra, terra, minerio e metal afundam e so
--   rolam na agua escorrendo);
-- * barcos e outros flutuantes: entidades com boat, barco, ship, canoa,
--   jangada, materassino (colchao do summer), hidroplane... no nome, mais as de
--   mineleo.correnteza_entidades. A lista sai no log ao iniciar
--   ("[correnteza] flutuantes");
-- * quem esta nadando (fora de barco ou montaria).
-- Bolhinhas na superficie, perto de cada jogador, mostram para onde a agua
-- corre. /correnteza diz a corrente onde voce esta.
--
-- Configuracoes (minetest.conf ou painel, aba Correnteza; valem na hora):
--   mineleo.correnteza = true             liga/desliga tudo
--   mineleo.correnteza_queda = 2          agua escorrendo, em blocos por segundo
--   mineleo.correnteza_rio = 1.2          rios
--   mineleo.correnteza_mar = 0.4          deriva do mar e dos lagos
--   mineleo.correnteza_jogadores = 1      forca em quem nada (0 = nao empurra)
--   mineleo.correnteza_espuma = true      bolhinhas mostrando a corrente
--   mineleo.itens_boiam = true            itens soltos boiam
--   mineleo.itens_pesados_afundam = true  pedra, terra, minerio e metal afundam
--   mineleo.correnteza_entidades =        nomes extras de entidades que boiam,
--                                         separados por virgula (vale ao reiniciar)

local get_node = minetest.get_node
local floor, sqrt, abs, min, max = math.floor, math.sqrt, math.abs, math.min, math.max
local RAIZ2 = sqrt(2)
local GRAVIDADE = tonumber(minetest.settings:get("movement_gravity")) or 9.81

correnteza = {}

---------------------------------------------------------------------------
-- Configuracao (relida a cada segundo)
---------------------------------------------------------------------------

local cfg = {}

local function ler_num(chave, padrao, minimo, maximo)
	local v = tonumber(minetest.settings:get(chave)) or padrao
	return max(minimo, min(maximo, v))
end

local function ler_bool(chave, padrao)
	local v = minetest.settings:get_bool(chave)
	if v == nil then return padrao end
	return v
end

local function ler_cfg()
	cfg.ligada = ler_bool("mineleo.correnteza", true)
	cfg.queda = ler_num("mineleo.correnteza_queda", 2, 0, 10)
	cfg.rio = ler_num("mineleo.correnteza_rio", 1.2, 0, 10)
	cfg.mar = ler_num("mineleo.correnteza_mar", 0.4, 0, 10)
	cfg.jogadores = ler_num("mineleo.correnteza_jogadores", 1, 0, 5)
	cfg.espuma = ler_bool("mineleo.correnteza_espuma", true)
	cfg.boiam = ler_bool("mineleo.itens_boiam", true)
	cfg.pesados = ler_bool("mineleo.itens_pesados_afundam", true)
end
ler_cfg()

-- Segundos desde que o servidor subiu (validade do cache).
local relogio = 0

---------------------------------------------------------------------------
-- Blocos
---------------------------------------------------------------------------

local agua_cache = {}

-- false, ou { fonte = bool, tipo = "rio" | "mar" }. Toda agua de qualquer
-- mod (mar, rio, variantes do agua_regional, aguas dos planetas); lava nao.
local function agua(nome)
	local a = agua_cache[nome]
	if a ~= nil then return a end
	a = false
	local def = minetest.registered_nodes[nome]
	if def and (def.liquidtype == "source" or def.liquidtype == "flowing")
			and minetest.get_item_group(nome, "lava") == 0 and not nome:find("lava")
			and (minetest.get_item_group(nome, "water") > 0 or nome:find("water") or nome:find("agua")) then
		local tipo = nome:find("river") and "rio" or "mar"
		local regional = rawget(_G, "agua_regional")
		local info = regional and regional.water_info and regional.water_info(nome)
		if info and info.kind then tipo = info.kind end
		a = { fonte = def.liquidtype == "source", tipo = tipo }
	end
	agua_cache[nome] = a
	return a
end

local solido_cache = {}

local function solido(nome)
	local s = solido_cache[nome]
	if s == nil then
		local def = minetest.registered_nodes[nome]
		s = not def or def.walkable ~= false
		solido_cache[nome] = s
	end
	return s
end

-- Quanta agua tem no bloco: fonte = 8, escorrendo = 1 a 8.
local function nivel(no, a)
	if a.fonte then return 8 end
	return no.param2 % 8 + 1
end

local function caindo(no, a)
	return not a.fonte and no.param2 % 16 >= 8
end

-- Altura (Y) da superficie da agua acima do bloco de agua p.
local function superficie(p, no, a)
	local y = p.y
	for _ = 1, 24 do
		local n = get_node({x = p.x, y = y + 1, z = p.z})
		local an = agua(n.name)
		if not an then break end
		y, no, a = y + 1, n, an
	end
	if a.fonte or caindo(no, a) then return y + 0.4 end
	return y - 0.5 + (no.param2 % 8 + 1) / 8
end

-- Bloco de agua em pos. Se ali nao for agua, olha `abaixo` blocos para baixo
-- (o que boia fica com o centro um pouco acima da agua).
local function agua_em(pos, abaixo)
	local p = vector.round(pos)
	local no = get_node(p)
	local a = agua(no.name)
	if not a and abaixo and abaixo > 0 then
		local p2 = vector.round({x = pos.x, y = pos.y - abaixo, z = pos.z})
		if p2.y ~= p.y then
			p, no = p2, get_node(p2)
			a = agua(no.name)
		end
	end
	if a then return p, no, a end
end

---------------------------------------------------------------------------
-- Agua escorrendo: direcao pelo nivel dos vizinhos
---------------------------------------------------------------------------

local V4 = { {1, 0}, {-1, 0}, {0, 1}, {0, -1} }

local function gradiente(p, no, a)
	local h = nivel(no, a)
	local fx, fz = 0, 0
	for i = 1, 4 do
		local d = V4[i]
		local n = get_node({x = p.x + d[1], y = p.y, z = p.z + d[2]})
		local an = agua(n.name)
		local hn
		if an then
			hn = nivel(n, an)
		elseif n.name == "air" then
			hn = 0
		end
		if hn then
			fx = fx + (h - hn) * d[1]
			fz = fz + (h - hn) * d[2]
		end
	end
	return fx, fz
end

---------------------------------------------------------------------------
-- Agua parada: deriva (agua aberta) e canais (rios)
---------------------------------------------------------------------------

local NP_U = {offset = 0, scale = 1, spread = {x = 300, y = 300, z = 300},
	seed = 73019, octaves = 2, persistence = 0.5, lacunarity = 2}
local NP_V = {offset = 0, scale = 1, spread = {x = 300, y = 300, z = 300},
	seed = 19077, octaves = 2, persistence = 0.5, lacunarity = 2}
local ruido_u, ruido_v

-- Direcao da deriva em (x, z) no instante t: vetor de tamanho 0.3 a 1 (ha
-- trechos mais calmos e outros mais fortes).
local function deriva(x, z, t)
	if not ruido_u then
		ruido_u = minetest.get_perlin(NP_U)
		ruido_v = minetest.get_perlin(NP_V)
	end
	local q = {x = x, y = t, z = z}
	local u, v = ruido_u:get_3d(q), ruido_v:get_3d(q)
	local m = sqrt(u * u + v * v)
	if m < 1e-6 then return 0.3, 0 end
	local forca = max(0.3, min(1, m * 1.5))
	return u / m * forca, v / m * forca
end

-- O desenho da deriva muda por inteiro em uns 20 minutos de jogo.
local function tempo_deriva()
	return (minetest.get_gametime() or 0) * 0.25
end

local ALCANCE = 16
local D8 = { {1, 0}, {1, 1}, {0, 1}, {-1, 1}, {-1, 0}, {-1, -1}, {0, -1}, {1, -1} }

-- Anda em linha reta pela agua a partir de p. Devolve quantos blocos de agua
-- achou e por que parou: "desce" (a agua segue um degrau abaixo: rio abaixo),
-- "sobe" (segue um degrau acima: rio acima), "margem" ou "aberto".
local function varrer(p, dx, dz)
	for k = 1, ALCANCE do
		local q = {x = p.x + dx * k, y = p.y, z = p.z + dz * k}
		local n = get_node(q)
		if not agua(n.name) then
			if n.name == "ignore" then return k - 1, "aberto" end
			if solido(n.name) then
				q.y = q.y + 1
				if agua(get_node(q).name) then return k - 1, "sobe" end
			else
				q.y = q.y - 1
				if agua(get_node(q).name) then return k - 1, "desce" end
			end
			return k - 1, "margem"
		end
	end
	return ALCANCE, "aberto"
end

-- Direcao (vetor ~unitario) e tipo da corrente na agua parada em p.
local function analisar(p, a)
	local dist, motivo = {}, {}
	for i = 1, 8 do
		dist[i], motivo[i] = varrer(p, D8[i][1], D8[i][2])
	end
	-- Comprimento da agua em cada um dos 4 eixos (as diagonais andam raiz de 2).
	local comp, eixo, maior = {}, 1, -1
	for i = 1, 4 do
		comp[i] = (dist[i] + dist[i + 4] + 1) * (i % 2 == 0 and RAIZ2 or 1)
		if comp[i] > maior then eixo, maior = i, comp[i] end
	end
	local perp = (eixo + 1) % 4 + 1
	local rio = a.tipo == "rio"

	if maior < 1.8 * comp[perp] then
		-- Agua aberta: deriva.
		local ux, uz = deriva(p.x, p.z, tempo_deriva())
		return ux, uz, rio and "lago" or "mar"
	end

	-- Canal: corre ao longo do eixo mais comprido.
	local passo = (eixo % 2 == 0) and RAIZ2 or 1
	local ex, ez = D8[eixo][1] / passo, D8[eixo][2] / passo
	local s = 0
	local m1, m2 = motivo[eixo], motivo[eixo + 4]
	if m1 == "desce" then s = s + 1 elseif m1 == "sobe" then s = s - 1 end
	if m2 == "desce" then s = s - 1 elseif m2 == "sobe" then s = s + 1 end
	if s == 0 then
		-- Rio plano: o sentido vem da deriva sem o tempo, que muda devagar de
		-- lugar para lugar; assim o rio nao inverte nem vai e volta.
		local dx, dz = deriva(p.x, p.z, 0)
		s = ex * dx + ez * dz
	end
	s = s >= 0 and 1 or -1
	-- Puxa para o meio: mais agua de um lado = o meio fica para la.
	local pp = (perp % 2 == 0) and RAIZ2 or 1
	local px, pz = D8[perp][1] / pp, D8[perp][2] / pp
	local desvio = (dist[perp] - dist[perp + 4]) / 2 * pp
	local centro = max(-0.6, min(0.6, desvio * 0.25))
	return ex * s + px * centro, ez * s + pz * centro, rio and "rio" or "canal"
end

-- A analise varre ate 16 blocos em 8 direcoes: guarda por 20 s, por
-- quadradinho de 2x2 blocos e altura.
local CACHE_VALIDADE = 20
local cache, cache_n = {}, 0

local function corrente_parada(p, a)
	local chave = floor(p.x / 2) .. ":" .. p.y .. ":" .. floor(p.z / 2)
	local e = cache[chave]
	if e and e.ate > relogio then return e.ux, e.uz, e.tipo end
	local ux, uz, tipo = analisar(p, a)
	if not e then
		cache_n = cache_n + 1
		if cache_n > 6000 then cache, cache_n = {}, 1 end
	end
	cache[chave] = {ux = ux, uz = uz, tipo = tipo, ate = relogio + CACHE_VALIDADE}
	return ux, uz, tipo
end

local function velocidade(tipo)
	if tipo == "rio" then return cfg.rio end
	if tipo == "canal" or tipo == "lago" then return max(cfg.mar, cfg.rio * 0.5) end
	return cfg.mar
end

-- Corrente (blocos por segundo) no bloco de agua p. Devolve vx, vy, vz e o
-- tipo: "queda", "escorrendo", "rio", "canal", "lago" ou "mar".
local function corrente(p, no, a)
	if caindo(no, a) then
		local b = get_node({x = p.x, y = p.y - 1, z = p.z})
		if agua(b.name) or not solido(b.name) then
			return 0, -1.5 * cfg.queda, 0, "queda"
		end
	end
	local fx, fz = gradiente(p, no, a)
	local m = sqrt(fx * fx + fz * fz)
	if m >= 0.5 then
		local v = cfg.queda * max(0.4, min(1, m / 2))
		return fx / m * v, 0, fz / m * v, "escorrendo"
	end
	local ux, uz, tipo = corrente_parada(p, a)
	local v = velocidade(tipo)
	return ux * v, 0, uz * v, tipo
end

-- Para outros mods: corrente em pos (nil se nao for agua).
function correnteza.em(pos)
	local p, no, a = agua_em(pos, 0)
	if not a then return nil end
	return corrente(p, no, a)
end

---------------------------------------------------------------------------
-- Itens soltos: boiam (ou afundam) e vao com a agua
---------------------------------------------------------------------------

-- Itens leves por grupo; pesados por palavra no nome (pick_steel, gold_lump...).
local LEVES = { "wood", "tree", "leaves", "flora", "flammable", "wool", "sapling",
	"seed", "choppy", "snappy", "leafdecay" }
local PESADOS = {}
for _, w in ipairs({ "ingot", "lump", "nugget", "ore", "mese", "diamond", "obsidian",
		"steel", "iron", "bronze", "copper", "tin", "gold", "silver", "mithril",
		"stone", "cobble", "brick", "anvil", "bucket" }) do
	PESADOS[w] = true
end
local afunda_cache = {}

local function afunda(nome)
	local s = afunda_cache[nome]
	if s ~= nil then return s end
	s = false
	local def = minetest.registered_items[nome]
	if def then
		local g = def.groups or {}
		local leve = false
		for _, grupo in ipairs(LEVES) do
			if (g[grupo] or 0) > 0 then leve = true break end
		end
		local curto = nome:match(":(.+)$") or nome
		for palavra in curto:gmatch("[^_]+") do
			if palavra == "ice" or palavra == "gelo" then leve = true end
		end
		if not leve then
			if def.type == "node" and ((g.cracky or 0) > 0 or (g.crumbly or 0) > 0) then
				s = true
			else
				for palavra in curto:gmatch("[^_]+") do
					if PESADOS[palavra] then s = true break end
				end
			end
		end
	end
	afunda_cache[nome] = s
	return s
end

-- Quao depressa o item pega a velocidade da agua (por segundo).
local ARRASTO = 1.5

local function nome_item(self)
	if self._corr_str ~= self.itemstring then
		self._corr_str = self.itemstring
		self._corr_nome = ItemStack(self.itemstring):get_name()
	end
	return self._corr_nome
end

-- Saiu da agua: devolve a gravidade normal do item.
local function soltar_item(self)
	if self._corr then
		self._corr, self._corr_v = nil, nil
		if self.physical_state ~= false then
			self.object:set_acceleration({x = 0, y = -GRAVIDADE, z = 0})
		end
	end
end

local function passo_item(self, dtime, moveresult)
	local obj = self.object
	local pos = obj:get_pos()
	if not pos then return end -- o item sumiu neste passo
	-- physical_state = false: o Luanti esta empurrando o item para fora de um
	-- bloco solido; nao mexe.
	if not cfg.ligada or self.physical_state == false or obj:get_attach() then
		return soltar_item(self)
	end
	local cb = self._collisionbox
	local meio = cb and cb[5] or 0.25
	local p, no, a = agua_em(pos, meio)
	if not a then return soltar_item(self) end
	self._corr = true

	self._corr_t = (self._corr_t or 0) - dtime
	local cv = self._corr_v
	if not cv or self._corr_t <= 0 then
		self._corr_t = 0.3
		local vx, vy, vz, tipo = corrente(p, no, a)
		cv = {x = vx, y = vy, z = vz, tipo = tipo}
		self._corr_v = cv
	end

	local boia = cfg.boiam and not (cfg.pesados and afunda(nome_item(self)))
	local escorre = cv.tipo == "queda" or cv.tipo == "escorrendo"
	local cx, cz = cv.x, cv.z
	local vel = obj:get_velocity()
	local ay
	if cv.tipo == "queda" then
		ay = (cv.y - vel.y) * 3
	elseif boia then
		-- Mola ate a superficie, com freio: sobe, balanca um pouco e fica.
		local alvo = superficie(p, no, a) - 0.1
		ay = max(-GRAVIDADE, min(12, (alvo - pos.y) * 12 - vel.y * 3))
	else
		-- Afunda devagar (a agua freia); no fundo da agua parada fica quieto.
		ay = -4 - vel.y * 2
		if not escorre then cx, cz = 0, 0 end
	end
	obj:set_acceleration({x = (cx - vel.x) * ARRASTO, y = ay, z = (cz - vel.z) * ARRASTO})

	-- Encostado no fundo, o Luanti zera a velocidade do item a cada passo; na
	-- agua escorrendo ele rola junto (o pesado, mais devagar).
	if escorre and moveresult and moveresult.touching_ground then
		local k = boia and 1 or 0.5
		obj:set_velocity({x = cx * k, y = 0, z = cz * k})
	end
end

local function envolver_item()
	local def = minetest.registered_entities["__builtin:item"]
	if not def or def._correnteza then return end
	local original = def.on_step
	def.on_step = function(self, dtime, moveresult, ...)
		if original then original(self, dtime, moveresult, ...) end
		passo_item(self, dtime, moveresult)
	end
	def._correnteza = true
end

---------------------------------------------------------------------------
-- Barcos e outros flutuantes: a agua arrasta de leve, sem atravessar margem
---------------------------------------------------------------------------

-- Pedacos do nome (minusculo) que marcam uma entidade que boia.
-- (So vale com o centro na agua ou ate 1 bloco acima dela: dirigivel e nave
-- passando alto nao sao afetados.)
local PADROES = { "boat", "barco", "ship", "navio", "canoe", "canoa", "jangada", "kayak",
	"caiaque", "materassino", "mattress", "hidroplane", "hidroaviao" }
-- Pecas de um veiculo (assento, roda, motor, bloco de colisao do navio...):
-- quem leva e o veiculo; a peca segue ele. As do plutoniumships nao ficam
-- presas (o navio as reposiciona), entao empurrar a peca desmontaria o navio.
local PECAS = { "part", "visual", "anchor", "seat", "pointer", "wheel", "engine",
	"stick", "floater" }

local function livre(x, y, z)
	local n = get_node(vector.round({x = x, y = y - 0.4, z = z}))
	if n.name == "ignore" or solido(n.name) then return false end
	n = get_node(vector.round({x = x, y = y + 0.3, z = z}))
	return n.name ~= "ignore" and not solido(n.name)
end

local function raio_horizontal(obj)
	local cb = obj:get_properties().collisionbox
	if not cb then return 0.5 end
	return max(0.2, abs(cb[1]), abs(cb[3]), abs(cb[4]), abs(cb[6]))
end

local function derivar(self, dtime)
	local obj = self.object
	local pos = obj:get_pos()
	if not pos or obj:get_attach() then return end
	local p, no, a = agua_em(pos, 1.0)
	if not a then
		self._corr_v = nil
		return
	end
	self._corr_t = (self._corr_t or 0) - dtime
	local cv = self._corr_v
	if not cv or self._corr_t <= 0 then
		self._corr_t = 0.3
		local vx, _, vz, tipo = corrente(p, no, a)
		cv = {x = vx, z = vz, tipo = tipo}
		self._corr_v = cv
	end
	if cv.tipo == "queda" then return end
	local dx, dz = cv.x * dtime, cv.z * dtime
	if dx == 0 and dz == 0 then return end
	self._corr_r = self._corr_r or raio_horizontal(obj)
	local r = self._corr_r
	-- Cada eixo separado: encostou na margem de um lado, ainda escorrega
	-- ao longo dela.
	local nx, nz = pos.x, pos.z
	if dx ~= 0 and livre(pos.x + dx + (dx > 0 and r or -r), pos.y, pos.z) then
		nx = pos.x + dx
	end
	if dz ~= 0 and livre(nx, pos.y, pos.z + dz + (dz > 0 and r or -r)) then
		nz = pos.z + dz
	end
	if nx ~= pos.x or nz ~= pos.z then
		obj:move_to({x = nx, y = pos.y, z = nz}, true)
	end
end

local function envolver_flutuante(nome)
	local def = minetest.registered_entities[nome]
	if not def or def._correnteza then return false end
	local original = def.on_step
	def.on_step = function(self, dtime, ...)
		if original then original(self, dtime, ...) end
		if cfg.ligada then derivar(self, dtime) end
	end
	def._correnteza = true
	return true
end

minetest.register_on_mods_loaded(function()
	envolver_item()
	local extras = {}
	for nome in (minetest.settings:get("mineleo.correnteza_entidades") or ""):gmatch("[^,%s]+") do
		extras[nome] = true
	end
	local lista = {}
	for nome in pairs(minetest.registered_entities) do
		local leva = extras[nome] or false
		if not leva and nome ~= "__builtin:item" then
			local baixo = nome:lower()
			for _, padrao in ipairs(PADROES) do
				if baixo:find(padrao, 1, true) then
					leva = true
					break
				end
			end
			local proprio = baixo:match(":(.+)$") or baixo
			for _, peca in ipairs(PECAS) do
				if leva and proprio:find(peca, 1, true) then
					leva = false
					break
				end
			end
		end
		if leva and envolver_flutuante(nome) then lista[#lista + 1] = nome end
	end
	table.sort(lista)
	minetest.log("action", "[correnteza] flutuantes levados pela agua: "
		.. (#lista > 0 and table.concat(lista, ", ") or "nenhum"))
end)

---------------------------------------------------------------------------
-- Quem nada e empurrado (sem vencer o nado: da para nadar contra)
---------------------------------------------------------------------------

-- Empurrao maximo, em blocos/s por segundo (multiplicado pela forca).
local EMPURRAO_MAX = 2
local jogadores = {}

local function empurrar(player, dtime)
	if player:get_attach() then return end
	local pos = player:get_pos()
	-- Corpo ou pes na agua.
	local p, no, a = agua_em({x = pos.x, y = pos.y + 0.8, z = pos.z}, 0.7)
	if not a then return end
	local nome = player:get_player_name()
	local st = jogadores[nome]
	if not st then
		st = {t = 0}
		jogadores[nome] = st
	end
	st.t = st.t - dtime
	if not st.v or st.t <= 0 then
		st.t = 0.3
		local vx, vy, vz = corrente(p, no, a)
		st.v = {x = vx, y = vy, z = vz}
	end
	local f = cfg.jogadores
	local cx, cy, cz = st.v.x * f, st.v.y * f, st.v.z * f
	local vel = player:get_velocity()
	local limite = EMPURRAO_MAX * f * dtime
	local ax, ay, az = 0, 0, 0
	local m = sqrt(cx * cx + cz * cz)
	if m > 0.05 then
		-- So completa o que falta na direcao da corrente: o resto do
		-- movimento e do jogador.
		local ux, uz = cx / m, cz / m
		local falta = m - (vel.x * ux + vel.z * uz)
		if falta > 0 then
			local dv = min(falta * 0.3, limite)
			ax, az = ux * dv, uz * dv
		end
	end
	if cy < 0 and vel.y > cy then
		ay = -min((vel.y - cy) * 0.3, limite)
	end
	if ax ~= 0 or ay ~= 0 or az ~= 0 then
		player:add_velocity({x = ax, y = ay, z = az})
	end
end

---------------------------------------------------------------------------
-- Bolhinhas na superficie mostram a corrente (so para quem esta perto)
---------------------------------------------------------------------------

local function espuma(player)
	local pos = player:get_pos()
	local nome = player:get_player_name()
	local bx, by, bz = floor(pos.x + 0.5), floor(pos.y + 0.5), floor(pos.z + 0.5)
	for _ = 1, 3 do
		local x, z = bx + math.random(-8, 8), bz + math.random(-8, 8)
		local acima = get_node({x = x, y = by + 5, z = z}).name
		for y = by + 4, by - 6, -1 do
			local q = {x = x, y = y, z = z}
			local no = get_node(q)
			local a = agua(no.name)
			if a then
				if acima == "air" then
					local vx, vy, vz = corrente(q, no, a)
					if vy == 0 and vx * vx + vz * vz > 0.01 then
						minetest.add_particle({
							pos = {x = x + math.random() - 0.5, y = superficie(q, no, a) + 0.03,
								z = z + math.random() - 0.5},
							velocity = {x = vx, y = 0, z = vz},
							expirationtime = 2.5,
							size = 1 + math.random() * 1.5,
							collisiondetection = false,
							vertical = false,
							texture = "bubble.png",
							playername = nome,
						})
					end
				end
				break
			end
			acima = no.name
		end
	end
end

---------------------------------------------------------------------------
-- Passo do servidor
---------------------------------------------------------------------------

local t_cfg, t_espuma = 0, 0

minetest.register_globalstep(function(dtime)
	relogio = relogio + dtime
	t_cfg = t_cfg + dtime
	if t_cfg >= 1 then
		t_cfg = 0
		ler_cfg()
	end
	if not cfg.ligada then return end
	t_espuma = t_espuma + dtime
	local bolhas = cfg.espuma and t_espuma >= 0.4
	if bolhas then t_espuma = 0 end
	local nadam = cfg.jogadores > 0
	if not (nadam or bolhas) then return end
	for _, player in ipairs(minetest.get_connected_players()) do
		if nadam then empurrar(player, dtime) end
		if bolhas then espuma(player) end
	end
end)

minetest.register_on_leaveplayer(function(player)
	jogadores[player:get_player_name()] = nil
end)

---------------------------------------------------------------------------
-- /correnteza
---------------------------------------------------------------------------

local RUMOS = { "Leste", "Nordeste", "Norte", "Noroeste", "Oeste", "Sudoeste", "Sul", "Sudeste" }
local TIPOS = {
	queda = "cachoeira", escorrendo = "água escorrendo", rio = "rio",
	canal = "canal", lago = "lago ou rio largo", mar = "mar ou lago",
}

local function rumo(vx, vz)
	return RUMOS[floor(math.atan2(vz, vx) / (math.pi / 4) + 0.5) % 8 + 1]
end

minetest.register_chatcommand("correnteza", {
	description = "Mostra para onde a água corre onde você está (ou logo abaixo).",
	func = function(name)
		local player = minetest.get_player_by_name(name)
		if not player then return false, "Jogador não encontrado." end
		if not cfg.ligada then
			return true, "A correnteza está desligada (painel, aba Correnteza)."
		end
		local base = vector.round(player:get_pos())
		local p, no, a
		for dy = 1, -4, -1 do
			local q = {x = base.x, y = base.y + dy, z = base.z}
			local n = get_node(q)
			if agua(n.name) then
				p, no, a = q, n, agua(n.name)
				break
			end
		end
		if not a then
			return false, "Nenhuma água aqui. Entre na água ou fique logo acima dela."
		end
		local vx, vy, vz, tipo = corrente(p, no, a)
		local rotulo = TIPOS[tipo] or tipo
		if tipo == "queda" then
			return true, ("Correnteza aqui (%s): %.1f blocos/s para baixo."):format(rotulo, -vy)
		end
		local v = sqrt(vx * vx + vz * vz)
		if v < 0.05 then
			return true, ("Água quase parada aqui (%s)."):format(rotulo)
		end
		return true, ("Correnteza aqui (%s): %.1f blocos/s para o %s."):format(rotulo, v, rumo(vx, vz))
	end,
})
