-- Aba "Visual" e editor de aparencia (no estilo do Edit Skin).
--
-- Armadura, escudo, luvas e arma aqui sao so APARENCIA: o jogador escolhe o
-- desenho de qualquer peca do jogo e a cor, sem precisar ter o item. A
-- protecao continua vindo do que esta vestido de verdade no inventario.
-- Cada parte pode ser "Equipado" (mostra o que veste, padrao), "Nenhum" ou
-- uma peca escolhida. Fica salvo no jogador.

local F = minetest.formspec_escape
local has_armor = minetest.global_exists("armor") and armor.update_player_visuals

local KEY = "i3_mineleo:visual"
local FORM = "i3_mineleo:visual"

local CORES = {
	{"Sem cor", nil},
	{"Branco", "#FFFFFF"}, {"Preto", "#202020"}, {"Cinza", "#8A8A8A"},
	{"Vermelho", "#E53935"}, {"Vinho", "#7B1F2B"}, {"Laranja", "#FB8C00"},
	{"Amarelo", "#FDD835"}, {"Dourado", "#D4AF37"}, {"Verde", "#43A047"},
	{"Verde-escuro", "#1B5E20"}, {"Azul-claro", "#4FC3F7"}, {"Azul", "#1E88E5"},
	{"Azul-marinho", "#1A237E"}, {"Roxo", "#8E24AA"}, {"Rosa", "#EC407A"},
	{"Marrom", "#795548"}, {"Bronze", "#B87333"},
}

local BRILHOS = { {"Sem brilho", 0}, {"Brilho fraco", 5}, {"Brilho forte", 12} }

local PARTES = {
	{"head", "Capacete"}, {"torso", "Peitoral"}, {"legs", "Calças"},
	{"feet", "Botas"}, {"hands", "Luvas"}, {"shield", "Escudo"},
}

---------------------------------------------------------------------------
-- Preferencias
---------------------------------------------------------------------------

local cache = {}

local function prefs(player)
	local name = player:get_player_name()
	if not cache[name] then
		local p = minetest.deserialize(player:get_meta():get_string(KEY))
		cache[name] = type(p) == "table" and p or {}
	end
	return cache[name]
end

local function save(player)
	local p = prefs(player)
	local meta = player:get_meta()
	if next(p) then
		meta:set_string(KEY, minetest.serialize(p))
	else
		meta:set_string(KEY, "")
	end
end

---------------------------------------------------------------------------
-- Pecas disponiveis por parte
---------------------------------------------------------------------------

local elements = {}  -- partes que existem neste servidor
local pieces = {}    -- parte -> lista de itens (um por desenho)

local function item_texture(item)
	local def = minetest.registered_items[item]
	if not def or def.texture == "" then return end
	local tex = def.texture or item:gsub("%:", "_")
	return (tex:gsub("%.png$", "")) .. ".png"
end

local function element_of(item)
	if not has_armor then return end
	for _, el in ipairs(armor.elements or {}) do
		if minetest.get_item_group(item, "armor_" .. el) > 0 then return el end
	end
end

