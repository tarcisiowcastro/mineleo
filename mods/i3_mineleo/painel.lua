-- Painel da direita do inventario (no lugar da lista de itens do I3).
--
-- Mostra, conforme o que o jogador tocou:
--   itens    o Catalogo (categorias em portugues, busca, recentes, pegar
--            pilha/1/ver receita) com a quantidade de quadros que o jogador
--            escolheu;
--   cats     as categorias, em botoes grandes;
--   ajustes  quantos itens por pagina;
--   arm      escolher a peca de armadura de uma parte (aparencia.lua);
--   capa     escolher a capa (capa.lua).
-- Tudo abre dentro do proprio inventario (sem rolagem: paginas).
--
-- A largura acompanha a tela do jogador (no celular ocupa a tela toda).

local F = minetest.formspec_escape
local get_recipes = i3.get("get_recipes")

local META_N = "i3_mineleo:por_pagina"
local LY = i3_mineleo.layout
local PADRAO_N = 30
local MODES = { "pilha", "um", "receita" }
local MODE_LABEL = { pilha = "Pegar: pilha", um = "Pegar: 1", receita = "Ver receita" }

local st = {}

function i3_mineleo.state(player)
	local name = player:get_player_name()
	local s = st[name]
	if not s then
		s = { view = LY.g("painel_inicial") or "itens", page = 1, mode = "pilha", busca = "", busca_txt = "", msg = "" }
		local rec = catalogo.get_recent and catalogo.get_recent(player) or {}
		s.cat = #rec > 0 and "recentes" or "construcao"
		if not catalogo.CAT_BY_ID[s.cat] then s.cat = "todos" end
		st[name] = s
	end
	return s
end
local state = i3_mineleo.state

minetest.register_on_leaveplayer(function(player)
	st[player:get_player_name()] = nil
end)

local function per_page(player)
	local n = player:get_meta():get_int(META_N)
	return n > 0 and n or tonumber(LY.g("por_pagina")) or PADRAO_N
end

-- Maior quadro (lado s, com 0,1 de folga) em que cabem n itens na area.
function i3_mineleo.grid(gw, gh, n)
	local s = 3.2
	while s > 0.65 do
		local cols = math.floor((gw + 0.1) / s)
		local rows = math.floor((gh + 0.1) / s)
		if cols >= 1 and rows >= 1 and cols * rows >= n then return cols, rows, s end
		s = s - 0.05
	end
	return math.max(1, math.floor((gw + 0.1) / 0.65)), math.max(1, math.floor((gh + 0.1) / 0.65)), 0.65
end
local grid = i3_mineleo.grid

local function first_line(s)
	return ((s or ""):match("^[^\n]*"))
end

---------------------------------------------------------------------------
-- Largura e tela cheia
---------------------------------------------------------------------------

function i3.panel_width(player, data)
	local w = 8
	local info = minetest.get_player_window_information
		and minetest.get_player_window_information(player:get_player_name())
	if info and info.size and info.size.y and info.size.y > 0 then
		local total = 12.6 * info.size.x / info.size.y
		w = math.max(8, math.min(26, total - data.inv_width))
	end
	return math.floor(w * 100) / 100
end

function i3.fs_extra(player)
	local info = minetest.get_player_window_information
		and minetest.get_player_window_information(player:get_player_name())
	-- No celular (controles de toque) sem margem: ocupa a tela toda.
	if info and info.touch_controls then return "padding[0,0]" end
	return "padding[0.01,0.01]"
end

---------------------------------------------------------------------------
-- Vistas
---------------------------------------------------------------------------

