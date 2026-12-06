-- Catalogo: pagina do inventario (unified_inventory) pensada para celular.
--
-- O item browser padrao do unified_inventory tem botoes pequenos (0,75) e,
-- com muitos mods, centenas de paginas. Esta pagina vira a tela padrao ao
-- abrir o inventario e mostra:
--   * botoes grandes de categoria com nome em portugues (Construcao, Moveis,
--     Luzes, Veiculos...), alem de Recentes e Todos;
--   * grade de itens maiores, com setas de pagina grandes;
--   * tocar num item coloca a pilha no inventario (ou 1 unidade, ou mostra a
--     receita, conforme o botao de modo);
--   * busca por nome (ignora acentos) e lixeira.
-- As outras abas do unified_inventory (craft, guia...) continuam na barra.

local ui = unified_inventory
local F = minetest.formspec_escape

local PAGE = "catalogo"
local RECENT_MAX = 32
local META_RECENT = "catalogo:recentes"

catalogo = {}

local CATEGORIES = {
	{ id = "recentes",    label = "Recentes",       icon = { "default:mese_crystal" } },
	{ id = "todos",       label = "Todos",          icon = { "default:chest" } },
	{ id = "construcao",  label = "Construção",     icon = { "default:brick" } },
	{ id = "cores",       label = "Cores",          icon = { "wool:magenta", "dye:magenta" } },
	{ id = "natureza",    label = "Natureza",       icon = { "default:dirt_with_grass" } },
	{ id = "plantas",     label = "Plantas",        icon = { "flowers:rose", "default:sapling" } },
	{ id = "moveis",      label = "Móveis",         icon = { "default:bookshelf" } },
	{ id = "portas",      label = "Portas/janelas", icon = { "doors:door_wood", "xpanes:pane_flat" } },
	{ id = "luzes",       label = "Luzes",          icon = { "default:torch", "default:meselamp" } },
	{ id = "casas",       label = "Casas",          icon = { "default:paper" } },
	{ id = "castelo",     label = "Castelo",        icon = { "castle_shields:shield_1", "default:stonebrick" } },
	{ id = "verao",       label = "Verão",          icon = { "summer:ombrellone_rosso", "default:sand" } },
	{ id = "jogos",       label = "Jogos",          icon = { "mychess:board", "default:diamond" } },
	{ id = "veiculos",    label = "Veículos",       icon = { "boats:boat", "carts:cart" } },
	{ id = "bichos",      label = "Bichos",         icon = { "mobs:lasso", "mobs:egg", "default:apple" } },
	{ id = "ferramentas", label = "Ferramentas",    icon = { "default:pick_diamond" } },
	{ id = "comida",      label = "Comida",         icon = { "farming:bread", "default:apple" } },
	{ id = "outros",      label = "Outros",         icon = { "default:stick" } },
}
local CAT_BY_ID = {}
for i, c in ipairs(CATEGORIES) do
	c.index = i
	CAT_BY_ID[c.id] = c
end

local MODES = { "pilha", "um", "receita" }
local MODE_LABEL = { pilha = "Pegar: pilha", um = "Pegar: 1", receita = "Ver receita" }

---------------------------------------------------------------------------
-- Classificacao dos itens
---------------------------------------------------------------------------

local function set(list)
	local t = {}
	for _, v in ipairs(list) do t[v] = true end
	return t
end

local JOGOS = set({ "my_game_pieces", "mycanadiancheckers", "mycheckers", "mychess",
	"myconnect4", "mydiamondblock", "mydraughts", "mygomoku", "mylittle_bg", "mymazes",
	"mypachisi", "mypirinola", "mypitfall", "mys_n_l", "mys_n_l_mini", "mytrouble", "myuno" })
local VEICULOS = set({ "airutils", "steampunk_blimp", "ww1_planes_lib", "albatros_d5",
	"sopwith_f1_camel", "supercub", "hidroplane", "bike", "hangglider", "boats", "carts",
	"elevator", "travelnet" })
