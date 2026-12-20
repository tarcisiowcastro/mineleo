-- Menu de conversa: clicar com o botao direito num morador (ou tocar e
-- segurar no celular) abre um menu com botoes grandes. Assim da para
-- conversar sem digitar, o que e bom para criancas e para o celular.

local abertos = {}   -- jogador -> { ent = entidade, texto = ultima resposta }

local HUMOR_TXT = { feliz = "feliz", normal = "tranquilo", cansado = "cansado",
	triste = "tristinho", assustado = "assustado" }

local BOTOES = {
	{ "oi", "Oi!", "saudacao" },
	{ "comovai", "Como vai?", "como_vai" },
	{ "quem", "Quem é você?", "quem_e_voce" },
	{ "faz", "O que está fazendo?", "o_que_faz" },
	{ "historia", "Conte uma história", "historia" },
	{ "piada", "Conte uma piada", "piada" },
	{ "dica", "Me dê uma dica", "dica" },
	{ "fofoca", "Novidades de alguém?", "sobre_outro" },
	{ "gosto", "Do que você gosta?", "gosto" },
	{ "sonho", "Qual seu sonho?", "sonho" },
	{ "elogio", "Você é legal!", "elogio" },
	{ "presente", "Dar o item da mão", "presente" },
	{ "missao", "Tem missão pra mim?", "missao" },
	{ "terminei", "Terminei a missão!", "missao_entregar" },
	{ "seguir", "Vem comigo!", "seguir" },
	{ "parar", "Pode ficar aqui", "parar_seguir" },
	{ "festa", "Vamos fazer festa?", "festa" },
	{ "jornal", "Jornal da vila", "jornal" },
	{ "tchau", "Tchau!", "despedida" },
}
local POR_CAMPO = {}
for _, b in ipairs(BOTOES) do POR_CAMPO[b[1]] = b[3] end

-- Outros mods podem acrescentar botoes:
-- cerebro.registrar_botao({ campo = "loja", rotulo = "Loja",
--   mostrar = function(ent, jogador) return true end,
--   acao = function(ent, jogador) return "texto" (ou nil se abriu outra tela) end })
cerebro.botoes_extra = {}
function cerebro.registrar_botao(def)
	table.insert(cerebro.botoes_extra, def)
end

