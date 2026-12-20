-- Lojas dos moradores: mercador, ferreiro, padeiro, pescador e cozinheiro
-- vendem coisas por moedas. Itens especiais (que nao existem no criativo):
-- fogos de artificio, luneta e mapa do tesouro.

local M = mundo_vivo.dados.aventura.mercador or {}
local sortear, preencher = mundo_vivo.sortear, mundo_vivo.preencher

----------------------------------------------------------------------
-- Itens especiais
----------------------------------------------------------------------
minetest.register_craftitem("mundo_vivo:fogos", {
	description = "Fogos de Artifício\nClique para soltar!",
	inventory_image = "mundo_vivo_fogos.png",
	groups = { not_in_creative_inventory = 1 },
	on_use = function(itemstack, user)
		if not user or not user:is_player() then
			return
		end
		local p = user:get_pos()
		for i = 0, 3 do
			minetest.after(i * 0.6, function()
				cerebro.fogos({ x = p.x, y = p.y - 6, z = p.z })
			end)
		end
		minetest.sound_play("default_place_node_hard", { pos = p, gain = 1.0, max_hear_distance = 32 }, true)
		itemstack:take_item(1)
		return itemstack
	end,
})

local zoom = {}
minetest.register_craftitem("mundo_vivo:luneta", {
	description = "Luneta de Pirata\nClique para olhar longe (de novo para voltar)",
	inventory_image = "mundo_vivo_luneta.png",
	stack_max = 1,
	groups = { not_in_creative_inventory = 1 },
	on_use = function(itemstack, user)
		if not user or not user:is_player() then
			return
		end
		local j = user:get_player_name()
		zoom[j] = not zoom[j]
		user:set_fov(zoom[j] and 15 or 0, false, 0.3)
		return itemstack
	end,
})

-- Larga a luneta: a visao volta ao normal.
local t = 0
minetest.register_globalstep(function(dtime)
	t = t + dtime
	if t < 0.5 then return end
	t = 0
	for _, p in ipairs(minetest.get_connected_players()) do
		local j = p:get_player_name()
		if zoom[j] and p:get_wielded_item():get_name() ~= "mundo_vivo:luneta" then
			zoom[j] = nil
			p:set_fov(0, false, 0.3)
		end
	end
end)

----------------------------------------------------------------------
-- Catalogos (so entram itens que existem no servidor)
----------------------------------------------------------------------
local CATALOGOS = {
	mercador = {
		{ "mundo_vivo:mapa_tesouro", 12 }, { "mundo_vivo:fogos 5", 8 }, { "mundo_vivo:luneta", 20 },
		{ "garrafa_tesouro:garrafa", 15 }, { "pescaria:peixe_lendario", 40 },
		{ "plutoniumships:engine_mese", 25 }, { "plutoniumships:barre", 20 },
		{ "default:diamondblock", 30 }, { "default:meselamp 8", 10 },
	},
	ferreiro = {
		{ "default:pick_diamond", 10 }, { "default:sword_diamond", 10 }, { "default:axe_diamond", 10 },
		{ "default:steelblock 2", 8 }, { "default:goldblock", 12 }, { "mundo_vivo:luneta", 20 },
	},
	padeiro = {
		{ "farming:bread 5", 3 }, { "default:apple 10", 2 }, { "default:blueberries 10", 2 },
		{ "mundo_vivo:fogos 3", 6 },
	},
	cozinheiro = {
		{ "farming:bread 5", 3 }, { "default:apple 10", 2 }, { "mobs:meat 4", 4 },
		{ "default:blueberries 10", 2 },
	},
	pescador = {
		{ "pescaria:peixinho 5", 4 }, { "pescaria:peixe_colorido 3", 6 },
		{ "pescaria:peixe_dourado", 12 }, { "pescaria:peixe_lendario", 40 },
		{ "boats:boat", 6 }, { "mundo_vivo:mapa_tesouro", 12 },
	},
}

