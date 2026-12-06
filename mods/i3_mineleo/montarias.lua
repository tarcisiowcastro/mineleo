-- Area de Montarias no inventario (como no WoW): escolhe a montaria
-- terrestre e a voadora. Os itens Sela e Pena na barra chamam a escolhida.

local F = minetest.formspec_escape
local has = minetest.global_exists("montaria") and montaria.colecao ~= nil

i3_mineleo.register_view("montarias", function(out, player, data, s, x, w, H)
	if not has then return end
	local tipo = s.mtipo or "terra"
	local lista = montaria.colecao()[tipo] or {}
	local esc = montaria.escolha(player)[tipo] or lista[1]

	out[#out + 1] = ("button[%.2f,0.2;2.2,0.85;cp_voltar;%s]"):format(x + w - 2.2, F("Voltar"))
	for i, t in ipairs({ { "terra", "Terrestre" }, { "ar", "Voadora" } }) do
		local id = "cp_mt_tipo_" .. t[1]
		if tipo == t[1] then out[#out + 1] = ("style[%s;bgcolor=#3B8526]"):format(id) end
		out[#out + 1] = ("button[%.2f,0.2;2.6,0.85;%s;%s]"):format(x + (i - 1) * 2.75, id, F(t[2]))
	end
	out[#out + 1] = ("label[%.2f,1.45;%s]"):format(x, F(("Sua montaria %s: %s"):format(
		tipo == "ar" and "voadora" or "terrestre", esc and montaria.nome_bicho(esc) or "nenhuma")))
	out[#out + 1] = ("style[cp_mt_chamar;bgcolor=#3B8526]button[%.2f,1.05;2.8,0.85;cp_mt_chamar;%s]")
		:format(x + w - 2.8, F("Chamar agora"))

	local gy = 2.1
	local gh = H - 1.2 - gy
	local sp = 1.75
	local cols = math.max(1, math.floor((w + 0.1) / sp))
	local rows = math.max(1, math.floor((gh + 0.1) / sp))
	local per = cols * rows
	s.mper = per
	local pages = math.max(1, math.ceil(#lista / per))
	s.mpage = math.max(1, math.min(s.mpage or 1, pages))
	for i = 1, per do
		local ent = lista[(s.mpage - 1) * per + i]
		if not ent then break end
		local cx = x + ((i - 1) % cols) * sp
		local cy = gy + math.floor((i - 1) / cols) * sp
		local id = "cp_mt_" .. i
		if ent == esc then
			out[#out + 1] = ("box[%.2f,%.2f;1.79,1.79;#FFD54F]"):format(cx - 0.07, cy - 0.07)
		end
		local icon = montaria.icone(ent)
		local nome = montaria.nome_bicho(ent)
		if icon then
			out[#out + 1] = ("item_image_button[%.2f,%.2f;1.65,1.65;%s;%s;]"):format(cx, cy, F(icon), id)
		else
			out[#out + 1] = ("button[%.2f,%.2f;1.65,1.65;%s;%s]"):format(cx, cy, id, F(nome:sub(1, 9)))
		end
		out[#out + 1] = ("tooltip[%s;%s]"):format(id, F(nome))
	end
	local fy = H - 0.95
	if pages > 1 then
		out[#out + 1] = ("button[%.2f,%.2f;2.4,0.85;cp_mt_prev;%s]"):format(x, fy, F("< Anterior"))
		out[#out + 1] = ("button[%.2f,%.2f;2.4,0.85;cp_mt_next;%s]"):format(x + w - 2.4, fy, F("Próxima >"))
	end
	out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(x + (pages > 1 and 2.6 or 0), fy + 0.42,
		F("Na barra: Sela chama a terrestre, Pena chama a voadora."))
end)

i3_mineleo.register_fields(function(player, s, f)
	if f.cp_montarias then
		s.view = "montarias"
		return true
	end
	if s.view ~= "montarias" or not has then return false end
	if f.cp_mt_tipo_terra then s.mtipo, s.mpage = "terra", 1 return true end
	if f.cp_mt_tipo_ar then s.mtipo, s.mpage = "ar", 1 return true end
	if f.cp_mt_prev then s.mpage = (s.mpage or 1) - 1 return true end
	if f.cp_mt_next then s.mpage = (s.mpage or 1) + 1 return true end
	if f.cp_mt_chamar then
		minetest.close_formspec(player:get_player_name(), "")
		montaria.invocar(player, s.mtipo or "terra")
		return true
	end
	for k in pairs(f) do
		local i = tonumber(k:match("^cp_mt_(%d+)$"))
		if i then
			local tipo = s.mtipo or "terra"
			local ent = (montaria.colecao()[tipo] or {})[((s.mpage or 1) - 1) * (s.mper or 1) + i]
			if ent then montaria.escolher(player, tipo, ent) end
			return true
		end
	end
	return false
end)
