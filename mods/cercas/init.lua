-- Bicho nao passa por cima de cerca, muro ou porteira fechada.
--
-- A cerca tem 1 bloco de altura e quase todo bicho sobe degrau de 1,1: ele
-- andava por cima dela. Aqui, depois de cada passo do bicho (mobs_redo,
-- creatura/animalia), a velocidade na direcao da cerca e
-- zerada antes de encostar; se mesmo assim ele subir (pulo, empurrao), volta
-- para o ultimo lugar bom.
--
-- * Porteira aberta deixa passar.
-- * Nao vale para bicho que voa (passaro, morcego, dragao), peixe, NPC
--   (gente) nem enquanto alguem esta montado nele.
-- * Bicho com dono (adotado: "Agora esse bicho e seu!") passa e segue o dono.
-- * O jogador continua pulando cerca como antes.
-- * mineleo.cercas_firmes = false desliga (vale na hora).

local GRUPO = "cercas_barreira"
local ALTO = 3.2 -- quanto o pe pode estar acima do topo da cerca e ainda conta

local function eh_barreira(name, def)
	if def.walkable == false or def.drawtype == "normal" or def.drawtype == "airlike" then return false end
	local g = def.groups or {}
	if (g.fence or 0) > 0 or (g.wall or 0) > 0 then return true end
	return name:find("fence", 1, true) ~= nil or name:find("[:_]gate") ~= nil
end

local barreira = {} -- nome do bloco -> true
local aberta = {}   -- porteira aberta -> true

local function andavel(name)
	local d = core.registered_nodes[name]
	return not d or d.walkable ~= false
end

local INTEIRO = { { -0.5, -0.5, -0.5, 0.5, 0.5, 0.5 } }

