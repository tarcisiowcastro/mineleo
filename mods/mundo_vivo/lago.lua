-- /lago [raio]  (admin): cava um lago bonito na frente do jogador, com praia,
-- cais de madeira com lanternas e barquinhos, farol listrado (da para subir
-- por dentro), ilhota com arvore, vitórias-regias e taboas.
--
-- REGRA: antes de mexer em qualquer coisa confere uma area bem maior que o
-- lago (raio + 15). Se tiver QUALQUER construcao (ou lugar onde jogador
-- colocou bloco), nao faz nada e avisa onde esta.

local A = mundo_vivo.dados.aventura.lago or {}

local AGUA = "default:river_water_source"

local function forma(ang, fase)
	return 0.82 + 0.16 * math.sin(3 * ang + fase) + 0.07 * math.sin(5 * ang + fase * 2)
end

-- Lugar bom para lago? Chao natural quase plano em volta, sem agua no
-- meio e nenhuma construcao com folga de 15 blocos. Devolve y0 ou nil, motivo.
function mundo_vivo.lugar_de_lago(cx, cz, yref, R)
	local chao, nome_chao = mundo_vivo.chao({ x = cx, y = yref, z = cz }, 20, 25)
	if not chao then
		return nil, "não achei o chão"
	end
	if not cerebro.e_natural(nome_chao) then
		return nil, "o chão ali é construção (" .. tostring(nome_chao) .. ")"
	end
	local y0 = chao.y - 1
	for i = 0, 11 do
		local a = i * math.pi / 6
		local r = R + 3
		local p, n = mundo_vivo.chao({ x = cx + math.sin(a) * r, y = y0, z = cz + math.cos(a) * r }, 8, 8)
		if not p then
			return nil, "terreno muito torto (morro ou buraco)"
		end
		if minetest.get_item_group(minetest.get_node(p).name, "water") > 0
				or minetest.get_item_group(n, "water") > 0 then
			return nil, "já tem água ali"
		end
		if math.abs((p.y - 1) - y0) > 3 then
			return nil, "terreno muito torto (morro ou buraco)"
		end
	end
	local M = R + 15
	local tem, onde, oque = cerebro.area_tem_construcao({ x = cx - M, y = y0 - 7, z = cz - M },
		{ x = cx + M, y = y0 + 20, z = cz + M })
	if tem then
		return nil, "tem construção perto (" .. tostring(oque) .. " em " .. minetest.pos_to_string(onde) .. ")"
	end
	-- prefere campo aberto: nao derruba um bosque para fazer lago
	if mundo_vivo.contar_arvores({ x = cx - R, y = y0 + 1, z = cz - R }, { x = cx + R, y = y0 + 14, z = cz + R }) > 30 then
		return nil, "muitas árvores ali"
	end
	return y0
end

local cid_tronco
function mundo_vivo.contar_arvores(p1, p2)
	if not cid_tronco then
		cid_tronco = {}
		for nome in pairs(minetest.registered_nodes) do
			if minetest.get_item_group(nome, "tree") > 0 then
				cid_tronco[minetest.get_content_id(nome)] = true
			end
		end
	end
	local vm = minetest.get_voxel_manip()
	local e1, e2 = vm:read_from_map(p1, p2)
	local area = VoxelArea:new({ MinEdge = e1, MaxEdge = e2 })
	local data = vm:get_data()
	local n = 0
	for i in area:iterp(p1, p2) do
		if cid_tronco[data[i]] then
			n = n + 1
		end
	end
	return n
end

