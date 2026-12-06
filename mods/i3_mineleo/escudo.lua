-- Visual das maos (so aparencia, nao muda o que voce segura de verdade).
--
--  * Mao direita: o 3D Armor (wieldview) desenha o item da mao. Aqui:
--      - se o jogador escolheu uma arma/tocha para a direita, ela aparece
--        SEMPRE (prioridade sobre o que esta segurando);
--      - sem escolha, aparece o que segura, MENOS blocos de construcao
--        (segurando bloco a mao fica vazia; tocha e luz continuam).
--  * Mao esquerda: uma peca 3D presa no braco esquerdo com a arma/tocha
--    escolhida para a esquerda ou, sem escolha, o escudo vestido (grande).
--
-- Escolha no inventario: vista "maos" (botao Mãos, ou no espaco do escudo).
-- Ajuste (admin, priv server), se ficar fora do lugar:
--   /escudo_ajuste <x> <y> <z> [tamanho] [giro] [virar]  escudo na esquerda (virar 180 = desvira)
--   /mao_ajuste <x> <y> <z> [tamanho] [rx] [ry] [rz]   arma na esquerda
--   /tocha_ajuste <x> <y> <z> [tamanho] [rx] [ry] [rz] tocha 3D (as duas maos)
-- x, y, z em decimos de bloco a partir do ombro.

local F = minetest.formspec_escape
local storage = minetest.get_mod_storage()
local KEY = "i3_mineleo:maos"

local function num(k, d) return tonumber(storage:get_string(k)) or d end

local function conf_escudo()
	return num("esc3_x", 2.7), num("esc3_y", 4.5), num("esc3_z", 0), num("esc3_tam", 0.4), num("esc3_giro", 90), num("esc3_virar", 180)
end
local function conf_arma()
	return num("arma_x", 0), num("arma_y", 6.5), num("arma_z", 1.5), num("arma_tam", 0.3),
		num("arma_rx", 90), num("arma_ry", 0), num("arma_rz", -45)
end

local function conf_tocha()
	return num("tocha_x", 0), num("tocha_y", 4.5), num("tocha_z", 0.5), num("tocha_tam", 7),
		num("tocha_rx", 180), num("tocha_ry", 0), num("tocha_rz", 0)
end

---------------------------------------------------------------------------
-- Escolha do jogador
---------------------------------------------------------------------------

local cache = {}
local function maos(player)
	local name = player:get_player_name()
	if not cache[name] then
		local t = minetest.deserialize(player:get_meta():get_string(KEY))
		cache[name] = type(t) == "table" and t or {}
	end
	return cache[name]
end
local function salvar(player)
	local t = maos(player)
	player:get_meta():set_string(KEY, next(t) and minetest.serialize(t) or "")
end
i3_mineleo.maos = maos

-- Lista: armas e tochas (e escudos, para a esquerda).
local ARMAS, TOCHAS, ESCUDOS = {}, {}, {}
local PADROES = { "sword", "espada", "bow", "arco", "spear", "lanca", "axe", "machado", "dagger", "faca",
	"knife", "mace", "hammer", "martelo", "katana", "staff", "wand", "cajado", "crossbow", "trident", "scythe",
	"club", "warhammer", "halberd", "battleaxe", "sabre", "saber", "rapier" }

local function eh_arma(name, def)
	local g = def.groups or {}
	if g.sword or g.weapon or g.bow or g.spear then return true end
	local base = name:match(":(.+)$") or name
	for _, p in ipairs(PADROES) do
		if base:find(p, 1, true) then return true end
	end
	return false
end

