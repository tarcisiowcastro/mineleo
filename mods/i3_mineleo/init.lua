-- Inventario I3 no MineLeo.
--
-- O I3 vira a tela do inventario (bom no celular: botoes grandes, guia de
-- receitas, ordenar, mochila). O Unified Inventory continua instalado so como
-- "motor": os mods que registram botoes/paginas nele (catalogo, painel,
-- teleportes, ajustes_inventario, WorldEdit, privilegios, roupas...) seguem
-- funcionando sem mudar nada. A aba "Mais" do I3 lista esses botoes; ao tocar
-- num deles a pagina antiga abre como uma janela propria (ponte abaixo).
--
-- Abas: Inventario (boneco, craft, armadura, Corpo, Capa, Montarias; o painel
-- da direita e o Catalogo) e Mais.

local MP = minetest.get_modpath(minetest.get_current_modname())
local F = minetest.formspec_escape
local ui = unified_inventory

i3_mineleo = {}

-- Fundo dos botoes: com border=false o Luanti nao desenha fundo nenhum (a
-- cor some). Uma imagem branca arredondada recebe a cor de cada botao.
i3_mineleo.CINZA = "#C9CDD3"        -- fundo dos botoes
i3_mineleo.CINZA_ESCOLHIDO = "#8D939B" -- botao marcado/escolhido
-- A cor vai "assada" na imagem (o tom do bgcolor do Luanti muda conforme o
-- tema do cliente e saia esverdeado). bgcolor branco = imagem como esta.
function i3_mineleo.fundo(cor)
	if type(cor) ~= "string" or not cor:match("^#%x%x%x%x%x%x$") then cor = i3_mineleo.CINZA end
	return ("bgcolor=#FFFFFF;bgimg=i3_mineleo_botao.png^[multiply:%s;bgimg_middle=4;"
		.. "bgimg_hovered=i3_mineleo_botao.png^[multiply:%s^[brighten;"
		.. "bgimg_pressed=i3_mineleo_botao_apertado.png^[multiply:%s"):format(cor, cor, cor)
end

function i3_mineleo.estilo_botoes(tipos, fonte, cor)
	-- a cor escura antiga vira o cinza claro
	if not cor or cor == "" or cor:lower() == "#3a3d45" or cor:lower() == "#2f3238" then cor = i3_mineleo.CINZA end
	return ("style_type[%s;font_size=%d;border=false;textcolor=#1D1F23;%s]"):format(
		tipos, tonumber(fonte) or 15, i3_mineleo.fundo(cor:sub(1, 7)))
end

-- Fundo e moldura de um campo de texto (antes do field[]).
function i3_mineleo.campo(x, y, w, h, id)
	return ("image[%.2f,%.2f;%.2f,%.2f;i3_mineleo_campo.png;4]style[%s;border=false;textcolor=#FFFFFF]")
		:format(x - 0.05, y - 0.05, w + 0.1, h + 0.1, id)
end

---------------------------------------------------------------------------
-- Ponte: paginas do Unified Inventory abertas como janela
---------------------------------------------------------------------------

local FORM = "i3_mineleo:ui"
local ui_mode = {} -- jogador com uma pagina antiga aberta
local shown = {}

local function with_close_button(fs)
	local h
	fs = fs:gsub("size%[([%d%.]+),([%d%.]+)%]", function(w, hh)
		h = tonumber(hh)
		return ("size[%s,%.2f]"):format(w, h + 1.0)
	end, 1)
	if not h then return fs end
	return fs .. i3_mineleo.estilo_botoes("button_exit", 16) .. ("style[i3m_fechar;font=bold]button_exit[0.3,%.2f;4,0.8;i3m_fechar;%s]")
		:format(h + 0.1, F("< Voltar ao jogo"))
end

local function open_ui_page(player, page)
	local name = player:get_player_name()
	local fs = ui.get_formspec(player, page)
	if not fs or fs == "" then return end
	shown[name] = true
	minetest.show_formspec(name, FORM, with_close_button(fs))
end

