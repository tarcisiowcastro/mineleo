-- Professor da vila: perguntas de multipla escolha que se adaptam ao
-- jogador (acertou 3 seguidas, sobe o nivel; errou 2 seguidas, desce).
-- Matematica e gerada na hora; o resto vem de dados/quiz.lua.
-- Cada acerto vale moedas (ate um limite por dia).

local Q = mundo_vivo.dados.quiz.perguntas or {}
local P = mundo_vivo.dados.aventura.professor or {}
local S = mundo_vivo.storage
local sortear, preencher = mundo_vivo.sortear, mundo_vivo.preencher
local LIMITE_DIA = 60

local estado = {}   -- jogador -> { pergunta, opcoes, certa, sequencia, erros, professor }

local function nivel(j)
	local n = S:get_int("quiz_nivel:" .. j)
	return n > 0 and n or 1
end

local function embaralhar(t)
	for i = #t, 2, -1 do
		local k = math.random(i)
		t[i], t[k] = t[k], t[i]
	end
	return t
end

local function erradas_numericas(certa)
	local s = {}
	local usados = { [certa] = true }
	local deltas = embaralhar({ -10, -3, -2, -1, 1, 2, 3, 10 })
	for _, d in ipairs(deltas) do
		local v = certa + d
		if v >= 0 and not usados[v] then
			usados[v] = true
			s[#s + 1] = tostring(v)
			if #s == 2 then break end
		end
	end
	return s
end

local function conta(n)
	local a, b, p, r
	if n == 1 then
		a, b = math.random(1, 5), math.random(1, 5)
		p, r = ("Quanto é %d + %d?"):format(a, b), a + b
	elseif n == 2 then
		if math.random() < 0.5 then
			a, b = math.random(5, 30), math.random(2, 20)
			p, r = ("Quanto é %d + %d?"):format(a, b), a + b
		else
			a = math.random(10, 30); b = math.random(1, a)
			p, r = ("Quanto é %d - %d?"):format(a, b), a - b
		end
	elseif n == 3 then
		a, b = math.random(2, 9), math.random(2, 9)
		p, r = ("Quanto é %d × %d?"):format(a, b), a * b
	elseif n == 4 then
		if math.random() < 0.5 then
			b, r = math.random(2, 9), math.random(2, 12)
			p = ("Quanto é %d ÷ %d?"):format(b * r, b)
		else
			a, b = math.random(25, 99), math.random(15, 99)
			p, r = ("Quanto é %d + %d?"):format(a, b), a + b
		end
	else
		local tipo = math.random(3)
		if tipo == 1 then
			a, b = math.random(11, 15), math.random(11, 15)
			p, r = ("Quanto é %d × %d?"):format(a, b), a * b
		elseif tipo == 2 then
			a = math.random(2, 9) * 10
			p, r = ("Quanto é metade de %d mais %d?"):format(a * 2, a), a * 2
		else
			a, b, r = math.random(2, 9), math.random(2, 9), nil
			local c = math.random(2, 5)
			p, r = ("Quanto é (%d + %d) × %d?"):format(a, b, c), (a + b) * c
		end
	end
	local opcoes = erradas_numericas(r)
	table.insert(opcoes, 1, tostring(r))
	return { p = p, r = opcoes, curiosidade = nil, tema = "matemática" }
end

local function sortear_pergunta(j)
	local n = nivel(j)
	if #Q == 0 or math.random() < 0.35 then
		return conta(n)
	end
	local boas = {}
	for _, q in ipairs(Q) do
		local nv = tonumber(q.nivel) or 1
		if math.abs(nv - n) <= 1 and type(q.r) == "table" and #q.r >= 2 then
			boas[#boas + 1] = q
		end
	end
	local ultima = estado[j] and estado[j].pergunta
	for _ = 1, 5 do
		local q = sortear(boas)
		if q and q.p ~= ultima then
			return q
		end
	end
	return sortear(boas) or conta(n)
end

local function tela(j, mensagem, mostrar_opcoes)
	local e = estado[j]
	local fs = {
		"formspec_version[4]size[13,9.4]",
		"label[0.5,0.6;", minetest.formspec_escape(("%s  —  nível %d  —  %d moedas")
			:format(e.professor or "Professor", nivel(j), mundo_vivo.moedas(j))), "]",
		"box[0.4,1;12.2,3.2;#00000066]",
		"textarea[0.6,1.1;11.8,3;;;", minetest.formspec_escape(mensagem), "]",
	}
	if mostrar_opcoes then
		for i, o in ipairs(e.opcoes) do
			fs[#fs + 1] = ("button[0.8,%.2f;11.4,1.1;resp%d;%s]"):format(4.5 + (i - 1) * 1.3, i,
				minetest.formspec_escape(o))
		end
	else
		fs[#fs + 1] = "button[0.8,5;5.5,1.2;outra;Outra pergunta!]"
		fs[#fs + 1] = "button_exit[6.7,5;5.5,1.2;sair;Chega por hoje]"
	end
	minetest.show_formspec(j, "mundo_vivo:quiz", table.concat(fs))
end

function mundo_vivo.perguntar(j, professor)
	local q = sortear_pergunta(j)
	local e = estado[j] or { sequencia = 0, erros = 0 }
	estado[j] = e
	e.professor = professor or e.professor or "Professor"
	e.pergunta = q.p
	e.curiosidade = q.curiosidade
	e.certa = q.r[1]
	local ops = {}
	for i = 1, math.min(3, #q.r) do ops[i] = q.r[i] end
	e.opcoes = embaralhar(ops)
	local chamada = preencher(sortear(P.chamada) or "Atenção, {jogador}!", { jogador = j })
	tela(j, chamada .. "\n\n" .. q.p, true)
end

local function responder(j, idx)
	local e = estado[j]
	if not e or not e.opcoes or not e.opcoes[idx] then
		return
	end
	local escolha = e.opcoes[idx]
	e.opcoes = nil
	local msg
	if escolha == e.certa then
		e.sequencia = e.sequencia + 1
		e.erros = 0
		msg = preencher(sortear(P.acertou) or "Acertou, {jogador}!", { jogador = j })
		local dia = "quiz_dia:" .. j .. ":" .. mundo_vivo.dia_id()
		local hoje = S:get_int(dia)
		local premio = nivel(j) + 1
		if hoje + premio <= LIMITE_DIA then
			S:set_int(dia, hoje + premio)
			mundo_vivo.dar_moedas(j, premio, "resposta certa")
		else
			msg = msg .. "\n(Hoje você já ganhou muitas moedas no quiz, mas continuar treinando deixa a cabeça forte!)"
		end
		mundo_vivo.contar(j, "quiz")
		if e.sequencia >= 3 then
			e.sequencia = 0
			if nivel(j) < 5 then
				S:set_int("quiz_nivel:" .. j, nivel(j) + 1)
				msg = msg .. "\n\n" .. preencher(sortear(P.subiu_nivel) or "Subiu de nível!", { jogador = j }) ..
					(" (Agora nível %d!)"):format(nivel(j))
			else
				msg = msg .. "\n\n" .. preencher(sortear(P.sequencia) or "Que sequência!", { jogador = j })
			end
		end
	else
		e.sequencia = 0
		e.erros = e.erros + 1
		msg = preencher(sortear(P.errou) or "Quase, {jogador}!", { jogador = j }) ..
			"\nA resposta certa era: " .. e.certa .. "."
		if e.erros >= 2 and nivel(j) > 1 then
			e.erros = 0
			S:set_int("quiz_nivel:" .. j, nivel(j) - 1)
			msg = msg .. "\n(Vou fazer perguntas um pouquinho mais fáceis.)"
		end
	end
	if e.curiosidade and e.curiosidade ~= "" then
		msg = msg .. "\n\nVocê sabia? " .. e.curiosidade
	end
	tela(j, msg, false)
end

minetest.register_on_player_receive_fields(function(player, formname, fields)
	if formname ~= "mundo_vivo:quiz" then
		return false
	end
	local j = player:get_player_name()
	for i = 1, 3 do
		if fields["resp" .. i] then
			responder(j, i)
			return true
		end
	end
	if fields.outra then
		mundo_vivo.perguntar(j)
	end
	return true
end)

minetest.register_on_leaveplayer(function(player)
	estado[player:get_player_name()] = nil
end)

-- Professores, bibliotecarios e contadores de historia fazem perguntas.
local PROFESSORES = { professor = true, bibliotecario = true, contador_de_historias = true }

cerebro.registrar_botao({
	campo = "quiz", rotulo = "Me faça uma pergunta!",
	mostrar = function(ent) return PROFESSORES[ent.cerebro.prof] end,
	acao = function(ent, j)
		mundo_vivo.perguntar(j, ent.cerebro.nome .. " (" .. cerebro.nome_profissao(ent.cerebro) .. ")")
		return nil
	end,
})

cerebro.registrar_intencao("quiz", {
	{ "pergunta", 3 }, { "me faz uma pergunta", 5 }, { "quiz", 5 }, { "desafio", 3 },
	{ "charada", 3 }, { "me pergunta", 4 }, { "aula", 3 },
}, function(ent, j)
	if PROFESSORES[ent.cerebro.prof] then
		mundo_vivo.perguntar(j, ent.cerebro.nome)
		return "Vamos lá! Preste atenção na pergunta."
	end
	return "Perguntas? Quem adora isso é o professor da vila! Ou escreva /quiz."
end)

minetest.register_chatcommand("quiz", {
	description = "Responda perguntas do professor e ganhe moedas",
	func = function(name)
		mundo_vivo.perguntar(name, "Professora Coruja")
		return true
	end,
})
