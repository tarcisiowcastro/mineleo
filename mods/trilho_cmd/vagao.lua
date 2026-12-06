-- Clique direito num vagao do advtrains (fora dele): menu com Entrar, Ver
-- carga, Apagar vagao e Cancelar. Apagar faz o mesmo que o advtrains pede
-- com Sneak + bater (bom no celular): so o dono (ou train_admin), carga
-- vazia e vagao sozinho (desengatado). Quem ja esta dentro ve o menu
-- normal do advtrains (descer, computador de bordo...).

local F = minetest.formspec_escape
local FORM = "trilho_cmd:vagao"
local aberto = {} -- jogador -> entidade do vagao

local function pode_mexer(self, pname)
	local data = advtrains.wagons[self.id]
	if not data then return false, "Vagão sem dados." end
	if data.owner and data.owner ~= pname and not minetest.check_player_privs(pname, { train_admin = true }) then
		return false, "Este vagão é de " .. data.owner .. "."
	end
	return true
end

local function carga_vazia(self)
	if not self.has_inventory then return true end
	local inv = minetest.get_inventory({ type = "detached", name = "advtrains_wgn_" .. self.id })
	if not inv then return false end
	for listname in pairs(inv:get_lists()) do
		if not inv:is_empty(listname) then return false end
	end
	return true
end

local function apagar(self, player)
	local pname = player:get_player_name()
	local ok, msg = pode_mexer(self, pname)
	if not ok then return msg end
	if not carga_vazia(self) then return "Tire a carga do vagão antes de apagar." end
	local train = self:train()
	if train and #(train.trainparts or {}) > 1 then
		return "Desengate este vagão dos outros antes de apagar."
	end
	local drops = self.drops or { self.name }
	if not self:destroy() then return "Não deu para apagar." end
	local inv = player:get_inventory()
	for _, item in ipairs(drops) do
		local sobra = inv:add_item("main", item)
		if not sobra:is_empty() then minetest.add_item(player:get_pos(), sobra) end
	end
	return "Vagão apagado."
end

local function menu(self, player)
	local pname = player:get_player_name()
	local botoes = {}
	if self.seats and #self.seats > 0 then botoes[#botoes + 1] = { "vg_entrar", "Entrar" } end
	if self.has_inventory and self.get_inventory_formspec then botoes[#botoes + 1] = { "vg_carga", "Ver carga" } end
	botoes[#botoes + 1] = { "vg_apagar", "Apagar vagão" }
	botoes[#botoes + 1] = { "vg_cancelar", "Cancelar" }
	local nome = minetest.registered_entities[self.name] and self.name or "Vagão"
	local def = minetest.registered_items[self.name]
	if def and def.description then nome = def.description:match("^[^\n]*") end
	local out = {
		("formspec_version[4]size[6,%.2f]"):format(1.6 + #botoes * 1.1),
		("label[0.4,0.6;%s]"):format(F(nome)),
	}
	for i, b in ipairs(botoes) do
		if b[1] == "vg_apagar" then out[#out + 1] = "style[vg_apagar;textcolor=#FF8080]" end
		out[#out + 1] = ("button_exit[0.4,%.2f;5.2,0.9;%s;%s]"):format(1.0 + (i - 1) * 1.1, b[1], F(b[2]))
	end
	aberto[pname] = self
	minetest.show_formspec(pname, FORM, table.concat(out))
end

minetest.register_on_player_receive_fields(function(player, formname, fields)
	if formname ~= FORM then return false end
	local pname = player:get_player_name()
	local self = aberto[pname]
	aberto[pname] = nil
	if not (self and self.object and self.object:get_pos()) then return true end
	if fields.vg_entrar and self._trilho_rightclick then
		self._trilho_rightclick(self, player)
	elseif fields.vg_carga then
		local data = advtrains.wagons[self.id]
		if data and advtrains.check_driving_couple_protection(pname, data.owner, data.whitelist) then
			minetest.after(0.1, function()
				if self.object and self.object:get_pos() then
					minetest.show_formspec(pname, "advtrains_inv_" .. self.id,
						self:get_inventory_formspec(pname, "detached:advtrains_wgn_" .. self.id))
				end
			end)
		else
			minetest.chat_send_player(pname, "Você não pode abrir a carga deste vagão.")
		end
	elseif fields.vg_apagar then
		minetest.chat_send_player(pname, apagar(self, player))
	end
	return true
end)

minetest.register_on_leaveplayer(function(player)
	aberto[player:get_player_name()] = nil
end)

minetest.register_on_mods_loaded(function()
	local n = 0
	for name, def in pairs(minetest.registered_entities) do
		if def.ensure_init and def.get_on and def.on_rightclick and def.destroy then
			local orig = def.on_rightclick
			def._trilho_rightclick = orig
			def.on_rightclick = function(self, clicker)
				if not (clicker and clicker:is_player()) then return orig(self, clicker) end
				if not self:ensure_init() then return end
				-- ja esta dentro: menu normal do advtrains
				if self:get_seatno(clicker:get_player_name()) then return orig(self, clicker) end
				menu(self, clicker)
			end
			n = n + 1
		end
	end
	minetest.log("action", ("[trilho_cmd] menu de vagao (entrar/apagar) em %d vagoes"):format(n))
end)
