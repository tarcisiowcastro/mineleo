-- Vilas: descobre a vila de cada morador, da nome a ela e guarda o jornal.

local mundo = cerebro.dados.mundo

-- Vilas geradas pelo mg_villages: { vx, vh, vz, vs, name }
local function todas_vilas()
	local mg = rawget(_G, "mg_villages")
	if mg and type(mg.all_villages) == "table" then
		return mg.all_villages
	end
	return {}
end

local function raio_vila(v)
	return (tonumber(v.vs) or 30) + 8
end

function cerebro.dentro_de_vila(pos)
	for _, v in pairs(todas_vilas()) do
		if v.vx and v.vz then
			local dx, dz = pos.x - v.vx, pos.z - v.vz
			local r = raio_vila(v)
			if dx * dx + dz * dz <= r * r then
				return true
			end
		end
	end
	return false
end

-- Nome bonito e fixo para a vila (sorteado uma vez e gravado).
local function nome_da_vila(id)
	local k = "nomevila:" .. id
	local n = cerebro.storage:get_string(k)
	if n ~= "" then
		return n
	end
	n = cerebro.sortear(mundo.nomes_vila) or ("Vila " .. id)
	cerebro.storage:set_string(k, n)
	return n
end

-- Vila mais proxima de uma posicao (ate 200 blocos). Sem vila: "campo".
function cerebro.vila_de(pos)
	local melhor, md
	for _, v in pairs(todas_vilas()) do
		if v.vx and v.vz then
			local dx, dz = pos.x - v.vx, pos.z - v.vz
			local d = dx * dx + dz * dz
			if d < 200 * 200 and (not md or d < md) then
				melhor, md = v, d
			end
		end
	end
	if not melhor then
		local id = ("campo_%d_%d"):format(math.floor(pos.x / 200), math.floor(pos.z / 200))
		return {
			id = id, nome = nome_da_vila(id),
			centro = { x = math.floor(pos.x / 200) * 200 + 100, y = pos.y,
				z = math.floor(pos.z / 200) * 200 + 100 },
			sem_vila = true,
		}
	end
	local id = tostring(melhor.vx) .. "_" .. tostring(melhor.vz)
	return {
		id = id,
		nome = nome_da_vila(id),
		centro = { x = melhor.vx, y = tonumber(melhor.vh) or pos.y, z = melhor.vz },
	}
end

----------------------------------------------------------------------
-- Moradores ativos (carregados) — para achar com quem conversar.
----------------------------------------------------------------------
cerebro.ativos = {}   -- id -> entidade

function cerebro.registrar(self)
	cerebro.ativos[self.inventory_name] = self
end

function cerebro.moradores_perto(pos, raio, exceto)
	local lista = {}
	for id, ent in pairs(cerebro.ativos) do
		local obj = ent.object
		local p = obj and obj:get_pos()
		if not p then
			cerebro.ativos[id] = nil
		elseif ent ~= exceto and ent.cerebro and vector.distance(p, pos) <= raio then
			lista[#lista + 1] = ent
		end
	end
	return lista
end

----------------------------------------------------------------------
-- Jornal da vila
----------------------------------------------------------------------
local MAX_NOTICIAS = 40

function cerebro.noticia(vila_id, tipo, vars, texto_pronto)
	local texto = texto_pronto
	if not texto then
		local lista = mundo.jornal and mundo.jornal[tipo]
		texto = cerebro.preencher(cerebro.sortear(lista) or "", vars)
	end
	if texto == "" then
		return
	end
	local dia = minetest.get_day_count and minetest.get_day_count() or 0
	local item = { t = os.time(), dia = dia, txt = texto }
	for _, k in ipairs({ "jornal:" .. vila_id, "jornal:geral" }) do
		local l = cerebro.ler(k, {})
		table.insert(l, 1, item)
		while #l > MAX_NOTICIAS do
			table.remove(l)
		end
		cerebro.gravar(k, l)
	end
end

function cerebro.noticias(vila_id, n)
	local l = cerebro.ler("jornal:" .. (vila_id or "geral"), {})
	local r = {}
	for i = 1, math.min(n or 10, #l) do
		r[#r + 1] = l[i]
	end
	return r
end

-- Curiosidades e clima aparecem sozinhos no jornal das vilas com jogador perto.
local function noticias_do_dia()
	local vistas = {}
	for _, player in ipairs(minetest.get_connected_players()) do
		local v = cerebro.vila_de(player:get_pos())
		if not vistas[v.id] then
			vistas[v.id] = true
			local moradores = cerebro.moradores_perto(player:get_pos(), 120)
			local m = moradores[1] and moradores[1].cerebro
			local tipo = math.random() < 0.6 and "curiosidade" or "clima"
			cerebro.noticia(v.id, tipo, {
				vila = v.nome, nome = m and m.nome, jogador = player:get_player_name(),
			})
		end
	end
	minetest.after(math.random(900, 1500), noticias_do_dia)
end
minetest.after(600, noticias_do_dia)

----------------------------------------------------------------------
-- /jornal: mostra as noticias da vila mais proxima
----------------------------------------------------------------------
function cerebro.formspec_jornal(pos)
	local v = cerebro.vila_de(pos)
	local linhas = {}
	for _, n in ipairs(cerebro.noticias(v.id, 12)) do
		linhas[#linhas + 1] = "• " .. n.txt
	end
	if #linhas == 0 then
		linhas[1] = "Nada de novo por aqui... ainda!"
	end
	local outras = {}
	for _, n in ipairs(cerebro.noticias("geral", 6)) do
		outras[#outras + 1] = "• " .. n.txt
	end
	return "formspec_version[4]size[14,11]" ..
		"label[0.5,0.6;" .. minetest.formspec_escape("JORNAL DE " .. v.nome:upper()) .. "]" ..
		"textarea[0.5,1.1;13,5.6;;;" .. minetest.formspec_escape(table.concat(linhas, "\n\n")) .. "]" ..
		"label[0.5,7.1;Pelo mundo]" ..
		"textarea[0.5,7.5;13,2.6;;;" .. minetest.formspec_escape(table.concat(outras, "\n")) .. "]" ..
		"button_exit[5.5,10.2;3,0.7;fechar;Fechar]"
end

minetest.register_chatcommand("jornal", {
	description = "Mostra as notícias da vila mais perto",
	func = function(name)
		local player = minetest.get_player_by_name(name)
		if not player then
			return false, "Só dentro do jogo."
		end
		minetest.show_formspec(name, "cerebro_npc:jornal", cerebro.formspec_jornal(player:get_pos()))
		return true
	end,
})
