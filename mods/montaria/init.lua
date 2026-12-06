-- Montaria: monte em QUALQUER bicho (mobs_redo, Animalia/creatura, dmobs...)
-- sem sela e sem domar. O bicho passa a ter dono.
--
--   * Mao vazia + botao direito (no celular: segurar o dedo no bicho) abre o
--     menu do bicho. Se ele nao tem dono, passa a ser seu (e ja comeca
--     acompanhando). Bicho de outro
--     jogador so o dono (ou admin) mexe.
--   * Menu: Montar, Dar nome, Ficar parado, Acompanhar (segue o dono; se ele
--     voar, teleportar ou o bicho empacar, aparece do lado dele), Passear (anda solto como
--     antes) e Liberar (deixa de ter dono).
--   * Bicho com dono nao toma dano (de jogador, monstro, queda, lava...) e
--     nao some sozinho.
--   * Andar: direcional/joystick, o bicho vira para onde voce olha.
--   * Pular: pulo. Correr: aux1 (E).
--   * Bicho que voa (dragao, morcego, passaro): olhe para cima/baixo e ande
--     para subir/descer; pulo sobe.
--   * Peixe/bicho de agua: dentro da agua sobe e desce como o voador.
--   * Descer: agachar (shift) ou botao direito de novo no bicho.
--   * Ao montar a camera vai para 3a pessoa e volta ao descer (so com
--     servidor e cliente Luanti 5.12+).
-- Com item na mao o botao direito faz o de sempre (alimentar, domar, laco...).
-- Dono, nome e ordem ficam salvos no bicho (sobrevivem a reinicio).
--
-- Configuracoes (valem na hora, o painel muda):
--   mineleo.montaria            = true   liga/desliga
--   mineleo.montaria_velocidade = 1.5    multiplica a velocidade do bicho
--   mineleo.montaria_pulo       = 6.5    forca do pulo
--   mineleo.montaria_npc        = false  deixa montar em NPC (gente)
--   mineleo.montaria_monstros   = true   deixa montar em monstro

local settings = minetest.settings
local function cfg_bool(key, default)
	local v = settings:get_bool(key)
	if v == nil then return default end
	return v
end
local function cfg_num(key, default)
	return tonumber(settings:get(key)) or default
end

montaria = {}
local riders = {} -- nome do jogador -> dados da montaria

local function is_mob(def)
	return type(def) == "table" and (def._cmi_is_mob or def._creatura_mob) and true or false
end

local function allowed(self)
	if not cfg_bool("mineleo.montaria", true) then return false end
	if self.type == "npc" and not cfg_bool("mineleo.montaria_npc", false) then return false end
	if self.type == "monster" and not cfg_bool("mineleo.montaria_monstros", true) then return false end
	if self.health and self.health <= 0 then return false end
	return true
end

local function fly_in_air(self)
	-- montaria voadora escolhida da colecao: qualquer bicho voa
	if self._mt_voa then return true end
	if self.fly then
		local fi = self.fly_in
		if fi == nil or fi == "air" then return true end
		if type(fi) == "table" then
			for _, n in ipairs(fi) do if n == "air" then return true end end
		end
		return false
	end
	return self._creatura_mob and self.animations and self.animations.fly ~= nil
end

local function swims(self)
	if self.fly and not fly_in_air(self) then return true end
	return self._creatura_mob and self.animations and self.animations.swim ~= nil
end

local function in_liquid(pos)
	local node = minetest.get_node_or_nil(pos)
	local def = node and minetest.registered_nodes[node.name]
	return def and def.liquidtype and def.liquidtype ~= "none" or false
end

-- Escolhe a primeira animacao que o bicho tiver.
local ANIMS = {
	parado = { "stand", "idle" },
	andando = { "walk", "run" },
	correndo = { "run", "walk" },
	voando = { "fly", "walk" },
	nadando = { "swim", "walk", "fly" },
}
local function animate(self, state)
	if self._montaria_anim == state then return end
	self._montaria_anim = state
	for _, a in ipairs(ANIMS[state]) do
		if self._creatura_mob and self.animate and self.animations then
			if self.animations[a] then pcall(self.animate, self, a) return end
		elseif self.set_animation and self.animation then
			if self.animation[a .. "_start"] then pcall(self.set_animation, self, a, true) return end
		end
	end
end

local function base_speed(self)
	local v = self.run_velocity or self.max_speed or self.speed or self.walk_velocity or 4
	return math.max(4, math.min(v, 12))
end

local function restore_player(player, r)
	local name = player:get_player_name()
	player:set_properties({ visual_size = r.player_vs })
	player:set_eye_offset(r.eye1 or { x = 0, y = 0, z = 0 }, r.eye3 or { x = 0, y = 0, z = 0 })
	-- Devolve a camera que o jogador tinha (ou libera todas).
	if player.set_camera then
		pcall(player.set_camera, player, r.camera or { mode = "any" })
	end
	if player_api and player_api.player_attached then
		player_api.player_attached[name] = false
		pcall(player_api.set_animation, player, "stand", 30)
	end
end

local function release_mob(r)
	local obj = r.obj
	local ent = obj and obj:get_luaentity()
	if ent and ent._mt_invocada then
		-- Montaria chamada da colecao: some quando o jogador desce.
		ent._montaria_rider = nil
		minetest.after(0.3, function()
			if obj:get_pos() then obj:remove() end
		end)
		return
	end
	if ent then
		ent._montaria_rider = nil
		ent._montaria_anim = nil
		obj:set_properties({ stepheight = r.stepheight })
		obj:set_velocity({ x = 0, y = 0, z = 0 })
		if r.mob_physics then obj:set_acceleration(r.mob_physics) end
	end
end

function montaria.dismount(player)
	local name = player:get_player_name()
	local r = riders[name]
	if not r then return end
	riders[name] = nil
	local pos = r.obj and r.obj:get_pos()
	if player:get_attach() then player:set_detach() end
	release_mob(r)
	restore_player(player, r)
	if pos then
		-- desce ao lado do bicho
		local yaw = player:get_look_horizontal()
		local side = { x = pos.x + math.cos(yaw) * 1.2, y = pos.y + 0.6, z = pos.z + math.sin(yaw) * 1.2 }
		minetest.after(0.1, function()
			local p = minetest.get_player_by_name(name)
			if p and not p:get_attach() then p:set_pos(side) end
		end)
	end
end