minetest.register_on_mods_loaded(function()
	for name, def in pairs(minetest.registered_items) do
		local g = def.groups or {}
		if g.not_in_creative_inventory ~= 1 and name ~= "" then
			local base = name:match(":(.+)$") or name
			if g.armor_shield and g.armor_shield > 0 then
				ESCUDOS[#ESCUDOS + 1] = name
			elseif base:find("torch", 1, true) or base:find("tocha", 1, true) or base:find("lantern", 1, true) then
				TOCHAS[#TOCHAS + 1] = name
			elseif minetest.registered_tools[name] and eh_arma(name, def) then
				ARMAS[#ARMAS + 1] = name
			end
		end
	end
	table.sort(ARMAS)
	table.sort(TOCHAS)
	table.sort(ESCUDOS)
end)

-- O 3D Armor tambem pinta o escudo achatado na textura do boneco: com a
-- peca 3D no braco ficavam dois escudos. A pintura sai (a protecao fica).
minetest.register_on_mods_loaded(function()
	if not minetest.global_exists("armor") then return end
	for name, def in pairs(minetest.registered_items) do
		if (def.groups or {}).armor_shield and def.texture ~= "blank.png" then
			local tex = (def.texture or name:gsub("%:", "_")):gsub("%.png$", "")
			minetest.override_item(name, { texture = "blank.png", preview = def.preview or (tex .. "_preview.png") })
		end
	end
end)

---------------------------------------------------------------------------
-- Tocha 3D animada (com luz) presa na mao
---------------------------------------------------------------------------

-- Tocha = bloco que da luz e e desenhado com modelo 3D (mesh). Se o desenho
-- tem animacao (chama), a peca troca de quadro sozinha.
local QUADROS = { ["default_torch_on_floor_animated.png"] = 16 }
local tocha_cache = {}
local function tocha_info(item)
	if tocha_cache[item] ~= nil then return tocha_cache[item] or nil end
	local def = minetest.registered_nodes[item]
	local info = false
	if def and (def.light_source or 0) > 0 and def.drawtype == "mesh" and def.mesh and def.tiles then
		local t = def.tiles[1]
		local nome = type(t) == "table" and t.name or t
		if type(nome) == "string" and nome ~= "" then
			local frames = 1
			if type(t) == "table" and t.animation and t.animation.type == "vertical_frames" then
				frames = QUADROS[nome] or (nome:find("_animated%.png$") and 16) or 1
			end
			local quadro = type(t) == "table" and t.animation and t.animation.length or 1
			info = { mesh = def.mesh, tex = nome, frames = frames, passo = quadro / math.max(1, frames) }
		end
	end
	tocha_cache[item] = info
	return info or nil
end
i3_mineleo.tocha_info = tocha_info

local animadas = {} -- objeto -> { info, quadro }

local function luz(o, item)
	local wl = rawget(_G, "wielded_light")
	if wl and wl.track_item_entity then pcall(wl.track_item_entity, o, "i3m_tocha", item) end
end

-- Poe a tocha (ou outro item) numa peca ja presa ao braco.
local function vestir_peca(o, item)
	local info = tocha_info(item)
	if info then
		local _, _, _, tam = conf_tocha()
		o:set_properties({ visual = "mesh", mesh = info.mesh, wield_item = "",
			textures = { info.frames > 1 and (info.tex .. "^[verticalframe:" .. info.frames .. ":0") or info.tex },
			visual_size = { x = tam, y = tam, z = tam }, glow = 14 })
		animadas[o] = info.frames > 1 and { info = info, q = 0, t = 0 } or nil
		luz(o, item)
	else
		o:set_properties({ visual = "wielditem", wield_item = item, textures = {}, glow = 0 })
		animadas[o] = nil
	end
	return info ~= nil
end

minetest.register_globalstep(function(dtime)
	for o, a in pairs(animadas) do
		if not o:get_pos() then
			animadas[o] = nil
		else
			a.t = a.t + dtime
			if a.t >= a.info.passo then
				a.t = 0
				a.q = (a.q + 1) % a.info.frames
				o:set_properties({ textures = { a.info.tex .. "^[verticalframe:" .. a.info.frames .. ":" .. a.q } })
			end
		end
	end
end)

---------------------------------------------------------------------------
-- Mao direita (wieldview do 3D Armor)
---------------------------------------------------------------------------

minetest.register_entity("i3_mineleo:tocha_dir", {
	initial_properties = {
		visual = "wielditem", wield_item = "", physical = false, pointable = false, static_save = false,
		collisionbox = { 0, 0, 0, 0, 0, 0 }, selectionbox = { 0, 0, 0, 0, 0, 0 },
	},
	on_step = function(self)
		if not self.object:get_attach() then self.object:remove() end
	end,
})

local direita = {} -- nome -> { obj, item }

local function tocha_direita(player, item)
	local name = player:get_player_name()
	local d = direita[name]
	if not item then
		if d and d.obj:get_pos() then d.obj:remove() end
		direita[name] = nil
		return
	end
	if d and d.obj:get_pos() and d.item == item then return end
	if not (d and d.obj:get_pos()) then
		local o = minetest.add_entity(player:get_pos(), "i3_mineleo:tocha_dir")
		if not o then return end
		d = { obj = o }
		direita[name] = d
	end
	d.item = item
	vestir_peca(d.obj, item)
	local x, y, z, _, rx, ry, rz = conf_tocha()
	d.obj:set_attach(player, "Arm_Right", { x = -x, y = y, z = z }, { x = rx, y = -ry, z = -rz })
end

local function item_direita(player)
	local esc = maos(player).dir
	if esc and esc ~= "" then
		if esc == "-" then return "" end
		if minetest.registered_items[esc] then return esc end
	end
	local item = player:get_wielded_item():get_name()
	local nd = minetest.registered_nodes[item]
	-- construindo: bloco na mao nao aparece (tocha/luz sim)
	if nd and (nd.light_source or 0) == 0 then return "" end
	return item
end

local function atualizar_direita(player)
	local wv = rawget(_G, "wieldview")
	if not (wv and wv.wielded_item and minetest.global_exists("armor") and armor.textures) then return end
	local name = player:get_player_name()
	wv.wielded_item[name] = nil -- forca refazer
	pcall(wv.update_wielded_item, wv, player)
end

minetest.register_on_mods_loaded(function()
	local wv = rawget(_G, "wieldview")
	if not (wv and wv.update_wielded_item and wv.get_item_texture) then return end
	wv.update_wielded_item = function(self, player)
		if not (player and player.get_player_name) then return end
		local name = player:get_player_name()
		local item = item_direita(player)
		if player:get_meta():get_int("show_wielded_item") == 2 then item = "" end
		-- tocha: modelo 3D animado com luz no lugar do desenho achatado
		if item ~= "" and tocha_info(item) then
			tocha_direita(player, item)
			item = ""
		else
			tocha_direita(player, nil)
		end
		if self.wielded_item[name] == item then return end
		self.wielded_item[name] = item
		local t = armor.textures and armor.textures[name]
		if t then
			t.wielditem = self:get_item_texture(item)
			armor:update_player_visuals(player)
		end
	end
end)

---------------------------------------------------------------------------
-- Mao esquerda (peca 3D no braco)
---------------------------------------------------------------------------

minetest.register_entity("i3_mineleo:escudo", {
	initial_properties = {
		visual = "wielditem",
		wield_item = "",
		visual_size = { x = 0.4, y = 0.4, z = 0.4 },
		physical = false,
		pointable = false,
		static_save = false,
		collisionbox = { 0, 0, 0, 0, 0, 0 },
		selectionbox = { 0, 0, 0, 0, 0, 0 },
	},
	on_step = function(self)
		if not self.object:get_attach() then self.object:remove() end
	end,
})

local esquerda = {} -- nome -> objeto

local function tirar(name)
	local o = esquerda[name]
	if o and o:get_pos() then o:remove() end
	esquerda[name] = nil
end

local function atualizar(player)
	local name = player:get_player_name()
	local esc = maos(player).esq
	local item, escudo
	if esc and esc ~= "" and esc ~= "-" and minetest.registered_items[esc] then
		item = esc
		escudo = minetest.get_item_group(esc, "armor_shield") > 0
	elseif esc ~= "-" then
		item = i3_mineleo.worn and i3_mineleo.worn(player).shield
		escudo = true
	end
	if not item or not minetest.registered_items[item] then
		tirar(name)
		return
	end
	local o = esquerda[name]
	if not (o and o:get_pos()) then
		o = minetest.add_entity(player:get_pos(), "i3_mineleo:escudo")
		if not o then return end
		esquerda[name] = o
	end
	if escudo then
		local x, y, z, tam, giro, virar = conf_escudo()
		vestir_peca(o, item)
		o:set_properties({ visual_size = { x = tam, y = tam, z = tam } })
		o:set_attach(player, "Arm_Left", { x = x, y = y, z = z }, { x = 0, y = giro, z = virar })
	else
		if vestir_peca(o, item) then
			local x, y, z, _, rx, ry, rz = conf_tocha()
			o:set_attach(player, "Arm_Left", { x = x, y = y, z = z }, { x = rx, y = ry, z = rz })
		else
			local x, y, z, tam, rx, ry, rz = conf_arma()
			o:set_properties({ visual_size = { x = tam, y = tam, z = tam } })
			o:set_attach(player, "Arm_Left", { x = x, y = y, z = z }, { x = rx, y = ry, z = rz })
		end
	end
end
i3_mineleo.atualizar_escudo = atualizar

local function atualizar_tudo(player)
	atualizar(player)
	atualizar_direita(player)
end

if minetest.global_exists("armor") and armor.register_on_update then
	armor:register_on_update(function(player)
		if player and player.is_player and player:is_player() then atualizar(player) end
	end)
end

-- Reconfere de tempos em tempos (montar/desmontar, morrer, outro mod
-- removendo a peca).
local t_conf = 0
minetest.register_globalstep(function(dtime)
	t_conf = t_conf + dtime
	if t_conf < 3 then return end
	t_conf = 0
	for _, p in ipairs(minetest.get_connected_players()) do
		local o = esquerda[p:get_player_name()]
		if (o and not o:get_pos()) or (not o and (maos(p).esq or (i3_mineleo.worn and i3_mineleo.worn(p).shield))) then
			atualizar(p)
		end
	end
end)

minetest.register_on_joinplayer(function(player)
	minetest.after(2.5, function(n)
		local p = minetest.get_player_by_name(n)
		if p then atualizar_tudo(p) end
	end, player:get_player_name())
end)

minetest.register_on_respawnplayer(function(player)
	minetest.after(0.5, function(n)
		local p = minetest.get_player_by_name(n)
		if p then atualizar(p) end
	end, player:get_player_name())
end)

minetest.register_on_leaveplayer(function(player)
	local name = player:get_player_name()
	tirar(name)
	local d = direita[name]
	if d and d.obj:get_pos() then d.obj:remove() end
	direita[name] = nil
	cache[name] = nil
end)

local function ajuste(prefixo, nomes, uso, conf)
	return function(name, param)
		local a = {}
		for v in param:gmatch("%S+") do a[#a + 1] = tonumber(v) end
		if #a < 3 then
			local atual = { conf() }
			for i, v in ipairs(atual) do atual[i] = tostring(v) end
			return false, "Uso: " .. uso .. ". Agora: " .. table.concat(atual, " ")
		end
		for i, k in ipairs(nomes) do
			if a[i] then storage:set_string(prefixo .. k, tostring(a[i])) end
		end
		for _, pl in ipairs(minetest.get_connected_players()) do atualizar(pl) end
		return true, "Ajustado para todos."
	end
end

minetest.register_chatcommand("escudo_ajuste", {
	params = "<x> <y> <z> [tamanho] [giro] [virar]",
	description = "Ajusta onde o escudo fica no braço esquerdo (décimos de bloco)",
	privs = { server = true },
	func = ajuste("esc3_", { "x", "y", "z", "tam", "giro", "virar" },
		"/escudo_ajuste <x> <y> <z> [tamanho] [giro] [virar]", conf_escudo),
})

minetest.register_chatcommand("tocha_ajuste", {
	params = "<x> <y> <z> [tamanho] [rx] [ry] [rz]",
	description = "Ajusta onde a tocha 3D fica na mão (décimos de bloco, graus)",
	privs = { server = true },
	func = function(name, param)
		local f = ajuste("tocha_", { "x", "y", "z", "tam", "rx", "ry", "rz" },
			"/tocha_ajuste <x> <y> <z> [tamanho] [rx] [ry] [rz]", conf_tocha)
		local ok, msg = f(name, param)
		if ok then
			for _, pl in ipairs(minetest.get_connected_players()) do
				tocha_direita(pl, nil)
				atualizar_direita(pl)
			end
		end
		return ok, msg
	end,
})

minetest.register_chatcommand("mao_ajuste", {
	params = "<x> <y> <z> [tamanho] [rx] [ry] [rz]",
	description = "Ajusta onde a arma/tocha fica na mão esquerda (décimos de bloco, graus)",
	privs = { server = true },
	func = ajuste("arma_", { "x", "y", "z", "tam", "rx", "ry", "rz" },
		"/mao_ajuste <x> <y> <z> [tamanho] [rx] [ry] [rz]", conf_arma),
})

---------------------------------------------------------------------------
-- Vista "maos" no painel
---------------------------------------------------------------------------

i3_mineleo.register_view("maos", function(out, player, data, s, x, w, H)
	local lado = s.mao or "dir"
	local esc = maos(player)[lado]
	out[#out + 1] = ("button[%.2f,0.2;2.2,0.85;cp_voltar;%s]"):format(x + w - 2.2, F("Voltar"))
	for i, t in ipairs({ { "dir", "Mão direita" }, { "esq", "Mão esquerda" } }) do
		local id = "cp_mo_lado_" .. t[1]
		if lado == t[1] then out[#out + 1] = ("style[%s;bgcolor=#FFFFFF;bgimg=i3_mineleo_botao.png^[multiply:#9A9A9A;bgimg_middle=4]"):format(id) end
		out[#out + 1] = ("button[%.2f,0.2;2.8,0.85;%s;%s]"):format(x + (i - 1) * 2.95, id, F(t[2]))
	end
	-- opcoes especiais
	local auto_txt = lado == "dir" and "O que eu seguro" or "Escudo vestido"
	local esp = { { "cp_mo_auto", auto_txt, not esc or esc == "" }, { "cp_mo_nada", "Nada", esc == "-" } }
	for i, e in ipairs(esp) do
		if e[3] then out[#out + 1] = ("style[%s;bgcolor=#FFFFFF;bgimg=i3_mineleo_botao.png^[multiply:#9A9A9A;bgimg_middle=4]"):format(e[1]) end
		out[#out + 1] = ("button[%.2f,1.15;3.2,0.8;%s;%s]"):format(x + (i - 1) * 3.35, e[1], F(e[2]))
	end
	out[#out + 1] = ("tooltip[cp_mo_auto;%s]"):format(F(lado == "dir"
		and "Mostra o item que você segura (bloco de construção não aparece)"
		or "Mostra o escudo que você vestiu"))

	-- abas Armas / Tochas / Escudos
	local cat = s.mocat or "armas"
	local cats = { { "armas", "Armas", ARMAS }, { "tochas", "Tochas", TOCHAS } }
	if lado == "esq" then cats[#cats + 1] = { "escudos", "Escudos", ESCUDOS } end
	local lista = ARMAS
	for i, c in ipairs(cats) do
		local id = "cp_mo_cat_" .. c[1]
		if cat == c[1] then
			lista = c[3]
			out[#out + 1] = ("style[%s;bgcolor=#FFFFFF;bgimg=i3_mineleo_botao.png^[multiply:#9A9A9A;bgimg_middle=4]"):format(id)
		end
		out[#out + 1] = ("button[%.2f,2.1;2.3,0.75;%s;%s]"):format(x + (i - 1) * 2.4, id, F(("%s (%d)"):format(c[2], #c[3])))
	end

	local gy, sp = 3.0, 1.4
	local cols = math.max(1, math.floor((w + 0.1) / sp))
	local rows = math.max(1, math.floor((H - 1.1 - gy + 0.1) / sp))
	local per = cols * rows
	s.moper = per
	local pages = math.max(1, math.ceil(#lista / per))
	s.mopage = math.max(1, math.min(s.mopage or 1, pages))
	for i = 1, per do
		local item = lista[(s.mopage - 1) * per + i]
		if not item then break end
		local cx = x + ((i - 1) % cols) * sp
		local cy = gy + math.floor((i - 1) / cols) * sp
		local id = "cp_mo_" .. i
		if esc == item then out[#out + 1] = ("box[%.2f,%.2f;1.38,1.38;#FFD54F]"):format(cx - 0.07, cy - 0.07) end
		out[#out + 1] = ("item_image_button[%.2f,%.2f;1.24,1.24;%s;%s;]"):format(cx, cy, F(item), id)
		local def = minetest.registered_items[item]
		out[#out + 1] = ("tooltip[%s;%s]"):format(id, F(((def and def.description) or item):match("^[^\n]*")))
	end
	if #lista == 0 then
		out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(x, gy + 0.4, F("Nada nesta lista."))
	end
	local fy = H - 0.95
	if pages > 1 then
		out[#out + 1] = ("button[%.2f,%.2f;0.9,0.85;cp_mo_prev;<]"):format(x, fy)
		out[#out + 1] = ("button[%.2f,%.2f;0.9,0.85;cp_mo_next;>]"):format(x + w - 0.9, fy)
		local bw = 0.8
		local cabe = math.max(1, math.floor((w - 2.0) / (bw + 0.05)))
		local ini = math.max(1, math.min(s.mopage - math.floor(cabe / 2), pages - cabe + 1))
		for pg = ini, math.min(pages, ini + cabe - 1) do
			local id = "cp_mo_pg_" .. pg
			if pg == s.mopage then out[#out + 1] = ("style[%s;bgcolor=#FFFFFF;bgimg=i3_mineleo_botao.png^[multiply:#9A9A9A;bgimg_middle=4]"):format(id) end
			out[#out + 1] = ("button[%.2f,%.2f;%.2f,0.85;%s;%d]"):format(x + 1.0 + (pg - ini) * (bw + 0.05), fy, bw, id, pg)
		end
	else
		out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(x, fy + 0.42,
			F("Só aparência: o que você segura de verdade não muda."))
	end
end)

i3_mineleo.register_fields(function(player, s, f)
	if f.cp_maos then
		s.view = "maos"
		return true
	end
	if s.view ~= "maos" then return false end
	local t = maos(player)
	local lado = s.mao or "dir"
	local function escolher(v)
		t[lado] = v
		salvar(player)
		atualizar_tudo(player)
		return true
	end
	if f.cp_mo_lado_dir then s.mao, s.mopage = "dir", 1 if s.mocat == "escudos" then s.mocat = "armas" end return true end
	if f.cp_mo_lado_esq then s.mao, s.mopage = "esq", 1 return true end
	if f.cp_mo_auto then return escolher(nil) end
	if f.cp_mo_nada then return escolher("-") end
	if f.cp_mo_prev then s.mopage = (s.mopage or 1) - 1 return true end
	if f.cp_mo_next then s.mopage = (s.mopage or 1) + 1 return true end
	for k in pairs(f) do
		local c = k:match("^cp_mo_cat_(%a+)$")
		if c then s.mocat, s.mopage = c, 1 return true end
		local pg = tonumber(k:match("^cp_mo_pg_(%d+)$"))
		if pg then s.mopage = pg return true end
		local i = tonumber(k:match("^cp_mo_(%d+)$"))
		if i then
			local cat = s.mocat or "armas"
			local lista = cat == "tochas" and TOCHAS or (cat == "escudos" and ESCUDOS) or ARMAS
			local item = lista[((s.mopage or 1) - 1) * (s.moper or 1) + i]
			if item then return escolher(item) end
			return true
		end
	end
	return false
end)