local function botoes_de(ent, jogador)
	local lista = {}
	for _, b in ipairs(BOTOES) do
		lista[#lista + 1] = { campo = b[1], rotulo = b[2] }
	end
	for _, b in ipairs(cerebro.botoes_extra) do
		local ok, mostrar = pcall(b.mostrar or function() return true end, ent, jogador)
		if ok and mostrar then
			lista[#lista + 1] = { campo = "x_" .. b.campo, rotulo = b.rotulo }
		end
	end
	return lista
end

local function coracoes(n)
	local cheios = math.floor(cerebro.limitar(n, 0, 100) / 20 + 0.5)
	return string.rep("♥", cheios) .. string.rep("♡", 5 - cheios)
end

local function formspec(jogador)
	local a = abertos[jogador]
	local ent = a.ent
	local m = ent.cerebro
	local tracos = {}
	for _, id in ipairs(m.tracos or {}) do
		local t = cerebro.traco_por_id(id)
		tracos[#tracos + 1] = t and t.nome or id
	end
	local cab = ("%s — %s de %s\nEstá %s, %s. Jeito: %s.\nAmizade com você: %s")
		:format(m.nome, cerebro.nome_profissao(m), m.vila_nome or "vila",
			HUMOR_TXT[cerebro.humor(ent)] or "bem", m.acao_texto or "por aqui",
			table.concat(tracos, " e "), coracoes(cerebro.amizade(m, jogador)))
	local lista = botoes_de(ent, jogador)
	lista[#lista + 1] = { campo = "sim", rotulo = "Sim!" }
	lista[#lista + 1] = { campo = "nao", rotulo = "Não" }
	local COLS = 4
	local linhas = math.ceil(#lista / COLS)
	local altura = 5.1 + linhas * 1.0 + 0.3
	local fs = {
		"formspec_version[4]size[15,", ("%.2f"):format(altura), "]",
		"textarea[0.4,0.3;14.2,1.8;;;", minetest.formspec_escape(cab), "]",
		"box[0.4,2.2;14.2,2.6;#00000066]",
		"textarea[0.6,2.3;13.8,2.4;;;", minetest.formspec_escape(a.texto or "..."), "]",
	}
	for i, b in ipairs(lista) do
		local col = (i - 1) % COLS
		local lin = math.floor((i - 1) / COLS)
		fs[#fs + 1] = ("button[%.2f,%.2f;3.45,0.9;%s;%s]"):format(0.4 + col * 3.58,
			5.1 + lin * 1.0, b.campo, minetest.formspec_escape(b.rotulo))
	end
	return table.concat(fs)
end

local function abrir(ent, clicker)
	local jogador = clicker:get_player_name()
	if not ent.cerebro then
		return false
	end
	local m = ent.cerebro
	local texto
	if not (m.conhece and m.conhece[jogador]) then
		texto = cerebro.responder(ent, jogador, "saudacao", true)
	else
		texto = "(" .. m.nome .. " olha pra você e sorri.)"
	end
	abertos[jogador] = { ent = ent, texto = texto }
	local me, p = ent.object:get_pos(), clicker:get_pos()
	if me and p then
		ent:set_yaw_by_direction(vector.subtract(p, me))
	end
	minetest.show_formspec(jogador, "cerebro_npc:conversa", formspec(jogador))
	return true
end

for _, nome in ipairs({ "working_villages:villager_male", "working_villages:villager_female" }) do
	local def = minetest.registered_entities[nome]
	if def then
		local original = def.on_rightclick
		def.on_rightclick = function(self, clicker)
			local item = clicker:get_wielded_item():get_name()
			if item == "working_villages:commanding_sceptre" or not self.cerebro then
				return original(self, clicker)
			end
			if not abrir(self, clicker) then
				return original(self, clicker)
			end
		end
	end
end

minetest.register_on_player_receive_fields(function(player, formname, fields)
	if formname ~= "cerebro_npc:conversa" then
		return false
	end
	local jogador = player:get_player_name()
	local a = abertos[jogador]
	if not a then
		return true
	end
	if fields.quit then
		abertos[jogador] = nil
		return true
	end
	local ent = a.ent
	if not (ent.object and ent.object:get_pos()) then
		abertos[jogador] = nil
		minetest.close_formspec(jogador, "cerebro_npc:conversa")
		return true
	end
	if fields.jornal then
		abertos[jogador] = nil
		minetest.show_formspec(jogador, "cerebro_npc:jornal", cerebro.formspec_jornal(player:get_pos()))
		return true
	end
	-- botoes de outros mods
	for _, b in ipairs(cerebro.botoes_extra) do
		if fields["x_" .. b.campo] then
			local ok, t = pcall(b.acao, ent, jogador)
			if not ok then
				minetest.log("error", "[cerebro_npc] botao " .. b.campo .. ": " .. tostring(t))
				t = "Hã... me perdi. Tenta de novo?"
			end
			if t == nil then
				-- o botao abriu outra tela
				abertos[jogador] = nil
				return true
			end
			a.texto = t
			cerebro.falar(ent, t, nil, 8)
			minetest.show_formspec(jogador, "cerebro_npc:conversa", formspec(jogador))
			return true
		end
	end
	local intencao
	if fields.sim then
		intencao = "sim"
	elseif fields.nao then
		intencao = "nao"
	else
		for campo in pairs(fields) do
			if POR_CAMPO[campo] then
				intencao = POR_CAMPO[campo]
			end
		end
	end
	if not intencao then
		return true
	end
	if cerebro.missao_recado_pendente(ent, jogador) and intencao ~= "despedida" then
		intencao = "recado"
	end
	local t = cerebro.responder(ent, jogador, intencao, true)
	if intencao == "sim" or intencao == "nao" then
		t = t or "Hã? Eu não te perguntei nada... Quer uma missão?"
	end
	a.texto = t
	-- quem esta perto tambem ouve
	cerebro.falar(ent, t, nil, 8)
	if intencao == "despedida" then
		abertos[jogador] = nil
		minetest.close_formspec(jogador, "cerebro_npc:conversa")
		return true
	end
	minetest.show_formspec(jogador, "cerebro_npc:conversa", formspec(jogador))
	return true
end)

minetest.register_on_leaveplayer(function(player)
	abertos[player:get_player_name()] = nil
end)
