-- Aba "Inventario": a area da esquerda e desenhada a partir dos blocos do
-- layout (layout.lua), que o admin monta pelo editor. Embaixo o I3 desenha
-- a mochila (slots = true); a direita fica o painel (painel.lua).

local F = minetest.formspec_escape
local L = i3_mineleo.layout

-- Lixeira: o que cair aqui some.
local lixo = minetest.create_detached_inventory("i3_mineleo_lixo", {
	allow_put = function(inv, listname, index, stack) return stack:get_count() end,
	on_put = function(inv) inv:set_list("main", {}) end,
})
lixo:set_size("main", 1)

function i3_mineleo.model(player, x, y, w, h, fname)
	local props = player:get_properties()
	if not props.mesh or props.mesh == "" then return "" end
	local tex = {}
	for i, v in ipairs(props.textures or {}) do tex[i] = F(v) end
	return ("model[%.2f,%.2f;%.2f,%.2f;%s;%s;%s;0,-150;false;true;0,79]"):format(
		x, y, w, h, fname, F(props.mesh), table.concat(tex, ","))
end

local function has_list(player, list)
	local inv = player:get_inventory()
	return inv and inv:get_size(list) > 0
end

local function num(v, d) return tonumber(v) or d end

-- Tamanho ocupado por um bloco (para o editor desenhar a moldura).
function i3_mineleo.bloco_area(b)
	local t = num(b.tam, 1)
	if b.tipo == "craft" then return 5.45 * t, 3.2 * t end
	if b.tipo == "lixeira" or b.tipo == "mao2" then return 1 * t, 1.6 * t end
	if b.tipo == "armadura" then
		local n = #(i3_mineleo.armor_parts and i3_mineleo.armor_parts() or {})
		n = math.max(1, n)
		if b.param == "v" then return 1.1 * t, 1.1 * t * n end
		return 1.1 * t * n, 1.1 * t
	end
	if b.tipo == "protecao" or b.tipo == "texto" then return num(b.w, 4.5), num(b.h, 0.5) end
	return num(b.w, 2), num(b.h, 1)
end

local function icone(b, id, x, y, w, h, label)
	local ic = b.icone or ""
	if ic ~= "" and minetest.registered_items[ic] then
		return ("item_image_button[%.2f,%.2f;%.2f,%.2f;%s;%s;%s]"):format(x, y, w, h, F(ic), id, F(label))
	elseif ic:find("%.png") then
		return ("image_button[%.2f,%.2f;%.2f,%.2f;%s;%s;%s]"):format(x, y, w, h, F(ic), id, F(label))
	end
	return ("button[%.2f,%.2f;%.2f,%.2f;%s;%s]"):format(x, y, w, h, id, F(label))
end

local DESENHO = {}