-- Roda um botao do Unified Inventory (a acao dele normalmente abre a pagina).
function i3_mineleo.run_ui_button(player, def)
	local name = player:get_player_name()
	if def.condition and not def.condition(player) then
		minetest.chat_send_player(name, "Você não tem permissão para isso.")
		return
	end
	ui_mode[name], shown[name] = true, false
	local ok, err = pcall(def.action, player)
	if not ok then
		minetest.log("error", "[i3_mineleo] botao " .. tostring(def.name) .. ": " .. tostring(err))
	end
	if not shown[name] then ui_mode[name] = nil end
end

function i3_mineleo.find_ui_button(pattern)
	for _, def in ipairs(ui.buttons) do
		if def.name and def.name:find(pattern) then return def end
	end
end

local function origin_mod(f)
	local o = minetest.callback_origins and minetest.callback_origins[f]
	if o and o.mod then return o.mod end
	-- Sem a origem registrada: o I3 carrega o codigo com loadstring (sem
	-- nome de arquivo), entao a "fonte" e o proprio texto do codigo.
	local info = debug.getinfo(f, "S")
	local src = info and info.source or ""
	if src:sub(1, 1) ~= "@" and src:find("i3%.") then return "i3" end
	if src:find("i3_mineleo", 1, true) then return "i3_mineleo" end
end

minetest.register_on_player_receive_fields(function(player, formname, fields)
	local name = player:get_player_name()
	if formname == "" then
		-- Mexeu no inventario do I3: nenhuma pagina antiga aberta.
		ui_mode[name] = nil
		return false
	end
	if formname ~= FORM then
		-- Fechou outra janela que um botao antigo abriu.
		if fields.quit then ui_mode[name] = nil end
		return false
	end
	if fields.quit or fields.i3m_fechar then
		ui_mode[name] = nil
		return true
	end
	ui_mode[name] = true
	-- Entrega os campos aos mods como se fosse o inventario antigo (menos o
	-- I3 e este mod).
	for _, f in ipairs(minetest.registered_on_player_receive_fields) do
		local mod = origin_mod(f)
		if mod ~= "i3" and mod ~= "i3_mineleo" then
			local ok, ret = pcall(f, player, "", fields)
			if not ok then
				minetest.log("error", "[i3_mineleo] ponte (" .. tostring(mod) .. "): " .. tostring(ret))
			elseif ret then
				break
			end
		end
	end
	return true
end)

minetest.register_on_leaveplayer(function(player)
	local name = player:get_player_name()
	ui_mode[name], shown[name] = nil, nil
end)

minetest.register_on_mods_loaded(function()
	-- Roda depois do I3 (que deixou ui.set_inventory_formspec sem efeito):
	-- so mostra a pagina antiga quando o jogador pediu uma pela aba Mais.
	function ui.set_inventory_formspec(player, page)
		if not player or not player.get_player_name then return end
		if ui_mode[player:get_player_name()] then
			open_ui_page(player, page)
		end
	end

	-- A barra rapida agora e a do I3 (9 espacos).
	if minetest.global_exists("catalogo") then
		catalogo.apply_hotbar = function() end
	end

	-- Itens escondidos pelo catalogo/roupas_mineleo (admin, ingredientes,
	-- roupas de duas cores) tambem ficam fora da lista do I3.
	local kept, removed = {}, 0
	for _, item in ipairs(i3.init_items) do
		local def = minetest.registered_items[item]
		if def and (def.groups or {}).not_in_creative_inventory ~= 1 then
			kept[#kept + 1] = item
		else
			removed = removed + 1
		end
	end
	for i = #i3.init_items, 1, -1 do i3.init_items[i] = nil end
	for i, item in ipairs(kept) do i3.init_items[i] = item end
	minetest.log("action", ("[i3_mineleo] I3 ativo: %d itens na lista, %d escondidos"):format(#kept, removed))
end)

---------------------------------------------------------------------------
-- Abas
---------------------------------------------------------------------------

dofile(MP .. "/layout.lua")
dofile(MP .. "/painel.lua")
dofile(MP .. "/inventario.lua")
dofile(MP .. "/aparencia.lua")
dofile(MP .. "/capa.lua")
dofile(MP .. "/corpo.lua")
dofile(MP .. "/escudo.lua")
dofile(MP .. "/montarias.lua")
dofile(MP .. "/pets.lua")
dofile(MP .. "/animacoes.lua")
dofile(MP .. "/mais.lua")
dofile(MP .. "/editor.lua")
