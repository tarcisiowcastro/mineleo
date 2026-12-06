-- Escudo grande no braco esquerdo. O 3D Armor so pinta o escudo na textura
-- do boneco (fica minusculo); aqui uma placa com o desenho do escudo vai
-- presa no braco esquerdo enquanto um escudo estiver vestido.
--
-- Ajuste (admin, priv server), se ficar fora do lugar:
--   /escudo_ajuste <x> <y> <z> [tamanho] [giro]
-- x, y, z em decimos de bloco a partir do ombro (padrao -2.3 5 0), tamanho
-- em blocos (padrao 0.55), giro em graus no eixo vertical (padrao 90).

local storage = minetest.get_mod_storage()

local function conf()
	return tonumber(storage:get_string("esc_x")) or -2.3,
		tonumber(storage:get_string("esc_y")) or 5,
		tonumber(storage:get_string("esc_z")) or 0,
		tonumber(storage:get_string("esc_tam")) or 0.55,
		tonumber(storage:get_string("esc_giro")) or 90
end

minetest.register_entity("i3_mineleo:escudo", {
	initial_properties = {
		visual = "upright_sprite",
		textures = { "blank.png", "blank.png" },
		visual_size = { x = 0.55, y = 0.55 },
		physical = false,
		pointable = false,
		static_save = false,
		collisionbox = { 0, 0, 0, 0, 0, 0 },
	},
	on_step = function(self)
		if not self.object:get_attach() then self.object:remove() end
	end,
})

local escudos = {} -- nome -> objeto

local function tirar(name)
	local o = escudos[name]
	if o and o:get_pos() then o:remove() end
	escudos[name] = nil
end

local function atualizar(player)
	local name = player:get_player_name()
	local item = i3_mineleo.worn and i3_mineleo.worn(player).shield
	local def = item and minetest.registered_items[item]
	local img = def and def.inventory_image
	if not img or img == "" then
		tirar(name)
		return
	end
	local o = escudos[name]
	if not (o and o:get_pos()) then
		o = minetest.add_entity(player:get_pos(), "i3_mineleo:escudo")
		if not o then return end
		escudos[name] = o
	end
	local x, y, z, tam, giro = conf()
	o:set_properties({ textures = { img, img }, visual_size = { x = tam, y = tam } })
	o:set_attach(player, "Arm_Left", { x = x, y = y, z = z }, { x = 0, y = giro, z = 0 })
end
i3_mineleo.atualizar_escudo = atualizar

if minetest.global_exists("armor") and armor.register_on_update then
	armor:register_on_update(function(player)
		if player and player:is_player() then atualizar(player) end
	end)
end

minetest.register_on_joinplayer(function(player)
	minetest.after(2.5, function(n)
		local p = minetest.get_player_by_name(n)
		if p then atualizar(p) end
	end, player:get_player_name())
end)

minetest.register_on_respawnplayer(function(player)
	minetest.after(0.5, function(n)
		local p = minetest.get_player_by_name(n)
		if p then atualizar(p) end
	end, player:get_player_name())
end)

minetest.register_on_leaveplayer(function(player)
	tirar(player:get_player_name())
end)

minetest.register_chatcommand("escudo_ajuste", {
	params = "<x> <y> <z> [tamanho] [giro]",
	description = "Ajusta onde o escudo fica no braco (decimos de bloco)",
	privs = { server = true },
	func = function(name, param)
		local a = {}
		for v in param:gmatch("%S+") do a[#a + 1] = tonumber(v) end
		if #a < 3 then
			local x, y, z, tam, giro = conf()
			return false, ("Uso: /escudo_ajuste <x> <y> <z> [tamanho] [giro]. Agora: %.1f %.1f %.1f %.2f %d")
				:format(x, y, z, tam, giro)
		end
		storage:set_string("esc_x", tostring(a[1]))
		storage:set_string("esc_y", tostring(a[2]))
		storage:set_string("esc_z", tostring(a[3]))
		if a[4] then storage:set_string("esc_tam", tostring(a[4])) end
		if a[5] then storage:set_string("esc_giro", tostring(a[5])) end
		for _, pl in ipairs(minetest.get_connected_players()) do atualizar(pl) end
		return true, "Escudo ajustado para todos."
	end,
})
