-- Painel do servidor MineLeo: o "faz tudo" do admin. Abre pelo botao na
-- barra do inventario (unified_inventory), por /painel ou pelo atalho
-- (padrao: segurar Agachar + E).
--
-- * Abas de acao (Construcao, Agua, Casas e bichos, Itens...): cada botao
--   chama o comando de chat correspondente, com os mesmos privilegios.
-- * Abas de configuracao: mudam minetest.settings na hora (os mods proprios
--   leem as configuracoes mineleo.* a cada uso) e gravam em
--   world/painel.conf. O entrypoint.sh junta esse arquivo ao minetest.conf
--   ao iniciar, entao vale tambem depois de reiniciar, sem deploy.
--   Itens marcados com * so valem depois de "Reiniciar servidor".
-- * Avancado: todas as configuracoes de todos os mods (settingtypes.txt) e
--   qualquer chave livre.
-- Mudar configuracao exige o privilegio server.

local FORMNAME = "painel_mineleo:main"
local esc = minetest.formspec_escape
local settings = minetest.settings

local W, H = 20.5, 12.6          -- tamanho da janela
local MENU_W = 4.0               -- menu da esquerda
local CX = MENU_W + 0.5          -- inicio do conteudo
local CW = W - CX - 0.3          -- largura do conteudo
local CONTENT_H = 11.0           -- altura util do conteudo

---------------------------------------------------------------------------
-- Configuracoes: na hora + world/painel.conf
---------------------------------------------------------------------------

local conf_path = minetest.get_worldpath() .. "/painel.conf"
local conf = Settings(conf_path)

-- Chaves que o painel nunca mexe (identidade/seguranca do servidor).
local DENY = { "^name$", "^port$", "^bind_address$", "^map%-dir$", "^secure%.", "^ipv6",
	"^remote_port$", "^debug_log", "^world$", "^gameid$", "^backend$" }

local function key_ok(key)
	if type(key) ~= "string" or not key:match("^[%w%._%-]+$") or #key > 100 then return false end
	for _, p in ipairs(DENY) do
		if key:find(p) then return false end
	end
	return true
end

local function cfg_get(key, default)
	local v = settings:get(key)
	if v == nil then return default end
	return v
end

local function cfg_bool(key, default)
	local v = settings:get_bool(key)
	if v == nil then return default end
	return v
end

local function cfg_set(key, value)
	if not key_ok(key) then return false, "Configuração protegida: " .. tostring(key) end
	value = tostring(value):gsub("[\r\n]", " ")
	settings:set(key, value)
	conf:set(key, value)
	if not conf:write() then
		return false, "Mudou agora, mas não consegui gravar world/painel.conf."
	end
	minetest.log("action", ("[painel] %s = %s"):format(key, value))
	return true
end

local function can_config(name)
	return minetest.check_player_privs(name, { server = true })
end

painel_mineleo = { cfg_set = cfg_set, cfg_get = cfg_get }

---------------------------------------------------------------------------
-- Estado por jogador
---------------------------------------------------------------------------

local ALCANCES = { "1", "2", "3", "4", "5", "6", "7", "8", "padrao" }
local ALCANCE_LABELS = { "1", "2", "3", "4", "5", "6", "7", "8", "Padrão (rio 2, mar 8)" }
local TIPOS = { "todas", "rio", "mar" }
local TIPO_LABELS = { "Todas as águas", "Só rio", "Mar e planetas" }
local AREA_LABELS = { "Seleção do WorldEdit", "Raio em volta de mim" }
local L_TIPOS = { "mar", "rio", "todas" }
local L_TIPO_LABELS = { "Mar e planetas", "Só rio", "Todas as águas" }

local ITENS = {
	{ "pescaria:vara", "Vara de pesca" },
	{ "garrafa_tesouro:manipulador", "Manipulador" },
	{ "garrafa_tesouro:garrafa", "Garrafa do tesouro" },
	{ "piso_escorregadio:piso", "Piso escorregadio" },
}

local state = {}

local function get_state(name)
	local s = state[name]
	if not s then
		local _, esc_alt, esc_larg = nil, 3, 3
		if minetest.global_exists("escavacao") then
			_, esc_alt, esc_larg = escavacao.get(name)
		end
		s = {
			name = name, tab = 1, status = "",
			esc_altura = tostring(esc_alt), esc_largura = tostring(esc_larg),
			qtd = "10", altura = "2", largura = "1", ap_raio = "15", ap_altura = "", ap_aterro = "",
			alcance = 8, tipo = 1, area = 2, raio = "16",
			l_tipo = 1, l_area = 2, l_raio = "64", ymin = "", ymax = "", nivel = "",
			item_qtd = "1",
			adv_busca = "", adv_sel = nil, adv_key = "", adv_val = "",
			restart_msg = "O servidor vai reiniciar. Entre de novo em 1 minuto!",
		}
		state[name] = s
	end
	return s
end

minetest.register_on_leaveplayer(function(player)
	state[player:get_player_name()] = nil
end)

---------------------------------------------------------------------------
-- Pecas de formspec
---------------------------------------------------------------------------

local function run(name, cmd, param)
	local def = minetest.registered_chatcommands[cmd]
	if not def then
		return false, "Recurso indisponível (/" .. cmd .. " não está carregado)."
	end
	local ok, missing = minetest.check_player_privs(name, def.privs or {})
	if not ok then
		return false, "Falta o privilégio: " .. table.concat(missing, ", ")
	end
	local success, msg = def.func(name, param or "")
	if msg == nil or msg == "" then
		msg = success == false and "Não foi possível executar." or "Feito."
	end
	return success ~= false, msg
end

local function button(x, y, w, id, label)
	return ("button[%s,%s;%s,0.8;%s;%s]"):format(x, y, w, id, esc(label))
end

local function field(x, y, w, id, label, value)
	return ("field[%s,%s;%s,0.8;%s;%s;%s]field_close_on_enter[%s;false]")
		:format(x, y, w, id, esc(label), esc(value), id)
end

local function dropdown(x, y, w, id, labels, index)
	local items = {}
	for i, l in ipairs(labels) do items[i] = esc(l) end
	return ("dropdown[%s,%s;%s,0.8;%s;%s;%d;true]"):format(x, y, w, id, table.concat(items, ","), index)
end

-- Corta sem quebrar letra acentuada (UTF-8).
local function cut(text, n)
	text = tostring(text or "")
	if #text <= n then return text end
	return (text:sub(1, n):gsub("[\192-\255][\128-\191]*$", ""))
end

local function label(x, y, text)
	return ("label[%s,%s;%s]"):format(x, y, esc(text))
end

local function section(x, y, text)
	return ("style_type[label;font=bold]label[%s,%s;%s]style_type[label;font=normal]"):format(x, y, esc(text))
end

---------------------------------------------------------------------------
-- Linhas de configuracao (desenhadas e salvas automaticamente)
--   { t = "bool"|"num"|"text"|"enum"|"sec"|"note", key, label, def,
--     min, max, values, labels, r = precisa reiniciar, after = funcao }
---------------------------------------------------------------------------

local function after_inventory()
	if minetest.global_exists("catalogo") and catalogo.apply_all then catalogo.apply_all() end
end

local function row_value(row)
	if row.t == "bool" then return cfg_bool(row.key, row.def) end
	return cfg_get(row.key, row.def ~= nil and tostring(row.def) or "")
end

local ROW_H = { bool = 0.6, num = 1.25, text = 1.25, enum = 1.25, sec = 0.75, note = 0.5 }

