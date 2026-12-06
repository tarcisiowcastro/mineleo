-- Layout do inventario, configuravel pelo admin (/inventario_layout ou
-- Painel > Inventario). Vale para todo mundo e fica salvo no mundo (mod
-- storage): muda na hora, sem deploy.
--
-- A area da esquerda e feita de BLOCOS. Cada bloco tem tipo, posicao
-- (x, y), tamanho (w, h ou tam), se aparece e, nos botoes, rotulo, icone,
-- cor, dica e a acao (gatilho) do toque.
-- Tipos: boneco, craft, lixeira, armadura, protecao, mao2, botao, texto.
-- Acoes dos botoes: ver i3_mineleo.ACOES.
--
-- Configuracoes gerais (G): nomes das abas, aba Mais, painel inicial,
-- itens por pagina, cor do fundo do painel.

local storage = minetest.get_mod_storage()
local KEY = "layout"

local L = {}
i3_mineleo.layout = L

L.TIPOS = {
	{ "botao", "Botão" },
	{ "texto", "Texto" },
	{ "boneco", "Boneco (prévia ao vivo)" },
	{ "craft", "Craft 3x3 + resultado" },
	{ "lixeira", "Lixeira" },
	{ "armadura", "Espaços de armadura" },
	{ "protecao", "Proteção e cura" },
	{ "mao2", "Segunda mão" },
}

-- Acoes (gatilhos) de um botao: id, rotulo, ajuda do parametro
i3_mineleo.ACOES = {
	{ "view", "Abrir no painel da direita", "itens, cats, ajustes, corpo, capa, montarias, pets, maos, anim" },
	{ "corpo", "Abrir Corpo (pele, rosto, cabelo)", "(sem parâmetro)" },
	{ "categoria", "Abrir uma categoria do catálogo", "id da categoria" },
	{ "busca", "Buscar no catálogo", "texto da busca" },
	{ "modo", "Modo de pegar do catálogo", "pilha, um ou receita" },
	{ "montaria", "Chamar montaria", "terra ou ar" },
	{ "anim", "Fazer animação", "sentar, deitar, acenar, balanco, festa, robo, polichinelo, mj" },
	{ "cmd", "Comando de chat", "comando e parâmetros, sem a barra. Ex.: home" },
	{ "ui", "Página antiga (aba Mais)", "nome do botão (ex.: teleportes)" },
	{ "tab", "Ir para a aba", "inventory ou mineleo_mais" },
	{ "fechar", "Fechar o inventário", "(sem parâmetro)" },
	{ "nada", "Nada", "" },
}

L.DEFAULT_BLOCOS = {
	{ id = "boneco", tipo = "boneco", x = 0.15, y = 0.2, w = 3.2, h = 5.6 },
	{ id = "animacoes", tipo = "botao", x = 0.15, y = 5.95, w = 1.55, h = 0.85, rotulo = "Animações",
		acao = "view", param = "anim", dica = "Sentar, deitar, acenar e dançar" },
	{ id = "pets", tipo = "botao", x = 1.8, y = 5.95, w = 1.55, h = 0.85, rotulo = "Pets",
		acao = "view", param = "pets", dica = "Seus bichos: chamar, montar, cor, nome, liberar, remover" },
	{ id = "craft", tipo = "craft", x = 3.55, y = 0.25, tam = 1 },
	{ id = "maos", tipo = "botao", x = 9.1, y = 0.25, w = 1, h = 0.95, rotulo = "Mãos",
		acao = "view", param = "maos", dica = "Arma ou tocha que aparece na mão direita e na esquerda" },
	{ id = "lixeira", tipo = "lixeira", x = 9.1, y = 1.35, tam = 1, rotulo = "Lixo" },
	{ id = "armadura", tipo = "armadura", x = 3.55, y = 3.7, tam = 1, param = "h" },
	{ id = "corpo", tipo = "botao", x = 3.55, y = 5.0, w = 1.9, h = 1, rotulo = "Corpo",
		icone = "@boneco", acao = "corpo", dica = "Pele, rosto, cabelo, olhos, boca, blusa, calça, calçado" },
	{ id = "capa", tipo = "botao", x = 5.55, y = 5.0, w = 1.4, h = 1, rotulo = "Capa", icone = "@capa",
		acao = "view", param = "capa", dica = "Cor, emblema e borda da capa" },
	{ id = "montarias", tipo = "botao", x = 7.05, y = 5.0, w = 1.95, h = 1, rotulo = "Montarias",
		acao = "view", param = "montarias", dica = "Escolha sua montaria terrestre e a voadora" },
	{ id = "mao2", tipo = "mao2", x = 9.1, y = 5.0, tam = 1, dica = "Segunda mão: arraste uma tocha, escudo..." },
	{ id = "protecao", tipo = "protecao", x = 3.55, y = 6.4 },
}

L.DEFAULT_G = {
	aba_inv = "Inventário",
	aba_mais = "Mais",
	mais_visivel = true,
	painel_inicial = "itens",
	por_pagina = 30,
	opcoes_pagina = "12,20,30,42,56,80",
	fundo_painel = "#202227F2",
	cor_botao = "#D3D3D3",
	fonte_botao = 15,
}

local function copy(t)
	if type(t) ~= "table" then return t end
	local o = {}
	for k, v in pairs(t) do o[k] = copy(v) end
	return o
end
L.copy = copy

local data -- { blocos = {...}, g = {...} }