local function catalogo(prof)
	local r = {}
	for _, x in ipairs(CATALOGOS[prof] or {}) do
		if mundo_vivo.existe(x[1]) then
			r[#r + 1] = x
		end
	end
	return r
end

local abertas = {}  -- jogador -> { prof, nome, msg }

local function tela(j)
	local a = abertas[j]
	local itens = catalogo(a.prof)
	local fs = {
		"formspec_version[4]size[13,10]",
		"label[0.5,0.6;", minetest.formspec_escape(("Loja de %s — você tem %d moedas")
			:format(a.nome, mundo_vivo.moedas(j))), "]",
		"box[0.4,1;12.2,1.6;#00000066]",
		"textarea[0.6,1.1;11.8,1.4;;;", minetest.formspec_escape(a.msg or ""), "]",
	}
	for i, x in ipairs(itens) do
		local col = (i - 1) % 3
		local lin = math.floor((i - 1) / 3)
		local px, py = 0.5 + col * 4.1, 3 + lin * 2.2
		local st = ItemStack(x[1])
		local desc = ((minetest.registered_items[st:get_name()] or {}).description or st:get_name())
			:match("^[^\n]*")
		fs[#fs + 1] = ("item_image_button[%.2f,%.2f;1.4,1.4;%s;comprar%d;]"):format(px, py, x[1], i)
		fs[#fs + 1] = ("label[%.2f,%.2f;%s]"):format(px + 1.5, py + 0.35,
			minetest.formspec_escape(desc:sub(1, 22)))
		fs[#fs + 1] = ("label[%.2f,%.2f;%s]"):format(px + 1.5, py + 0.95,
			minetest.formspec_escape(("%dx  —  %d moedas"):format(st:get_count(), x[2])))
	end
	fs[#fs + 1] = "button_exit[5,9;3,0.8;sair;Tchau!]"
	minetest.show_formspec(j, "mundo_vivo:loja", table.concat(fs))
end

function mundo_vivo.abrir_loja(j, prof, nome)
	abertas[j] = { prof = prof, nome = nome,
		msg = preencher(sortear(M.saudacao) or "Bem-vindo à minha loja, {jogador}!", { jogador = j, nome = nome }) }
	tela(j)
end

minetest.register_on_player_receive_fields(function(player, formname, fields)
	if formname ~= "mundo_vivo:loja" then
		return false
	end
	local j = player:get_player_name()
	local a = abertas[j]
	if not a or fields.quit then
		abertas[j] = nil
		return true
	end
	local itens = catalogo(a.prof)
	for i, x in ipairs(itens) do
		if fields["comprar" .. i] then
			local st = ItemStack(x[1])
			local desc = ((minetest.registered_items[st:get_name()] or {}).description or st:get_name())
				:match("^[^\n]*")
			if mundo_vivo.gastar(j, x[2]) then
				if st:get_name() == "mundo_vivo:mapa_tesouro" then
					mundo_vivo.dar_mapa(j, player:get_pos(), true)
				else
					cerebro.dar_itens(player, { x[1] })
				end
				a.msg = preencher(sortear(M.comprou) or "Ótima compra!",
					{ jogador = j, item = desc, preco = x[2], moedas = mundo_vivo.moedas(j) })
			else
				a.msg = preencher(sortear(M.sem_dinheiro) or "Faltam moedas! Faça missões e responda o professor.",
					{ jogador = j, item = desc, preco = x[2], moedas = mundo_vivo.moedas(j) })
			end
			tela(j)
			return true
		end
	end
	return true
end)

cerebro.registrar_botao({
	campo = "loja", rotulo = "Ver a loja",
	mostrar = function(ent) return CATALOGOS[ent.cerebro.prof] ~= nil end,
	acao = function(ent, j)
		mundo_vivo.abrir_loja(j, ent.cerebro.prof, ent.cerebro.nome)
		return nil
	end,
})

cerebro.registrar_intencao("loja", {
	{ "loja", 5 }, { "comprar", 4 }, { "vender", 3 }, { "quanto custa", 5 }, { "moedas", 3 },
	{ "o que voce vende", 5 },
}, function(ent, j)
	if CATALOGOS[ent.cerebro.prof] then
		mundo_vivo.abrir_loja(j, ent.cerebro.prof, ent.cerebro.nome)
		return "Venha ver minhas mercadorias!"
	end
	return "Eu não vendo nada, mas o mercador, o ferreiro, o padeiro e o pescador têm lojas!"
end)
