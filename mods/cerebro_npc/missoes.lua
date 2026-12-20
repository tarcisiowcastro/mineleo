-- Missoes que os moradores pedem: construir/enfeitar perto da casa deles,
-- levar recado a outro morador, ou explorar um tipo de lugar e voltar.
-- Uma missao por jogador de cada vez. /missao mostra a atual.

local D = cerebro.dados.missoes
local ofertas = {}   -- jogador -> { npc = id, m = missao } (aguardando sim/nao)

local function chave(j) return "missao:" .. j end
local function atual(j) return cerebro.ler(chave(j), nil) end
local function salvar(j, ms) cerebro.gravar(chave(j), ms) end

local function modelo(ms)
	for _, x in ipairs(D[ms.tipo] or {}) do
		if x.id == ms.id then
			return x
		end
	end
	return nil
end

local function vars_de(ms, jogador)
	return { jogador = jogador, nome = ms.npc_nome, outro = ms.outro_nome,
		vila = ms.vila_nome, qtd = ms.qtd, raio = ms.raio,
		_f = { nome = ms.npc_f, outro = ms.outro_f } }
end

function cerebro.missao_tem_oferta(ent, jogador)
	local of = ofertas[jogador]
	return of ~= nil and of.npc == ent.inventory_name
end

----------------------------------------------------------------------
-- Construir: conta blocos perto da casa do morador
----------------------------------------------------------------------
local function contar(ms)
	local h = ms.home
	local r = ms.raio or 10
	local p1 = { x = h.x - r, y = h.y - 4, z = h.z - r }
	local p2 = { x = h.x + r, y = h.y + 12, z = h.z + r }
	local ok, achados = pcall(minetest.find_nodes_in_area, p1, p2, ms.blocos)
	if not ok or not achados then
		return 0
	end
	return #achados
end

