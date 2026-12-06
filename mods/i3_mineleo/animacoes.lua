-- Animacoes do boneco (botao "Animações" no inventario): sentar, deitar,
-- acenar e dancas, inclusive o moonwalk do Michael Jackson. Andar, pular ou
-- agachar sai da animacao.
--
-- Sentar/deitar usam as animacoes do proprio boneco (player_api). As dancas
-- giram os ossos (cabeca, corpo, bracos, pernas) com set_bone_override, a
-- cada passo do servidor e depois do character_anim (que tambem mexe nos
-- ossos a cada passo): por isso character_anim esta nas dependencias
-- opcionais.

local F = minetest.formspec_escape
local rad, sin, abs, floor = math.rad, math.sin, math.abs, math.floor

local BONES = { "Head", "Body", "Arm_Left", "Arm_Right", "Leg_Left", "Leg_Right" }

-- Cada danca: t (segundos) -> { osso = {x, y, z} em graus }, andar_para_tras
local DANCAS = {
	acenar = function(t)
		return { Arm_Right = { 165, 0, sin(t * 9) * 30 }, Head = { 0, 0, sin(t * 4) * 8 } }
	end,
	balanco = function(t)
		local s = sin(t * 4)
		return {
			Body = { 0, s * 15, 0 },
			Head = { sin(t * 8) * 10, 0, 0 },
			Arm_Left = { s * 50, 0, 0 },
			Arm_Right = { -s * 50, 0, 0 },
			Leg_Left = { -s * 15, 0, 0 },
			Leg_Right = { s * 15, 0, 0 },
		}
	end,
	festa = function(t)
		local s = sin(t * 6)
		return {
			Arm_Left = { 165 + s * 15, 0, s * 15 },
			Arm_Right = { 165 - s * 15, 0, -s * 15 },
			Head = { abs(s) * 15, 0, 0 },
			Body = { 0, sin(t * 3) * 12, 0 },
		}
	end,
	robo = function(t)
		local poses = {
			{ Arm_Left = { 90, 0, 0 }, Arm_Right = { 0, 0, 0 }, Head = { 0, 35, 0 }, Body = { 0, 15, 0 } },
			{ Arm_Left = { 90, 0, 0 }, Arm_Right = { 90, 0, 0 }, Head = { 0, 0, 0 }, Body = { 0, 0, 0 } },
			{ Arm_Left = { 0, 0, 0 }, Arm_Right = { 90, 0, 0 }, Head = { 0, -35, 0 }, Body = { 0, -15, 0 } },
			{ Arm_Left = { 45, 0, 0 }, Arm_Right = { 45, 0, 0 }, Head = { -15, 0, 0 }, Body = { 0, 0, 0 } },
		}
		return poses[floor(t * 2.5) % 4 + 1]
	end,
	polichinelo = function(t)
		local a = abs(sin(t * 5))
		return {
			Arm_Left = { 0, 0, a * 160 },
			Arm_Right = { 0, 0, -a * 160 },
			Leg_Left = { 0, 0, a * 25 },
			Leg_Right = { 0, 0, -a * 25 },
		}
	end,
	-- Michael Jackson: moonwalk (desliza para tras), e a cada ciclo a mao no
	-- chapeu, ponta dos pes e um giro.
	mj = function(t)
		local ciclo = t % 6
		local p = sin(t * 5)
		if ciclo > 4.3 then
			local k = (ciclo - 4.3) / 1.7
			return {
				Body = { 0, k * 360, 0 },
				Arm_Right = { 165, 0, 0 },
				Arm_Left = { 20, 0, 25 },
				Head = { -10, 0, 0 },
				Leg_Left = { -10, 0, 0 },
				Leg_Right = { 10, 0, 0 },
			}, false
		end
		return {
			Leg_Left = { p * 25, 0, 0 },
			Leg_Right = { -p * 25, 0, 0 },
			Arm_Left = { -p * 20, 0, 0 },
			Arm_Right = { p * 20, 0, 0 },
			Head = { 0, 0, p * 6 },
		}, true
	end,
}

local OPCOES = {
	{ "sentar", "Sentar" },
	{ "deitar", "Deitar" },
	{ "acenar", "Acenar" },
	{ "balanco", "Dança: balanço" },
	{ "festa", "Dança: festa" },
	{ "robo", "Dança do robô" },
	{ "polichinelo", "Polichinelo" },
	{ "mj", "Michael Jackson (moonwalk)" },
}

local ativos = {} -- nome -> { tipo, t, pa (usou player_api), danca }

local function limpar_ossos(player)
	if not player.set_bone_override then return end
	for _, b in ipairs(BONES) do player:set_bone_override(b, nil) end
end

