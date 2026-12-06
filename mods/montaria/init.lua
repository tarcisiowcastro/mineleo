-- Montaria: monte em QUALQUER bicho (mobs_redo, Animalia/creatura, dmobs...)
-- sem sela e sem domar.
--
--   * Mao vazia + botao direito (no celular: segurar o dedo no bicho) = montar.
--   * Andar: direcional/joystick, o bicho vira para onde voce olha.
--   * Pular: pulo. Correr: aux1 (E).
--   * Bicho que voa (dragao, morcego, passaro): olhe para cima/baixo e ande
--     para subir/descer; pulo sobe.
--   * Peixe/bicho de agua: dentro da agua sobe e desce como o voador.
--   * Descer: agachar (shift) ou botao direito de novo no bicho.
-- Com item na mao o botao direito faz o de sempre (alimentar, domar, laco...).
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
	if player_api and player_api.player_attached then
		player_api.player_attached[name] = false
		pcall(player_api.set_animation, player, "stand", 30)
	end
end

local function release_mob(r)
	local obj = r.obj
	local ent = obj and obj:get_luaentity()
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

	-- O jogador e preso "dentro" da malha do bicho: posicao e tamanho sao
	-- multiplicados pelo tamanho visual do bicho, entao compensamos.
	local seat = math.max(0.2, (cb[5] or 1) - 0.45)
	local rot = math.deg(self.rotate or 0)
	player:set_attach(obj, "", { x = 0, y = seat * 10 / sy, z = 0 }, { x = 0, y = rot, z = 0 })
	player:set_properties({ visual_size = {
		x = r.player_vs.x / sx, y = r.player_vs.y / sy, z = r.player_vs.z / sx } })
	if player_api and player_api.player_attached then
		player_api.player_attached[name] = true
		minetest.after(0.2, function()
			local p = minetest.get_player_by_name(name)
			if p and riders[name] then pcall(player_api.set_animation, p, "sit", 30) end
		end)
	end
	obj:set_properties({ stepheight = 1.1 })
	minetest.chat_send_player(name, "Montado! Ande para onde olha; agache (shift) para descer.")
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
			if clicker:get_wielded_item():is_empty() and not clicker:get_player_control().sneak
					and allowed(self) then
				montaria.mount(self, clicker)
				return
			end
		end
		if old_click then return old_click(self, clicker, ...) end
	end

	local old_step = def.on_step
	def.on_step = function(self, dtime, moveresult, ...)
		if self._montaria_rider then
			return drive(self, dtime, moveresult)
		end
		if old_step then return old_step(self, dtime, moveresult, ...) end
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
