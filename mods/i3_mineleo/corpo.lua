-- Corpo (Edit Skin) dentro do painel da direita do inventario, com Voltar:
-- partes em botoes (Modelo, Pele, Olhos, Boca, Cabelo, Chapeu, Blusa,
-- Calca, Calcado); cada opcao aparece num boneco ja vestido com ela; cores
-- da pele, cabelo, blusa e calca. Muda na hora no boneco do inventario.

local F = minetest.formspec_escape
local has = minetest.global_exists("edit_skin") and edit_skin.player_skins ~= nil
	and edit_skin.compile_skin ~= nil

local PARTES = {
	{ "template", "Modelo" }, { "base", "Pele" }, { "eye", "Olhos" }, { "mouth", "Boca" },
	{ "hair", "Cabelo" }, { "headwear", "Chapéu" }, { "top", "Blusa" }, { "bottom", "Calça" },
	{ "footwear", "Calçado" },
}
local COLORIVEL = { base = true, hair = true, top = true, bottom = true }

local function cor_str(n)
	if type(n) ~= "number" then return nil end
	if minetest.colorspec_to_colorstring then return minetest.colorspec_to_colorstring(n) end
	return ("#%06X"):format(n % 0x1000000)
end

local function pode(player, tex)
	local name = player:get_player_name()
	if edit_skin.restricted_to_admin and edit_skin.restricted_to_admin[tex]
		and not minetest.check_player_privs(name, { edit_skin_admin = true }) then
		return false
	end
	local rp = edit_skin.restricted_to_player and edit_skin.restricted_to_player[tex]
	if rp then
		if type(rp) == "string" then return rp == name end
		if type(rp) == "table" then
			if rp[name] then return true end
			for _, v in ipairs(rp) do if v == name then return true end end
			return false
		end
	end
	return true
end

