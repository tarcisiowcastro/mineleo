-- A mente de cada morador: identidade, vontades, escolha de acoes e rotina.
--
-- Escolha por utilidade: a cada ciclo cada acao recebe uma nota de 0 a 100
-- (vontades + hora + perigo + quem esta por perto), multiplicada pelos pesos
-- da personalidade e da profissao, com um pouco de acaso. Ganha a maior.

local P = cerebro.dados.pers
local S = cerebro.dados.situacao
local ANIM = working_villages.animation_frames

local ACOES = { "dormir", "comer", "trabalhar", "passear", "conversar_npc",
	"cumprimentar_jogador", "abrigar", "contemplar", "festejar", "descansar" }

local PRESENTES = { "default:apple 3", "farming:bread 2", "flowers:rose 1",
	"default:blueberries 4", "flowers:tulip 1", "default:torch 4" }

----------------------------------------------------------------------
-- Identidade
----------------------------------------------------------------------
local function profissao_por_id(id)
	for _, p in ipairs(P.profissoes or {}) do
		if p.id == id then
			return p
		end
	end
	return nil
end
cerebro.profissao_por_id = profissao_por_id

local function traco_por_id(id)
	for _, t in ipairs(P.tracos or {}) do
		if t.id == id then
			return t
		end
	end
	return nil
end
cerebro.traco_por_id = traco_por_id