local BICHOS = set({ "animalia", "creatura", "mobs", "mobs_monster", "mobs_animal",
	"mobs_npc", "dmobs", "working_villagers", "working_villages", "mob_spawn_panel",
	"visual_harm_1ndicators" })
local LUZES = set({ "lanterns", "ilights", "simple_streetlights", "castle_lighting" })
local PORTAS = set({ "doors", "xpanes", "odw", "lsw", "dsw" })
local MOVEIS = set({ "modern", "decor_api", "bench_n_stuff", "beds", "christmastree" })
local CORES = set({ "colored_concrete", "x_clay", "wool", "dye", "unifieddyes" })
local PLANTAS = set({ "herbs", "flowers" })
local CONSTRUCAO = set({ "moreblocks", "mt_expansion", "mypaths", "stairs", "walls" })

-- Palavras do nome tecnico (separadas por "_") que indicam a categoria.
local PALAVRAS_FERRAMENTA = set({ "pick", "shovel", "axe", "sword", "hoe", "bucket",
	"screwdriver", "wrench", "hammer", "key" })
local PALAVRAS_PORTA = set({ "door", "doors", "window", "windows", "gate", "pane",
	"trapdoor", "hatch" })
local PALAVRAS_MOVEL = set({ "chair", "chairs", "table", "tables", "bench", "sofa",
	"shelf", "shelves", "bookshelf", "cabinet", "wardrobe", "chest", "drawer", "drawers",
	"desk", "stool", "couch", "armchair", "bed", "closet", "nightstand", "cupboard" })
-- Materiais de construcao dentro de mods de moveis (pisos, telhas...).
local PALAVRAS_CONSTRUCAO = set({ "tile", "tiles", "parquet", "linoleum", "block", "brick",
	"bricks", "plank", "planks", "wallpaper", "plaster", "roof", "path", "cobble", "banister",
	"doorjamb", "slope", "feldweg" })
local PALAVRAS_MINERAL = set({ "lump", "ingot", "crystal", "diamond", "coal", "fragment",
	"shard", "flint", "clay", "obsidian", "mese" })

local GRUPOS_PLANTA = { "flora", "flower", "sapling", "leaves", "plant", "seed", "grass",
	"dry_grass", "mushroom", "vines", "leafdecay" }
local GRUPOS_NATUREZA = { "soil", "sand", "stone", "tree", "ore", "snowy", "ice",
	"gravel", "water", "lava", "liquid", "crumbly" }
local GRUPOS_CONSTRUCAO = { "stair", "slab", "wall", "fence" }
local DRAWTYPES_BLOCO = set({ "normal", "glasslike", "glasslike_framed",
	"glasslike_framed_optional", "allfaces", "allfaces_optional" })

local function mod_of(name, def)
	local mod = def and def.mod_origin
	if not mod or mod == "" or mod == "??" then
		mod = name:match("^([^:]+):") or ""
	end
	return mod
end

local function any_group(groups, list)
	for _, g in ipairs(list) do
		if (groups[g] or 0) ~= 0 then return true end
	end
	return false
end

