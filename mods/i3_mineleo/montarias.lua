-- Area de Montarias no inventario (como no WoW): escolhe a montaria
-- terrestre e a voadora. Os itens Sela e Pena na barra chamam a escolhida.

local F = minetest.formspec_escape
local has = minetest.global_exists("montaria") and montaria.colecao ~= nil

-- O bicho de verdade (malha 3D com a pele dele), parado na pose de pe.
local function modelo(ent, x, y, w, h, fname, cor)
	local def = minetest.registered_entities[ent]
	if not def then return end
	local p = def.initial_properties or {}
	local visual = p.visual or def.visual
	local mesh = p.mesh or def.mesh
	if visual ~= "mesh" or type(mesh) ~= "string" or mesh == "" then return end
	local tex = p.textures or def.textures or {}
	if type(tex) == "string" then tex = { tex } end
	-- mobs_redo: lista de peles alternativas (tabelas); creatura: lista de
	-- peles alternativas para uma malha de um material so.
	if type(tex[1]) == "table" then tex = tex[1] elseif def._creatura_mob and tex[1] then tex = { tex[1] } end
	local t = {}
	for i, v in ipairs(tex) do
		if type(v) == "string" then
			if cor and v ~= "" and v ~= "blank.png" then v = "(" .. v .. ")^[colorize:" .. cor .. ":140" end
			t[#t + 1] = F(v)
		end
	end
	if #t == 0 then return end
	local frames = "0,0"
	local a = def.animation
	if type(a) == "table" and a.stand_start and a.stand_end then
		frames = ("%d,%d"):format(a.stand_start, a.stand_end)
	elseif type(def.animations) == "table" and type(def.animations.stand) == "table"
		and type(def.animations.stand.range) == "table" then
		local r = def.animations.stand.range
		frames = ("%d,%d"):format(r.x or 0, r.y or 0)
	end
	return ("model[%.2f,%.2f;%.2f,%.2f;%s;%s;%s;-15,145;false;false;%s;15]"):format(
		x, y, w, h, fname, F(mesh), table.concat(t, ","), frames)
end

i3_mineleo.modelo_bicho = modelo

i3_mineleo.register_view("montarias", function(out, player, data, s, x, w, H)
	if not has then return end
	local tipo = s.mtipo or "terra"
	local lista = montaria.colecao()[tipo] or {}
	local esc = montaria.escolha(player)[tipo] or lista[1]

	out[#out + 1] = ("button[%.2f,0.2;2.2,0.85;cp_voltar;%s]"):format(x + w - 2.2, F("Voltar"))
	for i, t in ipairs({ { "terra", "Terrestre" }, { "ar", "Voadora" } }) do
		local id = "cp_mt_tipo_" .. t[1]
		if tipo == t[1] then out[#out + 1] = ("style[%s;bgcolor=#FFFFFF;bgimg=i3_mineleo_botao.png^[multiply:#9A9A9A;bgimg_middle=4]"):format(id) end
		out[#out + 1] = ("button[%.2f,0.2;2.6,0.85;%s;%s]"):format(x + (i - 1) * 2.75, id, F(t[2]))
	end
	out[#out + 1] = ("label[%.2f,1.45;%s]"):format(x, F(("Sua montaria %s: %s"):format(
		tipo == "ar" and "voadora" or "terrestre", esc and montaria.nome_bicho(esc) or "nenhuma")))
	out[#out + 1] = ("style[cp_mt_chamar;bgcolor=#FFFFFF;bgimg=i3_mineleo_botao.png^[multiply:#9A9A9A;bgimg_middle=4]button[%.2f,1.05;2.8,0.85;cp_mt_chamar;%s]")
		:format(x + w - 2.8, F(montaria.em_uso(player) and "Não usar" or "Usar"))

	-- Cor da montaria
	local cor = montaria.cor_escolhida and montaria.cor_escolhida(player, tipo)
	out[#out + 1] = ("label[%.2f,2.35;%s]"):format(x, F("Cor:"))
	for i, c in ipairs(montaria.CORES or {}) do
		local cx = x + 0.75 + (i - 1) * 0.62
		if cx + 0.55 > x + w then break end
		local sel = (c[2] == cor)
		out[#out + 1] = ("box[%.2f,2.05;0.58,0.58;%s]"):format(cx - 0.02, sel and "#FFD54F" or "#15171b")
		if c[2] then
			out[#out + 1] = ("box[%.2f,2.09;0.5,0.5;%s]"):format(cx + 0.02, c[2])
		else
			out[#out + 1] = ("box[%.2f,2.09;0.5,0.5;#555a63]label[%.2f,2.34;%s]"):format(cx + 0.02, cx + 0.12, "X")
		end
		local id = "cp_mt_cor_" .. i
		out[#out + 1] = ("style[%s;border=false;bgimg=blank.png;bgcolor=#00000000]"):format(id)
		out[#out + 1] = ("image_button[%.2f,2.05;0.58,0.58;blank.png;%s;]tooltip[%s;%s]"):format(cx - 0.02, id, id, F(c[1]))
	end

	local gy = 2.85
	local gh = H - 1.2 - gy
	local cw, ch = 2.5, 2.75
	local cols = math.max(1, math.floor((w + 0.1) / cw))
	local rows = math.max(1, math.floor((gh + 0.1) / ch))
	local per = cols * rows
	s.mper = per
	local pages = math.max(1, math.ceil(#lista / per))
	s.mpage = math.max(1, math.min(s.mpage or 1, pages))
	for i = 1, per do
		local ent = lista[(s.mpage - 1) * per + i]
		if not ent then break end
		local cx = x + ((i - 1) % cols) * cw
		local cy = gy + math.floor((i - 1) / cols) * ch
		local id = "cp_mt_" .. i
		local nome = montaria.nome_bicho(ent)
		out[#out + 1] = ("box[%.2f,%.2f;2.4,2.65;%s]"):format(cx, cy, ent == esc and "#FFD54F" or "#2f3238")
		out[#out + 1] = ("box[%.2f,%.2f;2.26,2.05;#3a3d45]"):format(cx + 0.07, cy + 0.07)
		local m = modelo(ent, cx + 0.07, cy + 0.07, 2.26, 2.05, "mt_m_" .. i, cor)
		if m then
			out[#out + 1] = m
		else
			local icon = montaria.icone(ent)
			if icon then
				out[#out + 1] = ("item_image[%.2f,%.2f;1.6,1.6;%s]"):format(cx + 0.4, cy + 0.3, F(icon))
			end
		end
		local curto = nome
		if #curto > 16 then curto = curto:sub(1, 15) .. "…" end
		out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(cx + 0.12, cy + 2.37, F(curto))
		-- botao invisivel por cima (o modelo nao recebe toque)
		out[#out + 1] = ("style[%s;border=false;bgimg=blank.png;bgcolor=#00000000]"):format(id)
		out[#out + 1] = ("image_button[%.2f,%.2f;2.4,2.65;blank.png;%s;]"):format(cx, cy, id)
		out[#out + 1] = ("tooltip[%s;%s]"):format(id, F(nome))
	end
	local fy = H - 0.95
	if pages > 1 then
		-- paginas numeradas: < 1 2 3 ... >
		out[#out + 1] = ("button[%.2f,%.2f;0.9,0.85;cp_mt_prev;<]"):format(x, fy)
		out[#out + 1] = ("button[%.2f,%.2f;0.9,0.85;cp_mt_next;>]"):format(x + w - 0.9, fy)
		local bw = 0.8
		local cabe = math.max(1, math.floor((w - 2.0) / (bw + 0.05)))
		local ini = math.max(1, math.min(s.mpage - math.floor(cabe / 2), pages - cabe + 1))
		local fim = math.min(pages, ini + cabe - 1)
		for p = ini, fim do
			local id = "cp_mt_pg_" .. p
			if p == s.mpage then out[#out + 1] = ("style[%s;bgcolor=#FFFFFF;bgimg=i3_mineleo_botao.png^[multiply:#9A9A9A;bgimg_middle=4]"):format(id) end
			out[#out + 1] = ("button[%.2f,%.2f;%.2f,0.85;%s;%d]"):format(
				x + 1.0 + (p - ini) * (bw + 0.05), fy, bw, id, p)
		end
	else
		out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(x, fy + 0.42,
			F("Só vem quando você toca em Usar, ou na Sela e na Pena da barra."))
	end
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
		local pg = tonumber(k:match("^cp_mt_pg_(%d+)$"))
		if pg then s.mpage = pg return true end
		local ci = tonumber(k:match("^cp_mt_cor_(%d+)$"))
		if ci then
			local c = (montaria.CORES or {})[ci]
			if c and montaria.escolher_cor then montaria.escolher_cor(player, s.mtipo or "terra", c[2]) end
			return true
		end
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