local function opcoes(player, parte)
	local out = {}
	for _, tex in ipairs(edit_skin[parte] or {}) do
		if pode(player, tex) then out[#out + 1] = tex end
	end
	return out
end

-- Boneco com a pele "skin".
local function boneco(player, skin, x, y, w, h, fname)
	local props = player:get_properties()
	if not props.mesh or props.mesh == "" then return "" end
	local ok, tex = pcall(edit_skin.compile_skin, skin)
	if not ok or type(tex) ~= "string" then return "" end
	local t = {}
	for i, v in ipairs(props.textures or {}) do t[i] = i == 1 and F(tex) or "blank.png" end
	if #t == 0 then t[1] = F(tex) end
	return ("model[%.2f,%.2f;%.2f,%.2f;%s;%s;%s;0,-160;false;false;0,0]"):format(
		x, y, w, h, fname, F(props.mesh), table.concat(t, ","))
end

local function aplicar(player)
	pcall(edit_skin.update_player_skin, player)
	pcall(edit_skin.save, player)
end

i3_mineleo.register_view("corpo", function(out, player, data, s, x, w, H)
	if not has then
		out[#out + 1] = ("label[%.2f,1;%s]"):format(x, F("Edit Skin não está ativo."))
		return
	end
	local skin = edit_skin.player_skins[player]
	if not skin then return end
	local parte = s.cparte or "base"

	out[#out + 1] = ("button[%.2f,0.2;2.2,0.85;cp_voltar;%s]"):format(x + w - 2.2, F("Voltar"))
	out[#out + 1] = ("label[%.2f,0.6;%s]"):format(x, F("Corpo: toque numa opção"))
	-- Partes (botoes, sem rolagem)
	local bw = 1.95
	local cols = math.max(1, math.floor((w + 0.1) / (bw + 0.1)))
	local py = 1.15
	for i, p in ipairs(PARTES) do
		local id = "cp_co_parte_" .. p[1]
		if p[1] == parte then out[#out + 1] = ("style[%s;bgcolor=#FFFFFF;bgimg=i3_mineleo_botao.png^[multiply:#8D939B;bgimg_middle=4]"):format(id) end
		out[#out + 1] = ("button[%.2f,%.2f;%.2f,0.75;%s;%s]"):format(
			x + ((i - 1) % cols) * (bw + 0.1), py + math.floor((i - 1) / cols) * 0.85, bw, id, F(p[2]))
	end
	local gy = py + math.ceil(#PARTES / cols) * 0.85 + 0.15

	-- Cores (embaixo)
	local cores
	if COLORIVEL[parte] then
		cores = parte == "base" and edit_skin.base_color or edit_skin.color
	end
	local fy = H - 0.95
	local cy = cores and (fy - 0.95) or fy
	local gh = cy - gy - 0.1

	if parte == "template" then
		local mw = math.min(3.2, (w - 0.3) / 2)
		for i, t in ipairs({ { "steve", "Modelo 1" }, { "alex", "Modelo 2" } }) do
			local cx = x + (i - 1) * (mw + 0.3)
			local preset = edit_skin[t[1]]
			if preset then
				out[#out + 1] = ("box[%.2f,%.2f;%.2f,%.2f;#3a3d45]"):format(cx, gy, mw, gh)
				out[#out + 1] = boneco(player, preset, cx, gy, mw, gh - 0.9, "co_tpl_" .. i)
				out[#out + 1] = ("button[%.2f,%.2f;%.2f,0.8;cp_co_%s;%s]"):format(cx, gy + gh - 0.85, mw, t[1], F(t[2]))
			end
		end
		out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(x, fy + 0.42, F("Um modelo troca tudo de uma vez."))
		return
	end

	local lista = opcoes(player, parte)
	local cw, ch = 1.9, 2.9
	local gc = math.max(1, math.floor((w + 0.1) / cw))
	local gr = math.max(1, math.floor((gh + 0.1) / ch))
	if gr * ch > gh + 0.1 then ch = gh / gr end
	local per = gc * gr
	s.cper = per
	local pages = math.max(1, math.ceil(#lista / per))
	s.cpage = math.max(1, math.min(s.cpage or 1, pages))
	for i = 1, per do
		local tex = lista[(s.cpage - 1) * per + i]
		if not tex then break end
		local cx = x + ((i - 1) % gc) * cw
		local cyy = gy + math.floor((i - 1) / gc) * ch
		local id = "cp_co_i_" .. i
		out[#out + 1] = ("box[%.2f,%.2f;%.2f,%.2f;%s]"):format(cx, cyy, cw - 0.1, ch - 0.1,
			skin[parte] == tex and "#FFD54F" or "#3a3d45")
		local prova = table.copy(skin)
		prova[parte] = tex
		out[#out + 1] = boneco(player, prova, cx + 0.05, cyy + 0.05, cw - 0.2, ch - 0.2, "co_m_" .. i)
		out[#out + 1] = ("style[%s;border=false;bgimg=blank.png;bgcolor=#00000000]"):format(id)
		out[#out + 1] = ("image_button[%.2f,%.2f;%.2f,%.2f;blank.png;%s;]"):format(cx, cyy, cw - 0.1, ch - 0.1, id)
	end
	if #lista == 0 then
		out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(x, gy + 0.5, F("Nenhuma opção."))
	end

	if cores then
		local n = #cores
		local cs = math.min(0.85, (w + 0.1) / n - 0.1)
		local atual = skin[parte .. "_color"]
		for i, c in ipairs(cores) do
			local cx = x + (i - 1) * (cs + 0.1)
			local id = "cp_co_cor_" .. i
			if atual == c then
				out[#out + 1] = ("box[%.2f,%.2f;%.2f,%.2f;#FFFFFF]"):format(cx - 0.05, cy - 0.05, cs + 0.1, cs + 0.1)
			end
			local str = cor_str(c)
			if str then
				out[#out + 1] = ("image_button[%.2f,%.2f;%.2f,%.2f;%s;%s;]"):format(cx, cy, cs, cs,
					F("blank.png^[noalpha^[colorize:" .. str .. ":255"), id)
			end
		end
	end
	if pages > 1 then
		out[#out + 1] = ("button[%.2f,%.2f;2.4,0.85;cp_co_prev;%s]"):format(x, fy, F("< Anterior"))
		out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(x + 2.6, fy + 0.42, F(("%d de %d"):format(s.cpage, pages)))
		out[#out + 1] = ("button[%.2f,%.2f;2.4,0.85;cp_co_next;%s]"):format(x + w - 2.4, fy, F("Próxima >"))
	end
end)

i3_mineleo.register_fields(function(player, s, f)
	if f.cp_corpo then
		s.view = "corpo"
		return true
	end
	if s.view ~= "corpo" or not has then return false end
	local skin = edit_skin.player_skins[player]
	if not skin then return false end
	local parte = s.cparte or "base"
	if f.cp_co_prev then s.cpage = (s.cpage or 1) - 1 return true end
	if f.cp_co_next then s.cpage = (s.cpage or 1) + 1 return true end
	for _, t in ipairs({ "steve", "alex" }) do
		if f["cp_co_" .. t] and edit_skin[t] then
			edit_skin.player_skins[player] = table.copy(edit_skin[t])
			aplicar(player)
			return true
		end
	end
	for k in pairs(f) do
		local p = k:match("^cp_co_parte_(%a+)$")
		if p then
			s.cparte, s.cpage = p, 1
			return true
		end
		local i = tonumber(k:match("^cp_co_i_(%d+)$"))
		if i then
			local tex = opcoes(player, parte)[((s.cpage or 1) - 1) * (s.cper or 1) + i]
			if tex then
				skin[parte] = tex
				aplicar(player)
			end
			return true
		end
		local ci = tonumber(k:match("^cp_co_cor_(%d+)$"))
		if ci and COLORIVEL[parte] then
			local cores = parte == "base" and edit_skin.base_color or edit_skin.color
			if cores and cores[ci] then
				skin[parte .. "_color"] = cores[ci]
				aplicar(player)
			end
			return true
		end
	end
	return false
end)
