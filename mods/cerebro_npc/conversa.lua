-- Conversa: entende o que o jogador escreve e responde.
--
-- Entender: a frase vira minusculas sem acento; cada intencao soma o peso
-- das expressoes que aparecem como palavras inteiras. Ganha a maior soma.
-- Responder: escolhe uma fala da intencao conforme o humor, preenche as
-- variaveis (nome, profissao, o que esta fazendo, lembrancas...) e da um
-- toque da personalidade (bordao, jeito de comecar/terminar a frase).

local F = cerebro.dados.sociais
local INT = cerebro.dados.intencoes
local MUNDO = cerebro.dados.mundo

-- Prepara as expressoes ja normalizadas.
local expressoes = {}
for intencao, lista in pairs(INT) do
	if type(lista) == "table" then
		for _, par in ipairs(lista) do
			if type(par) == "table" and type(par[1]) == "string" then
				local e = cerebro.normalizar(par[1])
				if e ~= "  " then
					expressoes[#expressoes + 1] = { e = e, i = intencao, p = tonumber(par[2]) or 1 }
				end
			end
		end
	end
end

-- Ganchos para outros mods (ex: Natal). Cada funcao devolve texto ou nil.
cerebro.ganchos = { saudacao = {}, ambiente = {}, missao_concluida = {} }

-- Todos os ganchos rodam (alguns so dao moedas); vale o primeiro texto.
function cerebro.gancho_texto(tipo, ...)
	local texto
	for _, f in ipairs(cerebro.ganchos[tipo] or {}) do
		local ok, t = pcall(f, ...)
		if not ok then
			minetest.log("error", "[cerebro_npc] gancho " .. tipo .. ": " .. tostring(t))
		elseif not texto and type(t) == "string" and t ~= "" then
			texto = t
		end
	end
	return texto
end

-- Outros mods acrescentam intencoes: lista de { "expressao", peso } e a funcao.
local TRATAR_EXTRA = {}
function cerebro.registrar_intencao(nome, lista, funcao)
	for _, par in ipairs(lista or {}) do
		expressoes[#expressoes + 1] = { e = cerebro.normalizar(par[1]), i = nome, p = par[2] or 1 }
	end
	TRATAR_EXTRA[nome] = funcao
end

function cerebro.entender(texto)
	local s = cerebro.normalizar(texto)
	local soma = {}
	for _, x in ipairs(expressoes) do
		if s:find(x.e, 1, true) then
			soma[x.i] = (soma[x.i] or 0) + x.p
		end
	end
	local melhor, mv = nil, 0
	for i, v in pairs(soma) do
		if v > mv then
			melhor, mv = i, v
		end
	end
	return melhor, mv
end

----------------------------------------------------------------------
-- Montar a fala
----------------------------------------------------------------------
local function fala_de(intencao, humor)
	local por_humor = F[intencao]
	if type(por_humor) ~= "table" then
		return nil
	end
	return cerebro.sortear(por_humor[humor]) or cerebro.sortear(por_humor.normal)
		or cerebro.sortear(por_humor.feliz)
end

local function outro_morador(self)
	local pos = self.object:get_pos()
	local outros = cerebro.moradores_perto(pos, 120, self)
	local o = outros[math.random(math.max(1, #outros))]
	if o and o.cerebro then
		return o.cerebro.nome, o.cerebro.feminino
	end
	return nil, false
end

local function minuscula(s)
	if type(s) ~= "string" then
		return s
	end
	return (s:gsub("^%u", string.lower))
end

function cerebro.variaveis(self, jogador)
	local m = self.cerebro
	local l = m.lembrancas[jogador]
	local outro, outro_f = outro_morador(self)
	return {
		jogador = jogador, nome = m.nome, vila = m.vila_nome,
		profissao = cerebro.nome_profissao(m), acao = minuscula(m.acao_texto),
		gosto = m.gosto, medo = m.medo, sonho = m.sonho,
		outro = outro, hora = cerebro.hora_texto(),
		lembranca = l and cerebro.sortear(l) or nil,
		_f = { outro = outro_f, nome = m.feminino },
	}
end

local function estilizar(self, texto)
	local m = self.cerebro
	local r = math.random()
	if r < 0.2 then
		local t = cerebro.traco_por_id(cerebro.sortear(m.tracos) or "")
		local pre = t and t.estilo and cerebro.sortear(t.estilo.prefixos)
		if pre then
			texto = pre .. " " .. texto
		end
	elseif r < 0.32 then
		local t = cerebro.traco_por_id(cerebro.sortear(m.tracos) or "")
		local suf = t and t.estilo and cerebro.sortear(t.estilo.sufixos)
		if suf then
			texto = texto .. " " .. suf
		end
	elseif r < 0.4 and m.bordao then
		texto = m.bordao .. " " .. texto
	end
	return texto
end

local function dizer(self, jogador, intencao, vars, estilo)
	local humor = cerebro.humor(self)
	local f = fala_de(intencao, humor)
	if not f then
		return nil
	end
	local t = cerebro.preencher(f, vars or cerebro.variaveis(self, jogador))
	if estilo ~= false then
		t = estilizar(self, t)
	end
	return t
end

----------------------------------------------------------------------
-- Responder a uma intencao. Devolve o texto dito (para o menu mostrar).
----------------------------------------------------------------------
local cooldown_amizade = {}

local function ganhar_amizade(self, jogador, n, motivo)
	local k = self.inventory_name .. "|" .. jogador .. "|" .. motivo
	if os.time() - (cooldown_amizade[k] or 0) < 120 then
		return
	end
	cooldown_amizade[k] = os.time()
	cerebro.mudar_amizade(self, jogador, n)
end

local TRATAR = {}

function TRATAR.saudacao(self, jogador)
	local m = self.cerebro
	local am = cerebro.amizade(m, jogador)
	m.cumprimentou[jogador] = os.time()
	local intencao = "saudacao"
	if not m.conhece then m.conhece = {} end
	if not m.conhece[jogador] then
		m.conhece[jogador] = true
		cerebro.lembrar(m, jogador, "a gente se conheceu " .. cerebro.hora_texto())
		intencao = "saudacao_primeira_vez"
	elseif am >= 40 then
		intencao = "saudacao_amigo"
	end
	ganhar_amizade(self, jogador, 2, "oi")
	if intencao ~= "saudacao_primeira_vez" then
		local extra = cerebro.gancho_texto("saudacao", self, jogador)
		if extra then
			return extra
		end
	end
	return dizer(self, jogador, intencao)
end

function TRATAR.historia(self, jogador)
	ganhar_amizade(self, jogador, 1, "hist")
	return cerebro.preencher(cerebro.sortear(MUNDO.historias) or "", cerebro.variaveis(self, jogador))
end

function TRATAR.elogio(self, jogador)
	local m = self.cerebro
	m.animo = math.min(100, m.animo + 10)
	ganhar_amizade(self, jogador, 5, "elogio")
	cerebro.lembrar(m, jogador, "você me fez um elogio tão bonito")
	return dizer(self, jogador, "elogio_recebido")
end

function TRATAR.agradecimento(self, jogador)
	ganhar_amizade(self, jogador, 2, "obg")
	return dizer(self, jogador, "agradecimento_recebido")
end

function TRATAR.xingamento(self, jogador)
	local m = self.cerebro
	m.animo = math.max(0, m.animo - 12)
	cerebro.mudar_amizade(self, jogador, -5)
	return dizer(self, jogador, "xingamento_recebido", nil, false)
end

function TRATAR.seguir(self, jogador)
	local m = self.cerebro
	local corajoso = false
	for _, t in ipairs(m.tracos or {}) do
		if t == "corajoso" or t == "curioso" or t == "aventureiro" then
			corajoso = true
		end
	end
	if cerebro.amizade(m, jogador) >= 10 or corajoso then
		m.seguindo = jogador
		m.seguir_ate = os.time() + 900
		return dizer(self, jogador, "seguir_sim")
	end
	return (dizer(self, jogador, "seguir_nao") or "Hoje não dá...") ..
		" (Fique mais amigo de mim primeiro!)"
end

function TRATAR.parar_seguir(self, jogador)
	local m = self.cerebro
	if m.seguindo == jogador then
		m.seguindo = nil
	end
	return dizer(self, jogador, "parar_seguir")
end

function TRATAR.dica(self, jogador)
	local m = self.cerebro
	local p = cerebro.profissao_por_id(m.prof)
	if p and p.dica and math.random() < 0.5 then
		return cerebro.sortear(p.dica)
	end
	return cerebro.sortear(MUNDO.dicas) or "Explore com cuidado!"
end

function TRATAR.sobre_outro(self, jogador)
	local vars = cerebro.variaveis(self, jogador)
	if not vars.outro then
		return "Por aqui é tão calmo que nem fofoca tem!"
	end
	local S = cerebro.dados.situacao
	if math.random() < 0.5 and S.fofocas then
		return cerebro.preencher(cerebro.sortear(S.fofocas), vars)
	end
	return dizer(self, jogador, "sobre_outro", vars)
end

function TRATAR.presente(self, jogador)
	local player = minetest.get_player_by_name(jogador)
	if not player then
		return nil
	end
	local stack = player:get_wielded_item()
	if stack:is_empty() then
		return "Presente? Cadê? Segure o presente na mão e me dê de novo! Hehe."
	end
	local nome_item = (minetest.registered_items[stack:get_name()] or {}).description or stack:get_name()
	nome_item = nome_item:match("^[^\n]*")
	stack:take_item(1)
	player:set_wielded_item(stack)
	local m = self.cerebro
	m.animo = math.min(100, m.animo + 15)
	ganhar_amizade(self, jogador, 8, "presente")
	cerebro.lembrar(m, jogador, "você me deu " .. nome_item .. " de presente")
	return dizer(self, jogador, "presente_recebido")
end

function TRATAR.jornal(self, jogador)
	local m = self.cerebro
	local ns = cerebro.noticias(m.vila_id, 3)
	if #ns == 0 then
		return "Novidade? Por aqui tudo calmo... mas pode usar /jornal pra ver o jornal da vila!"
	end
	local partes = {}
	for _, n in ipairs(ns) do
		partes[#partes + 1] = n.txt
	end
	return "Olha as novidades: " .. table.concat(partes, " | ")
end

function TRATAR.festa(self, jogador)
	if cerebro.festa_em and cerebro.festa_em(self) then
		return dizer(self, jogador, "festa") or "Tá tendo festa agora! Vem pra praça!"
	end
	if cerebro.comecar_festa then
		local ok = cerebro.comecar_festa(self, jogador)
		if ok then
			return "Festa? Que ideia boa! Vou chamar todo mundo pra praça!"
		end
	end
	return dizer(self, jogador, "festa") or "Daqui a pouco tem festa de novo, aguenta aí!"
end

-- Missoes: delegam para missoes.lua
function TRATAR.missao(self, jogador)
	return cerebro.missao_oferecer and cerebro.missao_oferecer(self, jogador)
end
function TRATAR.missao_entregar(self, jogador)
	return cerebro.missao_entregar and cerebro.missao_entregar(self, jogador)
end
function TRATAR.recado(self, jogador)
	return cerebro.missao_recado and cerebro.missao_recado(self, jogador)
		or dizer(self, jogador, "nao_entendi")
end
function TRATAR.sim(self, jogador)
	return cerebro.missao_responder and cerebro.missao_responder(self, jogador, true)
end
function TRATAR.nao(self, jogador)
	return cerebro.missao_responder and cerebro.missao_responder(self, jogador, false)
end

-- Intencoes cujo nome da fala e diferente
local APELIDO = { gosto = "gosto", medo = "medo", sonho = "sonho", conselho = "conselho" }

function cerebro.responder(self, jogador, intencao, nao_falar)
	if not self.cerebro or not self.object:get_pos() then
		return nil
	end
	local t
	local f = TRATAR[intencao] or TRATAR_EXTRA[intencao]
	if f then
		t = f(self, jogador)
	end
	if not t then
		t = dizer(self, jogador, APELIDO[intencao] or intencao)
	end
	if not t then
		t = dizer(self, jogador, "nao_entendi") or "Hã? Não entendi..."
	end
	self.cerebro.ultimo_jogador = jogador
	if not nao_falar then
		cerebro.falar(self, t, nil, 14)
	end
	return t
end

----------------------------------------------------------------------
-- Chat: "Ze, conta uma historia" ou falar perto de um morador.
----------------------------------------------------------------------
local function achar_morador(player, texto)
	local pos = player:get_pos()
	local s = cerebro.normalizar(texto)
	local perto = cerebro.moradores_perto(pos, 32)
	-- chamado pelo nome
	for _, ent in ipairs(perto) do
		local n = cerebro.normalizar(ent.cerebro.nome)
		if s:find(n, 1, true) then
			return ent, true
		end
	end
	-- o mais perto, se estiver bem perto
	local melhor, md
	for _, ent in ipairs(perto) do
		local d = vector.distance(ent.object:get_pos(), pos)
		if d <= 7 and (not md or d < md) then
			melhor, md = ent, d
		end
	end
	return melhor, false
end

minetest.register_on_chat_message(function(jogador, texto)
	if texto:sub(1, 1) == "/" then
		return false
	end
	local player = minetest.get_player_by_name(jogador)
	if not player then
		return false
	end
	local ent, pelo_nome = achar_morador(player, texto)
	if not ent then
		return false
	end
	local intencao, forca = cerebro.entender(texto)
	-- Sem chamar pelo nome, so responde se entendeu bem (para nao se meter
	-- na conversa da familia). "sim"/"nao" soltos so valem se o morador
	-- acabou de fazer uma pergunta para esse jogador.
	if not pelo_nome then
		if not intencao or forca < 3 then
			return false
		end
		if (intencao == "sim" or intencao == "nao")
				and not (cerebro.missao_tem_oferta and cerebro.missao_tem_oferta(ent, jogador)) then
			return false
		end
	end
	if not intencao or forca < 2 then
		intencao = "nao_entendi"
	end
	-- missao de recado: falar com o destinatario entrega o recado
	if cerebro.missao_recado_pendente and cerebro.missao_recado_pendente(ent, jogador) then
		intencao = "recado"
	end
	minetest.after(0.8 + math.random() * 1.2, function()
		if ent.object and ent.object:get_pos() then
			cerebro.responder(ent, jogador, intencao)
		end
	end)
	return false -- a mensagem continua aparecendo para todos
end)
