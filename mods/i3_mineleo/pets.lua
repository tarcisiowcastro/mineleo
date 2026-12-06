-- Aba Pets no painel do inventario: lista os bichos que o jogador adotou
-- (admin pode ver os de todo mundo) e controla cada um daqui, mesmo longe:
-- chamar, montar, ordens, cor, tamanho, brilho, nome, liberar e remover.

local F = minetest.formspec_escape
local has = minetest.global_exists("montaria") and montaria.pets ~= nil

local ORDENS = { { "parado", "Parado" }, { "acompanhar", "Seguir" }, { "passear", "Passear" } }

local function admin(name)
	return minetest.check_player_privs(name, { server = true })
end

local function lista(player, s)
	local name = player:get_player_name()
	return montaria.pets((s.pet_todos and admin(name)) and nil or name)
end

local function nome_pet(p)
	local r = p.r
	if r.nome and r.nome ~= "" then return r.nome end
	return r.ent and montaria.nome_bicho(r.ent) or "?"
end

local function situacao(player, p)
	if p.obj then
		local d = vector.distance(player:get_pos(), p.obj:get_pos())
		return ("Perto (%d m)"):format(math.floor(d + 0.5)), "#8BC34A"
	end
	if p.r.pos then
		return ("Longe, em %d, %d, %d"):format(p.r.pos.x, p.r.pos.y, p.r.pos.z), "#FFB74D"
	end
	return "Longe", "#FFB74D"
end