----------------------------------------------------------------------
-- Gerar uma missao
----------------------------------------------------------------------
local function gerar(self, jogador)
	local m = self.cerebro
	local pos = self.object:get_pos()
	local outros = cerebro.moradores_perto(pos, 150, self)
	local sacola = {}
	local function por(tipo, peso)
		if type(D[tipo]) == "table" and #D[tipo] > 0 then
			for _ = 1, peso do sacola[#sacola + 1] = tipo end
		end
	end
	por("construir", 5)
	por("explorar", 3)
	if #outros > 0 then por("recado", 3) end
	local tipo = cerebro.sortear(sacola)
	if not tipo then
		return nil
	end
	local x = cerebro.sortear(D[tipo])
	local ms = {
		tipo = tipo, id = x.id, npc = self.inventory_name, npc_nome = m.nome, npc_f = m.feminino,
		home = vector.new(m.home or pos), vila_id = m.vila_id, vila_nome = m.vila_nome,
		t = os.time(),
	}
	if tipo == "construir" then
		local q = x.qtd or { 4, 8 }
		ms.qtd = math.random(q[1] or 4, q[2] or q[1] or 8)
		ms.raio = cerebro.limitar(tonumber(x.raio) or 10, 4, 16)
		ms.blocos = x.blocos or { "group:flower" }
	elseif tipo == "recado" then
		local o = outros[math.random(#outros)]
		ms.outro = o.inventory_name
		ms.outro_nome = o.cerebro.nome
		ms.outro_f = o.cerebro.feminino
	elseif tipo == "explorar" then
		ms.alvo = x.alvo
	end
	return ms
end

function cerebro.missao_oferecer(self, jogador)
	local ms = atual(jogador)
	if ms then
		if ms.npc == self.inventory_name then
			local x = modelo(ms)
			return cerebro.preencher((x and x.lembrete) or "Ainda conto com você para aquela tarefa!",
				vars_de(ms, jogador)) .. " (Quando terminar, me diga: terminei!)"
		end
		return "Você já está ajudando " .. ms.npc_nome .. ". Termine aquela primeiro! (/missao mostra qual é)"
	end
	local nova = gerar(self, jogador)
	if not nova then
		return "Agora não preciso de nada, mas obrigado por perguntar!"
	end
	ofertas[jogador] = { npc = self.inventory_name, m = nova }
	local x = modelo(nova)
	return cerebro.preencher(x and x.pedido or "", vars_de(nova, jogador)) .. " Topa? (sim ou não)"
end

function cerebro.missao_responder(self, jogador, sim)
	local of = ofertas[jogador]
	if not of or of.npc ~= self.inventory_name then
		return nil
	end
	ofertas[jogador] = nil
	if not sim then
		return "Tudo bem, fica pra outra hora!"
	end
	local ms = of.m
	if ms.tipo == "construir" then
		ms.base = contar(ms)
	end
	salvar(jogador, ms)
	local fim = {
		construir = "Oba! Vou esperar aqui. Quando terminar, volte e me diga: terminei!",
		recado = "Obrigado! " .. tostring(ms.outro_nome) .. " mora aqui pertinho. Depois volte aqui!",
		explorar = "Que aventura! Vá com cuidado e volte pra me contar!",
	}
	return fim[ms.tipo]
end

----------------------------------------------------------------------
-- Recompensa e conquistas
----------------------------------------------------------------------
local awards = rawget(_G, "awards")
local CONQUISTAS = {
	{ n = 1, id = "cerebro_npc:vizinho", titulo = "Bom vizinho", desc = "Completou 1 missão de morador." },
	{ n = 5, id = "cerebro_npc:amigo_vila", titulo = "Amigo da vila", desc = "Completou 5 missões de moradores." },
	{ n = 15, id = "cerebro_npc:heroi", titulo = "Herói da vila", desc = "Completou 15 missões de moradores." },
	{ n = 40, id = "cerebro_npc:lenda", titulo = "Lenda das vilas", desc = "Completou 40 missões de moradores." },
}
if awards and awards.register_award then
	for _, c in ipairs(CONQUISTAS) do
		pcall(awards.register_award, c.id, {
			title = c.titulo, description = c.desc, icon = "default_paper.png",
		})
	end
end

local TITULO = {
	construir = "deixou a vila mais bonita",
	recado = "levou um recado importante",
	explorar = "voltou de uma grande aventura",
}

local function concluir(self, jogador, ms)
	local x = modelo(ms) or {}
	local player = minetest.get_player_by_name(jogador)
	salvar(jogador, nil)
	local ganhou = player and cerebro.dar_itens(player, x.recompensa) or {}
	cerebro.mudar_amizade(self, jogador, tonumber(x.amizade) or 10)
	cerebro.lembrar(self.cerebro, jogador, "você me ajudou quando eu precisei")
	cerebro.noticia(ms.vila_id or "geral", "missao_concluida", {
		jogador = jogador, nome = ms.npc_nome, vila = ms.vila_nome, missao = TITULO[ms.tipo],
	})
	local rep = cerebro.storage:get_int("rep:" .. jogador) + 1
	cerebro.storage:set_int("rep:" .. jogador, rep)
	for _, c in ipairs(CONQUISTAS) do
		if rep == c.n then
			minetest.chat_send_player(jogador, minetest.colorize("#7CFC00",
				"★ Conquista: " .. c.titulo .. "! (" .. c.desc .. ")"))
			if awards and awards.unlock then
				pcall(awards.unlock, jogador, c.id)
			end
		end
	end
	local bonus = cerebro.gancho_texto("missao_concluida", self, jogador, ms)
	local txt = x.concluida
	if not txt or txt == "" then
		txt = "Missão cumprida! Muito obrigado, {jogador}!"
	end
	txt = cerebro.preencher(txt, vars_de(ms, jogador))
	if #ganhou > 0 then
		txt = txt .. " (Você ganhou: " .. table.concat(ganhou, ", ") .. ")"
	end
	if bonus then
		txt = txt .. " " .. bonus
	end
	return txt
end

function cerebro.missao_entregar(self, jogador)
	local ms = atual(jogador)
	if not ms then
		return "Missão? Você ainda não pegou nenhuma comigo. Quer uma? É só pedir!"
	end
	if ms.npc ~= self.inventory_name then
		return "Essa missão é de " .. ms.npc_nome .. ", não minha! Vá falar com " ..
			(ms.npc_f and "ela" or "ele") .. "."
	end
	local x = modelo(ms) or {}
	if ms.tipo == "construir" then
		local feito = contar(ms) - (ms.base or 0)
		if feito >= ms.qtd then
			return concluir(self, jogador, ms)
		end
		return cerebro.preencher(x.lembrete or "Ainda falta um pouco!", vars_de(ms, jogador)) ..
			(" (Faltam %d, até %d blocos da minha casa.)"):format(ms.qtd - feito, ms.raio)
	end
	if ms.feito then
		return concluir(self, jogador, ms)
	end
	if ms.tipo == "recado" then
		return "Você ainda não falou com " .. ms.outro_nome .. "! Mora aqui perto, vai lá."
	end
	return cerebro.preencher(x.lembrete or "Você ainda não foi lá! Estou esperando a história.",
		vars_de(ms, jogador))
end

----------------------------------------------------------------------
-- Recado: falar com o destinatario
----------------------------------------------------------------------
function cerebro.missao_recado_pendente(ent, jogador)
	local ms = atual(jogador)
	return ms and ms.tipo == "recado" and not ms.feito and ms.outro == ent.inventory_name
end

function cerebro.missao_recado(self, jogador)
	local ms = atual(jogador)
	if not (ms and ms.tipo == "recado" and not ms.feito and ms.outro == self.inventory_name) then
		return nil
	end
	ms.feito = true
	salvar(jogador, ms)
	local x = modelo(ms) or {}
	local v = vars_de(ms, jogador)
	minetest.chat_send_player(jogador, minetest.colorize("#9AD0FF",
		"Você entrega o recado: \"" .. cerebro.preencher(x.mensagem or "", v) .. "\""))
	minetest.chat_send_player(jogador, minetest.colorize("#7CFC00",
		"✔ Recado entregue! Volte e fale com " .. ms.npc_nome .. "."))
	cerebro.mudar_amizade(self, jogador, 4)
	return cerebro.preencher(x.resposta or "Obrigado pelo recado!", v)
end

----------------------------------------------------------------------
-- Explorar: confere onde o jogador esta
----------------------------------------------------------------------
local function chegou(player, ms)
	local pos = player:get_pos()
	local alvo = ms.alvo
	if alvo == "montanha" then
		return pos.y > 40
	elseif alvo == "caverna" then
		return pos.y < -20
	elseif alvo == "longe" then
		return vector.distance(pos, ms.home) > 300
	end
	local p = vector.round(pos)
	local pes = minetest.get_node(p).name
	local chao = minetest.get_node({ x = p.x, y = p.y - 1, z = p.z }).name
	if alvo == "agua" then
		return minetest.get_item_group(pes, "water") > 0 or minetest.get_item_group(chao, "water") > 0
	elseif alvo == "neve" then
		return chao:find("snow") ~= nil or pes:find("snow") ~= nil
			or minetest.get_item_group(chao, "snowy") > 0
	elseif alvo == "deserto" then
		return chao:find("desert_sand") ~= nil or chao:find("desert_stone") ~= nil
	elseif alvo == "floresta" then
		local arv = minetest.find_nodes_in_area(vector.subtract(p, 5), vector.add(p, 5), { "group:tree" })
		return #arv >= 10
	end
	return false
end

local relogio = 0
minetest.register_globalstep(function(dtime)
	relogio = relogio + dtime
	if relogio < 3 then
		return
	end
	relogio = 0
	for _, player in ipairs(minetest.get_connected_players()) do
		local j = player:get_player_name()
		local ms = atual(j)
		if ms and ms.tipo == "explorar" and not ms.feito and chegou(player, ms) then
			ms.feito = true
			salvar(j, ms)
			minetest.chat_send_player(j, minetest.colorize("#7CFC00",
				"✔ Você chegou! Volte e conte para " .. ms.npc_nome .. " (diga: terminei)."))
		end
	end
end)

----------------------------------------------------------------------
-- /missao
----------------------------------------------------------------------
minetest.register_chatcommand("missao", {
	params = "[desistir]",
	description = "Mostra sua missão atual (ou desiste dela)",
	func = function(jogador, param)
		local ms = atual(jogador)
		if not ms then
			return true, "Você não tem missão. Fale com um morador e peça uma!"
		end
		if param == "desistir" then
			salvar(jogador, nil)
			return true, "Você desistiu da missão de " .. ms.npc_nome .. "."
		end
		local x = modelo(ms) or {}
		local txt = cerebro.preencher(x.pedido or "", vars_de(ms, jogador))
		local estado = ms.feito and " — PRONTA! Volte e fale com " .. ms.npc_nome .. "." or ""
		if ms.tipo == "construir" then
			local feito = contar(ms) - (ms.base or 0)
			estado = (" — %d de %d"):format(math.max(0, feito), ms.qtd)
		end
		local h = ms.home
		return true, ("Missão de %s (%s, perto de %d %d %d): %s%s"):format(ms.npc_nome,
			ms.vila_nome or "vila", h.x, h.y, h.z, txt, estado)
	end,
})

minetest.register_on_leaveplayer(function(player)
	ofertas[player:get_player_name()] = nil
end)