function montaria.mount(self, player)
	local name = player:get_player_name()
	if riders[name] then montaria.dismount(player) end
	if self._montaria_rider then
		minetest.chat_send_player(name, "Alguém já está montado nesse bicho.")
		return
	end
	local obj = self.object
	local props = obj:get_properties()
	local vs = props.visual_size or { x = 1, y = 1 }
	local sx = (vs.x and vs.x ~= 0) and vs.x or 1
	local sy = (vs.y and vs.y ~= 0) and vs.y or 1
	local cb = props.collisionbox or { -0.4, 0, -0.4, 0.4, 1, 0.4 }
	local pprops = player:get_properties()
	local pvs = pprops.visual_size or { x = 1, y = 1, z = 1 }
	local eye1, eye3 = player:get_eye_offset()

	local r = {
		obj = obj,
		player_vs = { x = pvs.x, y = pvs.y, z = pvs.z or pvs.x },
		eye1 = eye1, eye3 = eye3,
		stepheight = props.stepheight or 0.6,
		mob_physics = obj:get_acceleration(),
	}
	riders[name] = r
	self._montaria_rider = name
	self._montaria_anim = nil

	local rot = math.deg(self.rotate or 0)
	-- Ajuste fino do assento por especie (/assento, mod montar_padrao).
	local ajuste = minetest.global_exists("montar_padrao") and montar_padrao.ajuste(self.name) or 0
	local dat = self.driver_attach_at
	if type(dat) == "table" and (dat.y or 0) ~= 0 then
		-- Bicho feito para montar (mobs_redo): usa o assento que o autor
		-- dele acertou, igual ao mobs_redo faz.
		local ds = self.driver_scale or { x = 1, y = 1 }
		player:set_attach(obj, "", { x = dat.x or 0, y = (dat.y or 0) + ajuste, z = dat.z or 0 },
			self.player_rotation or { x = 0, y = rot, z = 0 })
		player:set_properties({ visual_size = {
			x = r.player_vs.x * (ds.x or 1), y = r.player_vs.y * (ds.y or 1), z = r.player_vs.z * (ds.x or 1) } })
	else
		-- O jogador e preso "dentro" da malha do bicho: posicao e tamanho sao
		-- multiplicados pelo tamanho visual do bicho, entao compensamos.
		-- Assento nas costas: perto do topo da caixa de colisao (a caixa pode
		-- comecar abaixo da origem do bicho).
		local bottom, top = cb[2] or 0, cb[5] or 1
		local seat = math.max(0.2, bottom + (top - bottom) * 0.85)
		player:set_attach(obj, "", { x = 0, y = seat * 10 / sy + ajuste, z = 0 }, { x = 0, y = rot, z = 0 })
		player:set_properties({ visual_size = {
			x = r.player_vs.x / sx, y = r.player_vs.y / sy, z = r.player_vs.z / sx } })
	end
	if player_api and player_api.player_attached then
		player_api.player_attached[name] = true
		minetest.after(0.2, function()
			local p = minetest.get_player_by_name(name)
			if p and riders[name] then pcall(player_api.set_animation, p, "sit", 30) end
		end)
	end
	obj:set_properties({ stepheight = 1.1 })
	-- Camera em 3a pessoa na hora. set_camera so existe no Luanti 5.12+
	-- (servidor e cliente); em versoes antigas nao faz nada.
	if player.set_camera then
		if player.get_camera then
			local ok, cam = pcall(player.get_camera, player)
			if ok and type(cam) == "table" then r.camera = cam end
		end
		pcall(player.set_camera, player, { mode = "third" })
		-- Comeca em 3a pessoa e depois libera: da para trocar para a 1a
		-- (tecla C / botao de camera do celular).
		minetest.after(0.6, function()
			local p = minetest.get_player_by_name(name)
			if p and riders[name] then pcall(p.set_camera, p, { mode = "any" }) end
		end)
	end
	minetest.chat_send_player(name, "Montado! Ande para onde olha. Para descer: segure o clique (ou agache). Câmera: tecla C troca 1ª/3ª pessoa.")
end

-- Controle do bicho enquanto montado (no lugar da IA dele).
local function drive(self, dtime, moveresult)
	local name = self._montaria_rider
	local player = name and minetest.get_player_by_name(name)
	local r = name and riders[name]
	if not (player and r and r.obj == self.object) then
		self._montaria_rider = nil
		return
	end
	local obj = self.object
	local ctrl = player:get_player_control()
	if ctrl.sneak then
		montaria.dismount(player)
		return
	end
	local look = player:get_look_horizontal()
	local pitch = player:get_look_vertical()
	local speed = base_speed(self) * cfg_num("mineleo.montaria_velocidade", 1.5)
	if ctrl.aux1 then speed = speed * 1.6 end

	local fwd = (ctrl.up and 1 or 0) - (ctrl.down and 0.6 or 0)
	local side = (ctrl.right and 1 or 0) - (ctrl.left and 1 or 0)
	local fx, fz = -math.sin(look), math.cos(look)
	local rx, rz = math.cos(look), math.sin(look)
	local vx = (fx * fwd + rx * side * 0.7) * speed
	local vz = (fz * fwd + rz * side * 0.7) * speed

	local pos = obj:get_pos()
	local vel = obj:get_velocity() or { x = 0, y = 0, z = 0 }
	local vy = vel.y
	local wet = pos and in_liquid(pos)
	local flying = fly_in_air(self)
	local free3d = flying or (wet and swims(self))
	local state
	if free3d then
		vy = 0
		if fwd ~= 0 then vy = -math.sin(pitch) * speed * fwd end
		if ctrl.jump then vy = speed * 0.7 end
		obj:set_acceleration({ x = 0, y = 0, z = 0 })
		state = (fwd ~= 0 or side ~= 0 or ctrl.jump) and (wet and "nadando" or "voando") or
			(flying and "voando" or "parado")
	else
		local ground = moveresult and moveresult.touching_ground
		if ground == nil and pos then
			local below = minetest.get_node_or_nil({ x = pos.x, y = pos.y - 0.6, z = pos.z })
			local bdef = below and minetest.registered_nodes[below.name]
			ground = bdef and bdef.walkable
		end
		if wet then
			obj:set_acceleration({ x = 0, y = -2, z = 0 })
			if ctrl.jump then vy = 3 end
		else
			obj:set_acceleration({ x = 0, y = -9.81, z = 0 })
			if ctrl.jump and ground then vy = cfg_num("mineleo.montaria_pulo", 6.5) end
		end
		state = (fwd ~= 0 or side ~= 0) and (ctrl.aux1 and "correndo" or "andando") or "parado"
	end
	obj:set_velocity({ x = vx, y = vy, z = vz })
	obj:set_yaw(look - (self.rotate or 0))
	animate(self, state)
