-- Editor do layout do inventario (admin, priv server): /inventario_layout
-- ou Painel > Inventario > "Editar layout do inventario".
--
-- A esquerda: a previa do inventario de verdade; tocar num bloco escolhe.
-- A direita (aba Blocos): posicao, tamanho, rotulo, icone, cor, dica, acao
-- (gatilho) e parametro do bloco; setas movem, Maior/Menor redimensionam;
-- novo bloco, duplicar, apagar, frente/tras. Aba Geral: nomes das abas,
-- aba Mais, painel inicial, itens por pagina, cores. Tudo salva na hora e
-- vale para todos.

local F = minetest.formspec_escape
local L = i3_mineleo.layout
local FORM = "i3_mineleo:layout"
local PX, PY = 0.3, 1.0 -- onde fica a previa

local ed = {}

local VIEWS = { "itens", "cats", "corpo", "capa", "montarias", "pets", "maos", "anim", "ajustes" }
local PASSOS = { 0.05, 0.1, 0.25, 0.5, 1 }

local function st(name)
	ed[name] = ed[name] or { aba = "blocos", passo = 2, msg = "" }
	return ed[name]
end

local function fmt(v) return v ~= nil and tostring(v) or "" end

local function idx(list, val, key)
	for i, v in ipairs(list) do
		if (key and v[key] or v) == val then return i end
	end
	return 1
end