local function has_group_prefix(groups, prefix)
	for k, v in pairs(groups) do
		if v ~= 0 and k:sub(1, #prefix) == prefix then return true end
	end
	return false
end

local function has_word(name, words)
	local short = name:match(":(.*)$") or name
	for w in short:gmatch("[^_]+") do
		if words[w] then return true end
	end
	return false
end

local function categorize(name, def)
	local mod = mod_of(name, def)
	local g = def.groups or {}

	if name:find("^garrafa_tesouro:deed_") then return "casas" end
	if JOGOS[mod] then return "jogos" end
	if VEICULOS[mod] or mod:find("^automobiles_") or mod:find("^advtrains") then
		return "veiculos"
	end
	if mod == "summer" then return "verao" end
	if LUZES[mod] then return "luzes" end
	if has_group_prefix(g, "food_") or (g.food or 0) ~= 0 or (g.eatable or 0) ~= 0 then
		return "comida"
	end
	if BICHOS[mod] or (g.spawn_egg or 0) ~= 0 then return "bichos" end
	if def.type == "tool" or (g.tool or 0) ~= 0 or mod:find("^worldedit")
			or (def.type ~= "node" and has_word(name, PALAVRAS_FERRAMENTA)) then
		return "ferramentas"
	end
	if def.liquidtype and def.liquidtype ~= "none" then return "natureza" end
	if (def.light_source or 0) > 0 then return "luzes" end
	if mod:find("^castle_") or mod == "anvil" then return "castelo" end
	if PORTAS[mod] or (g.door or 0) ~= 0 or (g.trapdoor or 0) ~= 0
			or has_word(name, PALAVRAS_PORTA) then
		return "portas"
	end
	if CORES[mod] or (g.dye or 0) ~= 0 or (g.wool or 0) ~= 0 then return "cores" end
	if any_group(g, GRUPOS_CONSTRUCAO) then return "construcao" end
	if has_word(name, PALAVRAS_MOVEL) then return "moveis" end
	if MOVEIS[mod] then
		return has_word(name, PALAVRAS_CONSTRUCAO) and "construcao" or "moveis"
	end
	if PLANTAS[mod] or any_group(g, GRUPOS_PLANTA) then return "plantas" end
	if CONSTRUCAO[mod] then return "construcao" end
	if any_group(g, GRUPOS_NATUREZA) or has_word(name, PALAVRAS_MINERAL) then
		return "natureza"
	end
	if def.type == "node" and DRAWTYPES_BLOCO[def.drawtype or "normal"] then
		return "construcao"
	end
	return "outros"
end
catalogo.categorize = categorize

---------------------------------------------------------------------------
-- Listas
---------------------------------------------------------------------------

local all_items
local by_cat

local function build()
	all_items, by_cat = {}, {}
	for _, c in ipairs(CATEGORIES) do by_cat[c.id] = {} end
	for name, def in pairs(minetest.registered_items) do
		if ui.is_itemdef_listable(def) then
			all_items[#all_items + 1] = name
		end
	end
	-- Por mod e depois por nome: itens parecidos ficam juntos.
	local mods = {}
	for _, name in ipairs(all_items) do
		mods[name] = mod_of(name, minetest.registered_items[name])
	end
	table.sort(all_items, function(a, b)
		if mods[a] ~= mods[b] then return mods[a] < mods[b] end
		return a < b
	end)
	for _, name in ipairs(all_items) do
		local c = categorize(name, minetest.registered_items[name])
		local list = by_cat[c]
		list[#list + 1] = name
	end
	by_cat.todos = all_items
end

local function ensure_built()
	if not all_items then build() end
end

function catalogo.counts()
	ensure_built()
	local out = {}
	for _, c in ipairs(CATEGORIES) do
		if c.id ~= "recentes" then
			out[#out + 1] = c.id .. "=" .. #by_cat[c.id]
		end
	end
	return #all_items, table.concat(out, " ")
end

local function icon_of(cat)
	for _, name in ipairs(cat.icon) do
		if minetest.registered_items[name] then return name end
	end
	local list = by_cat and by_cat[cat.id]
	return list and list[1] or nil
end

-- Busca: sem acentos e sem maiusculas, no nome tecnico e na descricao
-- traduzida para o idioma do jogador.
local ACENTOS = {
	["á"] = "a", ["à"] = "a", ["â"] = "a", ["ã"] = "a", ["ä"] = "a",
	["Á"] = "a", ["À"] = "a", ["Â"] = "a", ["Ã"] = "a", ["Ä"] = "a",
	["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e",
	["É"] = "e", ["È"] = "e", ["Ê"] = "e", ["Ë"] = "e",
	["í"] = "i", ["ì"] = "i", ["î"] = "i", ["ï"] = "i",
	["Í"] = "i", ["Ì"] = "i", ["Î"] = "i", ["Ï"] = "i",
	["ó"] = "o", ["ò"] = "o", ["ô"] = "o", ["õ"] = "o", ["ö"] = "o",
	["Ó"] = "o", ["Ò"] = "o", ["Ô"] = "o", ["Õ"] = "o", ["Ö"] = "o",
	["ú"] = "u", ["ù"] = "u", ["û"] = "u", ["ü"] = "u",
	["Ú"] = "u", ["Ù"] = "u", ["Û"] = "u", ["Ü"] = "u",
	["ç"] = "c", ["Ç"] = "c", ["ñ"] = "n", ["Ñ"] = "n",
}
local function normalize(s)
	s = minetest.strip_colors(s or ""):lower()
	return (s:gsub("\195[\128-\191]", function(c) return ACENTOS[c] or c end))
end
catalogo.normalize = normalize

local function player_lang(pname)
	local info = minetest.get_player_information(pname)
	return info and info.lang_code ~= "" and info.lang_code or "en"
end

local function translated_desc(name, lang)
	local def = minetest.registered_items[name]
	local desc = def and def.description or name
	return minetest.get_translated_string(lang, desc)
end

-- A maioria dos mods so tem nome em ingles: palavras comuns em portugues
-- tambem procuram o equivalente em ingles ("tijolo" acha "brick").
local SINONIMOS = {
	tijolo = { "brick" }, madeira = { "wood", "plank" }, tabua = { "plank" },
	pedra = { "stone", "cobble" }, vidro = { "glass" }, porta = { "door" },
	janela = { "window" }, portao = { "gate" }, cama = { "bed" }, cadeira = { "chair" },
	mesa = { "table" }, sofa = { "sofa", "couch" }, armario = { "cabinet", "wardrobe", "cupboard" },
	estante = { "shelf" }, bau = { "chest" }, luz = { "light", "lamp", "lantern", "torch" },
	lampada = { "lamp", "light" }, luminaria = { "lamp", "light" }, lanterna = { "lantern" },
	tocha = { "torch" }, poste = { "streetlight", "pole", "post" }, vela = { "candle" },
	flor = { "flower" }, arvore = { "tree", "sapling" }, folha = { "leaves" },
	muda = { "sapling" }, grama = { "grass" }, terra = { "dirt" }, areia = { "sand" },
	agua = { "water" }, neve = { "snow" }, gelo = { "ice" }, cerca = { "fence" },
	escada = { "ladder", "stair" }, degrau = { "stair" }, laje = { "slab" },
	telhado = { "roof" }, caminho = { "path" }, concreto = { "concrete" },
	argila = { "clay" }, la = { "wool" }, tinta = { "dye" }, corante = { "dye" },
	ferro = { "iron", "steel" }, aco = { "steel" }, ouro = { "gold" },
	diamante = { "diamond" }, carvao = { "coal" }, cobre = { "copper" },
	carro = { "car", "beetle", "buggy", "coupe", "roadster", "automobile" },
	moto = { "motorcycle", "vespa" }, aviao = { "plane", "albatros", "sopwith", "supercub" },
	barco = { "boat" }, trem = { "train", "wagon", "locomotive" }, trilho = { "rail", "track" },
	bicicleta = { "bike" }, cavalo = { "horse" }, vaca = { "cow" }, ovelha = { "sheep" },
	galinha = { "chicken" }, porco = { "pig" }, gato = { "cat" }, lobo = { "wolf" },
	cachorro = { "dog", "wolf" }, ovo = { "egg", "spawn" }, peixe = { "fish" },
	dragao = { "dragon" }, comida = { "food" }, pao = { "bread" }, maca = { "apple" },
	espada = { "sword" }, picareta = { "pick" }, pa = { "shovel" }, machado = { "axe" },
	enxada = { "hoe" }, balde = { "bucket" }, xadrez = { "chess" },
	damas = { "checkers", "draughts" }, dado = { "dice" }, castelo = { "castle" },
	escudo = { "shield" }, banco = { "bench" }, ["guarda-sol"] = { "umbrella", "ombrellone" },
	sombrinha = { "umbrella", "ombrellone" }, piscina = { "pool" }, boia = { "float", "salvag" },
	escorregador = { "slide" }, praia = { "beach" }, tapete = { "carpet", "rug" },
	espelho = { "mirror" }, banheira = { "bathtub" }, privada = { "toilet" },
	vaso = { "toilet", "pot" }, pia = { "sink" }, geladeira = { "fridge", "refrigerator" },
	fogao = { "stove", "cooker" }, forno = { "furnace", "oven" }, livro = { "book" },
	papel = { "paper" }, placa = { "sign" }, casa = { "deed", "house" },
	quadro = { "painting", "picture" }, relogio = { "clock" }, pilar = { "pillar" },
}

local function search_terms(q)
	-- Busca curta ("pa") so pelos sinonimos: o texto puro acharia de tudo.
	local terms = (#q >= 3 or not SINONIMOS[q]) and { q } or {}
	for key, list in pairs(SINONIMOS) do
		-- palavra inteira, ou o comeco dela a partir de 3 letras ("tijol")
		if key == q or (#q >= 3 and key:sub(1, #q) == q) then
			for _, t in ipairs(list) do terms[#terms + 1] = t end
		end
	end
	return terms
end

local search_text = {} -- lang -> item -> texto normalizado
local function search(query, lang)
	ensure_built()
	local terms = search_terms(normalize(query))
	local cache = search_text[lang]
	if not cache then
		cache = {}
		search_text[lang] = cache
	end
	local out = {}
	for _, name in ipairs(all_items) do
		local text = cache[name]
		if not text then
			text = normalize(name .. " " .. translated_desc(name, lang))
			cache[name] = text
		end
		for _, t in ipairs(terms) do
			if text:find(t, 1, true) then
				out[#out + 1] = name
				break
			end
		end
	end
	return out
end
catalogo.search = search

local function get_recent(player)
	local out = {}
	local s = player:get_meta():get_string(META_RECENT)
	for name in s:gmatch("[^,]+") do
		local def = minetest.registered_items[name]
		if def and ui.is_itemdef_listable(def) then out[#out + 1] = name end
	end
	return out
end

local function push_recent(player, item)
	local list = { item }
	for _, name in ipairs(get_recent(player)) do
		if name ~= item and #list < RECENT_MAX then list[#list + 1] = name end
	end
	player:get_meta():set_string(META_RECENT, table.concat(list, ","))
end

---------------------------------------------------------------------------
-- Estado por jogador
---------------------------------------------------------------------------

local state = {}

local function get_state(player)
	local pname = player:get_player_name()
	local s = state[pname]
	if not s then
		s = { page = 1, mode = "pilha", busca = "", busca_txt = "", msg = "" }
		s.cat = #get_recent(player) > 0 and "recentes" or "construcao"
		state[pname] = s
	end
	return s
end

minetest.register_on_leaveplayer(function(player)
	state[player:get_player_name()] = nil
end)

local function current_list(player, s)
	ensure_built()
	if s.busca ~= "" then
		return search(s.busca, player_lang(player:get_player_name())),
			"Busca: \"" .. s.busca .. "\""
	end
	if s.cat == "recentes" then
		return get_recent(player), CAT_BY_ID.recentes.label
	end
	return by_cat[s.cat] or all_items, CAT_BY_ID[s.cat].label
end

---------------------------------------------------------------------------
-- Formspec
---------------------------------------------------------------------------

local function first_line(s)
	return (s or ""):match("^[^\n]*")
end

-- Corta um texto em n letras sem quebrar acentos (UTF-8).
local function cut(text, n)
	local out, count = {}, 0
	for ch in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
		count = count + 1
		if count > n then
			return table.concat(out) .. "..."
		end
		out[count] = ch
	end
	return text
end

-- Itens grandes para tocar com o dedo no celular: cada quadro tem 1,9 de
-- lado (o inventario normal usa 0,75). Na tela cheia cabem 5 x 4 = 20.
local ITEM_SPC = 2.0
local ITEM_BTN = 1.9
-- Botoes de categoria e do cabecalho
local CAT_H = 0.95
local CAT_SPC = 1.05
local HEAD_H = 0.95

local function layout(style)
	local lite = style.is_lite_mode
	local slot = ui.imgscale or 1.25
	local L = {
		left_x = style.std_inv_x,
		head_y = lite and 0.15 or 0.25,
		grid_y = lite and 1.3 or 1.4,
		right_x = style.page_x - 0.1,
		slot = slot,
	}
	-- A barra rapida (8 espacos do inventario) fica embaixo da grade, acima
	-- dos botoes de abas quando eles ficam embaixo (tela cheia).
	local bottom = style.formh - 0.2
	if style.main_button_x < style.page_x then
		bottom = style.main_button_y - 0.15
	end
	L.hotbar_y = bottom - slot
	L.cols = math.max(1, math.floor((L.right_x - 0.15 - L.left_x + 0.1) / ITEM_SPC))
	L.rows = math.max(1, math.floor((L.hotbar_y - 0.15 - L.grid_y + 0.1) / ITEM_SPC))
	L.per_page = L.cols * L.rows
	L.grid_w = L.cols * ITEM_SPC - 0.1
	L.right_w = style.formw - L.right_x - 0.25
	return L
end

local function get_formspec(player, style)
	local pname = player:get_player_name()
	local s = get_state(player)
	local list, title = current_list(player, s)
	local L = layout(style)
	s.per_page = L.per_page

	local pages = math.max(1, math.ceil(#list / L.per_page))
	s.page = math.max(1, math.min(s.page, pages))

	-- Sem o inventario 8x4 do Unified Inventory (draw_inventory = false):
	-- o espaco vai para itens maiores. listcolors transparente e o mesmo que
	-- o Unified Inventory usa, para aparecer o fundo dos espacos.
	local fs = { "listcolors[#00000000;#00000000]" }
	local function add(str) fs[#fs + 1] = str end

	-- Cabecalho: titulo e pagina a esquerda; modo, anterior e proxima a direita
	local hx, hy = L.left_x, L.head_y
	local gx_end = hx + L.grid_w
	add(("label[%f,%f;%s]"):format(hx, hy + 0.2, F(cut(title, 18) .. " (" .. #list .. ")")))
	add(("label[%f,%f;%s]"):format(hx, hy + 0.72, F("Página " .. s.page .. " de " .. pages)))
	add(("button[%f,%f;2.3,%f;catalogo_modo;%s]"):format(
		gx_end - 5.6, hy, HEAD_H, F(MODE_LABEL[s.mode])))
	add(("image_button[%f,%f;1.5,%f;ui_left_icon.png;catalogo_prev;]"):format(
		gx_end - 3.15, hy, HEAD_H))
	add(("image_button[%f,%f;1.5,%f;ui_right_icon.png;catalogo_next;]"):format(
		gx_end - 1.5, hy, HEAD_H))
	add("tooltip[catalogo_prev;Página anterior]tooltip[catalogo_next;Próxima página]")

	-- Grade de itens
	local first = (s.page - 1) * L.per_page
	for i = 1, L.per_page do
		local name = list[first + i]
		if not name then break end
		local col = (i - 1) % L.cols
		local row = math.floor((i - 1) / L.cols)
		add(("item_image_button[%f,%f;%f,%f;%s;catalogo_it_%d;]"):format(
			L.left_x + col * ITEM_SPC, L.grid_y + row * ITEM_SPC, ITEM_BTN, ITEM_BTN, name, i))
		local def = minetest.registered_items[name]
		add(("tooltip[catalogo_it_%d;%s]"):format(i, F(first_line(def and def.description))))
	end
	if #list == 0 then
		local msg = s.cat == "recentes" and s.busca == ""
			and "Os itens que você pegar aparecem aqui."
			or "Nada encontrado."
		add(("label[%f,%f;%s]"):format(L.left_x, L.grid_y + 0.5, F(msg)))
	end

	-- Barra rapida do jogador (o inventario inteiro fica na aba de craft)
	add(ui.make_inv_img_grid(L.left_x, L.hotbar_y, 8, 1, true))
	add(("list[current_player;main;%f,%f;8,1;]"):format(
		L.left_x + ui.list_img_offset, L.hotbar_y + ui.list_img_offset))

	-- Painel da direita: busca, categorias, lixeira
	local rx, rw = L.right_x, L.right_w
	local y = L.head_y
	add(("field[%f,%f;%f,%f;catalogo_busca;;%s]"):format(rx, y, rw - 2.35, HEAD_H, F(s.busca_txt)))
	add("field_close_on_enter[catalogo_busca;false]")
	add(("button[%f,%f;1.3,%f;catalogo_buscar;Buscar]"):format(rx + rw - 2.3, y, HEAD_H))
	add(("button[%f,%f;0.95,%f;catalogo_limpar;X]"):format(rx + rw - 0.95, y, HEAD_H))
	add("tooltip[catalogo_limpar;Limpar busca]")
	y = L.grid_y

	local selected = s.busca == "" and s.cat or nil
	if style.is_lite_mode then
		-- Tela pequena (modo lite): lista suspensa em vez dos botoes.
		local labels, idx = {}, 1
		for i, c in ipairs(CATEGORIES) do
			labels[i] = F(c.label)
			if c.id == s.cat then idx = i end
		end
		add(("dropdown[%f,%f;%f,%f;catalogo_dd;%s;%d;true]"):format(
			rx, y, rw, HEAD_H, table.concat(labels, ","), idx))
		y = y + HEAD_H + 0.2
	else
		local ccols = 2
		local cell_w = (rw - 0.1 * (ccols - 1)) / ccols
		local text_w = cell_w - CAT_H - 0.05
		for i, c in ipairs(CATEGORIES) do
			local col = (i - 1) % ccols
			local row = math.floor((i - 1) / ccols)
			local x = rx + col * (cell_w + 0.1)
			local cy = y + row * CAT_SPC
			local ico_id, txt_id = "catalogo_ico_" .. c.id, "catalogo_cat_" .. c.id
			if c.id == selected then
				add(("style[%s,%s;bgcolor=#4a9a5a;textcolor=#ffffff]"):format(ico_id, txt_id))
			end
			local icon = icon_of(c)
			if icon then
				add(("item_image_button[%f,%f;%f,%f;%s;%s;]"):format(x, cy, CAT_H, CAT_H, icon, ico_id))
			else
				add(("button[%f,%f;%f,%f;%s;]"):format(x, cy, CAT_H, CAT_H, ico_id))
			end
			add(("button[%f,%f;%f,%f;%s;%s]"):format(
				x + CAT_H + 0.05, cy, text_w, CAT_H, txt_id, F(c.label)))
		end
		y = y + math.ceil(#CATEGORIES / ccols) * CAT_SPC + 0.1
	end

	if ui.trash_enabled or ui.is_creative(pname) or minetest.get_player_privs(pname).give then
		add(ui.make_trash_slot(rx, y))
		add(("label[%f,%f;%s]"):format(rx + L.slot + 0.15, y + 0.3, F("Lixeira: arraste aqui")))
	end
	if s.msg ~= "" then
		add(("label[%f,%f;%s]"):format(rx + L.slot + 0.15, y + 0.85, F(s.msg)))
	end

	return { formspec = table.concat(fs), draw_inventory = false, draw_item_list = false }
end
catalogo.get_formspec = get_formspec

ui.register_page(PAGE, { get_formspec = get_formspec })
ui.register_button(PAGE, {
	type = "image",
	image = "ui_category_all.png",
	tooltip = "Catálogo de itens",
})
-- Botao do catalogo primeiro na barra de abas.
table.insert(ui.buttons, 1, table.remove(ui.buttons))
-- Abrir o inventario cai direto no catalogo.
ui.default = PAGE

---------------------------------------------------------------------------
-- Cliques
---------------------------------------------------------------------------

local function can_take(pname)
	return ui.is_creative(pname) or minetest.get_player_privs(pname).give
end

local function on_item(player, s, idx)
	local pname = player:get_player_name()
	local list = current_list(player, s)
	local name = list[(s.page - 1) * (s.per_page or 20) + idx]
	local def = name and minetest.registered_items[name]
	if not def then return end
	local short = first_line(translated_desc(name, player_lang(pname)))
	short = cut(short, 28)

	if s.mode == "receita" or not can_take(pname) then
		ui.current_item[pname] = ItemStack(name)
		ui.alternate[pname] = 1
		ui.set_inventory_formspec(player, "craftguide")
		return true
	end

	local stack = ItemStack(name)
	local count = s.mode == "um" and 1 or stack:get_stack_max()
	stack:set_count(count)
	local left = player:get_inventory():add_item("main", stack)
	if left:get_count() == count then
		s.msg = "Inventário cheio! Use a lixeira."
		minetest.chat_send_player(pname, "Inventário cheio: arraste algo para a lixeira.")
	else
		s.msg = "Pegou: " .. short .. " x" .. (count - left:get_count())
		push_recent(player, name)
		minetest.sound_play("ui_click", { to_player = pname, gain = 0.1 }, true)
	end
	return false
end

minetest.register_on_player_receive_fields(function(player, formname, fields)
	if formname ~= "" then return end
	local pname = player:get_player_name()
	if ui.current_page[pname] ~= PAGE then return end
	local s = get_state(player)
	local changed = false

	if fields.catalogo_busca then s.busca_txt = fields.catalogo_busca end

	if fields.catalogo_buscar or fields.key_enter_field == "catalogo_busca" then
		s.busca = (fields.catalogo_busca or ""):match("^%s*(.-)%s*$")
		s.page, s.msg, changed = 1, "", true
	elseif fields.catalogo_limpar then
		s.busca, s.busca_txt, s.page, s.msg, changed = "", "", 1, "", true
	elseif fields.catalogo_prev or fields.catalogo_next then
		local list = current_list(player, s)
		local pages = math.max(1, math.ceil(#list / (s.per_page or 20)))
		s.page = s.page + (fields.catalogo_next and 1 or -1)
		if s.page > pages then s.page = 1 end -- da volta
		if s.page < 1 then s.page = pages end
		changed = true
	elseif fields.catalogo_modo then
		for i, m in ipairs(MODES) do
			if m == s.mode then
				s.mode = MODES[i % #MODES + 1]
				break
			end
		end
		changed = true
	else
		for k in pairs(fields) do
			local cid = k:match("^catalogo_cat_(.+)$") or k:match("^catalogo_ico_(.+)$")
			if cid and CAT_BY_ID[cid] then
				s.cat, s.page, s.busca, s.busca_txt, s.msg = cid, 1, "", "", ""
				changed = true
				break
			end
			local idx = k:match("^catalogo_it_(%d+)$")
			if idx then
				if on_item(player, s, tonumber(idx)) then return true end
				changed = true
				break
			end
		end
		local dd = tonumber(fields.catalogo_dd)
		if not changed and dd and CATEGORIES[dd] and CATEGORIES[dd].id ~= s.cat then
			s.cat, s.page, s.busca, s.busca_txt, s.msg = CATEGORIES[dd].id, 1, "", "", ""
			changed = true
		end
	end

	if changed then
		ui.set_inventory_formspec(player, PAGE)
		return true
	end
end)

minetest.register_on_mods_loaded(function()
	minetest.after(1, function()
		local total, detail = catalogo.counts()
		minetest.log("action", ("[catalogo] %d itens; por categoria: %s"):format(total, detail))
	end)
end)