end

montaria.drive = drive
montaria.riders = riders

---------------------------------------------------------------------------
-- Dono, nome e ordens
---------------------------------------------------------------------------

-- Campos salvos no bicho. mobs_redo salva sozinho todo campo do self;
-- creatura (Animalia) so salva o que passa por memorize().
local CAMPOS = { "_mt_dono", "_mt_nome", "_mt_ordem", "_mt_tamed_antes", "_mt_owner_antes" }
-- Aparencia escolhida pelo dono (continua mesmo se ele liberar o bicho).
local VISUAL = { "_mt_cor", "_mt_escala", "_mt_brilho", "_mt_tex_orig", "_mt_vs_orig", "_mt_glow_orig" }

local function lembrar(self, k, v)
	self[k] = v
	if self.memorize and self.perm_data then self:memorize(k, v) end
end

local function recuperar(self)
	if self.recall and self.perm_data then
		for _, lista in ipairs({ CAMPOS, VISUAL, { "_mt_id", "_mt_gen" } }) do
			for _, k in ipairs(lista) do
				local v = self:recall(k)
				if v ~= nil then self[k] = v end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Personalizar: cor (tinta por cima da textura), tamanho e brilho.
---------------------------------------------------------------------------

local CORES = {
	{ "Original", nil }, { "Branco", "#FFFFFF" }, { "Preto", "#202020" },
	{ "Vermelho", "#E53935" }, { "Laranja", "#FB8C00" }, { "Amarelo", "#FDD835" },
	{ "Verde", "#43A047" }, { "Azul", "#1E88E5" }, { "Roxo", "#8E24AA" },
	{ "Rosa", "#EC407A" }, { "Marrom", "#795548" }, { "Dourado", "#D4AF37" },
}
local ESCALAS = { { "Pequeno", 0.6 }, { "Normal", 1 }, { "Grande", 1.5 }, { "Gigante", 2.2 } }
local INTENSIDADE = 140 -- 0 a 255: quanto da cor vai por cima da textura

local function aplicar_visual(self)
	local obj = self.object
	if not (obj and obj:get_pos()) then return end
	local props = obj:get_properties()
	local novo = {}
	if self._mt_cor or self._mt_tex_orig then
		if not self._mt_tex_orig then lembrar(self, "_mt_tex_orig", table.copy(props.textures or {})) end
		local tex = {}
		for i, t in ipairs(self._mt_tex_orig) do
			if self._mt_cor and type(t) == "string" and t ~= "" and t ~= "blank.png" then
				tex[i] = "(" .. t .. ")^[colorize:" .. self._mt_cor .. ":" .. INTENSIDADE
			else
				tex[i] = t
			end
		end
		novo.textures = tex
	end
	if self._mt_escala or self._mt_vs_orig then
		if not self._mt_vs_orig then
			local vs = props.visual_size or { x = 1, y = 1, z = 1 }
			lembrar(self, "_mt_vs_orig", { x = vs.x, y = vs.y, z = vs.z or vs.x })
		end
		local k, vs = self._mt_escala or 1, self._mt_vs_orig
		novo.visual_size = { x = vs.x * k, y = vs.y * k, z = vs.z * k }
	end
	if self._mt_brilho ~= nil then
		if self._mt_glow_orig == nil then lembrar(self, "_mt_glow_orig", props.glow or 0) end
		novo.glow = self._mt_brilho and 12 or self._mt_glow_orig
	end
	if next(novo) then obj:set_properties(novo) end
end

-- Nome do bicho: branco sobre fundo escuro (o Luanti nao tem negrito em
-- nametag; o fundo deixa o nome destacado e legivel).
local function mostrar_nome(self)
	local nome = self._mt_nome or ""
	self.object:set_properties({
		nametag = nome,
		nametag_color = "#FFFFFF",
		nametag_bgcolor = nome ~= "" and "#000000B4" or false,
	})
end

local function aplicar_nome(self, nome)
	if self._cmi_is_mob then
		-- mobs_redo guarda o nome em _nametag (o update_tag dele pintaria
		-- pela vida; o wrap abaixo mantem branco).
		self.nametag = nil
		self._nametag = nome
	elseif self.memorize and self.perm_data then
		self.nametag = self:memorize("nametag", nome ~= "" and nome or nil)
	end
	mostrar_nome(self)
end

local function adotar(self, pname)
	lembrar(self, "_mt_dono", pname)
	lembrar(self, "_mt_ordem", "acompanhar")
	if self._cmi_is_mob then
		-- tamed: mobs_redo nao some com o bicho; owner: so o dono usa laco/rede.
		lembrar(self, "_mt_tamed_antes", self.tamed and true or false)
		lembrar(self, "_mt_owner_antes", self.owner or "")
		self.tamed = true
		self.owner = pname
	elseif self.memorize and self.perm_data then
		-- creatura: nao some com o tempo.
		self.despawn_after = self:memorize("despawn_after", false)
	end
end

local function liberar(self)
	if self._cmi_is_mob then
		self.tamed = self._mt_tamed_antes or false
		self.owner = self._mt_owner_antes or ""
	end
	for _, k in ipairs(CAMPOS) do
		if k ~= "_mt_nome" then lembrar(self, k, nil) end
	end
end

local function dono_ou_admin(self, pname)
	return self._mt_dono == pname or minetest.check_player_privs(pname, { server = true })
end

-- A partir desta distancia (ou empacado num obstaculo) o bicho que acompanha
-- aparece do lado do dono em vez de andar ate ele.
local TELEPORTE_DIST = 12

local function solido(p)
	local n = minetest.get_node_or_nil(p)
	if not n then return true end
	local d = minetest.registered_nodes[n.name]
	return not d or d.walkable ~= false
end

-- Lugar atras do dono para o bicho aparecer. Bicho que voa aparece no ar;
-- os outros no chao embaixo do dono (ate 25 blocos para baixo). Sem chao
-- (dono voando alto), devolve a posicao no ar e no_ar = true.
local function lugar_perto_do_dono(dono, alvo, voa)
	local yaw = dono and dono:get_look_horizontal() or 0
	local colunas = {
		{ x = alvo.x + math.sin(yaw) * 2, z = alvo.z - math.cos(yaw) * 2 },
		{ x = alvo.x, z = alvo.z },
	}
	if voa then
		local c = colunas[1]
		local p = { x = c.x, y = alvo.y + 1, z = c.z }
		if solido(vector.round(p)) then p = { x = alvo.x, y = alvo.y + 1, z = alvo.z } end
		return p, false
	end
	local y0 = math.floor(alvo.y + 0.5)
	for _, c in ipairs(colunas) do
		local cx, cz = math.floor(c.x + 0.5), math.floor(c.z + 0.5)
		for y = y0, y0 - 25, -1 do
			if solido({ x = cx, y = y, z = cz })
					and not solido({ x = cx, y = y + 1, z = cz })
					and not solido({ x = cx, y = y + 2, z = cz }) then
				return { x = c.x, y = y + 1, z = c.z }, false
			end
		end
	end
	return { x = colunas[2].x, y = alvo.y, z = colunas[2].z }, true
