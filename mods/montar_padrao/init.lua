-- Padrao para tudo em que o jogador monta ou senta (bicicleta, carros,
-- avioes, barcos, bichos, cadeiras...):
--
-- * camera em 3a pessoa ao subir (Luanti 5.12+), a anterior volta ao descer;
-- * segurar o clique (ou o toque, no celular) por ~1 segundo desce de
--   qualquer coisa. Usa a saida do proprio veiculo quando ela existe
--   (montaria, mobs_redo, airutils, automobiles); senao solta o jogador;
-- * /assento subir|descer|zerar: ajusta a altura do assento na hora; quem tem
--   a priv "server" grava o ajuste para aquele tipo de veiculo/bicho.

montar_padrao = {}

local storage = minetest.get_mod_storage()
local SEGURAR = tonumber(minetest.settings:get("mineleo.descer_segurando")) or 1.0
local PASSO = 1 -- decimos de bloco por toque no /assento

local estado = {} -- nome -> { parent, camera, armado, segurando, aviso }

function montar_padrao.ajuste(entname)
	if not entname then return 0 end
	return tonumber(storage:get_string("assento:" .. entname)) or 0
end

local function entname_of(obj)
	local ent = obj and obj:get_luaentity()
	return ent and ent.name, ent
end

---------------------------------------------------------------------------
-- Descer
---------------------------------------------------------------------------

local function soltar(player)
	local name = player:get_player_name()
	local parent = player:get_attach()
	local _, ent = entname_of(parent)

	-- 1) Saida propria de cada tipo.
	if minetest.global_exists("montaria") and montaria.riders and montaria.riders[name] then
		pcall(montaria.dismount, player)
	elseif ent and ent.driver == player and minetest.global_exists("mobs") and mobs.detach then
		pcall(mobs.detach, player)
	elseif ent and minetest.global_exists("airutils") and (ent.driver_name or ent._passengers) then
		if ent.driver_name == name and airutils.dettachPlayer then
			pcall(airutils.dettachPlayer, ent, player)
		elseif airutils.dettach_pax then
			pcall(airutils.dettach_pax, ent, player)
		end
	end
	if player:get_attach() and ent and ent.name and ent.name:find("^automobiles")
			and minetest.global_exists("automobiles_lib") then
		if ent.driver_name == name and automobiles_lib.dettach_driver then
			pcall(automobiles_lib.dettach_driver, ent, player)
		elseif automobiles_lib.dettach_pax then
			pcall(automobiles_lib.dettach_pax, ent, player)
		end
	end

	-- 2) Ainda preso: solta direto. A bicicleta e varios veiculos percebem
	--    sozinhos que o jogador saiu e se arrumam.
	if player:get_attach() then
		local pos = parent and parent:get_pos()
		player:set_detach()
		player:set_eye_offset({ x = 0, y = 0, z = 0 }, { x = 0, y = 0, z = 0 })
		if minetest.global_exists("player_api") and player_api.player_attached then
			player_api.player_attached[name] = false
			pcall(player_api.set_animation, player, "stand", 30)
		end
		if pos then
			minetest.after(0.1, function()
				local p = minetest.get_player_by_name(name)
				if p and not p:get_attach() then
					p:set_pos({ x = pos.x, y = pos.y + 0.8, z = pos.z })
				end
			end)
		end
	end
end
montar_padrao.descer = soltar

---------------------------------------------------------------------------
-- Subiu / desceu: camera e aviso
---------------------------------------------------------------------------

local function montaria_cuida(name)
	return minetest.global_exists("montaria") and montaria.riders and montaria.riders[name]
end

local function ao_subir(player, s, parent)
	local name = player:get_player_name()
	s.parent, s.armado, s.segurando = parent, false, 0
	-- Ajuste gravado para este tipo (a montaria ja aplica o dela).
	if not montaria_cuida(name) then
		local ajuste = montar_padrao.ajuste((entname_of(parent)))
		if ajuste ~= 0 then
			local p, bone, pos, rot, vis = player:get_attach()
			if p and pos then
				player:set_attach(p, bone or "", { x = pos.x, y = pos.y + ajuste, z = pos.z }, rot, vis)
			end
		end
		if player.set_camera then
			local ok, cam = pcall(player.get_camera, player)
			s.camera = ok and type(cam) == "table" and cam or nil
			pcall(player.set_camera, player, { mode = "third" })
			s.mexeu_camera = true
			-- Comeca em 3a pessoa e libera a troca (tecla C / botao do celular).
			minetest.after(0.6, function()
				local p = minetest.get_player_by_name(name)
				if p and p:get_attach() then pcall(p.set_camera, p, { mode = "any" }) end
			end)
		end
	end
	if not s.aviso then
		s.aviso = true
		minetest.chat_send_player(name, "Para descer: segure o clique (ou o dedo na tela) por 1 segundo.")
	end
end

local function ao_descer(player, s)
	if s.mexeu_camera and player.set_camera then
		pcall(player.set_camera, player, s.camera or { mode = "any" })
	end
	s.parent, s.camera, s.mexeu_camera, s.segurando = nil, nil, nil, 0
end

local timer = 0
minetest.register_globalstep(function(dtime)
	timer = timer + dtime
	if timer < 0.1 then return end
	local dt = timer
	timer = 0
	for _, player in ipairs(minetest.get_connected_players()) do
		local name = player:get_player_name()
		local s = estado[name]
		if not s then
			s = { segurando = 0 }
			estado[name] = s
		end
		local parent = player:get_attach()
		if parent and parent ~= s.parent then
			if s.parent then ao_descer(player, s) end
			ao_subir(player, s, parent)
		elseif not parent and s.parent then
			ao_descer(player, s)
		end
		if parent then
			local c = player:get_player_control()
			local clique = c.dig or c.place or c.LMB or c.RMB
			if not clique then
				-- So vale depois de soltar o clique que usou para subir.
				s.armado, s.segurando = true, 0
			elseif s.armado then
				s.segurando = s.segurando + dt
				if s.segurando >= SEGURAR then
					s.armado, s.segurando = false, 0
					soltar(player)
				end
			end
		end
	end
end)

minetest.register_on_leaveplayer(function(player)
	estado[player:get_player_name()] = nil
end)

minetest.register_on_dieplayer(function(player)
	local s = estado[player:get_player_name()]
	if s and s.parent then ao_descer(player, s) end
end)

---------------------------------------------------------------------------
-- /assento
---------------------------------------------------------------------------

minetest.register_chatcommand("assento", {
	params = "subir | descer | zerar",
	description = "Ajusta a altura do assento do que você está montado (admin grava para todos)",
	func = function(name, param)
		local player = minetest.get_player_by_name(name)
		local parent, bone, pos, rot, vis
		if player then parent, bone, pos, rot, vis = player:get_attach() end
		if not parent then return false, "Monte em algo primeiro." end
		local entname = entname_of(parent)
		local d
		if param == "subir" then
			d = PASSO
		elseif param == "descer" then
			d = -PASSO
		elseif param == "zerar" then
			d = -montar_padrao.ajuste(entname)
		else
			return false, "Use: /assento subir, /assento descer ou /assento zerar"
		end
		player:set_attach(parent, bone or "", { x = pos.x, y = pos.y + d, z = pos.z }, rot, vis)
		if entname and minetest.check_player_privs(name, { server = true }) then
			local novo = montar_padrao.ajuste(entname) + d
			storage:set_string("assento:" .. entname, novo ~= 0 and tostring(novo) or "")
			return true, ("Assento de %s: %+d (gravado para todos)."):format(entname, novo)
		end
		return true, "Assento ajustado (só nesta viagem)."
	end,
})
