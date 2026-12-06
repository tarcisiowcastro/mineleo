-- O mod clothing so desenha as roupas no boneco com skinsdb ou multiskin.
-- Aqui usamos o 3D Armor (que ja desenha a pele do Edit Skin): a roupa vai
-- por cima da pele, embaixo da armadura.

local base = {}     -- pele sem roupa (a que o Edit Skin montou)
local combined = {} -- pele com roupa que nos mesmos montamos

local function roupa(name)
	local t = clothing.player_textures and clothing.player_textures[name]
	local c = t and t.clothing
	if c and c ~= "" and c ~= "blank.png" then return c end
end

local update = armor.update_player_visuals
armor.update_player_visuals = function(self, player, ...)
	if player and player.get_player_name then
		local name = player:get_player_name()
		local t = self.textures and self.textures[name]
		if t and t.skin then
			-- Se outro mod (Edit Skin) trocou a pele, ela vira a nova base.
			if t.skin ~= combined[name] then base[name] = t.skin end
			local skin = base[name] or t.skin
			local c = roupa(name)
			if c then skin = skin .. "^(" .. c .. ")" end
			t.skin = skin
			combined[name] = skin
		end
	end
	return update(self, player, ...)
end

clothing:register_on_update(function(player)
	if player and armor.textures and armor.textures[player:get_player_name()] then
		armor:update_player_visuals(player)
	end
end)

minetest.register_on_leaveplayer(function(player)
	local name = player:get_player_name()
	base[name], combined[name] = nil, nil
end)

-- O clothing registra cada roupa em todas as combinacoes de duas cores (~1500
-- itens). No inventario ficam so as de uma cor (umas 15 cores por peca);
-- mineleo.roupas_duas_cores = true traz todas de volta (reinicie).
minetest.register_on_mods_loaded(function()
	if minetest.settings:get_bool("mineleo.roupas_duas_cores", false) then return end
	-- (clothing.colors some depois de carregar; as cores basicas ficam)
	local combos = {}
	for c1 in pairs(clothing.basic_colors or {}) do
		for c2 in pairs(clothing.basic_colors) do
			if c1 ~= c2 then combos[#combos + 1] = "_" .. c1 .. "_" .. c2 end
		end
	end
	local hidden = 0
	for name, def in pairs(minetest.registered_items) do
		if name:sub(1, 9) == "clothing:" then
			for _, suffix in ipairs(combos) do
				if name:sub(-#suffix) == suffix then
					local groups = table.copy(def.groups or {})
					groups.not_in_creative_inventory = 1
					minetest.override_item(name, { groups = groups })
					hidden = hidden + 1
					break
				end
			end
		end
	end
	minetest.log("action", ("[roupas_mineleo] %d roupas de duas cores fora do inventario"):format(hidden))
end)