end

-- Bicho com dono parado ou acompanhando: controlado aqui, no lugar da IA.
local function cuidar(self, dtime, moveresult)
	local obj = self.object
	local pos = obj:get_pos()
	if not pos then return end
	local vel = obj:get_velocity() or { x = 0, y = 0, z = 0 }
	local wet = in_liquid(pos)
	local flying = fly_in_air(self)
	local free3d = flying or (wet and swims(self))

	local alvo
	if self._mt_ordem == "acompanhar" then
		local dono = minetest.get_player_by_name(self._mt_dono or "")
		alvo = dono and dono:get_pos()
	end

	local vx, vy, vz = 0, vel.y, 0
	local state = "parado"
	if alvo then
		local dx, dy, dz = alvo.x - pos.x, alvo.y - pos.y, alvo.z - pos.z
		local h = math.sqrt(dx * dx + dz * dz)
		local dist = math.sqrt(h * h + dy * dy)
		-- Longe (dono voou, teleportou, correu, ou o bicho empacou num
		-- obstaculo): aparece do lado do dono em vez de procurar caminho.
		self._mt_preso = (dist > 3 and h > 0.5 and vel.x * vel.x + vel.z * vel.z < 0.3)
			and (self._mt_preso or 0) + dtime or 0
		if dist > TELEPORTE_DIST or self._mt_preso > 1.5 then
			self._mt_preso = 0
			local dono = minetest.get_player_by_name(self._mt_dono)
			local alvo_tp, no_ar = lugar_perto_do_dono(dono, alvo, flying)
			obj:set_pos(alvo_tp)
			obj:set_velocity({ x = 0, y = 0, z = 0 })
			self._mt_no_ar = no_ar
			if no_ar then obj:set_acceleration({ x = 0, y = 0, z = 0 }) end
			return
		end
		-- Dono la no alto sem chao embaixo: o bicho flutua junto dele e desce
		-- para o chao assim que houver chao perto do dono.
		if self._mt_no_ar and not free3d then
			self._mt_ar_timer = (self._mt_ar_timer or 0) + dtime
			if self._mt_ar_timer > 0.3 then
				self._mt_ar_timer = 0
				local dono = minetest.get_player_by_name(self._mt_dono)
				local alvo_tp, no_ar = lugar_perto_do_dono(dono, alvo, flying)
				obj:set_pos(alvo_tp)
				self._mt_no_ar = no_ar
			end
			if self._mt_no_ar then
				obj:set_velocity({ x = 0, y = 0, z = 0 })
				obj:set_acceleration({ x = 0, y = 0, z = 0 })
				animate(self, "parado")
				return
			end
		end
		if h > 0.1 then
			obj:set_yaw(minetest.dir_to_yaw({ x = dx, y = 0, z = dz }) - (self.rotate or 0))
		end
		if dist > 3 then
			local speed = base_speed(self) * (dist > 10 and 1.3 or 0.8)
			if h > 0.1 then vx, vz = dx / h * speed, dz / h * speed end
			if free3d then vy = math.max(-speed, math.min(speed, dy * 1.5)) end
			state = dist > 10 and "correndo" or "andando"
			if free3d then state = wet and "nadando" or "voando" end
		elseif free3d then
			vy = 0
		end
	elseif free3d then
		vy = 0
	end

	if free3d then
		obj:set_acceleration({ x = 0, y = 0, z = 0 })
		if state == "parado" and flying then state = "voando" end
	else
		obj:set_acceleration({ x = 0, y = wet and -2 or -9.81, z = 0 })
		-- Bateu num degrau/parede andando: pula.
		if (vx ~= 0 or vz ~= 0) and moveresult and moveresult.touching_ground then
			for _, c in ipairs(moveresult.collisions or {}) do
				if c.type == "node" and c.axis ~= "y" then
					vy = cfg_num("mineleo.montaria_pulo", 6.5)
					break
				end
			end
		end
	end
	obj:set_velocity({ x = vx, y = vy, z = vz })
	animate(self, state)
end

local ORDEM_TXT = { parado = "Parado", acompanhar = "Acompanhando o dono", passear = "Passeando" }
local menus = {} -- nome do jogador -> objeto do bicho com o menu aberto
local esc = minetest.formspec_escape

local function abrir_menu(self, player)
	local pname = player:get_player_name()
	menus[pname] = self.object
	local nome = self._mt_nome or ""
	local titulo = nome ~= "" and nome or "Seu bicho"
	if self._mt_dono ~= pname then titulo = titulo .. " (de " .. (self._mt_dono or "?") .. ")" end
	local fs = "formspec_version[4]size[8,8.7]" ..
		"label[0.4,0.6;" .. esc(titulo) .. "]" ..
		"label[0.4,1.1;Agora: " .. esc(ORDEM_TXT[self._mt_ordem] or "Parado") .. "]" ..
		"button_exit[0.4,1.5;7.2,0.9;montar;Montar]" ..
		"field[0.4,3.1;4.8,0.8;nome;Nome;" .. esc(nome) .. "]" ..
		"button_exit[5.4,3.1;2.2,0.8;dar_nome;Dar nome]" ..
		"button_exit[0.4,4.3;3.5,0.9;parado;Ficar parado]" ..
		"button_exit[4.1,4.3;3.5,0.9;acompanhar;Acompanhar]" ..
		"button_exit[0.4,5.4;3.5,0.9;passear;Passear]" ..
		"button_exit[4.1,5.4;3.5,0.9;liberar;Liberar]" ..
		"button[0.4,6.5;7.2,0.9;personalizar;Personalizar (cor, tamanho, brilho)]" ..
		"button_exit[0.4,7.6;7.2,0.8;fechar;Fechar]"
	minetest.show_formspec(pname, "montaria:menu", fs)
end

