-- Aba "Inventario": boneco ao vivo, craft, lixeira, espacos da armadura
-- (tocar abre a escolha no painel da direita), Corpo e roupa (Edit Skin),
-- Capa e Segunda mao. Embaixo o I3 desenha a mochila (slots = true).

local F = minetest.formspec_escape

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

local function inv_formspec(player, data, fs)
	local name = player:get_player_name()
	local out = {
		i3_mineleo.model(player, 0.15, 0.2, 3.2, 5.6, "i3m_boneco"),
		"style[cp_animacoes;bgcolor=#6A3FA0]",
		("button[0.15,5.95;3.2,0.85;cp_animacoes;%s]"):format(F("Animações")),
		("tooltip[cp_animacoes;%s]"):format(F("Sentar, deitar, acenar e dançar")),
		"style_type[list;size=1;spacing=0.1]",
		"list[current_player;craft;3.55,0.25;3,3;]",
		"image[6.85,1.35;1,1;gui_furnace_arrow_bg.png^[transformR270]",
		"list[current_player;craftpreview;7.95,1.35;1,1;]",
		"list[detached:i3_mineleo_lixo;main;9.1,1.35;1,1;]",
		("label[9.1,2.65;%s]"):format(F("Lixo")),
		"listring[current_player;craftpreview]listring[current_player;main]",
		"listring[current_player;craft]listring[current_player;main]",
		"style_type[button;font_size=15;border=false;bgcolor=#3a3d45]",
	}

	-- Armadura: um botao por parte, com a peca vestida.
	local parts = i3_mineleo.armor_parts and i3_mineleo.armor_parts() or {}
	local worn = i3_mineleo.worn and i3_mineleo.worn(player) or {}
	local s = i3_mineleo.state(player)
	for i, p in ipairs(parts) do
		local el, label = p[1], p[2]
		local x = 3.55 + (i - 1) * 1.1
		local id = "cp_arm_" .. el
		if s.view == "arm" and s.el == el then
			out[#out + 1] = ("box[%.2f,3.65;1.1,1.2;#3B8526]"):format(x - 0.05)
		end
		if worn[el] then
			out[#out + 1] = ("item_image_button[%.2f,3.7;1,1;%s;%s;]"):format(x, F(worn[el]), id)
		else
			out[#out + 1] = ("button[%.2f,3.7;1,1;%s;%s]"):format(x, id, F(p[3] or label:sub(1, 4)))
		end
		out[#out + 1] = ("tooltip[%s;%s]"):format(id, F(label .. ": tocar para escolher"))
	end
	if #parts > 0 then
		local d = minetest.global_exists("armor") and armor.def and armor.def[name]
		if d then
			out[#out + 1] = ("label[3.55,6.4;%s]"):format(F(("Proteção: %d   ·   Cura: %d"):format(
				math.floor(d.level or 0), math.floor(d.heal or 0))))
		end
	end

	out[#out + 1] = "style[cp_corpo;bgcolor=#3B8526]"
	out[#out + 1] = ("button[3.55,5.0;1.9,1;cp_corpo;%s]"):format(F("Corpo"))
	out[#out + 1] = ("tooltip[cp_corpo;%s]"):format(F("Pele, rosto, cabelo, olhos, boca, blusa, calça, calçado"))
	out[#out + 1] = ("button[5.55,5.0;1.4,1;cp_capa;%s]"):format(F("Capa"))
	out[#out + 1] = ("button[7.05,5.0;1.95,1;cp_montarias;%s]"):format(F("Montarias"))
	out[#out + 1] = ("tooltip[cp_montarias;%s]"):format(F("Escolha sua montaria terrestre e a voadora"))
	if has_list(player, "offhand") then
		out[#out + 1] = "list[current_player;offhand;9.1,5.0;1,1;]"
		out[#out + 1] = "listring[current_player;offhand]listring[current_player;main]"
		out[#out + 1] = ("tooltip[9.1,5.0;1,1;%s]"):format(F("Segunda mão: arraste uma tocha, escudo..."))
	end
	fs(table.concat(out))
end

i3_mineleo.register_fields(function(player, s, f)
	if f.cp_corpo then
		if minetest.global_exists("edit_skin") and edit_skin.show_formspec then
			edit_skin.show_formspec(player)
		end
		return true
	end
	if f.cp_capa then
		s.view = "capa"
		return true
	end
	for k in pairs(f) do
		local el = k:match("^cp_arm_(%a+)$")
		if el then
			s.view, s.el, s.apage = "arm", el, 1
			return true
		end
	end
end)

local inv = i3.tabs[1]
if inv and inv.name == "inventory" then
	i3.override_tab("inventory", {
		description = "Inventário",
		formspec = inv_formspec,
		slots = true,
	})
end
