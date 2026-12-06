-- Noite Perigosa: bichos noturnos que atacam, nao entram em casa e somem de dia.

local MONSTROS = {
	"mobs_monster:dirt_monster",
	"mobs_monster:stone_monster",
	"mobs_monster:tree_monster",
	"mobs_monster:spider",
	"mobs_monster:sand_monster",
	"dmobs:orc",
	"dmobs:skeleton",
	"dmobs:pig_evil",
}

-- Configuracoes (painel ou minetest.conf; valem na hora):
--   mineleo.noite_bichos = true        bichos aparecem de noite
--   mineleo.noite_max_bichos = 4       maximo de bichos perto de cada jogador
--   mineleo.noite_dano = 2             dano extra por segundo quando o bicho encosta
--   mineleo.noite_sons = true          uivos e som de terror
--   mineleo.noite_voz = true           voz gravada "a noite chegou"
--   mineleo.noite_voz_intervalo = 90   segundos entre repeticoes da voz
--   mineleo.noite_avisos = true        aviso no chat ao anoitecer/amanhecer
--   mineleo.ninguem_morre = true       a vida para em 1 (ninguem morre)
--   mineleo.sem_pvp = true             jogador nao machuca jogador
local settings = core.settings
local function cfg_num(key, default) return tonumber(settings:get(key)) or default end
local function cfg_bool(key, default) return settings:get_bool(key, default) end

local function is_night(t)
	t = t or core.get_timeofday()
	return t < 0.2 or t > 0.79
end

local function is_dusk(t)
	return t > 0.72 and t <= 0.79
end

-- "Ao ar livre" = enxerga o ceu (luz natural do meio-dia maxima).
local function ao_ar_livre(pos)
	local p = vector.round(pos)
	p.y = p.y + 1
	local l = core.get_natural_light(p, 0.5)
	return l ~= nil and l >= 15
end