-- Faz o lago com centro (cx, cz) e agua no nivel y0. O cais aponta para
-- (alvo_x, alvo_z), normalmente de onde as pessoas vem.
function mundo_vivo.lago_em(cx, cz, y0, R, alvo_x, alvo_z, sem_aviso)
	local M = R + 15
	local tem, onde, oque = cerebro.area_tem_construcao({ x = cx - M, y = y0 - 7, z = cz - M },
		{ x = cx + M, y = y0 + 20, z = cz + M })
	if tem then
		return false, "Tem construção perto (" .. tostring(oque) .. " em " .. minetest.pos_to_string(onde) ..
			"). O lago precisa de um lugar livre com folga de 15 blocos. Escolha outro lugar."
	end

	local o = mundo_vivo.obra(true)
	local fase = math.random() * 6.28
	local ilha = R >= 10 and { x = cx + math.floor(R * 0.25), z = cz - math.floor(R * 0.2), r = 2.6 } or nil

	-- angulo do cais: virado para quem chega; farol do lado oposto
	local ang_cais = math.atan2((alvo_x or cx) - cx, ((alvo_z or cz + 1) - cz))
	local ang_farol = ang_cais + math.pi * 0.8

	for dx = -R - 4, R + 4 do
		for dz = -R - 4, R + 4 do
			local x, z = cx + dx, cz + dz
			local ang = math.atan2(dx, dz)
			local d = math.sqrt(dx * dx + dz * dz) / (R * forma(ang, fase))
			local na_ilha = ilha and math.sqrt((x - ilha.x) ^ 2 + (z - ilha.z) ^ 2) <= ilha.r
			if d < 1 and not na_ilha then
				local fundo = math.max(1, math.floor(1 + 4 * (1 - d * d)))
				for y = y0 - fundo + 1, y0 do
					o.por({ x = x, y = y, z = z }, AGUA)
				end
				local piso = d > 0.75 and "default:sand" or (math.random() < 0.3 and "default:clay" or "default:dirt")
				o.por({ x = x, y = y0 - fundo, z = z }, piso)
				for y = y0 + 1, y0 + 18 do
					o.por({ x = x, y = y, z = z }, "air")
				end
			elseif d < 1.3 or na_ilha then
				-- margem/praia: chao firme ate o nivel da agua (a agua nao vaza)
				local topo = (d < 1.12 or na_ilha) and "default:sand" or "default:dirt_with_grass"
				local base = mundo_vivo.chao({ x = x, y = y0, z = z }, 12, 12)
				local yb = base and base.y or y0
				for y = math.min(yb, y0 - 1), y0 - 1 do
					o.por({ x = x, y = y, z = z }, "default:dirt")
				end
				o.por({ x = x, y = y0, z = z }, topo)
				if na_ilha then
					o.por({ x = x, y = y0 + 1, z = z }, "air")
				end
				for y = y0 + 1, y0 + 18 do
					if d < 1.15 and not na_ilha then
						o.por({ x = x, y = y, z = z }, "air")
					end
				end
				-- taboas e flores na margem
				if not na_ilha and d >= 1.12 and math.random() < 0.08 then
					o.por({ x = x, y = y0 + 1, z = z },
						mundo_vivo.qual("flowers:tulip", "flowers:rose", "flowers:viola") or "air")
				elseif not na_ilha and d < 1.12 and math.random() < 0.06 then
					o.por({ x = x, y = y0 + 1, z = z }, "default:papyrus")
				end
			end
		end
	end

	-- vitorias-regias
	local lirio = mundo_vivo.qual("flowers:waterlily", "flowers:waterlily_waving")
	if lirio then
		for _ = 1, math.floor(R / 2) do
			local a, r = math.random() * 6.28, R * (0.4 + math.random() * 0.4)
			local x, z = math.floor(cx + math.sin(a) * r), math.floor(cz + math.cos(a) * r)
			o.por({ x = x, y = y0 + 1, z = z }, lirio, math.random(0, 3))
		end
	end

	-- ilhota com arvore
	if ilha then
		o.por({ x = ilha.x, y = y0 + 1, z = ilha.z }, "default:sapling")
		o.por({ x = ilha.x, y = y0, z = ilha.z }, "default:dirt_with_grass")
	end

	-- cais de madeira saindo da margem para dentro do lago
	local ux, uz = -math.sin(ang_cais), -math.cos(ang_cais)
	local vx, vz = -uz, ux
	local inicio = R * forma(ang_cais, fase) + 1
	local tam = math.floor(R * 0.55)
	local cerca = mundo_vivo.qual("default:fence_wood") or "default:wood"
	local poste = mundo_vivo.qual("default:mese_post_light", "default:mese_post_light_pine_wood") or "default:meselamp"
	for i = 0, tam + math.floor(inicio * 0.2) do
		local dist = inicio - i
		for w = -1, 1 do
			local x = math.floor(cx + math.sin(ang_cais) * dist + vx * w + 0.5)
			local z = math.floor(cz + math.cos(ang_cais) * dist + vz * w + 0.5)
			o.por({ x = x, y = y0 + 1, z = z }, "default:pine_wood")
			if (w == -1 or w == 1) and i % 3 == 0 then
				for y = y0 - 3, y0 do
					if y >= y0 - 1 then
						o.por({ x = x, y = y, z = z }, "default:pine_tree")
					end
				end
				o.por({ x = x, y = y0 + 2, z = z }, (i == tam) and poste or cerca)
			end
		end
	end
	local fim = { x = math.floor(cx + math.sin(ang_cais) * (inicio - tam) + 0.5), y = y0 + 2,
		z = math.floor(cz + math.cos(ang_cais) * (inicio - tam) + 0.5) }

	-- farol listrado de vermelho e branco, oco, com escada por dentro
	local fd = R * forma(ang_farol, fase) + 2.5
	local fx = math.floor(cx + math.sin(ang_farol) * fd + 0.5)
	local fz = math.floor(cz + math.cos(ang_farol) * fd + 0.5)
	local branco = mundo_vivo.qual("wool:white") or "default:snowblock"
	local vermelho = mundo_vivo.qual("wool:red") or "default:brick"
	local ALT = 11
	local base = mundo_vivo.chao({ x = fx, y = y0, z = fz }, 10, 12)
	local yb = base and base.y or y0 + 1
	for dx = -1, 1 do
		for dz = -1, 1 do
			for y = math.min(yb, y0) - 1, y0 do
				o.por({ x = fx + dx, y = y, z = fz + dz }, "default:stonebrick")
			end
		end
	end
	for h = 1, ALT do
		local cor = (math.floor((h - 1) / 2) % 2 == 0) and branco or vermelho
		for dx = -1, 1 do
			for dz = -1, 1 do
				local pos = { x = fx + dx, y = y0 + h, z = fz + dz }
				if dx == 0 and dz == 0 then
					o.por(pos, "air")
				else
					o.por(pos, cor)
				end
			end
		end
	end
	-- porta virada para o lago (2 de altura) e escada encostada na parede oposta
	local px = (cx > fx) and 1 or ((cx < fx) and -1 or 0)
	local pz = (px == 0) and ((cz > fz) and 1 or -1) or 0
	o.por({ x = fx + px, y = y0 + 1, z = fz + pz }, "air")
	o.por({ x = fx + px, y = y0 + 2, z = fz + pz }, "air")
	local parede = { x = -px, y = 0, z = -pz }
	local wm = minetest.dir_to_wallmounted(parede)
	for h = 1, ALT + 1 do
		o.por({ x = fx, y = y0 + h, z = fz }, "default:ladder_wood", wm)
	end
	-- sala da luz: piso, dois andares de vidro (cabe uma pessoa em pe no
	-- meio, olhando pela janela), lampada e telhado
	for dx = -1, 1 do
		for dz = -1, 1 do
			local borda = dx ~= 0 or dz ~= 0
			if borda then
				o.por({ x = fx + dx, y = y0 + ALT + 1, z = fz + dz }, "default:stonebrick")
			end
			o.por({ x = fx + dx, y = y0 + ALT + 2, z = fz + dz }, borda and "default:glass" or "air")
			o.por({ x = fx + dx, y = y0 + ALT + 3, z = fz + dz }, borda and "default:glass" or "air")
			o.por({ x = fx + dx, y = y0 + ALT + 4, z = fz + dz }, borda and vermelho or "default:meselamp")
		end
	end
	o.por({ x = fx, y = y0 + ALT + 5, z = fz }, vermelho)

	local n = o.fazer()

	-- barquinhos no fim do cais
	if minetest.registered_entities["boats:boat"] then
		for i = 1, 2 do
			minetest.add_entity({ x = fim.x + vx * (i == 1 and 2 or -2), y = y0 + 0.5,
				z = fim.z + vz * (i == 1 and 2 or -2) }, "boats:boat")
		end
	end
	local lagos = minetest.deserialize(mundo_vivo.storage:get_string("lagos")) or {}
	lagos[#lagos + 1] = { x = cx, y = y0, z = cz, farol = { x = fx, y = y0, z = fz } }
	mundo_vivo.storage:set_string("lagos", minetest.serialize(lagos))
	local v = cerebro.vila_de({ x = cx, y = y0, z = cz })
	cerebro.noticia(v.id, nil, nil, "Um lago novinho apareceu perto de " .. v.nome ..
		", com cais, barquinhos e um farol listrado!")
	if not sem_aviso then
		minetest.chat_send_all(minetest.colorize("#7FC8FF", "🌊 " ..
			(mundo_vivo.sortear(A.falas) or "Um lago novo apareceu!") ..
			(" (Lago em %d %d %d)"):format(cx, y0, cz)))
	end
	return true, ("Lago pronto! %d blocos. Centro em %d %d %d, farol em %d %d."):format(n, cx, y0, cz, fx, fz)
end

function mundo_vivo.lagos()
	local l = minetest.deserialize(mundo_vivo.storage:get_string("lagos")) or {}
	local antigo = minetest.string_to_pos(mundo_vivo.storage:get_string("lago_spawn"))
	if antigo then
		l[#l + 1] = antigo
	end
	return l
end

local function fazer_lago(nome, R)
	local player = minetest.get_player_by_name(nome)
	if not player then
		return false, "Só dentro do jogo."
	end
	local p = vector.round(player:get_pos())
	local olhar = player:get_look_dir()
	local cx = math.floor(p.x + olhar.x * (R + 4) + 0.5)
	local cz = math.floor(p.z + olhar.z * (R + 4) + 0.5)
	local chao = mundo_vivo.chao({ x = cx, y = p.y, z = cz }, 15, 20)
	if not chao then
		return false, "Não achei o chão ali na frente. Chegue mais perto e olhe para um lugar aberto."
	end
	return mundo_vivo.lago_em(cx, cz, chao.y - 1, R, p.x, p.z)
end

minetest.register_chatcommand("lago", {
	params = "[raio 8-20]",
	description = "Admin: cria um lago com praia, cais, barquinhos e farol na sua frente",
	privs = { server = true },
	func = function(name, param)
		local R = cerebro.limitar(tonumber(param) or 13, 8, 20)
		return fazer_lago(name, math.floor(R))
	end,
})

-- O farol acende de noite (avisa quem esta perto uma vez por noite).
local avisou = {}
local relogio = 0
minetest.register_globalstep(function(dtime)
	relogio = relogio + dtime
	if relogio < 20 then return end
	relogio = 0
	if not cerebro.e_noite() then
		avisou = {}
		return
	end
	local lagos = mundo_vivo.lagos()
	for _, player in ipairs(minetest.get_connected_players()) do
		local j = player:get_player_name()
		for _, lp in ipairs(lagos) do
			if not avisou[j] and vector.distance(player:get_pos(), lp) < 60 and A.farol then
				avisou[j] = true
				minetest.chat_send_player(j, minetest.colorize("#FFF6A0", "🗼 " .. mundo_vivo.sortear(A.farol)))
			end
		end
	end
end)