local function load()
	local d = minetest.deserialize(storage:get_string(KEY))
	if type(d) ~= "table" then d = {} end
	if type(d.blocos) ~= "table" then d.blocos = copy(L.DEFAULT_BLOCOS) end
	if type(d.g) ~= "table" then d.g = {} end
	for k, v in pairs(L.DEFAULT_G) do
		if d.g[k] == nil then d.g[k] = v end
	end
	data = d
	-- Migracao: layouts salvos antes do botao Pets ganham o botao.
	if (d.g.versao or 1) < L.VERSAO then
		local tem = {}
		for _, b in ipairs(d.blocos) do tem[b.id] = true end
		if not tem.pets then
			for _, b in ipairs(d.blocos) do
				if b.id == "animacoes" and b.x == 0.15 and b.y == 5.95 and b.w == 3.2 then b.w = 1.55 end
			end
		end
		for _, b in ipairs(L.DEFAULT_BLOCOS) do
			if (b.id == "pets" or b.id == "maos") and not tem[b.id] then table.insert(d.blocos, copy(b)) end
		end
		-- v6: botoes padrao sem cor propria (ficam na "Cor dos botoes")
		if (d.g.versao or 1) < 6 then
			local antigas = { animacoes = "#6A3FA0", pets = "#B26A1E", corpo = "#3B8526", maos = "#1E6FB8" }
			for _, b in ipairs(d.blocos) do
				if antigas[b.id] and b.cor == antigas[b.id] then b.cor = nil end
			end
		end
		-- v5: a aba Mais volta a aparecer
		if (d.g.versao or 1) < 5 then d.g.mais_visivel = true end
		-- v4: Corpo mostra o boneco e Capa ganha icone de capa
		for _, b in ipairs(d.blocos) do
			if b.id == "corpo" and (b.icone or "") == "" then b.icone = "@boneco" end
			if b.id == "capa" and (b.icone or "") == "" then b.icone = "@capa" end
		end
		d.g.versao = L.VERSAO
		storage:set_string(KEY, minetest.serialize(d))
	end
end
L.VERSAO = 6
load()

function L.blocos() return data.blocos end
function L.g(k) return data.g[k] end
function L.data() return data end

function L.find(id)
	for i, b in ipairs(data.blocos) do
		if b.id == id then return b, i end
	end
end

function L.por_pagina_opcoes()
	local t = {}
	for n in tostring(data.g.opcoes_pagina or ""):gmatch("%d+") do
		n = tonumber(n)
		if n and n >= 1 and n <= 200 then t[#t + 1] = n end
	end
	if #t == 0 then t = { 12, 20, 30, 42, 56, 80 } end
	return t
end

-- Nomes das abas e aba Mais (o I3 le na hora de desenhar).
function L.apply_tabs()
	for _, def in ipairs(i3.tabs or {}) do
		if def.name == "inventory" then
			def.description = data.g.aba_inv ~= "" and data.g.aba_inv or "Inventário"
		elseif def.name == "mineleo_mais" then
			def.description = data.g.aba_mais ~= "" and data.g.aba_mais or "Mais"
			def.access = function() return data.g.mais_visivel ~= false end
		end
	end
end

function L.save()
	storage:set_string(KEY, minetest.serialize(data))
	L.apply_tabs()
	for _, p in ipairs(minetest.get_connected_players()) do
		pcall(i3.set_fs, p)
	end
end

function L.reset()
	data = { blocos = copy(L.DEFAULT_BLOCOS), g = copy(L.DEFAULT_G) }
	data.g.versao = L.VERSAO
	L.save()
end

minetest.register_on_mods_loaded(function() L.apply_tabs() end)

---------------------------------------------------------------------------
-- Gatilhos dos botoes
---------------------------------------------------------------------------

function i3_mineleo.run_action(player, s, acao, param)
	local name = player:get_player_name()
	param = param or ""
	if acao == "view" then
		if param ~= "" and param ~= "arm" then s.view = param end
	elseif acao == "corpo" then
		s.view = "corpo"
	elseif acao == "categoria" then
		if catalogo.CAT_BY_ID[param] then
			s.cat, s.page, s.busca, s.busca_txt, s.msg, s.view = param, 1, "", "", "", "itens"
		end
	elseif acao == "busca" then
		s.busca, s.busca_txt, s.page, s.msg, s.view = param, param, 1, "", "itens"
	elseif acao == "modo" then
		if param == "pilha" or param == "um" or param == "receita" then
			s.mode, s.view = param, "itens"
		end
	elseif acao == "montaria" then
		if minetest.global_exists("montaria") and montaria.invocar then
			minetest.close_formspec(name, "")
			montaria.invocar(player, param == "ar" and "ar" or "terra")
		end
	elseif acao == "anim" then
		if i3_mineleo.iniciar_animacao then
			minetest.close_formspec(name, "")
			i3_mineleo.iniciar_animacao(player, param)
		end
	elseif acao == "cmd" then
		local cmd, args = param:match("^/?(%S+)%s*(.*)$")
		local def = cmd and minetest.registered_chatcommands[cmd]
		if not def then
			minetest.chat_send_player(name, "Comando não existe: " .. tostring(cmd))
		else
			local ok, missing = minetest.check_player_privs(name, def.privs or {})
			if not ok then
				minetest.chat_send_player(name, "Falta o privilégio: " .. table.concat(missing, ", "))
			else
				local okc, ret, msg = pcall(def.func, name, args or "")
				if okc and msg and msg ~= "" then minetest.chat_send_player(name, msg) end
			end
		end
	elseif acao == "ui" then
		local def = i3_mineleo.find_ui_button and i3_mineleo.find_ui_button(param)
		if def then i3_mineleo.run_ui_button(player, def) end
	elseif acao == "tab" then
		pcall(i3.set_tab, player, param)
	elseif acao == "fechar" then
		minetest.close_formspec(name, "")
	end
end