local function lista_monstros()
	local ok = {}
	for _, n in ipairs(MONSTROS) do
		if core.registered_entities[n] then
			ok[#ok + 1] = n
		end
	end
	return ok
end
local disponiveis

local function eh_noturno(obj)
	local e = obj and obj:get_luaentity()
	return e and e.noite_perigosa and e or nil
end

local function chao_livre(x, z, y_ref)
	for y = y_ref + 12, y_ref - 12, -1 do
		local p = { x = x, y = y, z = z }
		local n = core.get_node_or_nil(p)
		local a1 = core.get_node_or_nil({ x = x, y = y + 1, z = z })
		local a2 = core.get_node_or_nil({ x = x, y = y + 2, z = z })
		if n and a1 and a2 and a1.name == "air" and a2.name == "air" then
			local def = core.registered_nodes[n.name]
			if def and def.walkable and not def.groups.leaves then
				return { x = x, y = y + 1, z = z }
			end
		end
	end
end

local function contar_perto(pos, raio)
	local c = 0
	for _, o in ipairs(core.get_objects_inside_radius(pos, raio)) do
		if eh_noturno(o) then
			c = c + 1
		end
	end
	return c
end

local function spawn_perto(player)
	local ppos = player:get_pos()
	if not ao_ar_livre(ppos) then
		return -- jogador dentro de casa: nada aparece
	end
	if contar_perto(ppos, 40) >= cfg_num("mineleo.noite_max_bichos", 4) then
		return
	end
	for _ = 1, 6 do
		local ang = math.random() * math.pi * 2
		local dist = math.random(14, 24)
		local x = math.floor(ppos.x + math.cos(ang) * dist)
		local z = math.floor(ppos.z + math.sin(ang) * dist)
		local p = chao_livre(x, z, math.floor(ppos.y))
		if p and ao_ar_livre(p) then
			local nome = disponiveis[math.random(#disponiveis)]
			local obj = core.add_entity(p, nome)
			local e = obj and obj:get_luaentity()
			if e then
				e.noite_perigosa = true -- mobs_redo salva esse campo no staticdata
				e.lifetimer = 100000 -- nao some sozinho antes do amanhecer
				e.ultimo_fora = vector.new(p)
				if e.type ~= "monster" then
					e.type = "monster"
				end
				e.passive = false
			end
			return
		end
	end
end

local function som(player, nome, gain)
	core.sound_play(nome, { to_player = player:get_player_name(), gain = gain or 1.0 }, true)
end

-- Loop principal
local t_spawn, t_casa, t_som, t_voz = 0, 0, 0, 0
local proximo_som = 0

core.register_globalstep(function(dtime)
	disponiveis = disponiveis or lista_monstros()
	local tod = core.get_timeofday()
	local noite = is_night(tod)

	t_casa = t_casa + dtime
	if t_casa >= 1 then
		t_casa = 0
		for _, player in ipairs(core.get_connected_players()) do
			local ppos = player:get_pos()
			for _, o in ipairs(core.get_objects_inside_radius(ppos, 64)) do
				local e = eh_noturno(o)
				if e then
					local pos = o:get_pos()
					if not noite then
						o:remove() -- amanheceu: some
					elseif not ao_ar_livre(pos) then
						-- tentou entrar em casa: volta pra fora (ou some)
						if e.ultimo_fora and ao_ar_livre(e.ultimo_fora) then
							o:set_pos(e.ultimo_fora)
							o:set_velocity({ x = 0, y = 0, z = 0 })
						else
							o:remove()
						end
					else
						e.ultimo_fora = vector.round(pos)
						-- ataque: garante dano mesmo se o mob nao bater
						if vector.distance(pos, ppos) < 2 and ao_ar_livre(ppos)
								and player:get_hp() > 0 then
							local dano = cfg_num("mineleo.noite_dano", 2)
							if dano > 0 then
								player:set_hp(player:get_hp() - dano, { type = "set_hp", from = "mod" })
							end
						end
					end
				end
			end
		end
	end

	-- Sons: avisos ao anoitecer e uivos durante a noite
	t_som = t_som + dtime
	if t_som >= proximo_som and not cfg_bool("mineleo.noite_sons", true) then
		t_som = 0
		proximo_som = 10
	elseif t_som >= proximo_som then
		t_som = 0
		if is_dusk(tod) then
			proximo_som = math.random(12, 20)
			for _, p in ipairs(core.get_connected_players()) do
				som(p, "noite_perigosa_terror", 0.9)
				core.after(2.5, function()
					if p:is_player() then som(p, "noite_perigosa_uivo", 0.8) end
				end)
			end
		elseif noite then
			proximo_som = math.random(25, 50)
			for _, p in ipairs(core.get_connected_players()) do
				som(p, math.random() < 0.7 and "noite_perigosa_uivo" or "noite_perigosa_terror", 0.6)
			end
		else
			proximo_som = 10
		end
	end

	-- Voz gravada "a noite chegou" repetindo durante a noite
	if noite and cfg_bool("mineleo.noite_voz", true) then
		t_voz = t_voz + dtime
		if t_voz >= cfg_num("mineleo.noite_voz_intervalo", 90) then
			t_voz = 0
			core.sound_play("noite_perigosa_voz_noite", { gain = 1.0 }, true)
		end
	else
		t_voz = 0
	end

	t_spawn = t_spawn + dtime
	if t_spawn >= 8 then
		t_spawn = 0
		if noite and #disponiveis > 0 and cfg_bool("mineleo.noite_bichos", true) then
			for _, player in ipairs(core.get_connected_players()) do
				spawn_perto(player)
			end
		end
	end
end)

-- Bichos noturnos carregados de dia (ex.: depois de reiniciar) somem.
core.register_on_mods_loaded(function()
	for _, nome in ipairs(MONSTROS) do
		local def = core.registered_entities[nome]
		if def then
			local orig = def.on_activate
			def.on_activate = function(self, staticdata, dtime_s)
				local r = orig and orig(self, staticdata, dtime_s)
				if self.noite_perigosa and not is_night() and self.object then
					self.object:remove()
				end
				return r
			end
		end
	end
end)

-- Aviso no chat ao anoitecer/amanhecer
local estava_noite = nil
local t_chat = 0
core.register_globalstep(function(dtime)
	t_chat = t_chat + dtime
	if t_chat < 3 then return end
	t_chat = 0
	local n = is_night()
	if estava_noite ~= nil and n ~= estava_noite and cfg_bool("mineleo.noite_avisos", true) then
		core.sound_play(n and "noite_perigosa_voz_noite" or "noite_perigosa_voz_dia",
			{ gain = 1.0 }, true)
		core.chat_send_all(n and core.colorize("#ff4040", "A noite chegou... entre em casa!")
			or core.colorize("#ffd040", "Amanheceu! Os bichos sumiram."))
	end
	estava_noite = n
end)

-- Ninguem morre: qualquer dano (bichos, queda, afogamento...) para em 1 de vida.
core.register_on_player_hpchange(function(player, change, reason)
	if change < 0 and reason and reason.object and reason.object:is_player()
			and cfg_bool("mineleo.sem_pvp", true) then
		return 0 -- dano vindo de outro jogador (flechas, armas etc.)
	end
	if change < 0 and cfg_bool("mineleo.ninguem_morre", true) then
		local hp = player:get_hp()
		if hp + change < 1 then
			return math.min(0, 1 - hp)
		end
	end
	return change
end, true)

-- Sem fogo amigo: jogador nao machuca jogador.
core.register_on_punchplayer(function(_, hitter)
	if hitter and hitter:is_player() and cfg_bool("mineleo.sem_pvp", true) then
		return true
	end
end)