local function draw_itens(out, player, data, s, x, w, H)
	local cat = catalogo.CAT_BY_ID[s.cat] or catalogo.CAT_BY_ID.todos
	local icon = catalogo.icon_of(cat)
	local cw = math.min(5.2, w * 0.45)
	local ajw = 1.9
	local mw = math.max(1.5, math.min(3.2, w - cw - ajw - 0.3))
	if icon then
		out[#out + 1] = ("item_image_button[%.2f,0.2;0.9,0.9;%s;cp_cats;]"):format(x, F(icon))
	end
	out[#out + 1] = ("button[%.2f,0.2;%.2f,0.9;cp_cats;%s]"):format(x + 0.95, cw - 0.95,
		F(cat.label .. "  v"))
	out[#out + 1] = ("tooltip[cp_cats;%s]"):format(F("Trocar a categoria"))
	out[#out + 1] = ("button[%.2f,0.2;%.2f,0.9;cp_modo;%s]"):format(x + cw + 0.15, mw,
		F(MODE_LABEL[s.mode] or MODE_LABEL.pilha))
	out[#out + 1] = ("tooltip[cp_modo;%s]"):format(F("Tocar no item: pega a pilha, pega 1 ou mostra a receita"))
	out[#out + 1] = ("button[%.2f,0.2;%.2f,0.9;cp_ajustes;%s]"):format(x + w - ajw, ajw, F("Ajustes"))

	out[#out + 1] = i3_mineleo.campo(x, 1.2, w - 2.1, 0.9, "cp_busca")
	out[#out + 1] = ("field[%.2f,1.2;%.2f,0.9;cp_busca;;%s]field_close_on_enter[cp_busca;false]")
		:format(x, w - 2.1, F(s.busca_txt or ""))
	out[#out + 1] = ("button[%.2f,1.2;1,0.9;cp_buscar;%s]button[%.2f,1.2;1,0.9;cp_limpar;X]")
		:format(x + w - 2.05, F("Ir"), x + w - 1.0)
	out[#out + 1] = ("tooltip[cp_buscar;%s]tooltip[cp_limpar;%s]"):format(F("Buscar"), F("Limpar a busca"))

	local list, title = catalogo.list(player, s.cat, s.busca)
	local n = per_page(player)
	local gy, gh = 2.3, H - 1.15 - 2.3
	local cols, _, sp = grid(w, gh, n)
	local b = sp - 0.1
	local pages = math.max(1, math.ceil(#list / n))
	s.page = math.max(1, math.min(s.page or 1, pages))
	s.n = n
	local lang = catalogo.player_lang(player:get_player_name())
	for i = 1, n do
		local item = list[(s.page - 1) * n + i]
		if not item then break end
		local cx = x + ((i - 1) % cols) * sp
		local cy = gy + math.floor((i - 1) / cols) * sp
		local id = "cp_it_" .. i
		out[#out + 1] = ("item_image_button[%.2f,%.2f;%.2f,%.2f;%s;%s;]"):format(cx, cy, b, b, F(item), id)
		local def = minetest.registered_items[item]
		local desc = def and minetest.get_translated_string(lang, def.description or item) or item
		out[#out + 1] = ("tooltip[%s;%s]"):format(id, F(first_line(desc)))
	end
	if #list == 0 then
		out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(x, gy + 0.5,
			F(s.cat == "recentes" and s.busca == "" and "Os itens que você pegar aparecem aqui."
				or "Nada encontrado."))
	end

	local fy = H - 0.95
	out[#out + 1] = ("button[%.2f,%.2f;2.4,0.85;cp_prev;%s]"):format(x, fy, F("< Anterior"))
	out[#out + 1] = ("button[%.2f,%.2f;2.4,0.85;cp_next;%s]"):format(x + w - 2.4, fy, F("Próxima >"))
	local info = ("%s  ·  %d de %d"):format(title or "", s.page, pages)
	if s.msg and s.msg ~= "" then info = info .. "  ·  " .. s.msg end
	out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(x + 2.6, fy + 0.42, F(info))
end

local function draw_cats(out, player, data, s, x, w, H)
	out[#out + 1] = ("label[%.2f,0.6;%s]"):format(x, F("Escolha a categoria"))
	out[#out + 1] = ("button[%.2f,0.2;2.2,0.85;cp_voltar;%s]"):format(x + w - 2.2, F("Voltar"))
	-- busca em todos os itens direto daqui
	out[#out + 1] = i3_mineleo.campo(x, 1.15, w - 1.1, 0.9, "cp_busca")
	out[#out + 1] = ("field[%.2f,1.15;%.2f,0.9;cp_busca;;%s]field_close_on_enter[cp_busca;false]")
		:format(x, w - 1.1, F(s.busca_txt or ""))
	out[#out + 1] = ("button[%.2f,1.15;1,0.9;cp_buscar;%s]tooltip[cp_buscar;%s]")
		:format(x + w - 1.0, F("Ir"), F("Buscar em todos os itens"))
	local cats = catalogo.visible_categories()
	local cellw, cellh = 3.6, 1.15
	local cols = math.max(1, math.floor((w + 0.1) / cellw))
	cellw = (w + 0.1) / cols
	for i, c in ipairs(cats) do
		local cx = x + ((i - 1) % cols) * cellw
		local cy = 2.3 + math.floor((i - 1) / cols) * cellh
		local id = "cp_cat_" .. c.id
		if c.id == s.cat then
			out[#out + 1] = ("box[%.2f,%.2f;%.2f,%.2f;#3B8526]"):format(cx - 0.05, cy - 0.05, cellw, cellh - 0.05)
		end
		local icon = catalogo.icon_of(c)
		if icon then
			out[#out + 1] = ("item_image_button[%.2f,%.2f;1,1;%s;%s;]"):format(cx, cy, F(icon), id)
		end
		out[#out + 1] = ("button[%.2f,%.2f;%.2f,1;%s;%s]"):format(cx + 1.05, cy, cellw - 1.2, id, F(c.label))
	end
end

local function draw_ajustes(out, player, data, s, x, w, H)
	out[#out + 1] = ("label[%.2f,0.6;%s]"):format(x, F("Quantos itens por página?"))
	out[#out + 1] = ("button[%.2f,0.2;2.2,0.85;cp_voltar;%s]"):format(x + w - 2.2, F("Voltar"))
	local atual = per_page(player)
	for i, n in ipairs(LY.por_pagina_opcoes()) do
		local cx = x + ((i - 1) % 3) * 2.5
		local cy = 1.4 + math.floor((i - 1) / 3) * 1.3
		local id = "cp_n_" .. n
		if n == atual then out[#out + 1] = ("style[%s;bgcolor=#3B8526]"):format(id) end
		out[#out + 1] = ("button[%.2f,%.2f;2.3,1.1;%s;%d]"):format(cx, cy, id, n)
	end
	out[#out + 1] = ("label[%.2f,4.4;%s]"):format(x,
		F("Menos itens = quadros maiores (melhor para tocar no celular)."))
	if i3_mineleo.abrir_editor and minetest.check_player_privs(player, { server = true }) then
		out[#out + 1] = ("label[%.2f,5.4;%s]"):format(x, F("Administração"))
		out[#out + 1] = ("style[cp_editar_inv;bgcolor=#1E6FB8]button[%.2f,5.8;4.6,1.1;cp_editar_inv;%s]")
			:format(x, F("Editar inventário"))
		out[#out + 1] = ("tooltip[cp_editar_inv;%s]"):format(
			F("Muda os botões, posições, ícones e abas do inventário de todo mundo"))
	end
end

local VIEWS = { itens = draw_itens, cats = draw_cats, ajustes = draw_ajustes }
function i3_mineleo.register_view(name, fn) VIEWS[name] = fn end

function i3.items_panel(fs, player, data, H)
	local s = state(player)
	local x0 = data.inv_width + 0.1
	local pw = (data.panel_w or 8) - 0.2
	local out = {
		("box[%.2f,0;%.2f,%.2f;%s]"):format(x0, pw, H, LY.g("fundo_painel") or "#202227F2"),
		i3_mineleo.estilo_botoes("button,image_button", LY.g("fonte_botao"), LY.g("cor_botao") or "#3a3d45"),
		i3_mineleo.estilo_botoes("item_image_button", 15, "#2f3238"),
		-- cores dos botoes de navegacao (busca, paginas, voltar)
		"style[cp_buscar;bgcolor=#3B8526]style[cp_limpar;bgcolor=#8B2A2A]style[cp_voltar;bgcolor=#55606E]",
		"style[cp_prev,cp_next,cp_aprev,cp_anext,cp_mo_prev,cp_mo_next;bgcolor=#2D5F8A]",
	}
	local ok, err = pcall(VIEWS[s.view] or draw_itens, out, player, data, s, x0 + 0.15, pw - 0.3, H)
	if not ok then
		minetest.log("error", "[i3_mineleo] painel: " .. tostring(err))
		s.view = "itens"
	end
	fs(table.concat(out))
end

---------------------------------------------------------------------------
-- Cliques
---------------------------------------------------------------------------

local function on_item(player, s, i)
	local name = player:get_player_name()
	local list = catalogo.list(player, s.cat, s.busca)
	local item = list[(s.page - 1) * (s.n or PADRAO_N) + i]
	if not item or not minetest.registered_items[item] then return end
	if s.mode == "receita" or not catalogo.can_take(name) then
		local data = i3.data[name]
		if not data then return end
		local recipes, usages = get_recipes(player, item)
		data.query_item = item
		data.recipes, data.usages = recipes, usages
		data.rnum, data.unum, data.scrbar_rcp, data.scrbar_usg = 1, 1, 1, 1
		data.crafting_rcp, data.crafting_usg = nil, nil
		return
	end
	local stack = ItemStack(item)
	local count = s.mode == "um" and 1 or stack:get_stack_max()
	stack:set_count(count)
	local left = player:get_inventory():add_item("main", stack)
	if left:get_count() == count then
		s.msg = "Inventário cheio! Use a lixeira."
	else
		s.msg = ""
		catalogo.push_recent(player, item)
		minetest.sound_play("ui_click", { to_player = name, gain = 0.1 }, true)
	end
end

local handlers = {}
function i3_mineleo.register_fields(fn) handlers[#handlers + 1] = fn end

local function on_fields(player, formname, f)
	if formname ~= "" then return false end
	local s = state(player)
	local changed = false

	if f.cp_busca then s.busca_txt = f.cp_busca end
	if f.cp_buscar or f.key_enter_field == "cp_busca" then
		s.busca = ((f.cp_busca or ""):match("^%s*(.-)%s*$"))
		-- buscando na tela de categorias: procura em todos os itens
		if s.view == "cats" and s.busca ~= "" and catalogo.CAT_BY_ID.todos then s.cat = "todos" end
		s.page, s.msg, s.view, changed = 1, "", "itens", true
	elseif f.cp_limpar then
		s.busca, s.busca_txt, s.page, s.msg, changed = "", "", 1, "", true
	elseif f.cp_prev or f.cp_next then
		local list = catalogo.list(player, s.cat, s.busca)
		local pages = math.max(1, math.ceil(#list / (s.n or PADRAO_N)))
		s.page = (s.page or 1) + (f.cp_next and 1 or -1)
		if s.page > pages then s.page = 1 end
		if s.page < 1 then s.page = pages end
		changed = true
	elseif f.cp_modo then
		for i, m in ipairs(MODES) do
			if m == s.mode then s.mode = MODES[i % #MODES + 1]; break end
		end
		changed = true
	elseif f.cp_cats then
		s.view, changed = "cats", true
	elseif f.cp_ajustes then
		s.view, changed = "ajustes", true
	elseif f.cp_editar_inv then
		local name = player:get_player_name()
		if i3_mineleo.abrir_editor and minetest.check_player_privs(name, { server = true }) then
			minetest.after(0.1, i3_mineleo.abrir_editor, name)
		end
		return true
	elseif f.cp_voltar then
		s.view, changed = "itens", true
	else
		for k in pairs(f) do
			local cid = k:match("^cp_cat_(.+)$")
			if cid and catalogo.CAT_BY_ID[cid] then
				s.cat, s.page, s.busca, s.busca_txt, s.msg, s.view = cid, 1, "", "", "", "itens"
				changed = true
				break
			end
			local n = tonumber(k:match("^cp_n_(%d+)$"))
			if n then
				player:get_meta():set_int(META_N, n)
				s.page, s.view, changed = 1, "itens", true
				break
			end
			local i = tonumber(k:match("^cp_it_(%d+)$"))
			if i then
				on_item(player, s, i)
				changed = true
				break
			end
		end
	end
	if not changed then
		for _, fn in ipairs(handlers) do
			local ok, ret = pcall(fn, player, s, f)
			if not ok then
				minetest.log("error", "[i3_mineleo] clique: " .. tostring(ret))
			elseif ret then
				changed = true
				break
			end
		end
	end
	if changed then
		i3.set_fs(player)
		return true
	end
	return false
end

-- O I3 responde "tratado" a todo clique do inventario e a fila de quem
-- recebe os cliques para ali: este precisa rodar antes dele.
minetest.register_on_player_receive_fields(on_fields)
do
	local list = minetest.registered_on_player_receive_fields
	for i = #list, 1, -1 do
		if list[i] == on_fields then
			table.remove(list, i)
			table.insert(list, 1, on_fields)
			break
		end
	end
end
