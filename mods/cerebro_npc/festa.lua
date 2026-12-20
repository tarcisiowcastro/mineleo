-- Festas na vila: os moradores vao para a praca, dancam, falam animados,
-- e sobem fogos de artificio. Acontecem sozinhas de vez em quando (quando
-- tem jogador perto) ou quando um jogador pede a um morador.

local MUNDO = cerebro.dados.mundo
local DURACAO = 240          -- segundos
local INTERVALO_PEDIDO = 1200 -- entre festas pedidas na mesma vila

local festas = {}   -- vila_id -> { ate, centro, atracao }
local ultima = {}   -- vila_id -> quando comecou a ultima

function cerebro.festa_em(self)
	local m = self.cerebro
	local f = m and festas[m.vila_id or ""]
	if f and os.time() < f.ate then
		return f.centro
	end
	return nil
end

local CORES = { "#FF4040", "#FFD700", "#40FF70", "#40C0FF", "#FF60E0", "#FFFFFF" }

local function fogos(centro)
	local cor = CORES[math.random(#CORES)]
	local alto = { x = centro.x + math.random(-6, 6), y = centro.y + math.random(14, 22),
		z = centro.z + math.random(-6, 6) }
	minetest.add_particlespawner({
		amount = 60, time = 0.3,
		minpos = alto, maxpos = alto,
		minvel = { x = -6, y = -6, z = -6 }, maxvel = { x = 6, y = 6, z = 6 },
		minacc = { x = 0, y = -3, z = 0 }, maxacc = { x = 0, y = -3, z = 0 },
		minexptime = 1, maxexptime = 2, minsize = 2, maxsize = 4,
		glow = 14,
		texture = "default_cloud.png^[colorize:" .. cor .. ":255",
	})
end

local function soltar_fogos(vila_id)
	local f = festas[vila_id]
	if not f or os.time() >= f.ate then
		return
	end
	if not cerebro.e_noite() and math.random() < 0.5 then
		-- de dia solta menos
		minetest.after(6, soltar_fogos, vila_id)
		return
	end
	fogos(f.centro)
	minetest.after(math.random(2, 5), soltar_fogos, vila_id)
end

local function anunciar(centro, texto)
	for _, player in ipairs(minetest.get_connected_players()) do
		if vector.distance(player:get_pos(), centro) < 160 then
			minetest.chat_send_player(player:get_player_name(), minetest.colorize("#FFB6F0", texto))
		end
	end
end

local function comecar(vila_id, vila_nome, centro, quem)
	local atracao = cerebro.sortear(MUNDO.festa_atracoes) or "dança na praça"
	festas[vila_id] = { ate = os.time() + DURACAO, centro = centro, atracao = atracao }
	ultima[vila_id] = os.time()
	anunciar(centro, ("🎉 FESTA em %s! Atração: %s. Venha para a praça (%d %d %d)!")
		:format(vila_nome, atracao, centro.x, centro.y, centro.z))
	cerebro.noticia(vila_id, "festa", { vila = vila_nome, jogador = quem })
	soltar_fogos(vila_id)
end

-- Para outros mods (Natal, Ano Novo, item de fogos).
cerebro.fogos = fogos
function cerebro.festa_na_vila(vila, quem, atracao)
	if festas[vila.id] and os.time() < festas[vila.id].ate then
		return false
	end
	comecar(vila.id, vila.nome, vila.centro, quem)
	if atracao then
		festas[vila.id].atracao = atracao
	end
	return true
end

function cerebro.comecar_festa(self, jogador)
	local m = self.cerebro
	if not m or not m.vila_id then
		return false
	end
	if os.time() - (ultima[m.vila_id] or 0) < INTERVALO_PEDIDO then
		return false
	end
	comecar(m.vila_id, m.vila_nome, m.vila_centro or m.home, jogador)
	return true
end

-- Festas sozinhas: a cada 30-50 minutos, numa vila com jogador perto.
local function festa_sozinha()
	local players = minetest.get_connected_players()
	if #players > 0 and math.random() < 0.6 then
		local p = players[math.random(#players)]
		local v = cerebro.vila_de(p:get_pos())
		if not v.sem_vila and #cerebro.moradores_perto(p:get_pos(), 120) >= 2
				and os.time() - (ultima[v.id] or 0) > INTERVALO_PEDIDO then
			comecar(v.id, v.nome, v.centro, p:get_player_name())
		end
	end
	minetest.after(math.random(1800, 3000), festa_sozinha)
end
minetest.after(1200, festa_sozinha)

minetest.register_chatcommand("festa", {
	description = "Começa uma festa na vila mais perto (uma a cada 20 minutos por vila)",
	func = function(name)
		local player = minetest.get_player_by_name(name)
		if not player then
			return false, "Só dentro do jogo."
		end
		local v = cerebro.vila_de(player:get_pos())
		if v.sem_vila then
			return false, "Não tem vila aqui perto para fazer festa."
		end
		local falta = INTERVALO_PEDIDO - (os.time() - (ultima[v.id] or 0))
		if falta > 0 then
			return false, ("A vila ainda está descansando da última festa. Volte em %d minutos.")
				:format(math.ceil(falta / 60))
		end
		comecar(v.id, v.nome, v.centro, name)
		return true
	end,
})