DESENHO.boneco = function(out, player, b)
	out[#out + 1] = i3_mineleo.model(player, b.x, b.y, num(b.w, 3.2), num(b.h, 5.6), "i3m_boneco")
end

DESENHO.craft = function(out, player, b)
	local t = num(b.tam, 1)
	out[#out + 1] = ("style_type[list;size=%.2f;spacing=%.2f]"):format(t, 0.1 * t)
	out[#out + 1] = ("list[current_player;craft;%.2f,%.2f;3,3;]"):format(b.x, b.y)
	out[#out + 1] = ("image[%.2f,%.2f;%.2f,%.2f;gui_furnace_arrow_bg.png^[transformR270]"):format(
		b.x + 3.3 * t, b.y + 1.1 * t, t, t)
	out[#out + 1] = ("list[current_player;craftpreview;%.2f,%.2f;1,1;]"):format(b.x + 4.4 * t, b.y + 1.1 * t)
	out[#out + 1] = "listring[current_player;craftpreview]listring[current_player;main]"
	out[#out + 1] = "listring[current_player;craft]listring[current_player;main]"
	out[#out + 1] = "style_type[list;size=1;spacing=0.1]"
end

DESENHO.lixeira = function(out, player, b)
	local t = num(b.tam, 1)
	out[#out + 1] = ("style_type[list;size=%.2f]"):format(t)
	out[#out + 1] = ("list[detached:i3_mineleo_lixo;main;%.2f,%.2f;1,1;]"):format(b.x, b.y)
	out[#out + 1] = "style_type[list;size=1]"
	if (b.rotulo or "") ~= "" then
		out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(b.x, b.y + t + 0.3, F(b.rotulo))
	end
end

DESENHO.mao2 = function(out, player, b)
	if not has_list(player, "offhand") then return end
	local t = num(b.tam, 1)
	out[#out + 1] = ("style_type[list;size=%.2f]"):format(t)
	out[#out + 1] = ("list[current_player;offhand;%.2f,%.2f;1,1;]"):format(b.x, b.y)
	out[#out + 1] = "style_type[list;size=1]"
	out[#out + 1] = "listring[current_player;offhand]listring[current_player;main]"
	if (b.rotulo or "") ~= "" then
		out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(b.x, b.y + t + 0.3, F(b.rotulo))
	end
	if (b.dica or "") ~= "" then
		out[#out + 1] = ("tooltip[%.2f,%.2f;%.2f,%.2f;%s]"):format(b.x, b.y, t, t, F(b.dica))
	end
end

DESENHO.armadura = function(out, player, b)
	local parts = i3_mineleo.armor_parts and i3_mineleo.armor_parts() or {}
	local worn = i3_mineleo.worn and i3_mineleo.worn(player) or {}
	local s = i3_mineleo.state(player)
	local t = num(b.tam, 1)
	for i, p in ipairs(parts) do
		local el, label = p[1], p[2]
		local x, y = b.x, b.y
		if b.param == "v" then y = y + (i - 1) * 1.1 * t else x = x + (i - 1) * 1.1 * t end
		local id = "cp_arm_" .. el
		if s.view == "arm" and s.el == el then
			out[#out + 1] = ("box[%.2f,%.2f;%.2f,%.2f;#3B8526]"):format(x - 0.05, y - 0.05, 1.1 * t, 1.1 * t)
		end
		if worn[el] then
			out[#out + 1] = ("item_image_button[%.2f,%.2f;%.2f,%.2f;%s;%s;]"):format(x, y, t, t, F(worn[el]), id)
		else
			out[#out + 1] = ("button[%.2f,%.2f;%.2f,%.2f;%s;%s]"):format(x, y, t, t, id, F(p[3] or label:sub(1, 4)))
		end
		out[#out + 1] = ("tooltip[%s;%s]"):format(id, F(label .. ": tocar para escolher"))
	end
end

DESENHO.protecao = function(out, player, b)
	local d = minetest.global_exists("armor") and armor.def and armor.def[player:get_player_name()]
	if d then
		out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(b.x, b.y, F(("Proteção: %d   ·   Cura: %d"):format(
			math.floor(d.level or 0), math.floor(d.heal or 0))))
	end
end

DESENHO.texto = function(out, player, b)
	local cor = b.cor and b.cor ~= "" and b.cor
	local txt = F(b.rotulo or "")
	if cor then txt = minetest.colorize(cor, b.rotulo or ""):gsub("[%[%];,\\]", "\\%0") end
	out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(b.x, b.y, txt)
end

-- Icones especiais: "@boneco" (o boneco do jogador, com a roupa de agora)
-- e "@capa" (desenho de capa na cor escolhida).
local function botao_especial(out, player, b, id, w, h)
	local ic = b.icone or ""
	local label = b.rotulo or ""
	if ic == "@capa" then
		local cor = i3_mineleo.capa_cor and i3_mineleo.capa_cor(player) or "#7B1F2B"
		local img = "i3_mineleo_capa_icone.png^[multiply:" .. (cor or "#7B1F2B")
		out[#out + 1] = ("image_button[%.2f,%.2f;%.2f,%.2f;%s;%s;]"):format(b.x, b.y, w, h, F("blank.png"), id)
		local s = math.min(h - 0.1, w * 0.45)
		out[#out + 1] = ("image[%.2f,%.2f;%.2f,%.2f;%s]"):format(b.x + 0.08, b.y + (h - s) / 2, s, s, F(img))
		out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(b.x + s + 0.15, b.y + h / 2, F(label))
		return true
	elseif ic == "@boneco" then
		-- fundo, boneco e texto; por cima um botao transparente pega o toque
		out[#out + 1] = ("box[%.2f,%.2f;%.2f,%.2f;%s]"):format(b.x, b.y, w, h,
			(type(b.cor) == "string" and b.cor:match("^#%x%x%x%x%x%x")) and b.cor:sub(1, 7) or (L.g("cor_botao") or i3_mineleo.CINZA))
		local mw = math.min(w * 0.45, h * 0.6)
		out[#out + 1] = i3_mineleo.model(player, b.x + 0.02, b.y + 0.02, mw, h - 0.04, id .. "_m")
		out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(b.x + mw + 0.1, b.y + h / 2, F(label))
		out[#out + 1] = ("style[%s;bgcolor=#00000000;bgimg=blank.png;bgimg_pressed=blank.png;border=false]"):format(id)
		out[#out + 1] = ("image_button[%.2f,%.2f;%.2f,%.2f;%s;%s;]"):format(b.x, b.y, w, h, F("blank.png"), id)
		return true
	end
end

DESENHO.botao = function(out, player, b)
	local id = "cp_bl_" .. b.id
	local w, h = num(b.w, 2), num(b.h, 1)
	if b.icone == "@boneco" then
		botao_especial(out, player, b, id, w, h)
	else
		if type(b.cor) == "string" and b.cor:match("^#%x%x%x%x%x%x") then
			out[#out + 1] = ("style[%s;%s]"):format(id, i3_mineleo.fundo(b.cor:sub(1, 7)))
		end
		if not botao_especial(out, player, b, id, w, h) then
			out[#out + 1] = icone(b, id, b.x, b.y, w, h, b.rotulo or "")
		end
	end
	if (b.dica or "") ~= "" then out[#out + 1] = ("tooltip[%s;%s]"):format(id, F(b.dica)) end
end

-- Desenha os blocos. opts.editor: marca o bloco escolhido e poe botoes
-- invisiveis por cima de cada um (para escolher no editor).
function i3_mineleo.render_blocos(player, out, opts)
	opts = opts or {}
	out[#out + 1] = "style_type[list;size=1;spacing=0.1]"
	out[#out + 1] = i3_mineleo.estilo_botoes("button,image_button,item_image_button",
		num(L.g("fonte_botao"), 15), L.g("cor_botao") or "#3a3d45")
	for _, b in ipairs(L.blocos()) do
		if b.vis ~= false or opts.editor then
			local fn = DESENHO[b.tipo]
			if fn then
				local ok, err = pcall(fn, out, player, b)
				if not ok then minetest.log("error", "[i3_mineleo] bloco " .. tostring(b.id) .. ": " .. tostring(err)) end
			end
		end
	end
	if opts.editor then
		for _, b in ipairs(L.blocos()) do
			local w, h = i3_mineleo.bloco_area(b)
			local cor = b.id == opts.sel and "#FFD54F60" or (b.vis == false and "#FF000040" or "#FFFFFF10")
			out[#out + 1] = ("box[%.2f,%.2f;%.2f,%.2f;%s]"):format(b.x, b.y, w, h, cor)
			out[#out + 1] = ("style[ed_sel_%s;border=false;bgcolor=#00000000;bgimg=blank.png]"):format(b.id)
			out[#out + 1] = ("image_button[%.2f,%.2f;%.2f,%.2f;blank.png;ed_sel_%s;]"):format(b.x, b.y, w, h, b.id)
			out[#out + 1] = ("tooltip[ed_sel_%s;%s]"):format(b.id, F(b.id .. " (" .. b.tipo .. ")"))
		end
	end
end

local function inv_formspec(player, data, fs)
	local out = {}
	i3_mineleo.render_blocos(player, out)
	fs(table.concat(out))
end

i3_mineleo.register_fields(function(player, s, f)
	for k in pairs(f) do
		local el = k:match("^cp_arm_(%a+)$")
		if el then
			s.view, s.el, s.apage = "arm", el, 1
			return true
		end
		local bid = k:match("^cp_bl_([%w_]+)$")
		if bid then
			local b = L.find(bid)
			if b then i3_mineleo.run_action(player, s, b.acao, b.param) end
			return true
		end
	end
end)

local inv = i3.tabs[1]
if inv and inv.name == "inventory" then
	i3.override_tab("inventory", {
		description = L.g("aba_inv") or "Inventário",
		formspec = inv_formspec,
		slots = true,
	})
end
