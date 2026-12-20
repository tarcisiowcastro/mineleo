-- Moedas da vila e placar da familia.
-- As moedas ficam guardadas no servidor (nao sao item), assim o modo
-- criativo nao cria moedas do nada. Aparecem no canto da tela.

local S = mundo_vivo.storage
local huds = {}

function mundo_vivo.moedas(j)
	return S:get_int("moedas:" .. j)
end

local function texto_hud(j)
	return tostring(mundo_vivo.moedas(j)) .. " moedas"
end

local function atualizar_hud(j)
	local player = minetest.get_player_by_name(j)
	local h = huds[j]
	if player and h then
		player:hud_change(h, "text", texto_hud(j))
	end
end

minetest.register_on_joinplayer(function(player)
	local j = player:get_player_name()
	player:hud_add({
		type = "image",
		position = { x = 1, y = 0 }, offset = { x = -150, y = 72 },
		text = "mundo_vivo_moeda.png", scale = { x = 2, y = 2 },
		alignment = { x = 0, y = 0 },
	})
	huds[j] = player:hud_add({
		type = "text",
		position = { x = 1, y = 0 }, offset = { x = -128, y = 72 },
		text = texto_hud(j), number = 0xFFD54A,
		alignment = { x = 1, y = 0 },
	})
end)

minetest.register_on_leaveplayer(function(player)
	huds[player:get_player_name()] = nil
end)

function mundo_vivo.dar_moedas(j, n, motivo)
	if n == 0 then
		return
	end
	local v = math.max(0, mundo_vivo.moedas(j) + n)
	S:set_int("moedas:" .. j, v)
	if n > 0 then
		S:set_int("ganhas:" .. j, S:get_int("ganhas:" .. j) + n)
		minetest.chat_send_player(j, minetest.colorize("#FFD54A",
			("+%d moedas%s (agora: %d)"):format(n, motivo and (" — " .. motivo) or "", v)))
	end
	atualizar_hud(j)
end

function mundo_vivo.gastar(j, n)
	if mundo_vivo.moedas(j) < n then
		return false
	end
	S:set_int("moedas:" .. j, mundo_vivo.moedas(j) - n)
	atualizar_hud(j)
	return true
end

-- Contadores do placar
function mundo_vivo.contar(j, chave, n)
	local k = "st:" .. chave .. ":" .. j
	S:set_int(k, S:get_int(k) + (n or 1))
	S:set_string("conhecido:" .. j, "1")
end

local function stat(j, chave)
	return S:get_int("st:" .. chave .. ":" .. j)
end

-- Missao de morador cumprida tambem da moedas.
table.insert(cerebro.ganchos.missao_concluida, function(_, j)
	local n = math.random(6, 12)
	mundo_vivo.dar_moedas(j, n, "missão cumprida")
	mundo_vivo.contar(j, "missoes")
	return nil
end)

----------------------------------------------------------------------
-- /placar
----------------------------------------------------------------------
local function jogadores_conhecidos()
	local r = {}
	for k in pairs(S:to_table().fields) do
		local j = k:match("^conhecido:(.+)$") or k:match("^moedas:(.+)$")
		if j then r[j] = true end
	end
	for _, p in ipairs(minetest.get_connected_players()) do
		r[p:get_player_name()] = true
	end
	local l = {}
	for j in pairs(r) do l[#l + 1] = j end
	table.sort(l, function(a, b) return S:get_int("ganhas:" .. a) > S:get_int("ganhas:" .. b) end)
	return l
end

function mundo_vivo.formspec_placar()
	local linhas = { "#FFD54A,Jogador,Moedas,Ganhas,Missões,Tesouros,Perguntas certas,Estrelas,Nível do quiz" }
	for _, j in ipairs(jogadores_conhecidos()) do
		local campos = {
			"#FFFFFF", j, mundo_vivo.moedas(j), S:get_int("ganhas:" .. j),
			stat(j, "missoes"), stat(j, "tesouros"), stat(j, "quiz"), stat(j, "estrelas"),
			S:get_int("quiz_nivel:" .. j) > 0 and S:get_int("quiz_nivel:" .. j) or 1,
		}
		for i, c in ipairs(campos) do
			campos[i] = minetest.formspec_escape(tostring(c))
		end
		linhas[#linhas + 1] = table.concat(campos, ",")
	end
	return "formspec_version[4]size[15,9]" ..
		"label[0.5,0.6;PLACAR DA FAMÍLIA]" ..
		"tablecolumns[color;text;text,align=center;text,align=center;text,align=center;" ..
		"text,align=center;text,align=center;text,align=center;text,align=center]" ..
		"table[0.5,1;14,6.8;placar;" .. table.concat(linhas, ",") .. ";1]" ..
		"button_exit[6,8;3,0.8;ok;Fechar]"
end

minetest.register_chatcommand("placar", {
	description = "Mostra o placar da família (moedas, missões, tesouros...)",
	func = function(name)
		minetest.show_formspec(name, "mundo_vivo:placar", mundo_vivo.formspec_placar())
		return true
	end,
})

minetest.register_chatcommand("moedas", {
	description = "Quantas moedas você tem",
	func = function(name)
		return true, ("Você tem %d moedas. Ganhe mais com missões, perguntas do professor, " ..
			"tesouros e estrelas cadentes! (/placar)"):format(mundo_vivo.moedas(name))
	end,
})

-- Admin da moedas: /dar_moedas nome quantidade
minetest.register_chatcommand("dar_moedas", {
	params = "<jogador> <quantidade>",
	privs = { server = true },
	func = function(_, param)
		local j, n = param:match("^(%S+)%s+(-?%d+)$")
		if not j then
			return false, "Use: /dar_moedas nome 10"
		end
		mundo_vivo.dar_moedas(j, tonumber(n), "presente do admin")
		return true, "Feito."
	end,
})
