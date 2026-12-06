-- Armadura no inventario: tocar num espaco (capacete, peitoral, calcas,
-- botas, luvas, escudo) abre no painel da direita todas as pecas daquela
-- parte. Tocar numa peca VESTE de verdade (com protecao):
--   * modo criativo: a peca vem do nada (e a trocada some);
--   * sem criativo: so as pecas que estao na mochila (a trocada volta).
-- "Tirar" desveste. Cada parte pode ser pintada com uma cor (so aparencia).

local F = minetest.formspec_escape
local has_armor = minetest.global_exists("armor") and armor.update_player_visuals ~= nil

local KEY = "i3_mineleo:visual"

local CORES = {
	{"Sem cor", nil},
	{"Branco", "#FFFFFF"}, {"Preto", "#202020"}, {"Cinza", "#8A8A8A"},
	{"Vermelho", "#E53935"}, {"Vinho", "#7B1F2B"}, {"Laranja", "#FB8C00"},
	{"Amarelo", "#FDD835"}, {"Dourado", "#D4AF37"}, {"Verde", "#43A047"},
	{"Verde-escuro", "#1B5E20"}, {"Azul-claro", "#4FC3F7"}, {"Azul", "#1E88E5"},
	{"Azul-marinho", "#1A237E"}, {"Roxo", "#8E24AA"}, {"Rosa", "#EC407A"},
	{"Marrom", "#795548"}, {"Bronze", "#B87333"},
}
i3_mineleo.CORES = CORES

local PARTES = {
	{"head", "Capacete", "Cab."}, {"torso", "Peitoral", "Peito"}, {"legs", "Calças", "Calça"},
	{"feet", "Botas", "Botas"}, {"hands", "Luvas", "Luvas"}, {"shield", "Escudo", "Esc."},
}

local elements, pieces, labels = {}, {}, {}

function i3_mineleo.armor_parts() return elements end

local function element_of(item)
	if not has_armor then return end
	for _, el in ipairs(armor.elements or {}) do
		if minetest.get_item_group(item, "armor_" .. el) > 0 then return el end
	end
end

local function item_texture(item)
	local def = minetest.registered_items[item]
	if not def or def.texture == "" then return end
	local tex = def.texture or item:gsub("%:", "_")
	return (tex:gsub("%.png$", "")) .. ".png"
end