minetest.register_on_mods_loaded(function()
	if not has_armor then return end
	local known = {}
	for _, el in ipairs(armor.elements or {}) do known[el] = true end
	for _, p in ipairs(PARTES) do
		if known[p[1]] then
			elements[#elements + 1] = p
			pieces[p[1]] = {}
		end
	end
	local seen = {}
	local names = {}
	for item in pairs(minetest.registered_items) do names[#names + 1] = item end
	table.sort(names)
	for _, item in ipairs(names) do
		local el = element_of(item)
		local tex = el and pieces[el] and item_texture(item)
		if tex and not seen[tex] then
			seen[tex] = true
			table.insert(pieces[el], item)
		end
	end
end)

---------------------------------------------------------------------------
-- Aplicar no boneco
---------------------------------------------------------------------------

local function tint(tex, cor)
	if not cor then return tex end
	return "(" .. tex .. "^[colorize:" .. cor .. ":150)"
end

local function build_armor(player, p)
	local equipped = {}
	local _, inv = armor:get_valid_player(player, "[i3_mineleo]")
	local list = inv and inv:get_list("armor")
	if type(list) == "table" then
		for _, stack in ipairs(list) do
			if stack:get_count() == 1 then
				local item = stack:get_name()
				local el = element_of(item)
				if el then equipped[el] = item_texture(item) end
			end
		end
	end
	local out = "blank.png"
	local done = {}
	for _, part in ipairs(elements) do
		local el = part[1]
		done[el] = true
		local c = p[el] or {}
		local tex
		if c.item == nil then
			tex = equipped[el]
		elseif c.item ~= "" then
			tex = item_texture(c.item)
		end
		if tex then out = out .. "^" .. tint(tex, c.cor) end
	end
	-- Pecas de partes que este editor nao conhece: como vieram.
	for el, tex in pairs(equipped) do
		if not done[el] then out = out .. "^" .. tex end
	end
	return out
end

local function has_part_prefs(p)
	for _, part in ipairs(elements) do
		if p[part[1]] then return true end
	end
	return false
end

local wield_raw, wield_done = {}, {}

if has_armor then
	local orig = armor.update_player_visuals
	armor.update_player_visuals = function(self, player, ...)
		if player and player.get_player_name then
			local name = player:get_player_name()
			local t = rawget(self.textures, name)
			if t then
				local p = prefs(player)
				if has_part_prefs(p) then
					local ok, tex = pcall(build_armor, player, p)
					if ok then t.armor = tex end
				end
				-- Arma: cor por cima do item na mao (visto de fora).
				if t.wielditem ~= wield_done[name] then wield_raw[name] = t.wielditem end
				local w = wield_raw[name] or t.wielditem
				local cor = p.arma and p.arma.cor
				if cor and w and w ~= "" and w ~= "blank.png" then
					w = "(" .. w .. ")^[colorize:" .. cor .. ":150"
				end
				t.wielditem = w
				wield_done[name] = w
			end
		end
		return orig(self, player, ...)
	end
end

local function apply_glow(player)
	local g = prefs(player).brilho
	if g then player:set_properties({ glow = g }) end
end

local function refresh(player)
	if has_armor and rawget(armor.textures, player:get_player_name()) then
		armor:update_player_visuals(player)
	end
	apply_glow(player)
end

minetest.register_on_joinplayer(function(player)
	minetest.after(1.5, function(n)
		local pl = minetest.get_player_by_name(n)
		if pl then refresh(pl) end
	end, player:get_player_name())
end)

minetest.register_on_leaveplayer(function(player)
	local name = player:get_player_name()
	cache[name], wield_raw[name], wield_done[name] = nil, nil, nil
end)

---------------------------------------------------------------------------
-- Boneco (previa giravel)
---------------------------------------------------------------------------

local function model(player, x, y, w, h, fname)
	local props = player:get_properties()
	if not props.mesh or props.mesh == "" then return "" end
	local tex = {}
	for i, v in ipairs(props.textures or {}) do tex[i] = F(v) end
	return ("model[%.2f,%.2f;%.2f,%.2f;%s;%s;%s;0,-150;false;true;0,79]"):format(
		x, y, w, h, fname, F(props.mesh), table.concat(tex, ","))
end

---------------------------------------------------------------------------
-- Editor (janela grande)
---------------------------------------------------------------------------

local state = {}
local COLS, ROWS = 6, 4
local PER_PAGE = COLS * ROWS

local function cats()
	local out = {}
	for _, p in ipairs(elements) do out[#out + 1] = p end
	out[#out + 1] = {"arma", "Arma (cor)"}
	out[#out + 1] = {"brilho", "Brilho"}
	return out
end

local function choices(el)
	local out = { "@equipado", "@nenhum" }
	for _, item in ipairs(pieces[el] or {}) do out[#out + 1] = item end
	return out
end

local function color_img(hex)
	return "blank.png^[noalpha^[colorize:" .. hex .. ":255"
end

local function editor_fs(player)
	local name = player:get_player_name()
	local s = state[name]
	local p = prefs(player)
	local fs = {
		"formspec_version[4]size[17.6,11]",
		"bgcolor[#00000080;true]",
		"style_type[button;font_size=16;border=false;bgcolor=#3a3d45]",
		"box[0,0;17.6,11;#2b2d33F0]",
	}
	-- Categorias
	local y = 0.4
	for _, c in ipairs(cats()) do
		local id = "cat_" .. c[1]
		if s.cat == c[1] then fs[#fs + 1] = ("style[%s;bgcolor=#3B8526]"):format(id) end
		fs[#fs + 1] = ("button[0.4,%.2f;3.6,0.85;%s;%s]"):format(y, id, F(c[2]))
		y = y + 0.95
	end
	fs[#fs + 1] = ("button[0.4,%.2f;3.6,0.85;i3m_pele;%s]"):format(y + 0.2, F("Pele e rosto"))

	local cur = p[s.cat] or {}
	local gx, gy, sz, sp = 4.4, 0.4, 1.4, 1.55
	if s.cat == "brilho" then
		fs[#fs + 1] = ("label[%.2f,%.2f;%s]"):format(gx, gy + 0.3, F("Seu boneco brilha no escuro:"))
		for i, b in ipairs(BRILHOS) do
			local id = "bri_" .. i
			if (p.brilho or 0) == b[2] then fs[#fs + 1] = ("style[%s;bgcolor=#3B8526]"):format(id) end
			fs[#fs + 1] = ("button[%.2f,%.2f;3,1;%s;%s]"):format(gx + (i - 1) * 3.15, gy + 0.9, id, F(b[1]))
		end
	elseif s.cat == "arma" then
		fs[#fs + 1] = ("label[%.2f,%.2f;%s]"):format(gx, gy + 0.3,
			F("A cor vale para o que estiver na sua mão (espada, picareta, tocha...)."))
		fs[#fs + 1] = ("label[%.2f,%.2f;%s]"):format(gx, gy + 0.8,
			F("Os outros jogadores veem a cor. Escolha embaixo."))
	else
		local list = choices(s.cat)
		local pages = math.max(1, math.ceil(#list / PER_PAGE))
		s.page = math.max(1, math.min(s.page or 1, pages))
		for i = 1, PER_PAGE do
			local idx = (s.page - 1) * PER_PAGE + i
			local item = list[idx]
			if not item then break end
			local cx = gx + ((i - 1) % COLS) * sp
			local cy = gy + math.floor((i - 1) / COLS) * sp
			local id = "pc_" .. idx
			local sel = (item == "@equipado" and cur.item == nil)
				or (item == "@nenhum" and cur.item == "")
				or (item == cur.item)
			if sel then
				fs[#fs + 1] = ("box[%.2f,%.2f;%.2f,%.2f;#FFD54F]"):format(cx - 0.07, cy - 0.07, sz + 0.14, sz + 0.14)
			end
			if item == "@equipado" then
				fs[#fs + 1] = ("button[%.2f,%.2f;%.2f,%.2f;%s;%s]"):format(cx, cy, sz, sz, id, F("Equipado"))
				fs[#fs + 1] = ("tooltip[%s;%s]"):format(id, F("Mostra a peça que você está vestindo"))
			elseif item == "@nenhum" then
				fs[#fs + 1] = ("button[%.2f,%.2f;%.2f,%.2f;%s;%s]"):format(cx, cy, sz, sz, id, F("Nenhum"))
				fs[#fs + 1] = ("tooltip[%s;%s]"):format(id, F("Esconde esta parte"))
			else
				fs[#fs + 1] = ("item_image_button[%.2f,%.2f;%.2f,%.2f;%s;%s;]"):format(cx, cy, sz, sz, F(item), id)
				local def = minetest.registered_items[item]
				fs[#fs + 1] = ("tooltip[%s;%s]"):format(id, F((def and def.description or item):match("^[^\n]*")))
			end
		end
		if pages > 1 then
			fs[#fs + 1] = ("button[%.2f,6.55;1,0.7;pg_prev;<]label[%.2f,6.9;%s]button[%.2f,6.55;1,0.7;pg_next;>]")
				:format(gx, gx + 1.3, F(("%d / %d"):format(s.page, pages)), gx + 3.2)
		end
	end

	-- Cores
	if s.cat ~= "brilho" then
		fs[#fs + 1] = ("label[%.2f,7.55;%s]"):format(gx, F("Cor"))
		local cs = 0.85
		for i, c in ipairs(CORES) do
			local cx = gx + ((i - 1) % 9) * (cs + 0.12)
			local cy = 7.85 + math.floor((i - 1) / 9) * (cs + 0.12)
			local id = "cor_" .. i
			if cur.cor == c[2] then
				fs[#fs + 1] = ("box[%.2f,%.2f;%.2f,%.2f;#FFFFFF]"):format(cx - 0.06, cy - 0.06, cs + 0.12, cs + 0.12)
			end
			if c[2] then
				fs[#fs + 1] = ("image_button[%.2f,%.2f;%.2f,%.2f;%s;%s;]"):format(cx, cy, cs, cs, F(color_img(c[2])), id)
			else
				fs[#fs + 1] = ("button[%.2f,%.2f;%.2f,%.2f;%s;%s]"):format(cx, cy, cs, cs, id, "X")
			end
			fs[#fs + 1] = ("tooltip[%s;%s]"):format(id, F(c[1]))
		end
	end

	-- Boneco e botoes finais
	fs[#fs + 1] = model(player, 13.9, 0.4, 3.3, 7.2, "previa")
	fs[#fs + 1] = ("button[13.9,8.0;3.3,0.9;i3m_reset;%s]"):format(F("Tirar tudo"))
	fs[#fs + 1] = "style[i3m_ok;bgcolor=#3B8526]"
	fs[#fs + 1] = ("button_exit[13.9,9.6;3.3,0.9;i3m_ok;%s]"):format(F("Pronto"))
	return table.concat(fs)
end

function i3_mineleo.open_visual_editor(player)
	local name = player:get_player_name()
	state[name] = state[name] or { cat = (elements[1] and elements[1][1]) or "arma", page = 1 }
	minetest.show_formspec(name, FORM, editor_fs(player))
end

minetest.register_on_player_receive_fields(function(player, formname, f)
	if formname ~= FORM then return false end
	local name = player:get_player_name()
	local s = state[name]
	if not s or f.quit or f.i3m_ok then return true end
	local p = prefs(player)
	local changed = false

	if f.i3m_pele then
		if minetest.global_exists("edit_skin") and edit_skin.show_formspec then
			edit_skin.show_formspec(player)
		end
		return true
	elseif f.i3m_reset then
		cache[name] = {}
		p = cache[name]
		player:set_properties({ glow = 0 })
		changed = true
	elseif f.pg_prev then
		s.page = (s.page or 1) - 1
	elseif f.pg_next then
		s.page = (s.page or 1) + 1
	end

	for k in pairs(f) do
		local cat = k:match("^cat_(.+)$")
		if cat then s.cat, s.page = cat, 1 end
		local pc = tonumber(k:match("^pc_(%d+)$"))
		if pc then
			local item = choices(s.cat)[pc]
			if item then
				p[s.cat] = p[s.cat] or {}
				if item == "@equipado" then
					p[s.cat].item = nil
				elseif item == "@nenhum" then
					p[s.cat].item = ""
				else
					p[s.cat].item = item
				end
				if next(p[s.cat]) == nil then p[s.cat] = nil end
				changed = true
			end
		end
		local ci = tonumber(k:match("^cor_(%d+)$"))
		if ci and CORES[ci] and s.cat ~= "brilho" then
			p[s.cat] = p[s.cat] or {}
			p[s.cat].cor = CORES[ci][2]
			if next(p[s.cat]) == nil then p[s.cat] = nil end
			changed = true
		end
		local bi = tonumber(k:match("^bri_(%d+)$"))
		if bi and BRILHOS[bi] then
			p.brilho = BRILHOS[bi][2] > 0 and BRILHOS[bi][2] or nil
			player:set_properties({ glow = BRILHOS[bi][2] })
			changed = true
		end
	end

	if changed then
		save(player)
		refresh(player)
	end
	minetest.show_formspec(name, FORM, editor_fs(player))
	return true
end)

minetest.register_on_leaveplayer(function(player)
	state[player:get_player_name()] = nil
end)

---------------------------------------------------------------------------
-- Aba "Visual" do I3 (com o inventario embaixo)
---------------------------------------------------------------------------

local function has_offhand(player)
	local inv = player:get_inventory()
	return inv and inv:get_size("offhand") > 0
end

local function tab_formspec(player, data, fs)
	local out = {
		("label[0.4,0.5;%s]"):format(F("Seu visual")),
		model(player, 0.3, 0.8, 3.2, 5.6, "i3m_boneco"),
		"style_type[button;font_size=16;border=false;bgcolor=#3a3d45]",
		"style[i3m_editor;bgcolor=#3B8526]",
		("button[3.8,0.8;6.1,0.95;i3m_editor;%s]"):format(F("Armadura, escudo, arma e brilho")),
		("button[3.8,1.85;6.1,0.95;i3m_pele;%s]"):format(F("Pele, rosto, cabelo e roupa base")),
	}
	local y = 2.9
	if i3_mineleo.find_ui_button("^clothing") then
		out[#out + 1] = ("button[3.8,%.2f;6.1,0.95;i3m_roupas;%s]"):format(y, F("Roupas (vestir e tirar)"))
		y = y + 1.05
	end
	if has_offhand(player) then
		out[#out + 1] = ("label[3.8,%.2f;%s]"):format(y + 0.45, F("Segunda mão (tocha, escudo...):"))
		out[#out + 1] = ("list[current_player;offhand;8.7,%.2f;1,1;]"):format(y)
		out[#out + 1] = "listring[current_player;offhand]listring[current_player;main]"
		out[#out + 1] = ("label[3.8,%.2f;%s]"):format(y + 1.25, F("Arraste o item da mochila para o quadrado."))
	end
	fs(table.concat(out))
end

local function tab_fields(player, data, f)
	if f.i3m_editor then
		i3_mineleo.open_visual_editor(player)
	elseif f.i3m_pele then
		if minetest.global_exists("edit_skin") and edit_skin.show_formspec then
			edit_skin.show_formspec(player)
		end
	elseif f.i3m_roupas then
		local def = i3_mineleo.find_ui_button("^clothing")
		if def then i3_mineleo.run_ui_button(player, def) end
	end
end

i3.new_tab("mineleo_visual", {
	description = "Visual",
	formspec = tab_formspec,
	fields = tab_fields,
	slots = true,
})