local function parar(player)
	local name = player:get_player_name()
	local a = ativos[name]
	if not a then return end
	ativos[name] = nil
	if a.pa and minetest.global_exists("player_api") then
		player_api.player_attached[name] = false
		player_api.set_animation(player, "stand", 30)
		player:set_eye_offset({ x = 0, y = 0, z = 0 }, { x = 0, y = 0, z = 0 })
	end
	if a.danca then limpar_ossos(player) end
end
i3_mineleo.parar_animacao = parar

local function iniciar(player, tipo)
	local name = player:get_player_name()
	parar(player)
	if player:get_attach() then
		minetest.chat_send_player(name, "Desça da montaria primeiro.")
		return
	end
	if tipo == "sentar" or tipo == "deitar" then
		if not minetest.global_exists("player_api") then return end
		player_api.player_attached[name] = true
		player_api.set_animation(player, tipo == "sentar" and "sit" or "lay", 30)
		local eye = tipo == "sentar" and { x = 0, y = -7, z = 2 } or { x = 0, y = -13, z = 0 }
		player:set_eye_offset(eye, eye)
		ativos[name] = { tipo = tipo, t = 0, pa = true }
	elseif DANCAS[tipo] then
		if not player.set_bone_override then
			minetest.chat_send_player(name, "Este servidor não consegue animar o boneco.")
			return
		end
		ativos[name] = { tipo = tipo, t = 0, danca = tipo }
	else
		return
	end
	minetest.chat_send_player(name, "Ande, pule ou agache para sair.")
end
i3_mineleo.iniciar_animacao = iniciar

local function mexeu(c)
	return c.up or c.down or c.left or c.right or c.jump or c.sneak
		or abs(c.movement_x or 0) > 0.1 or abs(c.movement_y or 0) > 0.1
end

minetest.register_globalstep(function(dtime)
	for name, a in pairs(ativos) do
		local player = minetest.get_player_by_name(name)
		if not player then
			ativos[name] = nil
		else
			a.t = a.t + dtime
			if (a.t > 0.4 and mexeu(player:get_player_control())) or player:get_attach() then
				parar(player)
			elseif a.danca then
				local pose, andar = DANCAS[a.danca](a.t)
				pose = pose or {}
				for _, b in ipairs(BONES) do
					local v = pose[b]
					if v then
						player:set_bone_override(b, { rotation = {
							vec = { x = rad(v[1]), y = rad(v[2]), z = rad(v[3]) },
							absolute = false,
							interpolation = 0.15,
						} })
					else
						player:set_bone_override(b, nil)
					end
				end
				if andar then
					-- desliza para tras devagar (moonwalk)
					local yaw = player:get_look_horizontal()
					local bx, bz = sin(yaw), -math.cos(yaw)
					local v = player:get_velocity()
					local vb = v.x * bx + v.z * bz
					local add = (1.3 - vb) * 0.5
					if add > 0 then player:add_velocity({ x = bx * add, y = 0, z = bz * add }) end
				end
			end
		end
	end
end)

minetest.register_on_leaveplayer(function(player)
	ativos[player:get_player_name()] = nil
end)

minetest.register_on_dieplayer(function(player)
	parar(player)
end)

---------------------------------------------------------------------------
-- Vista no painel do inventario
---------------------------------------------------------------------------

i3_mineleo.register_view("anim", function(out, player, data, s, x, w, H)
	out[#out + 1] = ("label[%.2f,0.6;%s]"):format(x, F("Animações: toque e feche o inventário"))
	out[#out + 1] = ("button[%.2f,0.2;2.2,0.85;cp_voltar;%s]"):format(x + w - 2.2, F("Voltar"))
	local cols = w >= 11 and 3 or 2
	local cw = (w + 0.15) / cols
	for i, o in ipairs(OPCOES) do
		local cx = x + ((i - 1) % cols) * cw
		local cy = 1.4 + floor((i - 1) / cols) * 1.35
		local id = "cp_an_" .. o[1]
		if o[1] == "mj" then out[#out + 1] = ("style[%s;bgcolor=#FFFFFF;bgimg=i3_mineleo_botao.png^[multiply:#8D939B;bgimg_middle=4]"):format(id) end
		out[#out + 1] = ("button[%.2f,%.2f;%.2f,1.2;%s;%s]"):format(cx, cy, cw - 0.15, id, F(o[2]))
	end
	out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(x, H - 0.6,
		F("Para sair: ande, pule ou agache."))
end)

i3_mineleo.register_fields(function(player, s, f)
	if f.cp_animacoes then
		s.view = "anim"
		return true
	end
	if s.view ~= "anim" then return false end
	for k in pairs(f) do
		local tipo = k:match("^cp_an_(%a+)$")
		if tipo then
			minetest.close_formspec(player:get_player_name(), "")
			iniciar(player, tipo)
			return true
		end
	end
	return false
end)