-- Desenha as linhas em colunas de largura colw, a partir de (x0, y0).
local function draw_rows(rows, x0, y0, colw, max_y)
	local out = {}
	local x, y = x0, y0
	for i, row in ipairs(rows) do
		local h = ROW_H[row.t] or 0.6
		if y + h > max_y and y > y0 then
			x, y = x + colw + 0.3, y0
		end
		local lbl = row.label .. (row.r and " *" or "")
		local id = "cfg_" .. i
		if row.t == "sec" then
			out[#out + 1] = section(x, y + 0.35, row.label)
		elseif row.t == "note" then
			out[#out + 1] = label(x, y + 0.25, row.label)
		elseif row.t == "bool" then
			out[#out + 1] = ("checkbox[%s,%s;%s;%s;%s]"):format(x, y + 0.3, id, esc(lbl),
				tostring(row_value(row)))
		elseif row.t == "num" or row.t == "text" then
			local w = row.t == "text" and colw or math.min(colw - 1.7, 3.2)
			out[#out + 1] = ("field[%s,%s;%s,0.75;%s;%s;%s]"):format(x, y + 0.45, w, id, esc(lbl),
				esc(row_value(row)))
			if row.t == "num" and (row.min or row.max) then
				out[#out + 1] = label(x + w + 0.15, y + 0.85,
					("(%s a %s)"):format(tostring(row.min or "..."), tostring(row.max or "...")))
			end
		elseif row.t == "enum" then
			local cur, idx = row_value(row), 1
			for vi, v in ipairs(row.values) do
				if v == cur then idx = vi end
			end
			out[#out + 1] = label(x, y + 0.25, lbl)
			out[#out + 1] = dropdown(x, y + 0.45, math.min(colw, 5.5), id, row.labels or row.values, idx)
		end
		y = y + h
	end
	return table.concat(out)
end

-- Le os campos enviados e grava o que mudou. Devolve a mensagem.
local function save_rows(name, rows, fields)
	local changed, errors, restart, afters = {}, {}, false, {}
	for i, row in ipairs(rows) do
		local id = "cfg_" .. i
		local v = fields[id]
		local new
		if v ~= nil then
			if row.t == "bool" then
				new = (v == "true") and "true" or "false"
			elseif row.t == "num" then
				local n = tonumber((v:gsub(",", ".")))
				if n then
					if row.min then n = math.max(row.min, n) end
					if row.max then n = math.min(row.max, n) end
					if row.int then n = math.floor(n + 0.5) end
					new = tostring(n)
				elseif v ~= "" then
					errors[#errors + 1] = row.label .. ": número inválido"
				end
			elseif row.t == "text" then
				new = v
			elseif row.t == "enum" then
				local idx = tonumber(v)
				new = idx and row.values[idx]
			end
		end
		if new ~= nil then
			local old = row.t == "bool" and tostring(cfg_bool(row.key, row.def)) or row_value(row)
			if new ~= tostring(old) then
				local ok, err = cfg_set(row.key, new)
				if ok then
					changed[#changed + 1] = row.label
					if row.r then restart = true end
					if row.after then afters[row.after] = true end
				else
					errors[#errors + 1] = err
				end
			end
		end
	end
	for fn in pairs(afters) do pcall(fn) end
	if #errors > 0 then return false, table.concat(errors, "; ") end
	if #changed == 0 then return nil end
	return true, "Salvo: " .. table.concat(changed, ", ") ..
		(restart and ". Itens com * valem depois de reiniciar o servidor (aba Servidor)." or ".")
end

---------------------------------------------------------------------------
-- Atalhos (gestos): o servidor so ve as teclas de movimento, nao F1..F12.
---------------------------------------------------------------------------

local GESTOS = { "nenhum", "sneak+aux1", "sneak+jump", "aux1+jump", "sneak+zoom", "aux1+zoom",
	"jump+zoom", "sneak+place", "sneak+dig" }
local GESTO_LABELS = { "Nenhum", "Agachar + E (aux1)", "Agachar + Pular", "E (aux1) + Pular",
	"Agachar + Z (zoom)", "E (aux1) + Z (zoom)", "Pular + Z (zoom)",
	"Agachar + botão direito", "Agachar + cavar (botão esquerdo)" }

-- Acoes que um atalho pode disparar: { id, rotulo, funcao(nome) }
local show -- definida mais abaixo
local ACOES = {
	{ "painel", "Abrir o painel", function(n) show(n) return true end },
	{ "itens_admin", "Escrituras e ovos (admin)", function(n) return run(n, "itens_admin", "") end },
	{ "casas", "Catálogo de casas", function(n) return run(n, "casas", "") end },
	{ "bichos", "Invocar animais", function(n) return run(n, "bichos", "") end },
	{ "monstros", "Invocar monstros", function(n) return run(n, "monstros", "") end },
	{ "turbo", "Turbo liga/desliga", function(n) return run(n, "turbo", "") end },
	{ "dia_on", "Ligar dia fixo", function(n) return run(n, "dia_fixo", "on") end },
	{ "dia_off", "Desligar dia fixo", function(n) return run(n, "dia_fixo", "off") end },
	{ "desfazer", "Desfazer última ação", function(n) return run(n, "desfazer", "") end },
	{ "aplainar", "Aplainar aqui (raio 15)", function(n) return run(n, "aplainar", "15") end },
	{ "escavacao", "Escavação liga/desliga", function(n) return run(n, "escavacao", "") end },
	{ "pescar", "Pescar", function(n) return run(n, "pescar", "") end },
	{ "agua_info", "Ver água para onde olho", function(n) return run(n, "agua_info", "") end },
	{ "curar", "Encher a vida", function(n)
		local p = minetest.get_player_by_name(n)
		if p then p:set_hp(p:get_properties().hp_max or 20) end
		return true, "Vida cheia."
	end },
}
local ACAO_IDS, ACAO_LABELS, ACAO_BY_ID = { "" }, { "Nada" }, {}
for _, a in ipairs(ACOES) do
	ACAO_IDS[#ACAO_IDS + 1] = a[1]
	ACAO_LABELS[#ACAO_LABELS + 1] = a[2]
	ACAO_BY_ID[a[1]] = a
end
local N_ATALHOS = 4

local function gesture_active(ctrl, g)
	if not g or g == "" or g == "nenhum" then return false end
	for k in g:gmatch("[^+]+") do
		if not ctrl[k] then return false end
	end
	return true
end

---------------------------------------------------------------------------
-- Abas
---------------------------------------------------------------------------

local TABS = {}
local function tab(def) TABS[#TABS + 1] = def; return def end

-- Construcao ---------------------------------------------------------------
-- Coluna da direita: modo de escavacao (mod escavacao)
local function escavacao_box(s, x)
	if not minetest.global_exists("escavacao") then return "" end
	local on, alt, larg = escavacao.get(s.name)
	return table.concat({
		("box[%s,0.75;3.8,5.0;#00000040]"):format(x - 0.1),
		section(x, 1.05, "Modo de escavação"),
		field(x, 1.85, 1.7, "esc_altura", "Altura", s.esc_altura),
		field(x + 1.9, 1.85, 1.7, "esc_largura", "Largura", s.esc_largura),
		on and "style[b_esc_ligar;bgcolor=#3d8b4f;textcolor=#ffffff]" or "",
		button(x, 2.85, 3.6, "b_esc_ligar", on and "Aplicar tamanho" or "Ligar"),
		button(x, 3.75, 3.6, "b_esc_desligar", "Desligar"),
		label(x, 4.9, on and ("Ligada: %d x %d"):format(alt, larg) or "Desligada"),
		label(x, 5.35, "De 1 a 9 cada."),
	})
end

tab({
	title = "Construção",
	custom_h = 7.4,
	custom = function(s)
		return table.concat({
			label(0, 0.3, "Tudo é feito na direção em que você está olhando, a partir do bloco à sua frente."),
			field(0, 1.1, 3.6, "qtd", "Quantidade (1 a 200)", s.qtd),
			field(4.0, 1.1, 3.6, "altura", "Altura do túnel (1 a 5)", s.altura),
			field(8.0, 1.1, 3.6, "largura", "Largura da ladeira (1 a 9)", s.largura),
			button(0, 2.2, 3.6, "b_trilho", "Trilhos"),
			button(4.0, 2.2, 3.6, "b_cavar", "Cavar túnel"),
			button(8.0, 2.2, 3.6, "b_ladeira", "Ladeira (bloco da mão)"),
			button(0, 3.1, 3.6, "b_replicar", "Replicar bloco da mão"),
			button(4.0, 3.1, 3.6, "b_desfazer", "Desfazer última ação"),
			section(0, 4.3, "Aplainar"),
			field(0, 4.9, 2.6, "ap_raio", "Raio", s.ap_raio),
			field(2.8, 4.9, 2.6, "ap_altura", "Altura (vazio = padrão)", s.ap_altura),
			field(5.6, 4.9, 2.6, "ap_aterro", "Aterro (vazio = padrão)", s.ap_aterro),
			button(8.4, 4.9, 3.2, "b_aplainar", "Aplainar aqui"),
			label(0, 6.1, "Aplainar: deixa plano em volta de você, na altura do chão em que pisa; não mexe"),
			label(0, 6.5, "em construções. Desfazer volta a última ação (até 20)."),
			escavacao_box(s, 12.0),
		})
	end,
	rows = {
		{ t = "sec", label = "Limites (admin)" },
		{ t = "num", key = "mineleo.aplainar_raio_max", label = "Raio máximo do aplainar", def = 40, min = 1, max = 100, int = true },
		{ t = "num", key = "mineleo.aplainar_altura_max", label = "Altura máxima limpa", def = 80, min = 1, max = 200, int = true },
		{ t = "num", key = "mineleo.aplainar_aterro", label = "Aterro padrão (blocos para baixo)", def = 24, min = 0, max = 64, int = true },
	},
})

-- Agua ---------------------------------------------------------------------
tab({
	title = "Água",
	custom_h = 8.2,
	custom = function(s)
		return table.concat({
			section(0, 0.3, "Alcance do escoamento da água"),
			label(6.5, 0.3, "(fora das áreas alteradas: rio 2, mar 8)"),
			label(0, 0.9, "Alcance"),
			dropdown(0, 1.1, 3.2, "alcance", ALCANCE_LABELS, s.alcance),
			label(3.5, 0.9, "Tipo de água"),
			dropdown(3.5, 1.1, 2.6, "tipo", TIPO_LABELS, s.tipo),
			label(6.4, 0.9, "Área"),
			dropdown(6.4, 1.1, 3.6, "area", AREA_LABELS, s.area),
			field(10.3, 1.1, 2.4, "raio", "Raio", s.raio),
			button(0, 2.2, 4.2, "b_alcance", "Aplicar alcance"),
			button(4.5, 2.2, 4.2, "b_agua_info", "Ver água para onde olho"),
			section(0, 3.4, "Remover água"),
			label(0, 4.0, "Tipo de água"),
			dropdown(0, 4.2, 2.6, "l_tipo", L_TIPO_LABELS, s.l_tipo),
			label(2.9, 4.0, "Área"),
			dropdown(2.9, 4.2, 3.6, "l_area", AREA_LABELS, s.l_area),
			field(6.8, 4.2, 1.8, "l_raio", "Raio", s.l_raio),
			field(8.9, 4.2, 1.8, "ymin", "Altura mín.", s.ymin),
			field(11.0, 4.2, 1.8, "ymax", "Altura máx.", s.ymax),
			field(0, 5.5, 2.6, "nivel", "Nível do mar", s.nivel),
			button(2.9, 5.5, 2.6, "b_detectar_nivel", "Detectar nível"),
			button(5.7, 5.5, 2.4, "b_limpar_contar", "Só contar"),
			button(8.3, 5.5, 2.4, "b_limpar_remover", "Remover"),
			button(10.9, 5.5, 1.9, "b_limpar_parar", "Parar"),
			label(0, 6.7, "Em branco = automático. Na Terra usa o nível do mar do mundo; num planeta,"),
			label(0, 7.1, "fique sobre o oceano e clique em Detectar nível. Mar nunca é removido abaixo"),
			label(0, 7.5, "do nível. Rio remove rios inteiros, inclusive naturais. Faça backup antes."),
		})
	end,
	rows = {
		{ t = "bool", key = "mineleo.mar_enche_tuneis", label = "Mar enche túneis e buracos perto dele", def = true },
	},
})

-- Correnteza (mod correnteza) ------------------------------------------------
tab({
	title = "Correnteza",
	custom_h = 2.4,
	custom = function()
		return table.concat({
			label(0, 0.3, "Toda água corre e leva o que boia: itens soltos, barcos e quem está nadando."),
			label(0, 0.7, "Água escorrendo e cachoeiras puxam forte; rios correm pelo comprimento; mar e"),
			label(0, 1.1, "lagos têm deriva lenta. Bolhinhas na superfície mostram para onde a água vai."),
			button(0, 1.5, 4.6, "b_correnteza", "Ver a correnteza aqui"),
		})
	end,
	rows = {
		{ t = "bool", key = "mineleo.correnteza", label = "Água corre e leva o que boia", def = true },
		{ t = "num", key = "mineleo.correnteza_rio", label = "Velocidade dos rios (blocos/s)", def = 1.2, min = 0, max = 10 },
		{ t = "num", key = "mineleo.correnteza_mar", label = "Deriva do mar e dos lagos (blocos/s)", def = 0.4, min = 0, max = 10 },
		{ t = "num", key = "mineleo.correnteza_queda", label = "Água escorrendo e cachoeira (blocos/s)", def = 2, min = 0, max = 10 },
		{ t = "num", key = "mineleo.correnteza_jogadores", label = "Força em quem nada (0 = não empurra)", def = 1, min = 0, max = 5 },
		{ t = "bool", key = "mineleo.correnteza_espuma", label = "Bolhinhas mostram a correnteza", def = true },
		{ t = "bool", key = "mineleo.itens_boiam", label = "Itens soltos boiam", def = true },
		{ t = "bool", key = "mineleo.itens_pesados_afundam", label = "Pedra, terra, minério e metal afundam", def = true },
	},
})

-- Mundo --------------------------------------------------------------------
tab({
	title = "Mundo",
	custom_h = 2.6,
	custom = function()
		return table.concat({
			section(0, 0.3, "Dia fixo"),
			button(0, 0.7, 3.0, "b_dia_on", "Ligar"),
			button(3.2, 0.7, 3.0, "b_dia_off", "Desligar"),
			button(6.4, 0.7, 3.0, "b_dia_estado", "Ver estado"),
			button(0, 1.7, 3.0, "b_povoar", "Povoar vilas vazias"),
			button(3.2, 1.7, 3.0, "b_limpar_lava", "Limpar lava perto"),
			button(6.4, 1.7, 5.0, "b_purge", "WorldEdit: apagar tudo na seleção"),
		})
	end,
	rows = {
		{ t = "num", key = "mineleo.dia_fixo_hora", label = "Hora do dia fixo (12 = meio-dia)", def = 12, min = 0, max = 24 },
		{ t = "num", key = "time_speed", label = "Velocidade do tempo (72 = normal)", def = 72, min = 0, max = 1000 },
		{ t = "bool", key = "mineleo.sem_lava", label = "Tirar lava do mapa novo", def = true },
		{ t = "num", key = "mineleo.arvores_manter", label = "Árvores mantidas no mapa novo (%)", def = 40, min = 0, max = 100, int = true },
		{ t = "num", key = "mineleo.vilas_intervalo", label = "Povoar vilas a cada (min, 0 = manual)", def = 5, min = 0, max = 600 },
		{ t = "bool", key = "terreno_plano.ativo", label = "Terreno novo mais plano", def = true, r = true },
		{ t = "bool", key = "mineleo.so_picareta", label = "Blocos só quebram com picareta", def = true, r = true },
	},
})

-- Clima --------------------------------------------------------------------
local CLIMAS = {
	{ "regional_weather:rain", "Chuva" }, { "regional_weather:rain_heavy", "Chuva forte" },
	{ "regional_weather:storm", "Tempestade" }, { "regional_weather:snow", "Neve" },
	{ "regional_weather:snow_heavy", "Nevasca" }, { "regional_weather:hail", "Granizo" },
	{ "regional_weather:fog", "Neblina" }, { "regional_weather:fog_heavy", "Neblina forte" },
	{ "regional_weather:sandstorm", "Tempestade de areia" }, { "regional_weather:pollen", "Pólen" },
}
tab({
	title = "Clima",
	custom_h = 4.2,
	custom = function(s)
		local out = { section(0, 0.3, "Forçar clima para todos (on = liga, off = nunca, auto = natural)") }
		local wx = rawget(_G, "climate_mod") and climate_mod.weathers or {}
		local n = 0
		for i, c in ipairs(CLIMAS) do
			if wx[c[1]] then
				n = n + 1
				local col, row = (n - 1) % 2, math.floor((n - 1) / 2)
				local x, y = col * 7.4, 0.7 + row * 0.65
				out[#out + 1] = label(x, y + 0.3, c[2])
				out[#out + 1] = ("button[%s,%s;1.4,0.6;clima_on_%d;on]button[%s,%s;1.4,0.6;clima_off_%d;off]button[%s,%s;1.6,0.6;clima_auto_%d;auto]")
					:format(x + 2.8, y, i, x + 4.25, y, i, x + 5.7, y, i)
			end
		end
		if n == 0 then out[#out + 1] = label(0, 1.0, "Regional Weather não está carregado.") end
		return table.concat(out)
	end,
	rows = {
		{ t = "bool", key = "mineleo.clima_ceu", label = "Clima muda o céu (nuvens, escuro na chuva)", def = true },
		{ t = "num", key = "mineleo.clima_y_max", label = "Céu do clima só até esta altura (planetas acima)", def = 1000, min = 0, max = 31000 },
		{ t = "bool", key = "climate_api_damage", label = "Clima tira vida (granizo, areia)", def = false, r = true },
		{ t = "bool", key = "climate_api_particles", label = "Mostrar chuva/neve (partículas)", def = true, r = true },
		{ t = "bool", key = "climate_api_sound", label = "Sons do clima", def = true, r = true },
		{ t = "bool", key = "regional_weather_snow_layers", label = "Neve acumula no chão", def = true, r = true },
		{ t = "bool", key = "regional_weather_snow_griefing", label = "Neve destrói plantações", def = false, r = true },
		{ t = "bool", key = "regional_weather_ice", label = "Rio congela no frio", def = true, r = true },
		{ t = "bool", key = "regional_weather_puddles", label = "Poças na chuva", def = true, r = true },
		{ t = "bool", key = "regional_weather_fire", label = "Chuva apaga fogo", def = true, r = true },
		{ t = "num", key = "regional_weather_lightning", label = "Raios (0 = nenhum, 1 = normal)", def = 1, min = 0, max = 20, r = true },
		{ t = "num", key = "climate_api_heat_base", label = "Temperatura base (+ quente, - frio)", def = 0, min = -50, max = 50, r = true },
	},
})

-- Casas e bichos -----------------------------------------------------------
tab({
	title = "Casas e bichos",
	custom_h = 3.5,
	custom = function()
		return table.concat({
			section(0, 0.3, "Casas"),
			button(0, 0.7, 3.6, "b_casas", "Catálogo de casas"),
			button(3.8, 0.7, 4.4, "b_recolher", "Recolher deed mais próximo"),
			button(8.4, 0.7, 4.0, "b_admin_itens", "Escrituras e ovos"),
			section(0, 1.9, "Invocar e pescar"),
			button(0, 2.3, 3.6, "b_bichos", "Animais"),
			button(3.8, 2.3, 4.4, "b_monstros", "Monstros e dragões"),
			button(8.4, 2.3, 4.0, "b_pescar", "Pescar agora"),
		})
	end,
	rows = {
		{ t = "num", key = "mineleo.tesouro_dist_min", label = "Tesouro: distância mínima", def = 64, min = 1, max = 2000, int = true },
		{ t = "num", key = "mineleo.tesouro_dist_max", label = "Tesouro: distância máxima", def = 180, min = 1, max = 5000, int = true },
		{ t = "num", key = "mineleo.tesouro_profundidade", label = "Tesouro: profundidade", def = 3, min = 0, max = 50, int = true },
		{ t = "num", key = "mineleo.casas_distancia", label = "Espaço entre casas", def = 2, min = 0, max = 50, int = true },
		{ t = "num", key = "mineleo.pesca_alcance", label = "Alcance da pesca", def = 20, min = 1, max = 100, int = true },
		{ t = "num", key = "mineleo.bichos_coleira", label = "Bichos invocados ficam até (0 = soltos)", def = 10, min = 0, max = 200, int = true },
	},
})

-- Noite --------------------------------------------------------------------
tab({
	title = "Noite perigosa",
	rows = {
		{ t = "bool", key = "mineleo.noite_bichos", label = "Monstros aparecem à noite", def = true },
		{ t = "num", key = "mineleo.noite_max_bichos", label = "Máximo de monstros por jogador", def = 4, min = 0, max = 30, int = true },
		{ t = "num", key = "mineleo.noite_dano", label = "Dano dos monstros", def = 2, min = 0, max = 20 },
		{ t = "bool", key = "mineleo.noite_sons", label = "Sons da noite", def = true },
		{ t = "bool", key = "mineleo.noite_voz", label = "Voz assustadora", def = true },
		{ t = "num", key = "mineleo.noite_voz_intervalo", label = "Voz a cada (segundos)", def = 90, min = 10, max = 3600 },
		{ t = "bool", key = "mineleo.noite_avisos", label = "Avisos no chat (anoitecer, amanhecer)", def = true },
		{ t = "bool", key = "mineleo.ninguem_morre", label = "Ninguém morre (a vida para em 1)", def = true },
		{ t = "bool", key = "mineleo.sem_pvp", label = "Jogador não machuca jogador", def = true },
	},
})

-- Jogadores ----------------------------------------------------------------
tab({
	title = "Jogadores",
	custom_h = 1.2,
	custom = function()
		return table.concat({
			button(0, 0.2, 3.6, "b_curar_todos", "Encher a vida de todos"),
			button(3.8, 0.2, 3.6, "b_turbo", "Meu turbo liga/desliga"),
		})
	end,
	rows = {
		{ t = "sec", label = "Vida e comida" },
		{ t = "bool", key = "mineleo.regen", label = "Vida volta sozinha", def = true },
		{ t = "num", key = "mineleo.regen_intervalo", label = "Cura a cada (segundos)", def = 3, min = 0.5, max = 120 },
		{ t = "num", key = "mineleo.regen_quantidade", label = "Quanto cura (2 = 1 coração)", def = 1, min = 1, max = 20, int = true },
		{ t = "num", key = "mineleo.regen_espera", label = "Espera depois de levar dano (s)", def = 6, min = 0, max = 120 },
		{ t = "bool", key = "mineleo.toque_usa", label = "Celular: toque rápido usa o item", def = true },
		{ t = "sec", label = "Movimento" },
		{ t = "num", key = "mineleo.turbo_velocidade", label = "Velocidade do turbo", def = 2.5, min = 1, max = 20 },
		{ t = "sec", label = "Montaria" },
		{ t = "bool", key = "mineleo.montaria", label = "Montar em qualquer bicho (mão vazia)", def = true },
		{ t = "num", key = "mineleo.montaria_velocidade", label = "Velocidade montado", def = 1.5, min = 0.2, max = 10 },
		{ t = "num", key = "mineleo.montaria_pulo", label = "Pulo montado", def = 6.5, min = 0, max = 30 },
		{ t = "bool", key = "mineleo.montaria_monstros", label = "Montar em monstros", def = true },
		{ t = "bool", key = "mineleo.cercas_firmes", label = "Cerca segura bicho sem dono", def = true },
		{ t = "bool", key = "mineleo.montaria_npc", label = "Montar em NPCs (gente)", def = false },
	},
})

-- Itens --------------------------------------------------------------------
tab({
	title = "Itens",
	custom_h = 6,
	custom = function(s)
		local out = {
			field(0, 0.6, 2.4, "item_qtd", "Quantidade", s.item_qtd),
			label(2.7, 1.0, "Toque no item para recebê-lo (precisa do privilégio give)."),
			button(0, 4.9, 4.5, "b_admin_itens", "Escrituras de casas e ovos"),
		}
		for i, it in ipairs(ITENS) do
			local col = (i - 1) % 2
			local row = math.floor((i - 1) / 2)
			local x, y = col * 6.4, 1.8 + row * 1.5
			if minetest.registered_items[it[1]] then
				out[#out + 1] = ("item_image_button[%s,%s;1.2,1.2;%s;item_%d;]"):format(x, y, it[1], i)
				out[#out + 1] = label(x + 1.4, y + 0.6, it[2])
			end
		end
		return table.concat(out)
	end,
})

-- Inventario ---------------------------------------------------------------
local function inv_buttons()
	if not (minetest.global_exists("catalogo") and catalogo.inventory_buttons) then return {} end
	return catalogo.inventory_buttons()
end
local function csv_set(key)
	local t = {}
	for v in (cfg_get(key, "")):gmatch("[^,%s]+") do t[v] = true end
	return t
end

tab({
	title = "Inventário",
	custom_h = 0,
	custom_w = 7.0, -- coluna da esquerda: icones; configuracoes a direita
	custom = function()
		local out = {
			button(0, 0.1, 6.8, "b_inv_layout", "Editar layout do inventário (todos)"),
			section(0, 1.3, "Ícones da aba Mais"),
		}
		local hidden = csv_set("mineleo.inv_ocultos")
		local list = inv_buttons()
		local y = 1.65
		local step = math.min(0.66, (CONTENT_H - 0.9) / math.max(1, #list))
		step = math.max(step, 0.52)
		for i, b in ipairs(list) do
			if y > CONTENT_H - 0.6 then break end
			local img = b.image or "blank.png"
			out[#out + 1] = ("image[0,%s;0.5,0.5;%s]"):format(y, esc(img))
			local name = b.tooltip or b.name
			if type(name) ~= "string" then name = b.name end
			name = minetest.get_translated_string("pt_BR", name):gsub("\n.*", "")
			out[#out + 1] = label(0.65, y + 0.25, cut(name, 20))
			out[#out + 1] = ("button[4.1,%s;0.6,0.5;inv_up_%d;^]button[4.75,%s;0.6,0.5;inv_dn_%d;v]"):format(y, i, y, i)
			out[#out + 1] = ("checkbox[5.5,%s;inv_vis_%d;%s;%s]"):format(y + 0.25, i, esc("ver"), tostring(not hidden[b.name]))
			y = y + step
		end
		return table.concat(out)
	end,
	rows = {
		{ t = "sec", label = "Catálogo" },
		{ t = "num", key = "mineleo.catalogo_tamanho", label = "Tamanho dos quadros de item", def = 1.9, min = 1.2, max = 3, after = after_inventory },
		{ t = "bool", key = "mineleo.catalogo_inicial", label = "Inventário abre no catálogo", def = true, after = after_inventory },
		{ t = "num", key = "mineleo.inv_icones_tamanho", label = "Tamanho dos ícones da barra", def = 1, min = 1, max = 2, after = after_inventory },
		{ t = "num", key = "mineleo.barra_espacos", label = "Espaços da barra rápida", def = 8, min = 1, max = 16, int = true, after = after_inventory },
		{ t = "sec", label = "O que aparece" },
		{ t = "bool", key = "mineleo.esconder_admin", label = "Escrituras e ovos só no painel", def = true, r = true },
		{ t = "bool", key = "mineleo.esconder_ingredientes", label = "Esconder ingredientes de receita", def = true, r = true },
		{ t = "text", key = "mineleo.ingredientes_manter", label = "Ingredientes que ficam (mod:item, ...)", def = "", r = true },
		{ t = "bool", key = "mineleo.roupas_duas_cores", label = "Roupas de duas cores (+1100 itens)", def = false, r = true },
		{ t = "bool", key = "moreblocks.stairsplus_in_creative_inventory", label = "Formas do More Blocks (+12 mil itens)", def = false, r = true },
	},
})

-- Atalhos ------------------------------------------------------------------
local atalho_rows = {
	{ t = "sec", label = "Abrir o painel" },
	{ t = "enum", key = "mineleo.painel_gesto", label = "Gesto (segurar junto)", def = "sneak+aux1", values = GESTOS, labels = GESTO_LABELS },
	{ t = "num", key = "mineleo.gesto_tempo", label = "Segurar por (segundos)", def = 0.5, min = 0.1, max = 5 },
}
for i = 1, N_ATALHOS do
	atalho_rows[#atalho_rows + 1] = { t = "sec", label = "Atalho " .. i }
	atalho_rows[#atalho_rows + 1] = { t = "enum", key = "mineleo.atalho_" .. i .. "_gesto", label = "Gesto",
		def = "nenhum", values = GESTOS, labels = GESTO_LABELS }
	atalho_rows[#atalho_rows + 1] = { t = "enum", key = "mineleo.atalho_" .. i .. "_acao", label = "Faz",
		def = "", values = ACAO_IDS, labels = ACAO_LABELS }
end
atalho_rows[#atalho_rows + 1] = { t = "sec", label = "Mão 2 (segunda mão)" }
atalho_rows[#atalho_rows + 1] = { t = "enum", key = "offhand_key", label = "Tecla que troca as mãos", def = "zoom",
	values = { "zoom", "aux1", "sneak", "jump", "none" },
	labels = { "Z (zoom)", "E (aux1) - atrapalha correr", "Agachar", "Pular", "Nenhuma (só arrastando)" }, r = true }

tab({
	title = "Atalhos",
	custom_h = 0,
	custom_w = 8.0,
	custom = function()
		return table.concat({
			section(0, 0.3, "Como funciona"),
			label(0, 0.8, "O servidor não recebe F1..F12: os atalhos são"),
			label(0, 1.2, "teclas de movimento seguradas juntas (no PC e"),
			label(0, 1.6, "nos botões do celular). Não valem montado."),
			section(0, 2.4, "Botões da tela do celular"),
			label(0, 2.9, "A posição e o tamanho dos botões de toque são"),
			label(0, 3.3, "do aplicativo, não do servidor. Nas versões"),
			label(0, 3.7, "recentes do app Luanti: menu de pausa (ESC) >"),
			label(0, 4.1, "Configurações > Touchscreen / 'Editar layout'"),
			label(0, 4.5, "para arrastar e redimensionar. No app antigo"),
			label(0, 4.9, "(5.6) não dá: atualize o Luanti na loja."),
			label(0, 5.5, "No app também dá para trocar o tamanho da"),
			label(0, 5.9, "interface (gui_scaling) e do hotbar."),
			section(0, 6.7, "Teclas do PC"),
			label(0, 7.2, "Também ficam no aplicativo: menu de pausa >"),
			label(0, 7.6, "Teclas (Change Keys)."),
		})
	end,
	rows = atalho_rows,
})

-- Servidor -----------------------------------------------------------------
tab({
	title = "Servidor",
	custom_h = 3.6,
	custom = function(s)
		return table.concat({
			section(0, 0.3, "Reiniciar (aplica os itens com *)"),
			field(0, 0.9, 9.0, "restart_msg", "Mensagem para os jogadores", s.restart_msg),
			button(0, 2.0, 3.6, "b_reiniciar", "Reiniciar agora"),
			button(3.8, 2.0, 4.2, "b_reiniciar_1min", "Reiniciar em 1 minuto"),
			button(8.2, 2.0, 3.0, "b_cancelar_reinicio", "Cancelar"),
			label(0, 3.2, "Os jogadores reconectam sozinhos; o mundo é salvo antes."),
		})
	end,
	rows = {
		{ t = "text", key = "motd", label = "Mensagem ao entrar", def = "" },
		{ t = "bool", key = "mineleo.textura", label = "Textura pintada à mão (Hand Painted)", def = true, r = true },
		{ t = "bool", key = "mineleo.textura_agua_original", label = "Água com a textura original", def = true, r = true },
		{ t = "num", key = "max_users", label = "Máximo de jogadores", def = 15, min = 1, max = 200, int = true },
		{ t = "bool", key = "creative_mode", label = "Modo criativo", def = true, r = true },
		{ t = "bool", key = "enable_damage", label = "Dano ligado (precisa para monstros)", def = true, r = true },
		{ t = "text", key = "default_privs", label = "Privilégios de quem entra", def = "interact, shout", r = true },
		{ t = "num", key = "active_block_range", label = "Distância ativa (blocos 16³)", def = 4, min = 1, max = 10, int = true, r = true },
		{ t = "num", key = "max_block_send_distance", label = "Distância de visão enviada", def = 12, min = 2, max = 30, int = true, r = true },
	},
})

-- Avancado -----------------------------------------------------------------
-- Le os settingtypes.txt de todos os mods carregados.
local all_settings
local function load_settingtypes()
	if all_settings then return all_settings end
	all_settings = {}
	local seen = {}
	local function parse(path, mod)
		-- (a seguranca de mods bloqueia fora da pasta do mod: ignora)
		local okf, f = pcall(io.open, path, "r")
		if not okf or not f then return end
		local desc = {}
		for line in f:lines() do
			if line:match("^%s*#") then
				local d = line:gsub("^%s*#%s?", "")
				if d ~= "" then desc[#desc + 1] = d end
			elseif line:match("^%s*%[") or line:match("^%s*$") then
				desc = {}
			else
				local key, readable, typ, rest = line:match("^%s*([%w%._%-]+)%s+%((.-)%)%s+(%w+)%s*(.*)$")
				if key and not seen[key] and typ ~= "noise_params_2d" and typ ~= "noise_params_3d" then
					seen[key] = true
					local def, extra = rest:match("^(%S*)%s*(.*)$")
					all_settings[#all_settings + 1] = { key = key, readable = readable, type = typ,
						default = def or "", extra = extra or "", desc = table.concat(desc, " "), mod = mod }
				end
				desc = {}
			end
		end
		f:close()
	end
	for _, mod in ipairs(minetest.get_modnames()) do
		local path = minetest.get_modpath(mod)
		if path then
			parse(path .. "/settingtypes.txt", mod)
		end
	end
	table.sort(all_settings, function(a, b) return a.key < b.key end)
	return all_settings
end

local function adv_filtered(s)
	local list, q = {}, s.adv_busca:lower()
	for _, e in ipairs(load_settingtypes()) do
		if key_ok(e.key) and (q == "" or e.key:lower():find(q, 1, true) or e.readable:lower():find(q, 1, true)
				or e.mod:lower():find(q, 1, true)) then
			list[#list + 1] = e
		end
	end
	return list
end

tab({
	title = "Avançado",
	custom_h = CONTENT_H,
	custom = function(s)
		local list = adv_filtered(s)
		s.adv_list = list
		local items, sel_idx = {}, 0
		for i, e in ipairs(list) do
			local cur = settings:get(e.key)
			local mark = cur ~= nil and cur ~= e.default and "#FFD966" or ""
			items[i] = mark .. esc(e.key .. " = " .. (cur or e.default))
			if e.key == s.adv_sel then sel_idx = i end
		end
		local out = {
			field(0, 0.4, 5.5, "adv_busca", "Buscar (nome, mod)", s.adv_busca),
			button(5.7, 0.4, 1.6, "b_adv_buscar", "Buscar"),
			label(7.6, 0.8, #list .. " configurações dos mods (amarelo = mudada)"),
			("textlist[0,1.4;7.6,9.4;adv_lista;%s;%d;false]"):format(table.concat(items, ","), sel_idx),
		}
		local e
		for _, x in ipairs(list) do if x.key == s.adv_sel then e = x end end
		local dx = 7.9
		if e then
			local cur = settings:get(e.key) or e.default
			out[#out + 1] = section(dx, 1.6, e.key)
			out[#out + 1] = label(dx, 2.1, ("%s  (mod %s, %s)"):format(e.readable, e.mod, e.type):sub(1, 70))
			out[#out + 1] = ("textarea[%s,2.4;%s,2.4;;;%s]"):format(dx, CW - dx - 0.2,
				esc((e.desc ~= "" and e.desc or "Sem descrição.") .. "\nPadrão: " .. e.default ..
					(e.extra ~= "" and ("\nValores/limites: " .. e.extra) or "")))
			if e.type == "bool" then
				out[#out + 1] = dropdown(dx, 5.1, 3.0, "adv_bool", { "true", "false" }, cur == "true" and 1 or 2)
			elseif e.type == "enum" then
				local vals = {}
				for v in e.extra:gmatch("[^,]+") do vals[#vals + 1] = v end
				local idx = 1
				for i, v in ipairs(vals) do if v == cur then idx = i end end
				s.adv_enum = vals
				out[#out + 1] = dropdown(dx, 5.1, 4.0, "adv_enum", vals, idx)
			else
				out[#out + 1] = field(dx, 5.1, CW - dx - 0.2, "adv_valor", "Valor", cur)
			end
			out[#out + 1] = button(dx, 6.2, 3.0, "b_adv_salvar", "Salvar")
			out[#out + 1] = button(dx + 3.2, 6.2, 3.0, "b_adv_padrao", "Voltar ao padrão")
			out[#out + 1] = label(dx, 7.3, "Muitas valem só depois de reiniciar (aba Servidor).")
		else
			out[#out + 1] = label(dx, 1.8, "Escolha uma configuração na lista.")
		end
		out[#out + 1] = section(dx, 8.3, "Qualquer chave")
		out[#out + 1] = field(dx, 8.9, 4.6, "adv_key", "Nome", s.adv_key)
		out[#out + 1] = field(dx + 4.8, 8.9, 3.0, "adv_val", "Valor", s.adv_val)
		out[#out + 1] = button(dx + 4.8, 9.9, 3.0, "b_adv_livre", "Salvar")
		return table.concat(out)
	end,
})

---------------------------------------------------------------------------
-- Montagem da janela
---------------------------------------------------------------------------

show = function(name)
	local s = get_state(name)
	if not TABS[s.tab] then s.tab = 1 end
	local t = TABS[s.tab]
	local admin = can_config(name)
	local fs = {
		"formspec_version[4]",
		("size[%s,%s]"):format(W, H),
		("box[0,0;%s,%s;#00000040]"):format(MENU_W + 0.2, H),
		section(0.3, 0.45, "Painel MineLeo"),
	}
	-- Menu da esquerda
	for i, tb in ipairs(TABS) do
		local id = "tab_" .. i
		if i == s.tab then
			fs[#fs + 1] = ("style[%s;bgcolor=#3d8b4f;textcolor=#ffffff]"):format(id)
		end
		fs[#fs + 1] = ("button[0.2,%s;%s,0.8;%s;%s]"):format(0.85 + (i - 1) * 0.88, MENU_W - 0.2, id, esc(tb.title))
	end
	-- Conteudo
	fs[#fs + 1] = ("container[%s,0.3]"):format(CX)
	local y = 0
	if t.custom then
		fs[#fs + 1] = t.custom(s)
		y = t.custom_h or 0
	end
	if t.rows then
		local x0 = t.custom_w or 0
		if not admin then
			fs[#fs + 1] = label(x0, y + 0.4, "Configurações: só administradores (privilégio server).")
		else
			local total = 0
			for _, row in ipairs(t.rows) do total = total + (ROW_H[row.t] or 0.6) end
			local colw = CW - x0 - 0.3
			if y + total > CONTENT_H - 0.2 then colw = (colw - 0.3) / 2 end
			if colw > 7.5 then colw = 7.5 end
			fs[#fs + 1] = draw_rows(t.rows, x0, y, colw, CONTENT_H - 0.2)
		end
	end
	fs[#fs + 1] = "container_end[]"
	-- Barra de status
	fs[#fs + 1] = ("box[%s,%s;%s,0.9;#00000055]"):format(CX - 0.1, H - 1.05, CW + 0.1)
	local status = s.status ~= "" and s.status or "Pronto."
	local has_rows = t.rows and admin
	-- textarea sem nome = texto que quebra linha (cabem 2 linhas)
	fs[#fs + 1] = ("textarea[%s,%s;%s,0.85;;;%s]"):format(CX, H - 1.0,
		(has_rows and (W - 5.7) or (W - 2.9)) - CX, esc(cut(status, 300)))
	if has_rows then
		fs[#fs + 1] = ("button[%s,%s;2.6,0.8;b_salvar;Salvar]"):format(W - 5.5, H - 1.0)
	end
	fs[#fs + 1] = ("button_exit[%s,%s;2.4,0.8;fechar;Fechar]"):format(W - 2.7, H - 1.0)
	minetest.show_formspec(name, FORMNAME, table.concat(fs))
end

local function int_or(value, fallback)
	local n = tonumber(value)
	return n and math.floor(n) or fallback
end

---------------------------------------------------------------------------
-- Acoes dos botoes: retornam ok, msg, abriu_outra_janela
---------------------------------------------------------------------------

local actions = {}

actions.b_trilho = function(n, s) return run(n, "trilho", s.qtd) end
actions.b_inv_layout = function(n) return run(n, "inventario_layout", "") end
actions.b_cavar = function(n, s) return run(n, "cavar", s.qtd .. " " .. s.altura) end
actions.b_ladeira = function(n, s) return run(n, "ladeira", s.qtd .. " " .. s.largura) end
actions.b_replicar = function(n, s) return run(n, "replicar", s.qtd) end
actions.b_desfazer = function(n) return run(n, "desfazer", "") end
actions.b_esc_ligar = function(n, s) return run(n, "escavacao", s.esc_altura .. " " .. s.esc_largura) end
actions.b_esc_desligar = function(n) return run(n, "escavacao", "off") end
actions.b_aplainar = function(n, s)
	local p = tostring(int_or(s.ap_raio, 15))
	local alt, ate = tonumber(s.ap_altura), tonumber(s.ap_aterro)
	if alt or ate then
		p = p .. " " .. (alt and tostring(math.floor(alt)) or "-")
		if ate then p = p .. " " .. tostring(math.floor(ate)) end
	end
	return run(n, "aplainar", p)
end

actions.b_alcance = function(n, s)
	local area = s.area == 1 and "sel" or tostring(int_or(s.raio, 16))
	return run(n, "agua_alcance", ALCANCES[s.alcance] .. " " .. area .. " " .. TIPOS[s.tipo])
end
actions.b_agua_info = function(n) return run(n, "agua_info", "") end
actions.b_correnteza = function(n) return run(n, "correnteza", "") end

local function limpar(mode)
	return function(n, s)
		local area = s.l_area == 1 and "sel" or tostring(int_or(s.l_raio, 64))
		local ymin = tonumber(s.ymin) and tostring(math.floor(tonumber(s.ymin))) or "auto"
		local ymax = tonumber(s.ymax) and tostring(math.floor(tonumber(s.ymax))) or "auto"
		local nivel = tonumber(s.nivel) and (" nivel=" .. math.floor(tonumber(s.nivel))) or ""
		return run(n, "agua_limpar", ("%s %s %s %s %s%s"):format(
			mode, area, ymin, ymax, L_TIPOS[s.l_tipo], nivel))
	end
end
actions.b_limpar_contar = limpar("contar")
actions.b_limpar_remover = limpar("remover")
actions.b_limpar_parar = function(n) return run(n, "agua_limpar", "parar") end
actions.b_detectar_nivel = function(n, s)
	if not (minetest.global_exists("agua_regional") and agua_regional.water_surface) then
		return false, "Recurso indisponível (agua_regional não está carregado)."
	end
	local player = minetest.get_player_by_name(n)
	local y = player and agua_regional.water_surface(player:get_pos())
	if not y then
		return false, "Nenhuma água embaixo de você. Fique em cima do oceano (ou dentro dele) e tente de novo."
	end
	s.nivel = tostring(y)
	return true, "Nível do mar detectado: Y " .. y .. "."
end

actions.b_dia_on = function(n) return run(n, "dia_fixo", "on") end
actions.b_dia_off = function(n) return run(n, "dia_fixo", "off") end
actions.b_dia_estado = function(n) return run(n, "dia_fixo", "") end
actions.b_turbo = function(n) return run(n, "turbo", "") end
actions.b_povoar = function(n) return run(n, "povoar_vilas", "") end
actions.b_recolher = function(n) return run(n, "recolher_deed", "") end
actions.b_pescar = function(n) return run(n, "pescar", "") end
actions.b_limpar_lava = function(n) return run(n, "limpar_lava", "") end

local function own_window(cmd)
	return function(n)
		local ok, msg = run(n, cmd, "")
		if ok then return ok, msg, true end
		return ok, msg
	end
end
actions.b_casas = own_window("casas")
actions.b_admin_itens = own_window("itens_admin")
actions.b_bichos = own_window("bichos")
actions.b_monstros = own_window("monstros")

actions.b_purge = function(n)
	if not (minetest.global_exists("worldedit") and worldedit.show_page and worldedit.pages
		and worldedit.pages["worldedit_purge_region"]) then
		return false, "WorldEdit GUI indisponível."
	end
	if not minetest.check_player_privs(n, { worldedit = true }) then
		return false, "Falta o privilégio: worldedit"
	end
	worldedit.show_page(n, "worldedit_purge_region")
	return true, "", true
end

actions.b_curar_todos = function(n)
	if not can_config(n) then return false, "Falta o privilégio: server" end
	for _, p in ipairs(minetest.get_connected_players()) do
		p:set_hp(p:get_properties().hp_max or 20)
	end
	return true, "Vida de todos cheia."
end

-- Reinicio: o processo sai e o Docker (restart: unless-stopped) sobe de novo,
-- lendo minetest.conf + world/painel.conf.
local restart_job
actions.b_reiniciar = function(n, s)
	if not can_config(n) then return false, "Falta o privilégio: server" end
	minetest.log("action", "[painel] " .. n .. " reiniciou o servidor")
	minetest.request_shutdown(s.restart_msg, true, 3)
	return true, "Reiniciando em 3 segundos..."
end
actions.b_reiniciar_1min = function(n, s)
	if not can_config(n) then return false, "Falta o privilégio: server" end
	minetest.chat_send_all("*** " .. s.restart_msg .. " (reinicia em 1 minuto)")
	minetest.log("action", "[painel] " .. n .. " agendou reinicio em 1 minuto")
	minetest.request_shutdown(s.restart_msg, true, 60)
	restart_job = true
	return true, "Reinício agendado para daqui a 1 minuto."
end
actions.b_cancelar_reinicio = function(n)
	if not can_config(n) then return false, "Falta o privilégio: server" end
	minetest.cancel_shutdown_requests()
	if restart_job then minetest.chat_send_all("*** Reinício cancelado.") end
	restart_job = nil
	return true, "Reinício cancelado."
end

-- Avancado
local function adv_entry(s)
	for _, e in ipairs(s.adv_list or {}) do
		if e.key == s.adv_sel then return e end
	end
end
actions.b_adv_buscar = function() return true, "" end
actions.b_salvar = function() return true, "" end
actions.b_adv_salvar = function(n, s, fields)
	if not can_config(n) then return false, "Falta o privilégio: server" end
	local e = adv_entry(s)
	if not e then return false, "Escolha uma configuração." end
	local v
	if e.type == "bool" then
		v = (tonumber(fields.adv_bool) == 2) and "false" or "true"
	elseif e.type == "enum" then
		v = s.adv_enum and s.adv_enum[tonumber(fields.adv_enum) or 0]
	else
		v = fields.adv_valor
		if (e.type == "int" or e.type == "float") and not tonumber(v or "") then
			return false, "Valor precisa ser um número."
		end
	end
	if not v then return false, "Valor inválido." end
	local ok, err = cfg_set(e.key, v)
	if not ok then return false, err end
	return true, e.key .. " = " .. v .. " (se não mudar na hora, reinicie o servidor)."
end
actions.b_adv_padrao = function(n, s)
	if not can_config(n) then return false, "Falta o privilégio: server" end
	local e = adv_entry(s)
	if not e then return false, "Escolha uma configuração." end
	local ok, err = cfg_set(e.key, e.default)
	if not ok then return false, err end
	return true, e.key .. " voltou ao padrão (" .. e.default .. ")."
end
actions.b_adv_livre = function(n, s)
	if not can_config(n) then return false, "Falta o privilégio: server" end
	local key = (s.adv_key or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if key == "" then return false, "Digite o nome da configuração." end
	local ok, err = cfg_set(key, s.adv_val or "")
	if not ok then return false, err end
	return true, key .. " = " .. (s.adv_val or "") .. " (se não mudar na hora, reinicie o servidor)."
end

-- Icones do inventario
local function inv_reorder(i, delta)
	local list = inv_buttons()
	local j = i + delta
	if not (list[i] and list[j]) then return end
	list[i], list[j] = list[j], list[i]
	local names = {}
	for k, b in ipairs(list) do names[k] = b.name end
	cfg_set("mineleo.inv_ordem", table.concat(names, ","))
	after_inventory()
end
local function inv_visible(i, visible)
	local list = inv_buttons()
	local b = list[i]
	if not b then return end
	local hidden = csv_set("mineleo.inv_ocultos")
	hidden[b.name] = (not visible) or nil
	if b.name == "painel_mineleo" then hidden[b.name] = nil end -- o painel nunca some
	local names = {}
	for k in pairs(hidden) do names[#names + 1] = k end
	table.sort(names)
	cfg_set("mineleo.inv_ocultos", table.concat(names, ","))
	after_inventory()
end

local function give_item(name, s, index)
	local it = ITENS[index]
	if not (it and minetest.registered_items[it[1]]) then
		return false, "Item indisponível."
	end
	if not minetest.check_player_privs(name, { give = true }) then
		return false, "Falta o privilégio: give"
	end
	local player = minetest.get_player_by_name(name)
	local qtd = math.max(1, math.min(int_or(s.item_qtd, 1), 99))
	local stack = ItemStack(it[1] .. " " .. qtd)
	local sobra = player:get_inventory():add_item("main", stack)
	if not sobra:is_empty() then
		minetest.add_item(player:get_pos(), sobra)
	end
	return true, ("Você recebeu %d x %s."):format(qtd, it[2])
end

local function set_weather(name, index, mode)
	local c = CLIMAS[index]
	if not c then return false, "Clima desconhecido." end
	local ok, msg = run(name, "set_weather", c[1] .. " " .. mode)
	if ok then
		msg = ({ on = "Ligado: ", off = "Desligado: ", auto = "Automático: " })[mode] .. c[2]
	end
	return ok, msg
end

local TEXT_FIELDS = { "qtd", "altura", "largura", "ap_raio", "ap_altura", "ap_aterro", "esc_altura", "esc_largura", "raio", "l_raio",
	"ymin", "ymax", "nivel", "item_qtd", "adv_busca", "adv_key", "adv_val", "restart_msg" }
local DROPDOWNS = {
	alcance = #ALCANCE_LABELS, tipo = #TIPO_LABELS, area = #AREA_LABELS, l_area = #AREA_LABELS,
	l_tipo = #L_TIPO_LABELS,
}

minetest.register_on_player_receive_fields(function(player, formname, fields)
	if formname ~= FORMNAME then return end
	local name = player:get_player_name()
	local s = get_state(name)

	for _, f in ipairs(TEXT_FIELDS) do
		if fields[f] then s[f] = fields[f] end
	end
	for f, max in pairs(DROPDOWNS) do
		local idx = tonumber(fields[f])
		if idx and idx >= 1 and idx <= max then s[f] = idx end
	end

	-- Configuracoes da aba (checkbox e lista mudam na hora; campos ao
	-- apertar Salvar, Enter, trocar de aba ou qualquer botao)
	local t = TABS[s.tab]
	local saved
	if t and t.rows and can_config(name) then
		local ok, msg = save_rows(name, t.rows, fields)
		if ok ~= nil then
			s.status = (ok and "" or "Erro: ") .. msg
			saved = true
		end
	end

	-- Trocar de aba
	for i = 1, #TABS do
		if fields["tab_" .. i] then
			s.tab = i
			if not saved then s.status = "" end
			show(name)
			return true
		end
	end

	if fields.quit then return true end

	if fields.adv_lista then
		local ev = minetest.explode_textlist_event(fields.adv_lista)
		local e = s.adv_list and s.adv_list[ev.index]
		if e then s.adv_sel = e.key end
	end
	if fields.key_enter_field == "adv_busca" then s.adv_sel = nil end

	for id, fn in pairs(actions) do
		if fields[id] then
			local ok, msg, other_window = fn(name, s, fields)
			msg = tostring(msg or "")
			if msg ~= "" and id ~= "b_adv_buscar" then minetest.chat_send_player(name, msg) end
			if msg ~= "" then s.status = (ok and "" or "Erro: ") .. msg:gsub("\n", " ") end
			if not other_window then show(name) end
			return true
		end
	end

	for f, v in pairs(fields) do
		local index = f:match("^item_(%d+)$")
		if index then
			local ok, msg = give_item(name, s, tonumber(index))
			s.status = (ok and "" or "Erro: ") .. msg
			break
		end
		local mode, ci = f:match("^clima_(%a+)_(%d+)$")
		if mode then
			local ok, msg = set_weather(name, tonumber(ci), mode)
			s.status = (ok and "" or "Erro: ") .. tostring(msg)
			break
		end
		if can_config(name) then
			local up = f:match("^inv_up_(%d+)$")
			local dn = f:match("^inv_dn_(%d+)$")
			local vis = f:match("^inv_vis_(%d+)$")
			if up then inv_reorder(tonumber(up), -1) s.status = "Ordem dos ícones salva." break end
			if dn then inv_reorder(tonumber(dn), 1) s.status = "Ordem dos ícones salva." break end
			if vis then inv_visible(tonumber(vis), v == "true") s.status = "Ícones salvos." break end
		end
	end

	show(name)
	return true
end)

minetest.register_chatcommand("painel", {
	description = "Abre o painel do servidor (o mesmo do botão no inventário)",
	func = function(name)
		show(name)
		return true
	end,
})

---------------------------------------------------------------------------
-- Gestos: painel + atalhos configuraveis (aba Atalhos)
---------------------------------------------------------------------------

local hold, fired = {}, {}

local function current_gestures()
	local list = { { g = cfg_get("mineleo.painel_gesto", "sneak+aux1"), acao = "painel" } }
	for i = 1, N_ATALHOS do
		local g = cfg_get("mineleo.atalho_" .. i .. "_gesto", "nenhum")
		local a = cfg_get("mineleo.atalho_" .. i .. "_acao", "")
		if g ~= "nenhum" and ACAO_BY_ID[a] then list[#list + 1] = { g = g, acao = a } end
	end
	return list
end

local gtimer, gestures = 0, nil
minetest.register_globalstep(function(dtime)
	gtimer = gtimer + dtime
	if not gestures or gtimer > 2 then
		gtimer = 0
		gestures = current_gestures()
	end
	local need = tonumber(cfg_get("mineleo.gesto_tempo", "0.5")) or 0.5
	for _, player in ipairs(minetest.get_connected_players()) do
		local name = player:get_player_name()
		local ctrl = player:get_player_control()
		local active
		if not player:get_attach() then
			for _, g in ipairs(gestures) do
				if gesture_active(ctrl, g.g) then active = g break end
			end
		end
		if active then
			local key = active.g
			if hold[name] and hold[name].g ~= key then hold[name] = nil fired[name] = nil end
			hold[name] = hold[name] or { g = key, t = 0 }
			hold[name].t = hold[name].t + dtime
			if hold[name].t >= need and not fired[name] then
				fired[name] = true
				local a = ACAO_BY_ID[active.acao]
				if a then
					local ok, msg = a[3](name)
					if msg and msg ~= "" and msg ~= "Feito." and active.acao ~= "painel" then
						minetest.chat_send_player(name, tostring(msg))
					end
				end
			end
		else
			hold[name] = nil
			fired[name] = nil
		end
	end
end)

minetest.register_on_leaveplayer(function(player)
	local name = player:get_player_name()
	hold[name] = nil
	fired[name] = nil
end)

if minetest.global_exists("unified_inventory") and unified_inventory.register_button then
	unified_inventory.register_button("painel_mineleo", {
		type = "image",
		image = "default_book_written.png",
		tooltip = "Painel do servidor (atalho: segure Agachar + E)",
		action = function(player)
			show(player:get_player_name())
		end,
	})
end

painel_mineleo.show = function(name) show(name) end
painel_mineleo.tabs = TABS