local function card(out, p, i, cx, cy, cw, ch, sel)
	local id = "cp_pt_" .. i
	out[#out + 1] = ("box[%.2f,%.2f;%.2f,%.2f;%s]"):format(cx, cy, cw - 0.1, ch - 0.1, sel and "#FFD54F" or "#2f3238")
	out[#out + 1] = ("box[%.2f,%.2f;%.2f,%.2f;#3a3d45]"):format(cx + 0.06, cy + 0.06, cw - 0.22, ch - 0.7)
	local m = p.r.ent and i3_mineleo.modelo_bicho and
		i3_mineleo.modelo_bicho(p.r.ent, cx + 0.06, cy + 0.06, cw - 0.22, ch - 0.7, "pt_m_" .. i, p.r.cor)
	if m then
		out[#out + 1] = m
	else
		local icon = p.r.ent and montaria.icone(p.r.ent)
		if icon then
			out[#out + 1] = ("item_image[%.2f,%.2f;1.3,1.3;%s]"):format(cx + (cw - 1.4) / 2, cy + 0.3, F(icon))
		end
	end
	local nm = nome_pet(p)
	if #nm > 14 then nm = nm:sub(1, 13) .. "…" end
	out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(cx + 0.1, cy + ch - 0.4,
		minetest.colorize(p.obj and "#FFFFFF" or "#B0B0B0", nm))
	out[#out + 1] = ("style[%s;border=false;bgimg=blank.png;bgcolor=#00000000]"):format(id)
	out[#out + 1] = ("image_button[%.2f,%.2f;%.2f,%.2f;blank.png;%s;]"):format(cx, cy, cw - 0.1, ch - 0.1, id)
	local tip = nome_pet(p) .. "\n" .. (montaria.nome_bicho(p.r.ent or "") or "")
	if p.r.dono then tip = tip .. "\nDono: " .. p.r.dono end
	out[#out + 1] = ("tooltip[%s;%s]"):format(id, F(tip))
end

-- Detalhe do pet escolhido (parte de cima). Devolve a altura usada.
local function detalhe(out, player, s, p, x, w)
	local y = 1.15
	local r = p.r
	local txt, cor = situacao(player, p)
	out[#out + 1] = ("box[%.2f,%.2f;%.2f,4.05;#1b1d22]"):format(x, y, w)
	out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(x + 0.2, y + 0.35, F(nome_pet(p) ..
		"  (" .. montaria.nome_bicho(r.ent or "") .. ")" .. (r.dono and r.dono ~= player:get_player_name()
			and ("  - de " .. r.dono) or "")))
	out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(x + 0.2, y + 0.75, minetest.colorize(cor, F(txt)))

	-- acoes principais
	local bx, by = x + 0.2, y + 1.05
	local bw = math.min(2.3, (w - 0.4 - 0.15 * 4) / 5)
	local acoes = {
		{ "cp_pt_chamar", "Chamar", "#3B8526" },
		{ "cp_pt_montar", "Montar", "#1E6FB8" },
		{ "cp_pt_liberar", "Liberar", "#8a6d1f" },
		{ "cp_pt_remover", s.pet_rm == p.id and "Confirmar?" or "Remover", "#a83232" },
	}
	for i, a in ipairs(acoes) do
		out[#out + 1] = ("button[%.2f,%.2f;%.2f,0.8;%s;%s]"):format(
			bx + (i - 1) * (bw + 0.15), by, bw, a[1], F(a[2]))
	end
	out[#out + 1] = ("tooltip[cp_pt_liberar;%s]tooltip[cp_pt_remover;%s]"):format(
		F("Deixa de ser seu e volta a ser bicho solto"), F("Some do mundo de vez"))

	-- ordens
	by = by + 0.95
	out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(bx, by + 0.38, F("Ordem:"))
	for i, o in ipairs(ORDENS) do
		local id = "cp_pt_o_" .. o[1]
		if r.ordem == o[1] then out[#out + 1] = ("style[%s;bgcolor=#FFFFFF;bgimg=i3_mineleo_botao.png^[multiply:#9A9A9A;bgimg_middle=4]"):format(id) end
		out[#out + 1] = ("button[%.2f,%.2f;1.9,0.75;%s;%s]"):format(bx + 1.2 + (i - 1) * 2.0, by, id, F(o[2]))
	end
	-- brilho
	local bxb = bx + 1.2 + 3 * 2.0 + 0.2
	if bxb + 1.9 <= x + w then
		local id = "cp_pt_brilho"
		if r.brilho then out[#out + 1] = ("style[%s;bgcolor=#FFFFFF;bgimg=i3_mineleo_botao.png^[multiply:#9A9A9A;bgimg_middle=4]"):format(id) end
		out[#out + 1] = ("button[%.2f,%.2f;1.9,0.75;%s;%s]"):format(bxb, by, id, F(r.brilho and "Brilho: sim" or "Brilho: não"))
	end

	-- cores
	by = by + 0.9
	out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(bx, by + 0.3, F("Cor:"))
	for i, c in ipairs(montaria.CORES or {}) do
		local cx = bx + 1.2 + (i - 1) * 0.62
		if cx + 0.58 > x + w then break end
		out[#out + 1] = ("box[%.2f,%.2f;0.58,0.58;%s]"):format(cx - 0.02, by, (c[2] == r.cor) and "#FFD54F" or "#15171b")
		if c[2] then
			out[#out + 1] = ("box[%.2f,%.2f;0.5,0.5;%s]"):format(cx + 0.02, by + 0.04, c[2])
		else
			out[#out + 1] = ("box[%.2f,%.2f;0.5,0.5;#555a63]label[%.2f,%.2f;X]"):format(cx + 0.02, by + 0.04, cx + 0.15, by + 0.3)
		end
		local id = "cp_pt_cor_" .. i
		out[#out + 1] = ("style[%s;border=false;bgimg=blank.png;bgcolor=#00000000]"):format(id)
		out[#out + 1] = ("image_button[%.2f,%.2f;0.58,0.58;blank.png;%s;]tooltip[%s;%s]"):format(cx - 0.02, by, id, id, F(c[1]))
	end

	-- tamanho e nome
	by = by + 0.75
	out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(bx, by + 0.38, F("Tamanho:"))
	local esc = r.escala or 1
	for i, e in ipairs(montaria.ESCALAS or {}) do
		local id = "cp_pt_esc_" .. i
		if math.abs(esc - e[2]) < 0.01 then out[#out + 1] = ("style[%s;bgcolor=#FFFFFF;bgimg=i3_mineleo_botao.png^[multiply:#9A9A9A;bgimg_middle=4]"):format(id) end
		out[#out + 1] = ("button[%.2f,%.2f;1.45,0.75;%s;%s]"):format(bx + 1.2 + (i - 1) * 1.5, by, id, F(e[1]))
	end
	local nx = bx + 1.2 + 4 * 1.5 + 0.2
	local nw = x + w - nx - 1.4
	if nw >= 1.5 then
		out[#out + 1] = i3_mineleo.campo(nx, by, nw, 0.75, "cp_pt_nome")
		out[#out + 1] = ("field[%.2f,%.2f;%.2f,0.75;cp_pt_nome;;%s]field_close_on_enter[cp_pt_nome;false]"):format(
			nx, by, nw, F(r.nome or ""))
		out[#out + 1] = ("button[%.2f,%.2f;1.2,0.75;cp_pt_nome_ok;%s]tooltip[cp_pt_nome_ok;%s]"):format(
			nx + nw + 0.1, by, F("Nome"), F("Salvar o nome escrito ao lado"))
	end
	return 4.2
end

i3_mineleo.register_view("pets", function(out, player, data, s, x, w, H)
	if not has then
		out[#out + 1] = ("label[%.2f,0.6;%s]"):format(x, F("Pets indisponíveis (mod montaria desligado)."))
		return
	end
	local name = player:get_player_name()
	local todos = lista(player, s)
	out[#out + 1] = ("button[%.2f,0.2;2.2,0.85;cp_voltar;%s]"):format(x + w - 2.2, F("Voltar"))
	out[#out + 1] = ("label[%.2f,0.62;%s]"):format(x, F(("%s (%d)"):format(
		s.pet_todos and "Pets de todos" or "Seus pets", #todos)))
	if admin(name) then
		out[#out + 1] = ("button[%.2f,0.2;3.2,0.85;cp_pt_todos;%s]"):format(x + w - 5.6,
			F(s.pet_todos and "Só os meus" or "Ver de todos"))
	end

	local sel
	for _, p in ipairs(todos) do
		if p.id == s.pet_sel then sel = p end
	end
	if not sel then s.pet_sel = nil end

	local gy = 1.15
	if sel then gy = gy + detalhe(out, player, s, sel, x, w) end
	if s.pet_msg and s.pet_msg ~= "" then
		out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(x, gy + 0.15, minetest.colorize("#FFD54F", F(s.pet_msg)))
		gy = gy + 0.45
	end

	if #todos == 0 then
		out[#out + 1] = ("textarea[%.2f,%.2f;%.2f,3;;;%s]"):format(x, gy + 0.2, w, F(
			"Você ainda não tem pets.\n\nPara adotar: mão vazia + botão direito num bicho " ..
			"(no celular, segure o dedo nele). Ele vira seu, segue você e aparece aqui."))
		return
	end

	local cw, ch = 2.1, 2.45
	local cols = math.max(1, math.floor((w + 0.1) / cw))
	cw = (w + 0.1) / cols
	local rows = math.max(1, math.floor((H - 1.1 - gy + 0.1) / ch))
	local per = cols * rows
	s.pet_per = per
	local pages = math.max(1, math.ceil(#todos / per))
	s.pet_page = math.max(1, math.min(s.pet_page or 1, pages))
	for i = 1, per do
		local p = todos[(s.pet_page - 1) * per + i]
		if not p then break end
		card(out, p, i, x + ((i - 1) % cols) * cw, gy + math.floor((i - 1) / cols) * ch, cw, ch, p.id == s.pet_sel)
	end
	local fy = H - 0.95
	if pages > 1 then
		out[#out + 1] = ("button[%.2f,%.2f;0.9,0.85;cp_pt_prev;<]"):format(x, fy)
		out[#out + 1] = ("button[%.2f,%.2f;0.9,0.85;cp_pt_next;>]"):format(x + w - 0.9, fy)
		local bw = 0.8
		local cabe = math.max(1, math.floor((w - 2.0) / (bw + 0.05)))
		local ini = math.max(1, math.min(s.pet_page - math.floor(cabe / 2), pages - cabe + 1))
		for pg = ini, math.min(pages, ini + cabe - 1) do
			local id = "cp_pt_pg_" .. pg
			if pg == s.pet_page then out[#out + 1] = ("style[%s;bgcolor=#FFFFFF;bgimg=i3_mineleo_botao.png^[multiply:#9A9A9A;bgimg_middle=4]"):format(id) end
			out[#out + 1] = ("button[%.2f,%.2f;%.2f,0.85;%s;%d]"):format(x + 1.0 + (pg - ini) * (bw + 0.05), fy, bw, id, pg)
		end
	else
		out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(x, fy + 0.42,
			F("Toque num pet para controlar. Cinza = longe (não carregado)."))
	end
end)

i3_mineleo.register_fields(function(player, s, f)
	if f.cp_pets then
		s.view, s.pet_msg = "pets", ""
		return true
	end
	if s.view ~= "pets" or not has then return false end
	local name = player:get_player_name()
	local function acao(a, arg)
		local msg = montaria.pet_acao(player, s.pet_sel, a, arg)
		s.pet_msg = msg or ""
		return true
	end
	if f.cp_pt_todos and admin(name) then
		s.pet_todos, s.pet_page, s.pet_sel = not s.pet_todos, 1, nil
		return true
	end
	if f.cp_pt_prev then s.pet_page = (s.pet_page or 1) - 1 return true end
	if f.cp_pt_next then s.pet_page = (s.pet_page or 1) + 1 return true end
	for k in pairs(f) do
		local pg = tonumber(k:match("^cp_pt_pg_(%d+)$"))
		if pg then s.pet_page = pg return true end
	end
	if s.pet_sel then
		if f.cp_pt_remover then
			if s.pet_rm == s.pet_sel then
				s.pet_rm = nil
				acao("remover")
				s.pet_sel = nil
			else
				s.pet_rm = s.pet_sel
				s.pet_msg = "Toque de novo em Confirmar para remover de vez."
			end
			return true
		end
		s.pet_rm = nil
		if f.cp_pt_chamar then return acao("chamar") end
		if f.cp_pt_montar then
			local msg = montaria.pet_acao(player, s.pet_sel, "montar")
			if msg == "" then
				minetest.close_formspec(name, "")
			else
				s.pet_msg = msg
			end
			return true
		end
		if f.cp_pt_liberar then
			acao("liberar")
			s.pet_sel = nil
			return true
		end
		if f.cp_pt_brilho then
			local r = montaria.pet(s.pet_sel)
			return acao("brilho", not (r and r.brilho))
		end
		if f.cp_pt_nome_ok or (f.key_enter_field == "cp_pt_nome") then
			return acao("nome", f.cp_pt_nome or "")
		end
		for _, o in ipairs(ORDENS) do
			if f["cp_pt_o_" .. o[1]] then return acao(o[1]) end
		end
		for k in pairs(f) do
			local ci = tonumber(k:match("^cp_pt_cor_(%d+)$"))
			if ci then
				local c = (montaria.CORES or {})[ci]
				if c then return acao("cor", c[2]) end
				return true
			end
			local ei = tonumber(k:match("^cp_pt_esc_(%d+)$"))
			if ei then
				local e = (montaria.ESCALAS or {})[ei]
				if e then return acao("escala", e[2]) end
				return true
			end
		end
	end
	for k in pairs(f) do
		local i = tonumber(k:match("^cp_pt_(%d+)$"))
		if i then
			local todos = lista(player, s)
			local p = todos[((s.pet_page or 1) - 1) * (s.pet_per or 1) + i]
			if p then
				s.pet_sel = (s.pet_sel ~= p.id) and p.id or nil
				s.pet_msg, s.pet_rm = "", nil
			end
			return true
		end
	end
	return false
end)