local function abrir_visual(self, player)
	local pname = player:get_player_name()
	menus[pname] = self.object
	local fs = { "formspec_version[4]size[9,9.4]",
		"label[0.4,0.6;Personalizar " .. esc(self._mt_nome or "seu bicho") .. "]",
		"label[0.4,1.2;Cor]" }
	-- Cores em grade 4 x 3, cada botao pintado com a propria cor.
	for i, c in ipairs(CORES) do
		local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
		local x, y = 0.4 + col * 2.1, 1.5 + row * 1.0
		local id = "cor_" .. i
		local escolhida = (self._mt_cor == c[2])
		if c[2] then
			local txt = (c[2] == "#FFFFFF" or c[2] == "#FDD835" or c[2] == "#D4AF37") and "#000000" or "#FFFFFF"
			fs[#fs + 1] = ("style[%s;bgcolor=%s;textcolor=%s]"):format(id, c[2], txt)
		end
		fs[#fs + 1] = ("button[%f,%f;2,0.85;%s;%s]"):format(x, y, id, esc((escolhida and "> " or "") .. c[1]))
	end
	fs[#fs + 1] = "label[0.4,4.85;Tamanho]"
	for i, e in ipairs(ESCALAS) do
		local escolhida = (self._mt_escala or 1) == e[2]
		fs[#fs + 1] = ("button[%f,5.1;2,0.85;esc_%d;%s]"):format(0.4 + (i - 1) * 2.1, i,
			esc((escolhida and "> " or "") .. e[1]))
	end
	fs[#fs + 1] = "label[0.4,6.35;Brilho no escuro]"
	fs[#fs + 1] = ("button[0.4,6.6;4.1,0.85;brilho;%s]"):format(self._mt_brilho and "> Brilhando" or "Brilhar")
	fs[#fs + 1] = ("button[4.6,6.6;4.0,0.85;sem_brilho;%s]"):format(self._mt_brilho and "Sem brilho" or "> Sem brilho")
	fs[#fs + 1] = "button[0.4,8.0;4.1,0.9;voltar;Voltar]"
	fs[#fs + 1] = "button_exit[4.6,8.0;4.0,0.9;fechar;Fechar]"
	minetest.show_formspec(pname, "montaria:visual", table.concat(fs))
end

minetest.register_on_player_receive_fields(function(player, formname, fields)
	if formname ~= "montaria:visual" then return end
	local pname = player:get_player_name()
	local obj = menus[pname]
	menus[pname] = nil
	local self = obj and obj:get_luaentity()
	if not self or not self._mt_dono or not dono_ou_admin(self, pname) then return true end
	local ppos, opos = player:get_pos(), obj:get_pos()
	if not (ppos and opos) or vector.distance(ppos, opos) > 12 then return true end
	if fields.quit or fields.fechar then return true end
	if fields.voltar then abrir_menu(self, player) return true end

	for i, c in ipairs(CORES) do
		if fields["cor_" .. i] then lembrar(self, "_mt_cor", c[2]) end
	end
	for i, e in ipairs(ESCALAS) do
		if fields["esc_" .. i] then lembrar(self, "_mt_escala", e[2] ~= 1 and e[2] or nil) end
	end
	if fields.brilho then lembrar(self, "_mt_brilho", true) end
	if fields.sem_brilho then lembrar(self, "_mt_brilho", false) end
	aplicar_visual(self)
	abrir_visual(self, player)
	return true
end)

minetest.register_on_player_receive_fields(function(player, formname, fields)
	if formname ~= "montaria:menu" then return end
	local pname = player:get_player_name()
	local obj = menus[pname]
	menus[pname] = nil
	local self = obj and obj:get_luaentity()
	if not self or not self._mt_dono or not dono_ou_admin(self, pname) then return true end
	local ppos, opos = player:get_pos(), obj:get_pos()
	if not (ppos and opos) or vector.distance(ppos, opos) > 12 then return true end

	if fields.dar_nome or fields.key_enter_field == "nome" then
		local nome = (fields.nome or ""):gsub("%c", "")
		if #nome > 40 then nome = nome:sub(1, 40) end
		lembrar(self, "_mt_nome", nome ~= "" and nome or nil)
		aplicar_nome(self, nome)
		minetest.chat_send_player(pname, nome ~= "" and ("Agora ele se chama " .. nome .. ".") or "Nome removido.")
	elseif fields.montar then
		if allowed(self) then
			montaria.mount(self, player)
		else
			minetest.chat_send_player(pname, "Não dá para montar nesse bicho.")
		end
	elseif fields.parado or fields.acompanhar or fields.passear then
		local ordem = fields.parado and "parado" or fields.acompanhar and "acompanhar" or "passear"
		lembrar(self, "_mt_ordem", ordem)
		self._montaria_anim = nil
		minetest.chat_send_player(pname, ORDEM_TXT[ordem] .. ".")
	elseif fields.personalizar then
		abrir_visual(self, player)
	elseif fields.liberar then
		liberar(self)
		self._montaria_anim = nil
		minetest.chat_send_player(pname, "Bicho liberado: não tem mais dono.")
	end
	return true
end)

minetest.register_on_leaveplayer(function(player)
	menus[player:get_player_name()] = nil
end)

---------------------------------------------------------------------------
-- Registro dos pets (aba Pets do inventario): cada bicho com dono ganha um
-- id e fica salvo aqui (dono, especie, nome, ordem, aparencia, ultima
-- posicao). Da para mandar ordens, chamar, liberar e remover mesmo com o
-- bicho longe (carregado ou nao):
--  * chamar um bicho nao carregado cria a copia ao lado do dono e sobe a
--    "geracao"; a copia velha, quando carregar, ve a geracao menor e some;
--  * remover deixa uma lapide com geracao maior (a copia velha some
--    quando carregar);
--  * ordens/aparencia/liberar ficam pendentes e valem quando carregar.
---------------------------------------------------------------------------

local pstore = minetest.get_mod_storage()
local pets = minetest.deserialize(pstore:get_string("pets")) or {}
local vivos = {} -- id -> objeto carregado
local pets_sujo = false

local function salvar_pets()
	if pets_sujo then
		pstore:set_string("pets", minetest.serialize(pets))
		pets_sujo = false
	end
end
local pets_timer = 0
minetest.register_globalstep(function(dtime)
	pets_timer = pets_timer + dtime
	if pets_timer > 10 then
		pets_timer = 0
		salvar_pets()
	end
end)
minetest.register_on_shutdown(salvar_pets)

local function novo_id()
	return ("%x%04x"):format(os.time(), math.random(0, 0xffff))
end

-- Atualiza o registro com o bicho carregado. Devolve false se ele some.
local function registrar(self)
	if not self._mt_dono then
		-- liberado pelo menu do bicho: sai da lista
		local r = self._mt_id and pets[self._mt_id]
		if r and not r.morto then
			pets[self._mt_id] = nil
			pets_sujo = true
		end
		return true
	end
	if self._mt_invocada then return true end
	local obj = self.object
	local pos = obj and obj:get_pos()
	if not pos then return true end
	if not self._mt_id then
		lembrar(self, "_mt_id", novo_id())
		lembrar(self, "_mt_gen", 1)
	end
	local id = self._mt_id
	local r = pets[id]
	if r and (r.morto or (self._mt_gen or 1) < (r.gen or 1)) then
		obj:remove()
		return false
	end
	if not r then
		r = { gen = self._mt_gen or 1 }
		pets[id] = r
	end
	-- pendencias feitas com ele longe
	if r.liberar then
		pets[id] = nil
		pets_sujo = true
		liberar(self)
		self._montaria_anim = nil
		return true
	end
	if r.pend_ordem then lembrar(self, "_mt_ordem", r.pend_ordem); r.pend_ordem = nil end
	if r.pend_visual then
		lembrar(self, "_mt_cor", r.cor)
		lembrar(self, "_mt_escala", r.escala)
		lembrar(self, "_mt_brilho", r.brilho)
		r.pend_visual = nil
		aplicar_visual(self)
	end
	r.dono, r.ent, r.nome, r.ordem = self._mt_dono, self.name, self._mt_nome, self._mt_ordem
	r.cor, r.escala, r.brilho = self._mt_cor, self._mt_escala, self._mt_brilho
	r.pos = vector.round(pos)
	vivos[id] = obj
	pets_sujo = true
	return true
end

local function pet_obj(id)
	local o = vivos[id]
	if o and o:get_pos() then
		local e = o:get_luaentity()
		if e and e._mt_id == id then return o, e end
	end
	vivos[id] = nil
end

-- Lista de pets: de um dono (ou de todos, se dono == nil).
function montaria.pets(dono)
	local out = {}
	for id, r in pairs(pets) do
		if not r.morto and not r.liberar and (dono == nil or r.dono == dono) then
			local o = pet_obj(id)
			out[#out + 1] = { id = id, r = r, obj = o }
		end
	end
	table.sort(out, function(a, b)
		local na = (a.r.nome or a.r.ent or ""):lower()
		local nb = (b.r.nome or b.r.ent or ""):lower()
		if na == nb then return a.id < b.id end
		return na < nb
	end)
	return out
end

function montaria.pet(id) return pets[id], pet_obj(id) end
montaria.CORES = CORES
montaria.ESCALAS = ESCALAS

local function perto_de(player)
	local p = player:get_pos()
	local yaw = player:get_look_horizontal()
	return { x = p.x - math.sin(yaw) * 2, y = p.y + 0.5, z = p.z + math.cos(yaw) * 2 }
end

-- acao: chamar, montar, parado, acompanhar, passear, cor, escala, brilho,
-- nome, liberar, remover. Devolve texto para o jogador.
function montaria.pet_acao(player, id, acao, arg)
	local pname = player:get_player_name()
	local r = pets[id]
	if not r or r.morto then return "Esse pet não existe mais." end
	if r.dono ~= pname and not minetest.check_player_privs(pname, { server = true }) then
		return "Esse pet é de " .. tostring(r.dono) .. "."
	end
	local obj, self = pet_obj(id)
	pets_sujo = true

	if acao == "remover" then
		if obj then obj:remove() end
		pets[id] = { morto = true, gen = (r.gen or 1) + 1 }
		vivos[id] = nil
		return "Pet removido."
	elseif acao == "liberar" then
		if self then
			pets[id] = nil
			liberar(self)
			self._montaria_anim = nil
		else
			r.liberar = true
		end
		return "Pet liberado: não tem mais dono."
	elseif acao == "chamar" then
		local alvo = perto_de(player)
		if obj then
			obj:set_pos(alvo)
			if self then lembrar(self, "_mt_ordem", "acompanhar"); self._montaria_anim = nil end
			return "Ele veio!"
		end
		local novo = r.ent and minetest.registered_entities[r.ent] and minetest.add_entity(alvo, r.ent)
		local e = novo and novo:get_luaentity()
		if not e then
			if novo then novo:remove() end
			return "Não deu para trazer esse pet."
		end
		r.gen = (r.gen or 1) + 1
		adotar(e, r.dono)
		lembrar(e, "_mt_id", id)
		lembrar(e, "_mt_gen", r.gen)
		if r.nome then lembrar(e, "_mt_nome", r.nome); aplicar_nome(e, r.nome) end
		lembrar(e, "_mt_cor", r.cor)
		lembrar(e, "_mt_escala", r.escala)
		lembrar(e, "_mt_brilho", r.brilho)
		if r.cor or r.escala or r.brilho ~= nil then aplicar_visual(e) end
		registrar(e)
		return "Ele veio!"
	elseif acao == "montar" then
		if not (obj and self) then return "Ele está longe: chame primeiro." end
		if vector.distance(obj:get_pos(), player:get_pos()) > 12 then return "Ele está longe: chame primeiro." end
		montaria.mount(self, player)
		return ""
	elseif acao == "parado" or acao == "acompanhar" or acao == "passear" then
		r.ordem = acao
		if self then lembrar(self, "_mt_ordem", acao); self._montaria_anim = nil else r.pend_ordem = acao end
		return ORDEM_TXT[acao] .. "."
	elseif acao == "cor" or acao == "escala" or acao == "brilho" then
		if acao == "cor" then r.cor = arg end
		if acao == "escala" then r.escala = (arg ~= 1) and arg or nil end
		if acao == "brilho" then r.brilho = arg end
		if self then
			lembrar(self, "_mt_cor", r.cor)
			lembrar(self, "_mt_escala", r.escala)
			lembrar(self, "_mt_brilho", r.brilho)
			aplicar_visual(self)
		else
			r.pend_visual = true
		end
		return ""
	elseif acao == "nome" then
		local nome = (arg or ""):gsub("%c", ""):sub(1, 40)
		r.nome = nome ~= "" and nome or nil
		if self then lembrar(self, "_mt_nome", r.nome); aplicar_nome(self, nome) end
		return nome ~= "" and ("Agora ele se chama " .. nome .. ".") or "Nome removido."
	end
	return ""
end

local function wrap(name, def)
	local old_click = def.on_rightclick
	def.on_rightclick = function(self, clicker, ...)
		if clicker and clicker:is_player() then
			local pname = clicker:get_player_name()
			local r = riders[pname]
			if r and r.obj == self.object then
				montaria.dismount(clicker)
				return
			end
			if clicker:get_wielded_item():is_empty() and not clicker:get_player_control().sneak then
				if self._mt_dono then
					if dono_ou_admin(self, pname) then
						abrir_menu(self, clicker)
					else
						minetest.chat_send_player(pname, "Esse bicho é de " .. self._mt_dono .. ".")
					end
					return
				end
				if allowed(self) then
					adotar(self, pname)
					minetest.chat_send_player(pname, "Agora esse bicho é seu!")
					abrir_menu(self, clicker)
					return
				end
			end
		end
		if old_click then return old_click(self, clicker, ...) end
	end

	local old_step = def.on_step
	def.on_step = function(self, dtime, moveresult, ...)
		if self._mt_dono or self._mt_id then
			self._mt_reg_t = (self._mt_reg_t or 0) + dtime
			if self._mt_reg_t > 3 then
				self._mt_reg_t = 0
				if not registrar(self) then return end
			end
		end
		if self._montaria_rider then
			return drive(self, dtime, moveresult)
		end
		if self._mt_dono and self._mt_ordem ~= "passear" then
			return cuidar(self, dtime, moveresult)
		end
		if old_step then return old_step(self, dtime, moveresult, ...) end
	end

	local old_activate = def.on_activate
	def.on_activate = function(self, staticdata, dtime, ...)
		local ret
		if old_activate then ret = old_activate(self, staticdata, dtime, ...) end
		if self.object and self.object:get_pos() then
			recuperar(self)
			if (self._mt_dono or self._mt_id) and not registrar(self) then return ret end
			if self._mt_nome then mostrar_nome(self) end
			if self._mt_cor or self._mt_escala or self._mt_brilho ~= nil then aplicar_visual(self) end
		end
		return ret
	end

	-- Sem dano para bicho com dono.
	local old_punch = def.on_punch
	def.on_punch = function(self, ...)
		if self._mt_dono then return true end
		if old_punch then return old_punch(self, ...) end
	end
	local old_blast = def.on_blast
	if old_blast then
		def.on_blast = function(self, ...)
			if self._mt_dono then return false, false, {} end
			return old_blast(self, ...)
		end
	end
	-- mobs_redo: dano de ambiente (lava, queda, afogar, luz) passa por aqui.
	local old_death = def.check_for_death
	if old_death then
		def.check_for_death = function(self, ...)
			if self._mt_dono then
				local max = (self.prop and self.prop.hp_max) or self.hp_max or self.health
				if self.health and max and self.health < max then self.health = max end
				self.old_health = self.health
				return false
			end
			return old_death(self, ...)
		end
	end
	-- mobs_redo: nome dado aqui fica branco (sem a cor da vida).
	local old_tag = def.update_tag
	if old_tag then
		def.update_tag = function(self, ...)
			if self._mt_nome then return mostrar_nome(self) end
			return old_tag(self, ...)
		end
	end
	-- creatura: todo dano passa por hurt().
	local old_hurt = def.hurt
	if old_hurt then
		def.hurt = function(self, ...)
			if self._mt_dono then return end
			return old_hurt(self, ...)
		end
	end
end

minetest.register_on_mods_loaded(function()
	local n = 0
	for name, def in pairs(minetest.registered_entities) do
		if is_mob(def) then
			wrap(name, def)
			n = n + 1
		end
	end
	minetest.log("action", ("[montaria] %d bichos podem ser montados"):format(n))
end)

-- Limpeza: bicho morreu/sumiu, jogador saiu ou foi desmontado por outro mod.
local timer = 0
minetest.register_globalstep(function(dtime)
	timer = timer + dtime
	if timer < 0.5 then return end
	timer = 0
	for name, r in pairs(riders) do
		local player = minetest.get_player_by_name(name)
		local ent = r.obj and r.obj:get_luaentity()
		if not player then
			riders[name] = nil
			release_mob(r)
		elseif not ent or player:get_attach() ~= r.obj then
			riders[name] = nil
			release_mob(r)
			restore_player(player, r)
		end
	end
end)

minetest.register_on_leaveplayer(function(player)
	local r = riders[player:get_player_name()]
	if r then
		player:set_detach()
		riders[player:get_player_name()] = nil
		release_mob(r)
		restore_player(player, r)
	end
end)

minetest.register_on_dieplayer(function(player)
	if riders[player:get_player_name()] then montaria.dismount(player) end
end)

---------------------------------------------------------------------------
-- Colecao de montarias (como no WoW): no inventario o jogador escolhe uma
-- montaria terrestre e uma voadora. Os itens Sela (terrestre) e Pena
-- (voadora) na barra chamam a escolhida ja montada; tocar de novo (ou
-- descer) faz ela sumir. Chamada da colecao nao toma dano e nao fica no
-- mapa.
---------------------------------------------------------------------------

local META_ESCOLHA = "montaria:escolha"
local colecao = { terra = {}, ar = {} }

minetest.register_on_mods_loaded(function()
	-- Terrestre: todo bicho (menos NPC e peixe). Voadora: os que voam
	-- primeiro e depois todos os outros (na montaria voadora qualquer um voa).
	local voam, outros = {}, {}
	for name, def in pairs(minetest.registered_entities) do
		if is_mob(def) and def.type ~= "npc" and not swims(def) then
			table.insert(fly_in_air(def) and voam or outros, name)
		end
	end
	table.sort(voam)
	table.sort(outros)
	for _, n in ipairs(outros) do colecao.terra[#colecao.terra + 1] = n end
	for _, n in ipairs(voam) do colecao.terra[#colecao.terra + 1] = n; colecao.ar[#colecao.ar + 1] = n end
	for _, n in ipairs(outros) do colecao.ar[#colecao.ar + 1] = n end
	minetest.log("action", ("[montaria] colecao: %d terrestres, %d voadoras"):format(#colecao.terra, #colecao.ar))
end)

function montaria.colecao() return colecao end

-- Item que representa o bicho (ovo/spawner com o mesmo nome, se houver).
function montaria.icone(entname)
	if minetest.registered_items[entname] then return entname end
	local mod, bicho = entname:match("^([^:]+):(.+)$")
	if not mod then return end
	for _, n in ipairs({ mod .. ":spawn_" .. bicho, entname .. "_set", entname .. "_egg" }) do
		if minetest.registered_items[n] then return n end
	end
end

function montaria.nome_bicho(entname)
	local item = montaria.icone(entname)
	local def = item and minetest.registered_items[item]
	local d = def and def.description
	if d and d ~= "" then return (d:match("^[^\n]*")) end
	local b = entname:match(":(.+)$") or entname
	return (b:gsub("_", " "):gsub("^%l", string.upper))
end

function montaria.escolha(player)
	local e = minetest.deserialize(player:get_meta():get_string(META_ESCOLHA))
	return type(e) == "table" and e or {}
end

function montaria.escolher(player, tipo, entname)
	local e = montaria.escolha(player)
	e[tipo] = entname
	player:get_meta():set_string(META_ESCOLHA, minetest.serialize(e))
end

-- Cor da montaria da colecao (por tipo), salva no jogador.
function montaria.cor_escolhida(player, tipo)
	local c = player:get_meta():get_string("montaria:cor_" .. tipo)
	return c ~= "" and c or nil
end

function montaria.escolher_cor(player, tipo, cor)
	player:get_meta():set_string("montaria:cor_" .. tipo, cor or "")
end

function montaria.invocar(player, tipo)
	local name = player:get_player_name()
	local r = riders[name]
	local ent = r and r.obj and r.obj:get_luaentity()
	if ent and ent._mt_invocada then
		montaria.dismount(player)
		return
	end
	if player:get_attach() then
		minetest.chat_send_player(name, "Desça de onde está primeiro.")
		return
	end
	local lista = colecao[tipo] or {}
	local esc = montaria.escolha(player)[tipo]
	if not esc or not minetest.registered_entities[esc] then esc = lista[1] end
	if not esc then
		minetest.chat_send_player(name, "Não há montaria desse tipo no servidor.")
		return
	end
	local pos = vector.add(player:get_pos(), { x = 0, y = 0.5, z = 0 })
	local obj = minetest.add_entity(pos, esc)
	ent = obj and obj:get_luaentity()
	if not ent then
		if obj then obj:remove() end
		minetest.chat_send_player(name, "Não deu para chamar a montaria aqui.")
		return
	end
	ent._mt_invocada = true
	if tipo == "ar" then ent._mt_voa = true end
	adotar(ent, name)
	local cor = montaria.cor_escolhida(player, tipo)
	if cor then
		ent._mt_cor = cor
		aplicar_visual(ent)
	end
	montaria.mount(ent, player)
	if tipo == "ar" then obj:set_velocity({ x = 0, y = 5, z = 0 }) end
end

local function item_montaria(tipo, nome, img, desc)
	minetest.register_craftitem("montaria:chamar_" .. tipo, {
		description = desc,
		inventory_image = img,
		wield_image = img,
		stack_max = 1,
		groups = { not_in_creative_inventory = 1 },
		on_use = function(stack, user)
			if user and user:is_player() then montaria.invocar(user, tipo) end
		end,
		on_secondary_use = function(stack, user)
			if user and user:is_player() then montaria.invocar(user, tipo) end
		end,
		on_place = function(stack, user)
			if user and user:is_player() then montaria.invocar(user, tipo) end
		end,
		on_drop = function(stack) return stack end, -- nao cai no chao
	})
end

local img_sela = minetest.get_modpath("mobs") and "mobs_saddle.png" or "default_paper.png"
local img_pena = minetest.get_modpath("animalia") and "animalia_feather.png"
	or "default_paper.png^[colorize:#4FC3F7:120"
item_montaria("terra", "Sela", img_sela, "Montaria terrestre\nToque para chamar (ou mandar embora) a sua montaria de chão")
item_montaria("ar", "Pena", img_pena, "Montaria voadora\nToque para chamar (ou mandar embora) a sua montaria que voa")

-- Todo jogador recebe os dois itens uma vez (de preferencia na barra).
minetest.register_on_joinplayer(function(player)
	local meta = player:get_meta()
	if meta:get_int("montaria:itens") == 1 then return end
	local inv = player:get_inventory()
	for _, it in ipairs({ "montaria:chamar_terra", "montaria:chamar_ar" }) do
		if not inv:contains_item("main", it) then inv:add_item("main", it) end
	end
	meta:set_int("montaria:itens", 1)
end)

-- Montaria automatica (mineleo.montaria_auto, padrao ligado): correndo
-- rapido no chao (modo rapido ou /turbo) vem a terrestre. Voando nao chama
-- nada (a voadora e pelo item Pena, pelo inventario ou /montaria ar).
-- Depois de descer, so chama de novo quando parar de correr. Tambem garante
-- a pose sentada enquanto monta.
local auto = {}

local function no_chao(pos)
	for dy = 0.2, 2.2, 1 do
		local n = minetest.get_node_or_nil({ x = pos.x, y = pos.y - dy, z = pos.z })
		if not n then return true end
		local def = minetest.registered_nodes[n.name]
		if not def or def.walkable ~= false or (def.liquidtype or "none") ~= "none" or def.climbable then
			return true
		end
	end
	return false
end

local auto_timer = 0
minetest.register_globalstep(function(dtime)
	auto_timer = auto_timer + dtime
	if auto_timer < 0.2 then return end
	local dt = auto_timer
	auto_timer = 0
	local ligado = cfg_bool("mineleo.montaria_auto", true)
	for _, player in ipairs(minetest.get_connected_players()) do
		local name = player:get_player_name()
		local a = auto[name]
		if not a then a = { ar = 0, terra = 0 }; auto[name] = a end
		if riders[name] then
			a.ar, a.terra = 0, 0
			-- sentado em cima (algum mod pode ter trocado a animacao)
			if player_api and player_api.get_animation then
				local ok, an = pcall(player_api.get_animation, player)
				if ok and type(an) == "table" and an.animation ~= "sit" then
					player_api.player_attached[name] = true
					pcall(player_api.set_animation, player, "sit", 30)
				end
			end
		elseif ligado and not player:get_attach() then
			local pos = player:get_pos()
			local v = player:get_velocity() or { x = 0, y = 0, z = 0 }
			local h = math.sqrt(v.x * v.x + v.z * v.z)
			local chao = no_chao(pos)
			if h < 2 then a.bloq_terra = nil end
			if chao and h > 5.5 and not a.bloq_terra then
				a.terra = a.terra + dt
			else
				a.terra = 0
			end
			if a.terra >= 0.6 then
				a.terra, a.bloq_terra = 0, true
				montaria.invocar(player, "terra")
			end
		end
	end
end)

minetest.register_on_leaveplayer(function(player)
	auto[player:get_player_name()] = nil
end)

minetest.register_chatcommand("montaria", {
	params = "terra | ar",
	description = "Chama (ou manda embora) sua montaria terrestre ou voadora",
	func = function(name, param)
		local player = minetest.get_player_by_name(name)
		if not player then return false end
		montaria.invocar(player, param == "ar" and "ar" or "terra")
		return true
	end,
})