minetest.register_on_mods_loaded(function()
	if not has_armor then return end
	local known = {}
	for _, el in ipairs(armor.elements or {}) do known[el] = true end
	for _, p in ipairs(PARTES) do
		if known[p[1]] then
			elements[#elements + 1] = p
			pieces[p[1]] = {}
			labels[p[1]] = p[2]
		end
	end
	-- Peca cuja textura do corpo nao existe em NENHUM mod estraga a camada
	-- inteira da armadura (nada aparece). So nesse caso usa vazio. A busca
	-- olha todos os mods e subpastas (armor_steel etc. registram pecas
	-- "3d_armor:..." com a textura no proprio mod).
	local todas = {}
	local function varrer(dir, prof)
		for _, f in ipairs(minetest.get_dir_list(dir, false) or {}) do todas[f] = true end
		if prof < 4 then
			for _, d in ipairs(minetest.get_dir_list(dir, true) or {}) do varrer(dir .. "/" .. d, prof + 1) end
		end
	end
	for _, mod in ipairs(minetest.get_modnames()) do
		local mp = minetest.get_modpath(mod)
		if mp then pcall(varrer, mp .. "/textures", 0) end
	end
	if next(todas) then
		for item, def in pairs(minetest.registered_items) do
			if element_of(item) and def.texture ~= "" then
				local tex = item_texture(item)
				if tex and not tex:find("[%^%[%(]") and not todas[tex] then
					minetest.log("action", ("[i3_mineleo] textura %s nao existe para %s; usando vazio"):format(tex, item))
					minetest.override_item(item, { texture = "blank.png" })
				end
			end
		end
	end

	local names = {}
	for item, def in pairs(minetest.registered_items) do
		-- pecas escondidas (admin etc.) ficam de fora
		if (def.groups or {}).not_in_creative_inventory ~= 1 then names[#names + 1] = item end
	end
	table.sort(names)
	for _, item in ipairs(names) do
		local el = element_of(item)
		if el and pieces[el] then table.insert(pieces[el], item) end
	end
end)

-- Peca vestida em cada parte.
function i3_mineleo.worn(player)
	local out = {}
	if not has_armor then return out end
	local _, inv = armor:get_valid_player(player, "[i3_mineleo]")
	local list = inv and inv:get_list("armor")
	if type(list) ~= "table" then return out end
	for _, stack in ipairs(list) do
		if not stack:is_empty() then
			local el = element_of(stack:get_name())
			if el then out[el] = stack:get_name() end
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Cor por parte (so aparencia)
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
	player:get_meta():set_string(KEY, next(p) and minetest.serialize(p) or "")
end

local function cor_de(p, el)
	local c = p[el]
	return type(c) == "table" and c.cor or nil
end

local function any_color(p)
	for _, part in ipairs(elements) do
		if cor_de(p, part[1]) then return true end
	end
	return false
end

local function textura_colorida(player, p)
	local out = "blank.png"
	local worn = i3_mineleo.worn(player)
	for _, part in ipairs(elements) do
		local item = worn[part[1]]
		local tx = item and item_texture(item)
		if tx then
			local cor = cor_de(p, part[1])
			out = out .. "^" .. (cor and ("(" .. tx .. "^[colorize:" .. cor .. ":150)") or tx)
		end
	end
	for el, item in pairs(worn) do
		if not labels[el] then
			local tx = item_texture(item)
			if tx then out = out .. "^" .. tx end
		end
	end
	return out
end

if has_armor then
	local orig = armor.update_player_visuals
	-- Reaplica a cor depois de qualquer atualizacao da armadura.
	local function colorir(player)
		if not (player and player.is_player and player:is_player()) then return end
		local t = rawget(armor.textures, player:get_player_name())
		local p = t and prefs(player)
		if p and any_color(p) then
			local ok, tex = pcall(textura_colorida, player, p)
			if ok and t.armor ~= tex then
				t.armor = tex
				pcall(orig, armor, player)
			end
		end
	end
	i3_mineleo.colorir_armadura = colorir
	if armor.register_on_update then
		armor:register_on_update(colorir)
	end
	armor.update_player_visuals = function(self, player, ...)
		if player and player.get_player_name then
			local t = rawget(self.textures, player:get_player_name())
			local p = t and prefs(player)
			if p and any_color(p) then
				local ok, tex = pcall(function()
					local out = "blank.png"
					local worn = i3_mineleo.worn(player)
					for _, part in ipairs(elements) do
						local item = worn[part[1]]
						local tx = item and item_texture(item)
						if tx then
							local cor = cor_de(p, part[1])
							out = out .. "^" .. (cor and ("(" .. tx .. "^[colorize:" .. cor .. ":150)") or tx)
						end
					end
					for el, item in pairs(worn) do
						if not labels[el] then
							local tx = item_texture(item)
							if tx then out = out .. "^" .. tx end
						end
					end
					return out
				end)
				if ok then t.armor = tex end
			end
		end
		return orig(self, player, ...)
	end
end

minetest.register_on_leaveplayer(function(player)
	cache[player:get_player_name()] = nil
end)

---------------------------------------------------------------------------
-- Vestir / tirar
---------------------------------------------------------------------------

local function creative(name)
	return minetest.is_creative_enabled(name)
end

-- O 3D Armor cria a lista "armor" com tamanho fixo; com luvas, escudo e
-- outros mods pode faltar espaco e a peca nao entra. Garante 1 por parte.
local function garantir_espacos(player)
	local _, ainv = armor:get_valid_player(player, "[i3_mineleo]")
	if not ainv then return end
	local precisa = #(armor.elements or {})
	if ainv:get_size("armor") < precisa then ainv:set_size("armor", precisa) end
	local pinv = player:get_inventory()
	if pinv:get_size("armor") > 0 and pinv:get_size("armor") < precisa then pinv:set_size("armor", precisa) end
end

-- O I3 so aceita cada peca num espaco fixo (capacete 1, peitoral 2, calca 3,
-- bota 4, escudo 5) e REMOVE na hora qualquer outra coisa vestida (luvas no
-- espaco 6, ou escudo que caiu no primeiro espaco vazio). Depois dos avisos
-- de "vestiu", se a peca sumiu do espaco, ela volta. A reordenacao do I3
-- (on_update) continua pondo cada peca no lugar.
if has_armor and armor.run_callbacks then
	local orig_run = armor.run_callbacks
	armor.run_callbacks = function(self, cb, player, index, stack, ...)
		local r = orig_run(self, cb, player, index, stack, ...)
		if cb == "on_equip" and type(index) == "number" and stack and stack.is_empty
				and not stack:is_empty() and player and player.get_player_name then
			local _, ainv = self:get_valid_player(player, "[i3_mineleo]")
			if ainv and ainv:get_stack("armor", index):is_empty() then
				ainv:set_stack("armor", index, stack)
				local i3d = minetest.global_exists("i3") and rawget(i3, "data")
				local d = i3d and i3d[player:get_player_name()]
				if d then d.armor_disallow = nil end
				minetest.log("action", ("[i3_mineleo] %s voltou para a armadura (o I3 tinha tirado)"):format(stack:get_name()))
			end
		end
		return r
	end
end

if has_armor then
	minetest.register_on_joinplayer(function(player)
		minetest.after(1, function(n)
			local p = minetest.get_player_by_name(n)
			if p then pcall(garantir_espacos, p) end
		end, player:get_player_name())
	end)
end

local function vestir(player, item)
	local name = player:get_player_name()
	pcall(garantir_espacos, player)
	local inv = player:get_inventory()
	local stack = ItemStack(item)
	local livre = creative(name)
	local el = element_of(item)
	if el and i3_mineleo.worn(player)[el] == item then return end
	if not livre then
		if not inv:contains_item("main", stack) then
			return "Você não tem essa peça na mochila (pegue no catálogo ou faça no craft)."
		end
		inv:remove_item("main", stack)
	end
	local left = armor:equip(player, stack)
	if left and not left:is_empty() then
		if left:get_name() == item then
			-- nao vestiu: devolve
			if not livre then inv:add_item("main", left) end
			return "Não deu para vestir essa peça."
		end
		if not livre then
			local sobra = inv:add_item("main", left)
			if not sobra:is_empty() then minetest.add_item(player:get_pos(), sobra) end
		end
	end
	if el and i3_mineleo.worn(player)[el] ~= item then
		local _, ainv = armor:get_valid_player(player, "[i3_mineleo]")
		minetest.log("warning", ("[i3_mineleo] nao vestiu %s (%s): armor=%s elementos=%d"):format(
			item, tostring(el), ainv and ainv:get_size("armor") or -1, #(armor.elements or {})))
		return "O 3D Armor não aceitou essa peça."
	end
end

local function tirar(player, el)
	local name = player:get_player_name()
	if not creative(name) then
		armor:unequip(player, el)
		return
	end
	local _, ainv = armor:get_valid_player(player, "[i3_mineleo]")
	if not ainv then return end
	for i = 1, ainv:get_size("armor") do
		local stack = ainv:get_stack("armor", i)
		if element_of(stack:get_name()) == el then
			ainv:set_stack("armor", i, "")
			armor:run_callbacks("on_unequip", player, i, stack)
			armor:set_player_armor(player)
			armor:save_armor_inventory(player)
			return
		end
	end
end

---------------------------------------------------------------------------
-- Vista no painel
---------------------------------------------------------------------------

i3_mineleo.register_view("arm", function(out, player, data, s, x, w, H)
	local el = s.el
	local list = pieces[el] or {}
	local worn = i3_mineleo.worn(player)
	local inv = player:get_inventory()
	local livre = creative(player:get_player_name())

	out[#out + 1] = ("label[%.2f,0.6;%s]"):format(x, F((labels[el] or el) ..
		(livre and "  ·  toque para vestir" or "  ·  toque numa peça da sua mochila")))
	out[#out + 1] = ("button[%.2f,0.2;2.2,0.85;cp_voltar;%s]"):format(x + w - 2.2, F("Voltar"))
	out[#out + 1] = ("button[%.2f,1.15;2.4,0.85;cp_ap_tirar;%s]"):format(x, F("Tirar"))
	if el == "shield" then
		out[#out + 1] = ("style[cp_maos;bgcolor=#FFFFFF;bgimg=i3_mineleo_botao.png^[multiply:#8D939B;bgimg_middle=4]button[%.2f,0.2;3.6,0.85;cp_maos;%s]"):format(
			x + w - 6.0, F("Armas e tochas nas mãos"))
	end
	if s.amsg and s.amsg ~= "" then
		out[#out + 1] = ("label[%.2f,1.58;%s]"):format(x + 2.6, F(s.amsg))
	end

	-- Pecas
	local gy = 2.2
	local gh = H - 2.4 - gy
	local sp = 1.6
	local cols = math.max(1, math.floor((w + 0.1) / sp))
	local rows = math.max(1, math.floor((gh + 0.1) / sp))
	local per = cols * rows
	s.aper = per
	local pages = math.max(1, math.ceil(#list / per))
	s.apage = math.max(1, math.min(s.apage or 1, pages))
	for i = 1, per do
		local item = list[(s.apage - 1) * per + i]
		if not item then break end
		local cx = x + ((i - 1) % cols) * sp
		local cy = gy + math.floor((i - 1) / cols) * sp
		local id = "cp_ap_" .. i
		if worn[el] == item then
			out[#out + 1] = ("box[%.2f,%.2f;1.64,1.64;#FFD54F]"):format(cx - 0.07, cy - 0.07)
		elseif not livre and not inv:contains_item("main", ItemStack(item)) then
			out[#out + 1] = ("box[%.2f,%.2f;1.5,1.5;#00000080]"):format(cx, cy)
		end
		out[#out + 1] = ("item_image_button[%.2f,%.2f;1.5,1.5;%s;%s;]"):format(cx, cy, F(item), id)
		local def = minetest.registered_items[item]
		out[#out + 1] = ("tooltip[%s;%s]"):format(id, F(((def and def.description) or item):match("^[^\n]*")))
	end
	if #list == 0 then
		out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(x, gy + 0.5, F("Nenhuma peça para esta parte."))
	end

	-- Cores
	local cy0 = H - 2.25
	out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(x, cy0 - 0.15, F("Cor da peça:"))
	local p = prefs(player)
	local atual = cor_de(p, el)
	local cs = math.min(0.75, (w - 0.1) / #CORES - 0.08)
	for i, c in ipairs(CORES) do
		local cx = x + (i - 1) * (cs + 0.08)
		local id = "cp_acor_" .. i
		if atual == c[2] then
			out[#out + 1] = ("box[%.2f,%.2f;%.2f,%.2f;#FFFFFF]"):format(cx - 0.05, cy0 + 0.15, cs + 0.1, cs + 0.1)
		end
		if c[2] then
			out[#out + 1] = ("image_button[%.2f,%.2f;%.2f,%.2f;%s;%s;]"):format(cx, cy0 + 0.2, cs, cs,
				F("blank.png^[noalpha^[colorize:" .. c[2] .. ":255"), id)
		else
			out[#out + 1] = ("button[%.2f,%.2f;%.2f,%.2f;%s;X]"):format(cx, cy0 + 0.2, cs, cs, id)
		end
		out[#out + 1] = ("tooltip[%s;%s]"):format(id, F(c[1]))
	end

	if pages > 1 then
		local fy = H - 0.95
		out[#out + 1] = ("button[%.2f,%.2f;2.4,0.85;cp_aprev;%s]"):format(x, fy, F("< Anterior"))
		out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(x + 2.6, fy + 0.42, F(("%d de %d"):format(s.apage, pages)))
		out[#out + 1] = ("button[%.2f,%.2f;2.4,0.85;cp_anext;%s]"):format(x + w - 2.4, fy, F("Próxima >"))
	end
end)

i3_mineleo.register_fields(function(player, s, f)
	if s.view ~= "arm" or not has_armor then return false end
	if f.cp_maos then s.view = "maos" return true end
	local el = s.el
	s.amsg = ""
	if f.cp_ap_tirar then
		tirar(player, el)
		return true
	elseif f.cp_aprev then
		s.apage = (s.apage or 1) - 1
		return true
	elseif f.cp_anext then
		s.apage = (s.apage or 1) + 1
		return true
	end
	for k in pairs(f) do
		local i = tonumber(k:match("^cp_ap_(%d+)$"))
		if i then
			local list = pieces[el] or {}
			-- mesma conta da vista (a pagina guarda quantas cabem)
			local per = s.aper or 1
			local item = list[(s.apage - 1) * per + i]
			if item then
				local msg = vestir(player, item)
				s.amsg = msg or ""
			end
			return true
		end
		local ci = tonumber(k:match("^cp_acor_(%d+)$"))
		if ci and CORES[ci] then
			local p = prefs(player)
			p[el] = CORES[ci][2] and { cor = CORES[ci][2] } or nil
			save(player)
			-- refaz a textura do zero (tirar a cor tambem precisa)
			armor:set_player_armor(player)
			if i3_mineleo.colorir_armadura then i3_mineleo.colorir_armadura(player) end
			return true
		end
	end
	return false
end)
