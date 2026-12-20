-- Utilidades: sorteio, texto, hora do dia, gravacao.

function cerebro.sortear(lista)
	if type(lista) ~= "table" or #lista == 0 then
		return nil
	end
	return lista[math.random(#lista)]
end

-- Tira acento, poe em minusculas, troca pontuacao por espaco.
local ACENTOS = {
	["á"] = "a", ["à"] = "a", ["â"] = "a", ["ã"] = "a", ["ä"] = "a",
	["Á"] = "a", ["À"] = "a", ["Â"] = "a", ["Ã"] = "a", ["Ä"] = "a",
	["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e",
	["É"] = "e", ["È"] = "e", ["Ê"] = "e", ["Ë"] = "e",
	["í"] = "i", ["ì"] = "i", ["î"] = "i", ["ï"] = "i",
	["Í"] = "i", ["Ì"] = "i", ["Î"] = "i", ["Ï"] = "i",
	["ó"] = "o", ["ò"] = "o", ["ô"] = "o", ["õ"] = "o", ["ö"] = "o",
	["Ó"] = "o", ["Ò"] = "o", ["Ô"] = "o", ["Õ"] = "o", ["Ö"] = "o",
	["ú"] = "u", ["ù"] = "u", ["û"] = "u", ["ü"] = "u",
	["Ú"] = "u", ["Ù"] = "u", ["Û"] = "u", ["Ü"] = "u",
	["ç"] = "c", ["Ç"] = "c", ["ñ"] = "n", ["Ñ"] = "n",
}

function cerebro.normalizar(s)
	s = tostring(s or "")
	s = s:gsub("[\195][\128-\191]", function(c) return ACENTOS[c] or c end)
	s = s:lower()
	s = s:gsub("[^%w%s]", " ")
	s = s:gsub("%s+", " ")
	return " " .. s:gsub("^%s+", ""):gsub("%s+$", "") .. " "
end

-- Troca {variavel} pelo valor. Variavel sem valor vira algo neutro.
local PADRAO_VAR = {
	jogador = "amigo", nome = "eu", vila = "nossa vila", profissao = "morador",
	acao = "cuidando da vila", gosto = "um bom pão quentinho", medo = "trovão",
	sonho = "ver o mundo todo", outro = "o vizinho", hora = "agora",
	lembranca = "a gente se conheceu", missao = "ajudou a vila", qtd = "alguns",
	raio = "10", a = "amigo", b = "amigo",
}

-- "O {outro}" vira "A {outro}" quando a pessoa e mulher (e do/no/pro/ao/ele).
local ARTIGO_F = { O = "A", o = "a", ["do"] = "da", Do = "Da", ["no"] = "na", No = "Na",
	pro = "pra", Pro = "Pra", ao = "à", Ao = "À", dele = "dela", ele = "ela", Ele = "Ela" }

local function ajustar_genero(texto, var)
	texto = texto:gsub("(%a+) {" .. var .. "}", function(art)
		local f = ARTIGO_F[art]
		return (f or art) .. " {" .. var .. "}"
	end)
	return texto
end

function cerebro.preencher(texto, vars)
	if type(texto) ~= "string" then
		return ""
	end
	vars = vars or {}
	for var, fem in pairs(vars._f or {}) do
		if fem then
			texto = ajustar_genero(texto, var)
		end
	end
	return (texto:gsub("{(%w+)}", function(k)
		local v = vars[k]
		if v == nil or v == "" then
			v = PADRAO_VAR[k] or ""
		end
		return tostring(v)
	end))
end

-- Periodo do dia: manha, tarde, entardecer, noite.
function cerebro.periodo()
	local t = minetest.get_timeofday()
	if t >= 0.21 and t < 0.5 then
		return "manha"
	elseif t >= 0.5 and t < 0.7 then
		return "tarde"
	elseif t >= 0.7 and t < 0.78 then
		return "entardecer"
	end
	return "noite"
end

function cerebro.e_noite()
	return cerebro.periodo() == "noite"
end

local HORA_TEXTO = {
	manha = "de manhã", tarde = "à tarde", entardecer = "no fim da tarde", noite = "de noite",
}

function cerebro.hora_texto()
	return HORA_TEXTO[cerebro.periodo()]
end

-- Le/grava tabelas no armazenamento do mod.
function cerebro.ler(chave, padrao)
	local s = cerebro.storage:get_string(chave)
	if s == "" then
		return padrao
	end
	local t = minetest.deserialize(s)
	if t == nil then
		return padrao
	end
	return t
end

function cerebro.gravar(chave, valor)
	if valor == nil then
		cerebro.storage:set_string(chave, "")
	else
		cerebro.storage:set_string(chave, minetest.serialize(valor))
	end
end

function cerebro.agora()
	return os.time()
end

function cerebro.limitar(v, a, b)
	if v < a then return a end
	if v > b then return b end
	return v
end

-- Entrega itens ao jogador; o que nao couber cai no chao perto dele.
function cerebro.dar_itens(player, itens)
	local inv = player:get_inventory()
	local dados = {}
	for _, s in ipairs(itens or {}) do
		local stack = ItemStack(s)
		if minetest.registered_items[stack:get_name()] then
			local sobra = inv:add_item("main", stack)
			if not sobra:is_empty() then
				minetest.add_item(player:get_pos(), sobra)
			end
			local def = minetest.registered_items[stack:get_name()]
			dados[#dados + 1] = stack:get_count() .. " " ..
				((def.description or stack:get_name()):match("^[^\n]*"))
		end
	end
	return dados
end
