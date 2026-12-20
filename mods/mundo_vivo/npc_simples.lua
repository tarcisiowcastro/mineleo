-- Personagens especiais (Papai Noel, Capitao pirata): andam devagar perto
-- de casa, olham para quem chega, falam sozinhos e abrem um menu no clique.
-- Nao cavam, nao constroem e nao levam dano.

local ANIM_PARADO = { x = 0, y = 79 }
local ANIM_ANDAR = { x = 168, y = 187 }

local function falar(self, texto, raio)
	if not texto or texto == "" then
		return
	end
	local pos = self.object:get_pos()
	if not pos then
		return
	end
	local nome = self._def.titulo
	mundo_vivo.avisar(pos, raio or 12, minetest.colorize(self._def.cor or "#FFE08A",
		"<" .. nome .. "> ") .. texto)
	self.object:set_nametag_attributes({ text = nome .. "\n\"" .. texto:sub(1, 70) ..
		(#texto > 70 and "..." or "") .. "\"" })
	local marca = os.time()
	self._balao = marca
	minetest.after(7, function()
		if self.object and self.object:get_pos() and self._balao == marca then
			self.object:set_nametag_attributes({ text = nome })
		end
	end)
end
mundo_vivo.npc_falar = falar

local function jogador_perto(pos, raio)
	local melhor, md
	for _, p in ipairs(minetest.get_connected_players()) do
		local d = vector.distance(p:get_pos(), pos)
		if d <= raio and (not md or d < md) then
			melhor, md = p, d
		end
	end
	return melhor, md
end

local function andar(self, alvo, vel)
	local pos = self.object:get_pos()
	local dir = vector.subtract(alvo, pos)
	dir.y = 0
	local len = vector.length(dir)
	if len < 0.5 then
		return
	end
	dir = vector.multiply(dir, (vel or 1.2) / len)
	local v = self.object:get_velocity()
	self.object:set_velocity({ x = dir.x, y = v.y, z = dir.z })
	self.object:set_yaw(minetest.dir_to_yaw(dir))
	self.object:set_animation(ANIM_ANDAR, 30, 0)
	self._andando = true
end

local function parar(self)
	local v = self.object:get_velocity()
	self.object:set_velocity({ x = 0, y = v.y, z = 0 })
	self.object:set_animation(ANIM_PARADO, 30, 0)
	self._andando = false
end

local function passo(self, dtime)
	local def = self._def
	self._t = (self._t or 0) + dtime
	self._fala_t = (self._fala_t or 0) + dtime
	if self._t < 0.5 then
		return
	end
	local dt = self._t
	self._t = 0
	local pos = self.object:get_pos()
	if not pos then
		return
	end
	if def.manter and not def.manter(self) then
		self.object:remove()
		return
	end
	-- pula se travou andando
	local v = self.object:get_velocity()
	if self._andando and math.abs(v.x) + math.abs(v.z) < 0.2 and math.abs(v.y) < 0.1 then
		self.object:set_velocity({ x = v.x, y = 5, z = v.z })
	end
	-- caiu longe demais (ou na agua funda): volta para casa
	if self.casa and vector.distance(pos, self.casa) > (def.raio or 6) * 4 then
		self.object:set_pos(self.casa)
		return
	end
	local p, d = jogador_perto(pos, 6)
	if p and d < 4 then
		parar(self)
		self.object:set_yaw(minetest.dir_to_yaw(vector.subtract(p:get_pos(), pos)))
	else
		self._decidir = (self._decidir or 0) - dt
		if self._decidir <= 0 then
			self._decidir = math.random(3, 7)
			local casa = self.casa or pos
			if math.random() < 0.45 or vector.distance(pos, casa) > (def.raio or 6) then
				local r = def.raio or 6
				andar(self, { x = casa.x + math.random(-r, r), y = pos.y, z = casa.z + math.random(-r, r) },
					def.velocidade)
			else
				parar(self)
			end
		end
	end
	-- fala sozinho de vez em quando
	if self._fala_t > math.random(35, 70) then
		self._fala_t = 0
		local pj = jogador_perto(pos, 12)
		if pj and def.falas then
			falar(self, def.falas(self, pj:get_player_name()))
		end
	end
end

-- def: titulo, textura, raio, velocidade, salvar (bool), manter(self),
--      falas(self) -> texto, menu(self, player), chegada(self) -> texto
function mundo_vivo.registrar_npc(nome, def)
	minetest.register_entity(nome, {
		initial_properties = {
			physical = true, collide_with_objects = true,
			collisionbox = { -0.3, 0, -0.3, 0.3, 1.75, 0.3 },
			selectionbox = { -0.3, 0, -0.3, 0.3, 1.75, 0.3 },
			visual = "mesh", mesh = "character.b3d", textures = { def.textura },
			stepheight = 1.1, makes_footstep_sound = true,
			nametag = def.titulo, nametag_color = def.cor or "#FFE08A",
			static_save = def.salvar ~= false,
			hp_max = 100,
		},
		on_activate = function(self, staticdata)
			self._def = def
			local d = minetest.deserialize(staticdata or "") or {}
			self.casa = d.casa or self.object:get_pos()
			self.dados = d.dados or {}
			self.object:set_acceleration({ x = 0, y = -9.8, z = 0 })
			self.object:set_armor_groups({ immortal = 1 })
			self.object:set_animation(ANIM_PARADO, 30, 0)
			if def.ativar then
				def.ativar(self)
			end
		end,
		get_staticdata = function(self)
			return minetest.serialize({ casa = self.casa, dados = self.dados })
		end,
		on_step = passo,
		on_rightclick = function(self, clicker)
			if clicker and clicker:is_player() and def.menu then
				self.object:set_yaw(minetest.dir_to_yaw(vector.subtract(clicker:get_pos(),
					self.object:get_pos())))
				def.menu(self, clicker)
			end
		end,
		on_punch = function(self, puncher)
			if puncher and puncher:is_player() and def.ai then
				falar(self, def.ai(self), 8)
			end
			return true
		end,
	})
end

function mundo_vivo.criar_npc(nome, pos, dados)
	local obj = minetest.add_entity(pos, nome)
	if obj then
		local e = obj:get_luaentity()
		if e then
			e.casa = vector.new(pos)
			e.dados = dados or {}
			if e._def and e._def.chegada then
				minetest.after(1, function()
					if obj:get_pos() then
						falar(e, e._def.chegada(e), 30)
					end
				end)
			end
		end
	end
	return obj
end

-- Menu generico: texto + botoes. botoes = { {campo, rotulo}, ... }
function mundo_vivo.menu_npc(jogador, formname, titulo, texto, botoes)
	local fs = {
		"formspec_version[4]size[13,", tostring(4.6 + math.ceil(#botoes / 3) * 1.0), "]",
		"label[0.5,0.6;", minetest.formspec_escape(titulo), "]",
		"box[0.4,1;12.2,3;#00000066]",
		"textarea[0.6,1.1;11.8,2.8;;;", minetest.formspec_escape(texto or "..."), "]",
	}
	for i, b in ipairs(botoes) do
		local col = (i - 1) % 3
		local lin = math.floor((i - 1) / 3)
		fs[#fs + 1] = ("button[%.2f,%.2f;3.9,0.9;%s;%s]"):format(0.4 + col * 4.1, 4.3 + lin * 1.0,
			b[1], minetest.formspec_escape(b[2]))
	end
	minetest.show_formspec(jogador, formname, table.concat(fs))
end