local function labels(list, i)
	local t = {}
	for _, v in ipairs(list) do t[#t + 1] = F(i and v[i] or v) end
	return table.concat(t, ",")
end

-- Todas as opcoes validas do parametro de cada gatilho (lidas do servidor).
local ANIMS = { "sentar", "deitar", "acenar", "balanco", "festa", "robo", "polichinelo", "mj" }
local function opcoes_param(acao)
	if acao == "view" then return VIEWS end
	if acao == "montaria" then return { "terra", "ar" } end
	if acao == "modo" then return { "pilha", "um", "receita" } end
	if acao == "categoria" then
		local t = {}
		for _, c in ipairs(catalogo.CATEGORIES or {}) do t[#t + 1] = c.id end
		return t
	end
	if acao == "anim" then return ANIMS end
	if acao == "tab" then
		local t = {}
		for _, d in ipairs(i3.tabs or {}) do t[#t + 1] = d.name end
		return t
	end
	if acao == "ui" then
		local t = {}
		local ui = rawget(_G, "unified_inventory")
		for _, d in ipairs(ui and ui.buttons or {}) do
			if d.name then t[#t + 1] = d.name end
		end
		table.sort(t)
		return #t > 0 and t or nil
	end
	if acao == "cmd" then
		local t = {}
		for c in pairs(minetest.registered_chatcommands) do t[#t + 1] = c end
		table.sort(t)
		return t
	end
end
i3_mineleo.opcoes_param = opcoes_param

local function tem_tam(tipo)
	return tipo == "craft" or tipo == "lixeira" or tipo == "mao2" or tipo == "armadura"
end

local function formspec(player)
	local name = player:get_player_name()
	local s = st(name)
	local b = s.sel and L.find(s.sel)
	if not b then s.sel = nil end
	local out = {
		"formspec_version[6]size[25,14]no_prepend[]bgcolor[#101114F0;true]",
		i3_mineleo.estilo_botoes("button,button_exit", 15, "#3a3d45"),
		("label[0.3,0.45;%s]"):format(F("Layout do inventário (vale para todos, salva na hora)")),
		("box[%.2f,%.2f;10.4,7.0;#1a1c20]"):format(PX - 0.1, PY - 0.1),
		("box[%.2f,%.2f;10.4,4.6;#26282e]"):format(PX - 0.1, PY + 7.0),
		("label[%.2f,%.2f;%s]"):format(PX + 3.2, PY + 9.2, F("Mochila (desenhada pelo I3, fixa)")),
		("container[%.2f,%.2f]"):format(PX, PY),
	}
	i3_mineleo.render_blocos(player, out, { editor = true, sel = s.sel })
	out[#out + 1] = "container_end[]"
	out[#out + 1] = ("label[0.3,13.1;%s]"):format(F("Toque num bloco da prévia para editar. Amarelo = escolhido; vermelho = escondido."))

	-- Abas do editor
	local X = 11.2
	for i, a in ipairs({ { "blocos", "Blocos" }, { "geral", "Geral" } }) do
		local id = "ed_aba_" .. a[1]
		if s.aba == a[1] then out[#out + 1] = ("style[%s;bgcolor=#FFFFFF;bgimg=i3_mineleo_botao.png^[multiply:#9A9A9A;bgimg_middle=4]"):format(id) end
		out[#out + 1] = ("button[%.2f,0.2;2.4,0.8;%s;%s]"):format(X + (i - 1) * 2.5, id, F(a[2]))
	end
	out[#out + 1] = ("button_exit[%.2f,0.2;2.2,0.8;ed_fechar;%s]"):format(24.7 - 2.2, F("Fechar"))
	if s.msg ~= "" then
		out[#out + 1] = ("label[%.2f,1.35;%s]"):format(X, F(s.msg))
	end

	if s.aba == "geral" then
		local g = L.data().g
		out[#out + 1] = ("field[%.2f,2.3;4.5,0.8;g_aba_inv;%s;%s]"):format(X, F("Nome da aba do inventário"), F(fmt(g.aba_inv)))
		out[#out + 1] = ("field[%.2f,2.3;4.5,0.8;g_aba_mais;%s;%s]"):format(X + 4.8, F("Nome da aba Mais"), F(fmt(g.aba_mais)))
		out[#out + 1] = ("checkbox[%.2f,3.5;g_mais_vis;%s;%s]"):format(X + 9.8, F("Mostrar aba Mais"), tostring(g.mais_visivel ~= false))
		out[#out + 1] = ("label[%.2f,3.6;%s]"):format(X, F("Painel da direita abre em"))
		out[#out + 1] = ("dropdown[%.2f,3.85;4.5,0.8;g_inicial;%s;%d;false]"):format(X, labels(VIEWS), idx(VIEWS, g.painel_inicial))
		out[#out + 1] = ("field[%.2f,4.0;4.5,0.8;g_por_pagina;%s;%s]"):format(X + 4.8, F("Itens por página (padrão)"), F(fmt(g.por_pagina)))
		out[#out + 1] = ("field[%.2f,5.3;9.3,0.8;g_opcoes;%s;%s]"):format(X, F("Opções de itens por página (separadas por vírgula)"), F(fmt(g.opcoes_pagina)))
		out[#out + 1] = ("field[%.2f,6.6;4.5,0.8;g_fundo;%s;%s]"):format(X, F("Cor do fundo do painel (#RRGGBBAA)"), F(fmt(g.fundo_painel)))
		out[#out + 1] = ("field[%.2f,6.6;4.5,0.8;g_cor_botao;%s;%s]"):format(X + 4.8, F("Cor dos botões"), F(fmt(g.cor_botao)))
		out[#out + 1] = ("field[%.2f,7.9;4.5,0.8;g_fonte;%s;%s]"):format(X, F("Tamanho da letra dos botões"), F(fmt(g.fonte_botao)))
		out[#out + 1] = ("button[%.2f,9.0;4.5,0.9;g_salvar;%s]"):format(X, F("Salvar"))
		out[#out + 1] = ("style[g_padrao;bgcolor=#FFFFFF;bgimg=i3_mineleo_botao.png^[multiply:#9A9A9A;bgimg_middle=4]button[%.2f,9.0;6,0.9;g_padrao;%s]"):format(X + 4.8,
			F(s.confirma and "Tocar de novo: apaga tudo!" or "Voltar tudo ao padrão"))
		out[#out + 1] = ("label[%.2f,10.6;%s]"):format(X, F("Ações dos botões e o que cada bloco faz: aba Blocos."))
		out[#out + 1] = ("label[%.2f,11.1;%s]"):format(X, F("Lista de todas as opções no chat: /inventario_opcoes"))
		return table.concat(out)
	end

	-- Aba Blocos
	local tipos = L.TIPOS
	out[#out + 1] = ("label[%.2f,1.9;%s]"):format(X, F("Novo bloco:"))
	out[#out + 1] = ("dropdown[%.2f,2.15;5,0.8;ed_tipo_novo;%s;%d;true]"):format(X, labels(tipos, 2), s.tipo_novo or 1)
	out[#out + 1] = ("button[%.2f,2.15;2.4,0.8;ed_novo;%s]"):format(X + 5.2, F("Adicionar"))

	if not b then
		out[#out + 1] = ("label[%.2f,3.6;%s]"):format(X, F("Nenhum bloco escolhido."))
		return table.concat(out)
	end

	local y = 3.4
	out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(X, y, F(("Bloco: %s  (%s)"):format(b.id, b.tipo)))
	y = y + 0.75
	out[#out + 1] = ("field[%.2f,%.2f;2.2,0.8;ed_x;X;%s]"):format(X, y, fmt(b.x))
	out[#out + 1] = ("field[%.2f,%.2f;2.2,0.8;ed_y;Y;%s]"):format(X + 2.4, y, fmt(b.y))
	if tem_tam(b.tipo) then
		out[#out + 1] = ("field[%.2f,%.2f;2.2,0.8;ed_tam;%s;%s]"):format(X + 4.8, y, F("Tamanho"), fmt(b.tam or 1))
	else
		out[#out + 1] = ("field[%.2f,%.2f;2.2,0.8;ed_w;%s;%s]"):format(X + 4.8, y, F("Largura"), fmt(b.w))
		out[#out + 1] = ("field[%.2f,%.2f;2.2,0.8;ed_h;%s;%s]"):format(X + 7.2, y, F("Altura"), fmt(b.h))
	end
	out[#out + 1] = ("checkbox[%.2f,%.2f;ed_vis;%s;%s]"):format(X + 9.7, y + 0.4, F("Aparece"), tostring(b.vis ~= false))
	y = y + 1.1
	-- setas
	out[#out + 1] = ("button[%.2f,%.2f;1,0.8;ed_esq;<]button[%.2f,%.2f;1,0.8;ed_dir;>]"):format(X, y, X + 1.1, y)
	out[#out + 1] = ("button[%.2f,%.2f;1,0.8;ed_cima;^]button[%.2f,%.2f;1,0.8;ed_baixo;v]"):format(X + 2.2, y, X + 3.3, y)
	out[#out + 1] = ("button[%.2f,%.2f;2.2,0.8;ed_passo;%s]"):format(X + 4.4, y, F("Passo " .. PASSOS[s.passo]))
	out[#out + 1] = ("button[%.2f,%.2f;1.6,0.8;ed_maior;%s]button[%.2f,%.2f;1.6,0.8;ed_menor;%s]"):format(
		X + 6.8, y, F("Maior"), X + 8.5, y, F("Menor"))
	y = y + 1.35
	if b.tipo == "botao" or b.tipo == "texto" or b.tipo == "lixeira" or b.tipo == "mao2" then
		out[#out + 1] = ("field[%.2f,%.2f;4.6,0.8;ed_rot;%s;%s]"):format(X, y, F("Rótulo / texto"), F(fmt(b.rotulo)))
		out[#out + 1] = ("field[%.2f,%.2f;4.6,0.8;ed_dica;%s;%s]"):format(X + 4.8, y, F("Dica (ao passar o dedo)"), F(fmt(b.dica)))
		y = y + 1.3
	end
	if b.tipo == "botao" or b.tipo == "texto" then
		out[#out + 1] = ("field[%.2f,%.2f;4.6,0.8;ed_cor;%s;%s]"):format(X, y, F("Cor do botão (#RRGGBB, vazio = Cor dos botões)"), F(fmt(b.cor)))
		if b.tipo == "botao" then
			out[#out + 1] = ("field[%.2f,%.2f;4.6,0.8;ed_ico;%s;%s]"):format(X + 4.8, y, F("Ícone: mod:item, imagem .png, @boneco ou @capa"), F(fmt(b.icone)))
		end
		y = y + 1.3
	end
	if b.tipo == "botao" then
		local acoes = i3_mineleo.ACOES
		local ai = idx(acoes, b.acao or "nada", 1)
		out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(X, y - 0.25, F("Ao tocar (gatilho)"))
		out[#out + 1] = ("dropdown[%.2f,%.2f;4.6,0.8;ed_acao;%s;%d;true]"):format(X, y, labels(acoes, 2), ai)
		local ops = opcoes_param(b.acao)
		if ops then
			local cur = b.param or ""
			if b.acao == "cmd" then cur = cur:match("^(%S*)") end
			local sel = 0
			for i, v in ipairs(ops) do if v == cur then sel = i end end
			out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(X + 4.8, y - 0.25, F(("Parâmetro (%d opções)"):format(#ops)))
			out[#out + 1] = ("dropdown[%.2f,%.2f;4.6,0.8;ed_param_dd;%s;%d;true]"):format(X + 4.8, y,
				labels(ops), sel > 0 and sel or 1)
			if b.acao == "cmd" then
				y = y + 1.15
				out[#out + 1] = ("field[%.2f,%.2f;9.4,0.8;ed_args;%s;%s]"):format(X, y,
					F("Parâmetros do comando (o que vem depois do nome)"), F((b.param or ""):match("^%S*%s*(.*)$") or ""))
			end
		elseif b.acao == "busca" then
			out[#out + 1] = ("field[%.2f,%.2f;4.6,0.8;ed_param;%s;%s]"):format(X + 4.8, y, F("Texto da busca"), F(fmt(b.param)))
		else
			out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(X + 4.8, y + 0.4, F("(sem parâmetro)"))
		end
		y = y + 1.3
	elseif b.tipo == "armadura" then
		out[#out + 1] = ("field[%.2f,%.2f;4.6,0.8;ed_param;%s;%s]"):format(X, y, F("Direção: h (deitado) ou v (em pé)"), F(fmt(b.param or "h")))
		y = y + 1.3
	end
	out[#out + 1] = ("button[%.2f,%.2f;2.3,0.85;ed_aplicar;%s]"):format(X, y, F("Aplicar"))
	out[#out + 1] = ("button[%.2f,%.2f;2.3,0.85;ed_duplicar;%s]"):format(X + 2.4, y, F("Duplicar"))
	out[#out + 1] = ("button[%.2f,%.2f;2.3,0.85;ed_frente;%s]"):format(X + 4.8, y, F("Para frente"))
	out[#out + 1] = ("button[%.2f,%.2f;2.3,0.85;ed_tras;%s]"):format(X + 7.2, y, F("Para trás"))
	out[#out + 1] = ("style[ed_apagar;bgcolor=#FFFFFF;bgimg=i3_mineleo_botao.png^[multiply:#9A9A9A;bgimg_middle=4]button[%.2f,%.2f;2.3,0.85;ed_apagar;%s]"):format(X + 9.6, y, F("Apagar"))
	return table.concat(out)
end

local function abrir(name)
	local player = minetest.get_player_by_name(name)
	if not player then return end
	minetest.show_formspec(name, FORM, formspec(player))
end
i3_mineleo.abrir_editor = abrir

-- Aba "Editar" la embaixo (so para admin): abre o editor do inventario.
i3.new_tab("mineleo_editar", {
	description = "Editar",
	access = function(player) return minetest.check_player_privs(player, { server = true }) end,
	formspec = function(player, data, fs) end,
	fields = function(player, data, fields)
		i3.set_tab(player, "inventory")
		minetest.after(0.1, abrir, player:get_player_name())
	end,
})

local function novo_id(base)
	local i = 1
	while L.find(base .. i) do i = i + 1 end
	return base .. i
end

local function aplicar_campos(b, f)
	local function n(k, min, max)
		local v = tonumber(f[k])
		if v then return math.max(min, math.min(max, v)) end
	end
	b.x = n("ed_x", -1, 30) or b.x
	b.y = n("ed_y", -1, 20) or b.y
	if f.ed_tam then b.tam = n("ed_tam", 0.3, 4) or b.tam end
	if f.ed_w then b.w = n("ed_w", 0.2, 30) or b.w end
	if f.ed_h then b.h = n("ed_h", 0.2, 20) or b.h end
	if f.ed_rot then b.rotulo = f.ed_rot end
	if f.ed_dica then b.dica = f.ed_dica end
	if f.ed_cor then b.cor = f.ed_cor:match("^%s*(#%x+)%s*$") or (f.ed_cor == "" and "" or b.cor) end
	if f.ed_ico then b.icone = f.ed_ico:match("^%s*(.-)%s*$") end
	if f.ed_param then b.param = f.ed_param:match("^%s*(.-)%s*$") end
	local mudou_acao = false
	if f.ed_acao then
		local a = i3_mineleo.ACOES[tonumber(f.ed_acao) or 0]
		if a and a[1] ~= b.acao then
			b.acao, b.param, mudou_acao = a[1], "", true
		end
	end
	if not mudou_acao and f.ed_param_dd then
		local ops = opcoes_param(b.acao)
		local v = ops and ops[tonumber(f.ed_param_dd) or 0]
		if v then
			if b.acao == "cmd" then
				local args = (f.ed_args or ""):match("^%s*(.-)%s*$")
				b.param = args ~= "" and (v .. " " .. args) or v
			else
				b.param = v
			end
		end
	end
	if mudou_acao then
		local ops = opcoes_param(b.acao)
		if ops and ops[1] then b.param = ops[1] end
	end
	if f.ed_vis then b.vis = f.ed_vis == "true" end
end

minetest.register_on_player_receive_fields(function(player, formname, f)
	if formname ~= FORM then return false end
	local name = player:get_player_name()
	if not minetest.check_player_privs(name, { server = true }) then return true end
	if f.quit or f.ed_fechar then
		ed[name] = nil
		return true
	end
	local s = st(name)
	s.msg = ""
	local blocos = L.blocos()

	if f.ed_aba_blocos then s.aba = "blocos" end
	if f.ed_aba_geral then s.aba = "geral" end
	if f.ed_tipo_novo then s.tipo_novo = tonumber(f.ed_tipo_novo) or s.tipo_novo end

	if s.aba == "geral" and (f.g_salvar or f.g_mais_vis or f.g_inicial) then
		local g = L.data().g
		if f.g_aba_inv then g.aba_inv = f.g_aba_inv end
		if f.g_aba_mais then g.aba_mais = f.g_aba_mais end
		if f.g_mais_vis then g.mais_visivel = f.g_mais_vis == "true" end
		if f.g_inicial then
			for _, v in ipairs(VIEWS) do if v == f.g_inicial then g.painel_inicial = v end end
		end
		g.por_pagina = tonumber(f.g_por_pagina) or g.por_pagina
		if f.g_opcoes then g.opcoes_pagina = f.g_opcoes end
		if f.g_fundo and f.g_fundo:match("^#%x+$") then g.fundo_painel = f.g_fundo end
		if f.g_cor_botao and f.g_cor_botao:match("^#%x+$") then g.cor_botao = f.g_cor_botao end
		g.fonte_botao = tonumber(f.g_fonte) or g.fonte_botao
		L.save()
		s.msg = "Salvo."
	end
	if f.g_padrao then
		if s.confirma then
			L.reset()
			s.confirma, s.sel, s.msg = nil, nil, "Layout voltou ao padrão."
		else
			s.confirma = true
		end
	elseif s.aba == "geral" then
		s.confirma = nil
	end

	-- Campos do bloco escolhido (salvam a cada toque)
	local b, bi = nil, nil
	if s.sel then b, bi = L.find(s.sel) end
	if b and f.ed_x then
		aplicar_campos(b, f)
	end

	if b then
		local p = PASSOS[s.passo] or 0.1
		if f.ed_esq then b.x = b.x - p end
		if f.ed_dir then b.x = b.x + p end
		if f.ed_cima then b.y = b.y - p end
		if f.ed_baixo then b.y = b.y + p end
		if f.ed_maior or f.ed_menor then
			local k = f.ed_maior and 1.1 or (1 / 1.1)
			if tem_tam(b.tipo) then
				b.tam = math.floor((b.tam or 1) * k * 100 + 0.5) / 100
			else
				b.w = math.floor((b.w or 2) * k * 100 + 0.5) / 100
				b.h = math.floor((b.h or 1) * k * 100 + 0.5) / 100
			end
		end
		b.x = math.floor(b.x * 100 + 0.5) / 100
		b.y = math.floor(b.y * 100 + 0.5) / 100
		if f.ed_duplicar then
			local c = L.copy(b)
			c.id = novo_id(b.tipo)
			c.x, c.y = b.x + 0.3, b.y + 0.3
			table.insert(blocos, c)
			s.sel = c.id
		elseif f.ed_apagar then
			table.remove(blocos, bi)
			s.sel = nil
			s.msg = "Bloco apagado."
		elseif f.ed_frente and bi < #blocos then
			table.insert(blocos, table.remove(blocos, bi))
		elseif f.ed_tras and bi > 1 then
			table.insert(blocos, 1, table.remove(blocos, bi))
		end
	end
	if f.ed_passo then s.passo = s.passo % #PASSOS + 1 end

	if f.ed_novo then
		local t = L.TIPOS[s.tipo_novo or 1]
		if t then
			local nb = { id = novo_id(t[1]), tipo = t[1], x = 0.5, y = 0.5, w = 2, h = 0.9, tam = 1 }
			if t[1] == "botao" then nb.rotulo, nb.acao, nb.param = "Botão", "nada", "" end
			if t[1] == "texto" then nb.rotulo, nb.w, nb.h = "Texto", 3, 0.5 end
			if t[1] == "boneco" then nb.w, nb.h = 3, 5 end
			table.insert(blocos, nb)
			s.sel = nb.id
			s.msg = "Bloco novo no canto de cima: mova com as setas."
		end
	end

	for k in pairs(f) do
		local id = k:match("^ed_sel_([%w_]+)$")
		if id and L.find(id) then
			s.sel = id
			break
		end
	end

	L.save()
	abrir(name)
	return true
end)

minetest.register_on_leaveplayer(function(player) ed[player:get_player_name()] = nil end)

minetest.register_chatcommand("inventario_opcoes", {
	description = "Lista todos os gatilhos dos botoes do inventario e todos os parametros",
	privs = { server = true },
	func = function(name)
		for _, a in ipairs(i3_mineleo.ACOES) do
			local ops = opcoes_param(a[1])
			local txt = ops and table.concat(ops, ", ") or (a[3] ~= "" and a[3] or "(sem parâmetro)")
			minetest.chat_send_player(name, minetest.colorize("#FFD54F", a[2] .. " [" .. a[1] .. "]: ") .. txt)
		end
		return true
	end,
})

minetest.register_chatcommand("inventario_layout", {
	description = "Editor do layout do inventario de todos",
	privs = { server = true },
	func = function(name)
		-- depois de um instante: se veio do painel, ele fecha antes
		minetest.after(0.3, abrir, name)
		return true, "Abrindo o editor do inventário..."
	end,
})