local function juntar(lista, b)
	if type(b) ~= "table" then return end
	if type(b[1]) == "number" then
		lista[#lista + 1] = b
	else
		for _, c in ipairs(b) do lista[#lista + 1] = c end
	end
end

-- Lados de caixa "connected". Liga em outra cerca ou em bloco inteiro (na
-- duvida liga: melhor segurar o bicho do que deixar um vao).
local LADOS = {
	connect_front = { x = 0, z = -1 }, connect_back = { x = 0, z = 1 },
	connect_left = { x = -1, z = 0 }, connect_right = { x = 1, z = 0 },
}

-- Caixas de colisao do bloco como ele esta no mapa (ligado e girado).
local function caixas(p, node)
	local def = core.registered_nodes[node.name]
	local box = def.collision_box or (def.drawtype == "nodebox" and def.node_box) or nil
	if not box or not box.fixed then return INTEIRO end
	local lista = {}
	juntar(lista, box.fixed)
	if box.type == "connected" then
		for lado, d in pairs(LADOS) do
			local n = core.get_node({ x = p.x + d.x, y = p.y, z = p.z + d.z }).name
			local nd = core.registered_nodes[n]
			if barreira[n] or aberta[n] or (nd and nd.walkable ~= false and nd.drawtype == "normal") then
				juntar(lista, box[lado])
			end
		end
	elseif def.paramtype2 == "facedir" or def.paramtype2 == "colorfacedir"
			or def.paramtype2 == "4dir" or def.paramtype2 == "color4dir" then
		local giro = (node.param2 or 0) % 4
		for i, b in ipairs(lista) do
			for _ = 1, giro do
				b = { b[3], b[2], -b[4], b[6], b[5], -b[1] }
			end
			lista[i] = b
		end
	end
	return #lista > 0 and lista or INTEIRO
end

-- A caixa do bicho (cb) em x,y,z encosta em alguma cerca na horizontal, com
-- a cerca na altura dele ou logo abaixo do pe?
local function encosta(x, y, z, cb, estreito)
	if estreito then cb = { -0.15, cb[2], -0.15, 0.15, cb[5], 0.15 } end
	local x1, x2, z1, z2 = x + cb[1], x + cb[4], z + cb[3], z + cb[6]
	local pe = y + cb[2]
	local topo = math.floor(math.max(pe + 0.1, y + cb[5] - 0.1) + 0.5)
	for cx = math.floor(x1 + 0.5), math.floor(x2 + 0.5) do
		for cz = math.floor(z1 + 0.5), math.floor(z2 + 0.5) do
			for cy = topo, math.floor(pe - ALTO + 0.5), -1 do
				local p = { x = cx, y = cy, z = cz }
				local node = core.get_node(p)
				if barreira[node.name] then
					for _, b in ipairs(caixas(p, node)) do
						if cx + b[1] < x2 and cx + b[4] > x1 and cz + b[3] < z2 and cz + b[6] > z1
								and cy + b[5] > pe - ALTO then
							return true
						end
					end
				elseif cy + 0.5 <= pe + 0.1 and not aberta[node.name] and andavel(node.name) then
					break -- piso entre o pe e a cerca (ponte, laje): nao conta
				end
			end
		end
	end
	return false
end

-- No vao de uma porteira aberta o bicho conta como estreito: vaca e cavalo
-- sao mais largos que o vao e nao passariam nunca.
local function no_vao(pos, portas)
	for _, p in ipairs(portas) do
		local dx, dz = math.abs(pos.x - p.x), math.abs(pos.z - p.z)
		if math.min(dx, dz) < 0.5 and math.max(dx, dz) < 1.3 and math.abs(pos.y - p.y) < 2 then
			return true
		end
	end
	return false
end

local function voa_ou_nada(def)
	if def.fly then return true end
	local a = def._creatura_mob and def.animations
	return a and (a.fly ~= nil or a.swim ~= nil) and true or false
end

local function vigiar(self, dtime)
	local obj = self.object
	local pos = obj and obj:get_pos()
	if not pos then return end
	if self._mt_dono or self._montaria_rider or self._mt_voa or self.driver or self.rider or obj:get_attach()
			or not core.settings:get_bool("mineleo.cercas_firmes", true) then
		self._cerca_ok, self._cerca_perto = nil, nil
		return
	end

	-- So faz a conta fina quando ha cerca por perto (olha a cada 0,3 s).
	self._cerca_t = (self._cerca_t or math.random() * 0.3) - dtime
	local ok = self._cerca_ok
	if self._cerca_t <= 0 or self._cerca_perto == nil
			or (ok and vector.distance(ok, pos) > 3) then
		self._cerca_t = 0.3
		local de, ate = vector.offset(pos, -3, -4, -3), vector.offset(pos, 3, 2, 3)
		self._cerca_perto = #core.find_nodes_in_area(de, ate, "group:" .. GRUPO) > 0
		self._cerca_portas = self._cerca_perto
			and core.find_nodes_in_area(de, ate, "group:" .. GRUPO .. "_aberta") or nil
	end
	if not self._cerca_perto then
		self._cerca_ok = pos
		return
	end

	local cb = obj:get_properties().collisionbox
	local portas = self._cerca_portas or {}
	if encosta(pos.x, pos.y, pos.z, cb, no_vao(pos, portas)) then
		-- Subiu na cerca: volta. (Longe demais = foi teleportado, deixa.)
		if not ok or vector.distance(ok, pos) > 3 then
			self._cerca_ok = nil
			return
		end
		obj:set_pos(ok)
		pos = ok
	else
		self._cerca_ok = pos
	end

	local v = obj:get_velocity()
	if not v or (v.x == 0 and v.z == 0) then return end
	local dt = math.min(math.max(dtime, 0.1), 0.3) * 1.3
	local function livre(vx, vz)
		local passos = math.ceil(math.max(math.abs(vx), math.abs(vz)) * dt / 0.3)
		for i = 1, passos do
			local f = dt * i / passos
			local q = { x = pos.x + vx * f, y = pos.y, z = pos.z + vz * f }
			if encosta(q.x, q.y, q.z, cb, no_vao(q, portas)) then return false end
		end
		return true
	end
	if livre(v.x, v.z) then return end
	-- Escorrega ao longo da cerca, se der.
	if v.x ~= 0 and livre(v.x, 0) then
		v.z = 0
	elseif v.z ~= 0 and livre(0, v.z) then
		v.x = 0
	else
		v.x, v.z = 0, 0
	end
	obj:set_velocity(v)
end

core.register_on_mods_loaded(function()
	local nb, nm = 0, 0
	for name, def in pairs(core.registered_nodes) do
		if eh_barreira(name, def) then
			local groups = table.copy(def.groups or {})
			if name:find("[:_]gate") and name:find("open", 1, true) then
				aberta[name] = true
				groups[GRUPO .. "_aberta"] = 1
			else
				barreira[name] = true
				nb = nb + 1
				groups[GRUPO] = 1
			end
			core.override_item(name, { groups = groups })
		end
	end
	for _, def in pairs(core.registered_entities) do
		if (def._cmi_is_mob or def._creatura_mob) and def.type ~= "npc" and def.on_step
				and not voa_ou_nada(def) then
			nm = nm + 1
			local old = def.on_step
			def.on_step = function(self, dtime, ...)
				local ret = old(self, dtime, ...)
				vigiar(self, dtime)
				return ret
			end
		end
	end
	core.log("action", ("[cercas] %d cercas/muros/porteiras seguram %d tipos de bicho"):format(nb, nm))
end)
