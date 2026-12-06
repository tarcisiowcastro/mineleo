-- Aba "Mais": os botoes do inventario antigo (catalogo, painel, teleportes,
-- WorldEdit, privilegios, mochilas, pontos de referencia...) em botoes
-- grandes. Segue a ordem e os ocultos do painel (mineleo.inv_ordem e
-- mineleo.inv_ocultos), que o catalogo aplica em unified_inventory.buttons.

local F = minetest.formspec_escape
local ui = unified_inventory

-- Ja existem no inventario (receitas, craft, catalogo, roupas do boneco).
local SKIP = { craft = true, craftguide = true, catalogo = true, clothing = true, edit_skin = true }

-- Sempre no topo do Mais (nao dependem da lista do painel, que pode
-- esconder botoes): editar a skin e, para admin, editar o inventario.
local FIXOS = {
	{
		name = "i3m_skin", image = "edit_skin_button.png", tooltip = "Editar skin",
		condition = function() return minetest.global_exists("edit_skin") and edit_skin.show_formspec ~= nil end,
		action = function(player) edit_skin.show_formspec(player) end,
	},
	{
		name = "i3m_editor", image = "default_paper.png", tooltip = "Editar inventário",
		condition = function(player)
			return i3_mineleo.abrir_editor ~= nil and minetest.check_player_privs(player, { server = true })
		end,
		action = function(player)
			minetest.after(0.1, i3_mineleo.abrir_editor, player:get_player_name())
		end,
	},
}

local COLS, ROWS = 3, 8
local PER_PAGE = COLS * ROWS
local page = {}

local function visible_buttons(player)
	if minetest.global_exists("catalogo") and catalogo.apply_buttons then
		pcall(catalogo.apply_buttons)
	end
	local out = {}
	for _, def in ipairs(FIXOS) do
		if def.condition(player) then out[#out + 1] = def end
	end
	for _, def in ipairs(ui.buttons) do
		if def.name and not SKIP[def.name] and def.action
				and (def.condition == nil or def.condition(player)) then
			out[#out + 1] = def
		end
	end
	return out
end

local function short_label(def)
	local t = def.tooltip or def.name
	if type(t) ~= "string" then return def.name end
	-- Texto traduzido (com codigos de escape): mostra inteiro.
	if t:find("\27", 1, true) then return t end
	t = t:gsub("%s*%(.*$", ""):gsub("\n.*$", "")
	if #t > 22 then t = t:sub(1, 21) .. "…" end
	return t
end

local function formspec(player, data, fs)
	local name = player:get_player_name()
	local list = visible_buttons(player)
	local pages = math.max(1, math.ceil(#list / PER_PAGE))
	local p = math.min(page[name] or 1, pages)
	page[name] = p

	local out = {
		("label[0.4,0.55;%s]"):format(F("Mais opções")),
		i3_mineleo.estilo_botoes("button,image_button", 15, "#3a3d45"),
	}
	if #list == 0 then
		out[#out + 1] = ("label[0.4,1.4;%s]"):format(F("Nada por aqui ainda."))
	end
	local w, h = 3.15, 1.25
	for i = 1, PER_PAGE do
		local idx = (p - 1) * PER_PAGE + i
		local def = list[idx]
		if not def then break end
		local c = (i - 1) % COLS
		local r = math.floor((i - 1) / COLS)
		local x = 0.3 + c * (w + 0.1)
		local y = 1.0 + r * (h + 0.1)
		local fname = "i3m_mais_" .. idx
		out[#out + 1] = ("image_button[%.2f,%.2f;%.2f,%.2f;%s;%s;]"):format(
			x, y, h, h, F(def.image or "unknown_item.png"), fname)
		out[#out + 1] = ("button[%.2f,%.2f;%.2f,%.2f;%s;%s]"):format(
			x + h, y, w - h, h, fname, F(short_label(def)))
		if type(def.tooltip) == "string" then
			out[#out + 1] = ("tooltip[%s;%s]"):format(fname, F(def.tooltip))
		end
	end
	if pages > 1 then
		out[#out + 1] = ("button[0.3,11.1;2,0.7;i3m_mais_prev;<]label[4.4,11.45;%s]button[7.9,11.1;2,0.7;i3m_mais_next;>]")
			:format(F(("Página %d de %d"):format(p, pages)))
	end
	fs(table.concat(out))
end

local function fields(player, data, f)
	local name = player:get_player_name()
	if f.i3m_mais_prev then
		page[name] = math.max(1, (page[name] or 1) - 1)
		return
	elseif f.i3m_mais_next then
		page[name] = (page[name] or 1) + 1
		return
	end
	for k in pairs(f) do
		local idx = tonumber(k:match("^i3m_mais_(%d+)$"))
		if idx then
			local def = visible_buttons(player)[idx]
			if def then i3_mineleo.run_ui_button(player, def) end
			return
		end
	end
end

minetest.register_on_leaveplayer(function(player)
	page[player:get_player_name()] = nil
end)

-- O Edit Skin cria uma aba propria la embaixo; ele fica so aqui no Mais.
minetest.register_on_mods_loaded(function()
	-- so esconde (tirar da lista mudaria o numero das outras abas)
	for _, def in ipairs(i3.tabs or {}) do
		if def.name == "edit_skin" then def.access = function() return false end end
	end
end)

i3.new_tab("mineleo_mais", {
	description = "Mais",
	formspec = formspec,
	fields = fields,
})