local function sortear_tracos()
	local lista = P.tracos or {}
	if #lista == 0 then
		return {}
	end
	local a = lista[math.random(#lista)]
	for _ = 1, 20 do
		local b = lista[math.random(#lista)]
		if b.id ~= a.id and b.id ~= a.oposto and a.id ~= b.oposto then
			return { a.id, b.id }
		end
	end
	return { a.id }
end

local function nome_do_rotulo(self)
	local attr = self.object:get_nametag_attributes()
	local txt = (attr and attr.text) or self.nametag or ""
	txt = txt:match("^[^\n(]*") or ""
	txt = txt:gsub("%s+$", "")
	local ultimo = txt:match("(%S+)$")
	if ultimo and #ultimo >= 2 then
		return ultimo
	end
	return nil
end

-- A vila (mg_villages) da um titulo ao morador, ex "Ferreiro Joaquim".
-- Se o titulo bate com uma profissao, ela e usada.
local function profissao_do_rotulo(self)
	local attr = self.object:get_nametag_attributes()
	local txt = cerebro.normalizar((attr and attr.text) or "")
	for _, p in ipairs(P.profissoes or {}) do
		for _, n in ipairs({ p.nome, p.nome_f }) do
			if n and txt:find(cerebro.normalizar(n), 1, true) then
				return p
			end
		end
	end
	return nil
end

-- Toda vila precisa destes (loja, professor, mapas do tesouro, historias,
-- peixe): os primeiros moradores sem titulo de uma vila ficam com eles.
local ESSENCIAIS = { "mercador", "professor", "explorador", "contador_de_historias", "pescador" }

local function profissao_da_vila(self)
	local home = self:get_job_data("home") or (self.object and self.object:get_pos())
	if not home then
		return nil
	end
	local k = "profs:" .. cerebro.vila_de(home).id
	local tem = cerebro.ler(k, {})
	local escolhida = profissao_do_rotulo(self)
	if not escolhida then
		for _, id in ipairs(ESSENCIAIS) do
			if not tem[id] and profissao_por_id(id) then
				escolhida = profissao_por_id(id)
				break
			end
		end
	end
	escolhida = escolhida or cerebro.sortear(P.profissoes or {})
	if escolhida then
		tem[escolhida.id] = (tem[escolhida.id] or 0) + 1
		cerebro.gravar(k, tem)
	end
	return escolhida
end

local function criar_mente(self)
	local feminino = (self.name or ""):find("female") ~= nil
	local nomes = P.nomes and (feminino and P.nomes.feminino or P.nomes.masculino) or {}
	local ok, prof = pcall(profissao_da_vila, self)
	prof = (ok and prof) or profissao_do_rotulo(self) or cerebro.sortear(P.profissoes or {})
		or { id = "morador", nome = "Morador" }
	local m = {
		v = 1,
		feminino = feminino,
		nome = nome_do_rotulo(self) or cerebro.sortear(nomes) or "Morador",
		prof = prof.id,
		tracos = sortear_tracos(),
		gosto = cerebro.sortear(P.gostos),
		medo = cerebro.sortear(P.medos),
		sonho = cerebro.sortear(P.sonhos),
		mania = cerebro.sortear(P.manias),
		bordao = cerebro.sortear(P.bordoes),
		fome = math.random(10, 40), sono = math.random(0, 30),
		social = math.random(20, 60), animo = math.random(45, 75),
		amizade = {}, lembrancas = {}, cumprimentou = {}, presente_em = {},
		t = os.time(),
	}
	return m
end

function cerebro.nome_profissao(m)
	local p = profissao_por_id(m.prof)
	if not p then
		return "morador"
	end
	return (m.feminino and p.nome_f or p.nome) or "morador"
end

local function atualizar_rotulo(self)
	local m = self.cerebro
	self.nametag = m.nome .. " (" .. cerebro.nome_profissao(m) .. ")"
	if not self.cerebro_balao then
		self.object:set_nametag_attributes({ text = self.nametag, color = "#FFFFFF" })
	end
end

function cerebro.mente_de(self)
	local m = self:get_job_data("mente")
	if type(m) ~= "table" or m.v ~= 1 then
		m = criar_mente(self)
		self:set_job_data("mente", m)
	end
	self.cerebro = m
	return m
end

----------------------------------------------------------------------
-- Humor e memoria
----------------------------------------------------------------------
function cerebro.humor(self)
	local m = self.cerebro
	if self.cerebro_perigo then
		return "assustado"
	end
	if m.sono > 75 then
		return "cansado"
	end
	if m.animo < 30 then
		return "triste"
	end
	if m.animo > 65 then
		return "feliz"
	end
	return "normal"
end

function cerebro.amizade(m, jogador)
	return m.amizade[jogador] or 0
end

function cerebro.mudar_amizade(self, jogador, delta)
	local m = self.cerebro
	local antes = m.amizade[jogador] or 0
	local depois = cerebro.limitar(antes + delta, -50, 100)
	m.amizade[jogador] = depois
	-- virou grande amigo: comemora e sai no jornal
	if antes < 60 and depois >= 60 then
		local v = cerebro.vila_de(self.object:get_pos() or m.home or { x = 0, y = 0, z = 0 })
		cerebro.noticia(v.id, "amizade", { jogador = jogador, nome = m.nome, vila = v.nome })
		minetest.after(2, function()
			if self.object and self.object:get_pos() and cerebro.responder then
				cerebro.responder(self, jogador, "amizade_subiu")
			end
		end)
	end
	return depois
end

function cerebro.lembrar(m, jogador, texto)
	local l = m.lembrancas[jogador] or {}
	table.insert(l, 1, texto)
	while #l > 6 do
		table.remove(l)
	end
	m.lembrancas[jogador] = l
end

----------------------------------------------------------------------
-- Falar (chat para quem esta perto + balao em cima da cabeca)
----------------------------------------------------------------------
local function cortar(txt, n)
	if #txt <= n then
		return txt
	end
	-- corta sem quebrar letra acentuada (bytes de continuacao 128-191)
	local i = n
	while i > 1 and txt:byte(i + 1) and txt:byte(i + 1) >= 128 and txt:byte(i + 1) < 192 do
		i = i - 1
	end
	return txt:sub(1, i) .. "..."
end

function cerebro.falar(self, texto, para, raio)
	if type(texto) ~= "string" or texto == "" or not self.cerebro then
		return
	end
	local pos = self.object:get_pos()
	if not pos then
		return
	end
	local m = self.cerebro
	local linha = minetest.colorize("#FFD27F", "<" .. m.nome .. "> ") .. texto
	if para then
		minetest.chat_send_player(para, linha)
	else
		for _, player in ipairs(minetest.get_connected_players()) do
			if vector.distance(player:get_pos(), pos) <= (raio or 12) then
				minetest.chat_send_player(player:get_player_name(), linha)
			end
		end
	end
	-- balao
	local ate = os.time() + 7
	self.cerebro_balao = ate
	self.object:set_nametag_attributes({
		text = m.nome .. "\n\"" .. cortar(texto, 70) .. "\"",
		color = "#FFF4C2",
	})
	minetest.after(7.2, function()
		if self.object and self.object:get_pos() and self.cerebro_balao == ate then
			self.cerebro_balao = nil
			self.object:set_nametag_attributes({ text = self.nametag or m.nome, color = "#FFFFFF" })
		end
	end)
end

local function pensar(self, acao, texto)
	local m = self.cerebro
	texto = texto or cerebro.sortear(S.pensamentos and S.pensamentos[acao]) or acao
	m.acao = acao
	m.acao_texto = texto
	self:set_displayed_action(texto)
	self:set_state_info(texto)
end

----------------------------------------------------------------------
-- Percepcao
----------------------------------------------------------------------
local function e_monstro(obj)
	local e = obj:get_luaentity()
	if not e or not e.name then
		return false
	end
	if e.tamed or e.owner and e.owner ~= "" then
		return false
	end
	return e.type == "monster" or e.name:find("^mobs_monster:") ~= nil
		or e.name:find("^dmobs:") ~= nil
end

local function perceber(self)
	local pos = self.object:get_pos()
	local r = { jogadores = {}, perigo = nil, agua = nil }
	for _, obj in ipairs(minetest.get_objects_inside_radius(pos, 16)) do
		if obj:is_player() then
			r.jogadores[#r.jogadores + 1] = obj
		elseif e_monstro(obj) then
			r.perigo = obj
		end
	end
	self.cerebro_perigo = r.perigo ~= nil
	return r
end

----------------------------------------------------------------------
-- Vontades
----------------------------------------------------------------------
local function atualizar_vontades(self)
	local m = self.cerebro
	local agora = os.time()
	local dt = cerebro.limitar(agora - (m.t or agora), 0, 600)
	m.t = agora
	m.fome = cerebro.limitar(m.fome + dt / 30, 0, 100)
	m.sono = cerebro.limitar(m.sono + dt / (cerebro.e_noite() and 12 or 40), 0, 100)
	m.social = cerebro.limitar(m.social + dt / 20, 0, 100)
	-- o animo volta devagar para o meio
	m.animo = m.animo + (55 - m.animo) * math.min(1, dt / 600)
	if m.fome > 80 then
		m.animo = m.animo - dt / 60
	end
	m.animo = cerebro.limitar(m.animo, 0, 100)
end

local function peso_personalidade(m, acao)
	local w = 1
	for _, id in ipairs(m.tracos or {}) do
		local t = traco_por_id(id)
		if t and t.pesos and t.pesos[acao] then
			w = w * t.pesos[acao]
		end
	end
	local p = profissao_por_id(m.prof)
	if p and p.pesos and p.pesos[acao] then
		w = w * p.pesos[acao]
	end
	return w
end

local function jogador_para_cumprimentar(self, perc)
	local m = self.cerebro
	local agora = os.time()
	for _, p in ipairs(perc.jogadores) do
		local n = p:get_player_name()
		if agora - (m.cumprimentou[n] or 0) > 300 then
			return p
		end
	end
	return nil
end

local function notas(self, perc)
	local m = self.cerebro
	local noite = cerebro.e_noite()
	local per = cerebro.periodo()
	local n = {}
	n.dormir = noite and (75 + m.sono * 0.2) or (m.sono > 85 and 55 or 0)
	n.comer = m.fome * 0.9 + ((per == "manha" or per == "entardecer") and m.fome > 30 and 15 or 0)
	n.trabalhar = noite and 0 or (55 - m.sono * 0.2)
	n.passear = noite and 5 or (25 + m.animo * 0.15)
	n.conversar_npc = 0
	if not noite and #cerebro.moradores_perto(self.object:get_pos(), 16, self) > 0 then
		n.conversar_npc = m.social * 0.75
	end
	n.cumprimentar_jogador = 0
	if jogador_para_cumprimentar(self, perc) then
		n.cumprimentar_jogador = 72
	end
	n.abrigar = perc.perigo and 95 or 0
	n.contemplar = (per == "entardecer") and 40 or 15
	n.festejar = (cerebro.festa_em and cerebro.festa_em(self)) and 88 or 0
	n.descansar = noite and 0 or (m.sono * 0.55)
	for acao, v in pairs(n) do
		n[acao] = v * peso_personalidade(m, acao) + math.random(0, 10)
		if acao == m.ultima and (m.repeticoes or 0) >= 2 then
			n[acao] = n[acao] * 0.6
		end
	end
	return n
end

local function escolher(self, perc)
	local n = notas(self, perc)
	local melhor, mv = "passear", -1
	for _, acao in ipairs(ACOES) do
		if (n[acao] or 0) > mv then
			melhor, mv = acao, n[acao]
		end
	end
	local m = self.cerebro
	if m.ultima == melhor then
		m.repeticoes = (m.repeticoes or 0) + 1
	else
		m.repeticoes = 0
	end
	m.ultima = melhor
	return melhor
end

----------------------------------------------------------------------
-- Acoes (rodam dentro da corrotina; podem esperar)
----------------------------------------------------------------------
local function perto_de(base, r)
	return { x = base.x + math.random(-r, r), y = base.y, z = base.z + math.random(-r, r) }
end

-- (go_to nao pode ficar dentro de pcall: ele espera passos da corrotina)
local function ir(self, alvo)
	if alvo then
		self:go_to(alvo)
	end
end

local function olhar_para(self, pos)
	local me = self.object:get_pos()
	if me and pos then
		self:set_yaw_by_direction(vector.subtract(pos, me))
	end
end

local EXECUTAR = {}

function EXECUTAR.dormir(self, m)
	pensar(self, "dormir")
	if m.home and vector.distance(self.object:get_pos(), m.home) > 3 then
		cerebro.falar(self, cerebro.sortear(S.reacoes and S.reacoes.anoitecer))
		ir(self, m.home)
	end
	self:set_animation(ANIM.LAY)
	for _ = 1, 6 do
		self:delay(50)
		m.sono = math.max(0, m.sono - 6)
		if self.cerebro_perigo or not cerebro.e_noite() and m.sono < 20 then
			break
		end
	end
	self:set_animation(ANIM.STAND)
	if not cerebro.e_noite() then
		cerebro.falar(self, cerebro.sortear(S.reacoes and S.reacoes.acordou))
	end
end

function EXECUTAR.comer(self, m)
	pensar(self, "comer")
	if m.home then
		ir(self, perto_de(m.home, 2))
	end
	self:set_animation(ANIM.SIT)
	self:delay(70)
	m.fome = math.max(0, m.fome - 55)
	m.animo = math.min(100, m.animo + 6)
	self:set_animation(ANIM.STAND)
end

local function posto_de_trabalho(self, m)
	if not m.posto then
		local base = m.home or self.object:get_pos()
		m.posto = perto_de(base, 9)
	end
	return m.posto
end

-- Jardineiros e fazendeiros plantam flores de vez em quando (so cria, nunca tira).
local FLORES = { "flowers:rose", "flowers:tulip", "flowers:dandelion_yellow",
	"flowers:geranium", "flowers:viola" }
local function plantar_flor(self, m)
	if (m.prof ~= "jardineiro" and m.prof ~= "fazendeiro") then
		return
	end
	if os.time() - (m.plantou or 0) < 900 then
		return
	end
	local pos = vector.round(self.object:get_pos())
	local alvos = minetest.find_nodes_in_area_under_air(vector.subtract(pos, 3),
		vector.add(pos, 3), { "default:dirt_with_grass" })
	if #alvos == 0 then
		return
	end
	local chao = alvos[math.random(#alvos)]
	local cima = { x = chao.x, y = chao.y + 1, z = chao.z }
	local flor = FLORES[math.random(#FLORES)]
	if minetest.registered_nodes[flor] and cerebro.pode_colocar(cima) then
		minetest.set_node(cima, { name = flor })
		m.plantou = os.time()
	end
end

function EXECUTAR.trabalhar(self, m)
	local p = profissao_por_id(m.prof)
	pensar(self, "trabalhar", p and cerebro.sortear(p.trabalhando))
	ir(self, posto_de_trabalho(self, m))
	self:set_animation(ANIM.MINE)
	self:delay(math.random(80, 160))
	self:set_animation(ANIM.STAND)
	plantar_flor(self, m)
	m.sono = math.min(100, m.sono + 4)
	m.fome = math.min(100, m.fome + 4)
	m.animo = math.min(100, m.animo + 3)
	-- as vezes muda de lugar de trabalho
	if math.random() < 0.25 then
		m.posto = nil
	end
end

function EXECUTAR.passear(self, m)
	pensar(self, "passear")
	local base = m.home or self.object:get_pos()
	if m.vila_centro and math.random() < 0.4 then
		base = m.vila_centro
	end
	ir(self, perto_de(base, 12))
	self:delay(math.random(20, 60))
	m.animo = math.min(100, m.animo + 2)
end

function EXECUTAR.descansar(self, m)
	pensar(self, "descansar")
	self:set_animation(ANIM.SIT)
	self:delay(math.random(80, 140))
	m.sono = math.max(0, m.sono - 15)
	self:set_animation(ANIM.STAND)
end

function EXECUTAR.contemplar(self, m)
	pensar(self, "contemplar")
	local pos = vector.round(self.object:get_pos())
	local agua = minetest.find_node_near(pos, 20, { "group:water" })
	if agua then
		ir(self, agua)
		olhar_para(self, agua)
		self:delay(40)
		cerebro.falar(self, cerebro.sortear(S.ambiente and S.ambiente.lago), nil, 10)
	else
		self:delay(40)
		cerebro.falar(self, cerebro.sortear(S.ambiente and S.ambiente[cerebro.periodo()]), nil, 10)
	end
	self:delay(60)
	m.animo = math.min(100, m.animo + 8)
end

function EXECUTAR.abrigar(self, m)
	pensar(self, "abrigar")
	cerebro.falar(self, cerebro.sortear(S.ambiente and S.ambiente.monstro_perto), nil, 16)
	if m.home then
		ir(self, m.home)
	end
	self:delay(60)
	if not self.cerebro_perigo then
		cerebro.falar(self, cerebro.sortear(S.ambiente and S.ambiente.depois_do_susto), nil, 12)
		local v = cerebro.vila_de(self.object:get_pos())
		if math.random() < 0.3 then
			cerebro.noticia(v.id, "monstro", { vila = v.nome, nome = m.nome })
		end
	end
end

function EXECUTAR.conversar_npc(self, m)
	local pos = self.object:get_pos()
	local outros = cerebro.moradores_perto(pos, 16, self)
	local par
	for _, o in ipairs(outros) do
		if not o.cerebro_ouvindo and not o.cerebro_conversando then
			par = o
			break
		end
	end
	if not par then
		m.social = math.max(0, m.social - 10)
		return
	end
	local conv = cerebro.sortear(S.conversas)
	if type(conv) ~= "table" then
		return
	end
	pensar(self, "conversar_npc")
	local dur = 6 + #conv * 4
	par.cerebro_ouvindo = { ate = os.time() + dur + 10, com = self }
	self.cerebro_conversando = true
	ir(self, perto_de(par.object:get_pos() or pos, 1))
	local vars = { a = m.nome, b = par.cerebro.nome, vila = m.vila_nome,
		_f = { a = m.feminino, b = par.cerebro.feminino } }
	for i, fala in ipairs(conv) do
		local quem = (i % 2 == 1) and self or par
		if not (quem.object and quem.object:get_pos()) then
			break
		end
		olhar_para(self, par.object:get_pos())
		cerebro.falar(quem, cerebro.preencher(fala, vars), nil, 10)
		self:delay(40)
	end
	self.cerebro_conversando = nil
	par.cerebro_ouvindo = nil
	m.social = math.max(0, m.social - 60)
	m.animo = math.min(100, m.animo + 8)
	if par.cerebro then
		par.cerebro.social = math.max(0, par.cerebro.social - 50)
	end
	if math.random() < 0.15 then
		cerebro.noticia(m.vila_id or "geral", "conversa",
			{ nome = m.nome, outro = par.cerebro.nome, vila = m.vila_nome,
				_f = { nome = m.feminino, outro = par.cerebro.feminino } })
	end
end

function EXECUTAR.cumprimentar_jogador(self, m, perc)
	local alvo = jogador_para_cumprimentar(self, perc)
	if not alvo then
		return
	end
	local nome = alvo:get_player_name()
	m.cumprimentou[nome] = os.time()
	pensar(self, "cumprimentar_jogador")
	local p = alvo:get_pos()
	if p and vector.distance(p, self.object:get_pos()) > 4 then
		ir(self, p)
	end
	if alvo:get_pos() then
		olhar_para(self, alvo:get_pos())
		if cerebro.responder then
			cerebro.responder(self, nome, "saudacao")
		end
		-- grandes amigos ganham presentinho uma vez por dia
		if cerebro.amizade(m, nome) >= 60 and os.time() - (m.presente_em[nome] or 0) > 86400 then
			m.presente_em[nome] = os.time()
			local dados = cerebro.dar_itens(alvo, { cerebro.sortear(PRESENTES) })
			if #dados > 0 then
				cerebro.falar(self, "Trouxe uma coisinha pra você: " .. dados[1] .. "!", nome)
			end
		end
	end
	self:delay(30)
end

function EXECUTAR.festejar(self, m)
	pensar(self, "festejar")
	local centro = cerebro.festa_em and cerebro.festa_em(self)
	if centro then
		ir(self, perto_de(centro, 5))
	end
	for _ = 1, 4 do
		self:set_animation(ANIM.WALK_MINE)
		self:jump()
		self:delay(15)
	end
	self:set_animation(ANIM.STAND)
	if math.random() < 0.5 then
		cerebro.falar(self, cerebro.sortear(cerebro.dados.mundo.festa_falas), nil, 14)
	end
	m.animo = math.min(100, m.animo + 10)
	m.social = math.max(0, m.social - 15)
end

-- Seguir um jogador que pediu.
local function seguir(self, m)
	local alvo = minetest.get_player_by_name(m.seguindo)
	if not alvo or os.time() > (m.seguir_ate or 0) then
		m.seguindo = nil
		return
	end
	local p = alvo:get_pos()
	local me = self.object:get_pos()
	if vector.distance(p, me) > 80 then
		m.seguindo = nil
		return
	end
	pensar(self, "seguir", "seguindo " .. m.seguindo)
	if vector.distance(p, me) > 3.5 then
		self:go_to(p)
	else
		self:set_animation(ANIM.STAND)
		olhar_para(self, p)
		self:delay(10)
	end
end

-- Fala sozinho quando um jogador passa perto.
local function comentar(self, m, perc)
	local agora = os.time()
	if agora - (m.comentou or 0) < 90 or #perc.jogadores == 0 or math.random() > 0.3 then
		return
	end
	m.comentou = agora
	local sit = cerebro.periodo()
	if perc.perigo then
		sit = "monstro_perto"
	elseif m.fome > 75 then
		sit = "fome"
	elseif m.sono > 75 then
		sit = "cansaco"
	elseif cerebro.festa_em and cerebro.festa_em(self) then
		sit = "festa"
	end
	local vars = { nome = m.nome, vila = m.vila_nome, gosto = m.gosto,
		profissao = cerebro.nome_profissao(m),
		jogador = perc.jogadores[1]:get_player_name() }
	local extra = cerebro.gancho_texto and cerebro.gancho_texto("ambiente", self, sit, vars)
	cerebro.falar(self, extra or
		cerebro.preencher(cerebro.sortear(S.ambiente and S.ambiente[sit]), vars), nil, 10)
end

----------------------------------------------------------------------
-- O ciclo de vida (substitui a rotina simples do village_populate)
----------------------------------------------------------------------
local function preparar(self)
	local m = cerebro.mente_de(self)
	local home = self:get_job_data("home") or self.object:get_pos()
	self:set_job_data("home", home)
	m.home = vector.new(home)
	local v = cerebro.vila_de(m.home)
	m.vila_id, m.vila_nome, m.vila_centro = v.id, v.nome, v.centro
	atualizar_rotulo(self)
	cerebro.registrar(self)
	if not m.anunciado then
		m.anunciado = true
		if math.random() < 0.3 then
			cerebro.noticia(v.id, "novo_morador", { nome = m.nome, vila = v.nome })
		end
	end
	return m
end

function cerebro.vida(self)
	local m = preparar(self)
	while true do
		local ok, perc = pcall(perceber, self)
		if not ok then
			perc = { jogadores = {} }
		end
		pcall(atualizar_vontades, self)
		if self.cerebro_ouvindo and os.time() < self.cerebro_ouvindo.ate then
			-- outro morador esta conversando comigo: fico parado olhando
			local com = self.cerebro_ouvindo.com
			if com and com.object and com.object:get_pos() then
				olhar_para(self, com.object:get_pos())
			end
			self:set_animation(ANIM.STAND)
			self:delay(10)
		elseif m.seguindo then
			seguir(self, m)
		else
			self.cerebro_ouvindo = nil
			pcall(comentar, self, m, perc)
			local ok2, acao = pcall(escolher, self, perc)
			if not ok2 then
				acao = "passear"
			end
			EXECUTAR[acao](self, m, perc)
			self:delay(5)
		end
	end
end

-- Troca a rotina dos moradores pela vida nova.
local job = working_villages.registered_jobs["village_populate:resident"]
if job then
	job.jobfunc = cerebro.vida
	job.description = "morador da vila"
	job.long_description = "Tem vida própria: trabalha, conversa, come, dorme, faz amigos e dá missões."
else
	minetest.log("error", "[cerebro_npc] rotina village_populate:resident nao encontrada")
end
