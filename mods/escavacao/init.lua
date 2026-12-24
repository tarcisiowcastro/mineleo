-- Modo de escavacao: com ele ligado, cada bloco quebrado com picareta abre
-- de uma vez um corte de altura x largura. Liga e desliga pelo painel (aba
-- Construcao), por /escavacao ou por um atalho do painel.
--
-- * Parede: a largura fica centrada no bloco batido e a altura sobe a partir
--   do chao em que o jogador pisa (nao abre buraco no piso do tunel).
-- * Chao ou teto: o corte fica deitado (largura para os lados, altura no
--   sentido do olhar), centrado no bloco batido.
-- * Cada bloco passa pelo dig normal do jogo: respeita areas protegidas,
--   gasta a picareta e entrega os itens. Nao quebra o que a picareta nao
--   quebraria, nem bau ou forno com coisas dentro.
-- * O tamanho fica salvo no jogador; o modo comeca desligado a cada entrada.

local MAX = 9
local PADRAO = { altura = 3, largura = 3 }

local ligado = {}  -- nome -> true
local hud = {}     -- nome -> id do aviso na tela
local face = {}    -- nome -> { pos, dir } da ultima face batida
local cavando = false

escavacao = { MAX = MAX }

local function limitar(v, padrao)
	v = tonumber(v)
	if not v or v ~= v then return padrao end
	return math.floor(math.max(1, math.min(v, MAX)))
end

-- Devolve ligado, altura, largura
function escavacao.get(name)
	local player = core.get_player_by_name(name)
	local meta = player and player:get_meta()
	local function ler(k)
		return limitar(meta and meta:get("escavacao:" .. k), PADRAO[k])
	end
	return ligado[name] == true, ler("altura"), ler("largura")
end

local function atualizar_hud(player)
	local name = player:get_player_name()
	local on, altura, largura = escavacao.get(name)
	if hud[name] then
		player:hud_remove(hud[name])
		hud[name] = nil
	end
	if on then
		hud[name] = player:hud_add({
			hud_elem_type = "text",
			position = { x = 0.5, y = 0 },
			offset = { x = 0, y = 24 },
			alignment = { x = 0, y = 1 },
			text = ("Escavação ligada: %d de altura x %d de largura"):format(altura, largura),
			number = 0xFFD966,
		})
	end
end

-- altura/largura nil = mantem o tamanho salvo
function escavacao.set(name, on, altura, largura)
	local player = core.get_player_by_name(name)
	if not player then return false end
	local _, a, l = escavacao.get(name)
	local meta = player:get_meta()
	meta:set_int("escavacao:altura", limitar(altura, a))
	meta:set_int("escavacao:largura", limitar(largura, l))
	ligado[name] = on and true or nil
	atualizar_hud(player)
	return true
end

core.register_on_leaveplayer(function(player)
	local name = player:get_player_name()
	ligado[name], hud[name], face[name] = nil, nil, nil
end)

---------------------------------------------------------------------------
-- Corte
---------------------------------------------------------------------------

-- Guarda a face batida: o dig nao informa de que lado o bloco foi quebrado.
core.register_on_punchnode(function(pos, _, puncher, pointed)
	if not (puncher and puncher:is_player()) then return end
	local name = puncher:get_player_name()
	if not ligado[name] then return end
	face[name] = nil
	if pointed and pointed.under and pointed.above then
		face[name] = { pos = vector.new(pos), dir = vector.subtract(pointed.under, pointed.above) }
	end
end)

-- Direcao cardinal do olhar na horizontal
local function olhar(player)
	local d = core.yaw_to_dir(player:get_look_horizontal())
	if math.abs(d.x) > math.abs(d.z) then
		return vector.new(d.x > 0 and 1 or -1, 0, 0)
	end
	return vector.new(0, 0, d.z > 0 and 1 or -1)
end

-- Posicoes do corte, de cima para baixo (areia nao despenca no meio)
local function corte(player, pos, altura, largura)
	local pe = math.floor(player:get_pos().y + 0.5)
	local frente = olhar(player)
	local f = face[player:get_player_name()]
	local dir = f and vector.equals(f.pos, pos) and f.dir or frente

	-- So e chao se estiver abaixo do pe, e teto se estiver acima da cabeca:
	-- bater no topo de um degrau a frente continua sendo parede.
	local deitado = (dir.y < 0 and pos.y < pe) or (dir.y > 0 and pos.y > pe + 1)
	if not deitado and dir.y == 0 and (dir.x ~= 0 or dir.z ~= 0) then
		frente = dir
	end
	local lado = vector.new(frente.z, 0, -frente.x) -- direita de quem olha

	local sobe, ini
	if deitado then
		sobe, ini = frente, -math.floor((altura - 1) / 2)
	else
		sobe, ini = vector.new(0, 1, 0), 0
		if pos.y >= pe and pos.y < pe + altura then ini = pe - pos.y end
	end

	local lista = {}
	local esq = -math.floor((largura - 1) / 2)
	for a = ini + altura - 1, ini, -1 do
		for l = esq, esq + largura - 1 do
			if a ~= 0 or l ~= 0 then
				lista[#lista + 1] = vector.add(pos,
					vector.add(vector.multiply(sobe, a), vector.multiply(lado, l)))
			end
		end
	end
	return lista
end

local function eh_picareta(stack)
	return stack:get_name():find("pick", 1, true) ~= nil
end

local function tem_itens(pos)
	local inv = core.get_meta(pos):get_inventory()
	for lista in pairs(inv:get_lists()) do
		if not inv:is_empty(lista) then return true end
	end
	return false
end

core.register_on_dignode(function(pos, _, digger)
	if cavando or not (digger and digger:is_player()) then return end
	local name = digger:get_player_name()
	if not ligado[name] or not eh_picareta(digger:get_wielded_item()) then return end
	local _, altura, largura = escavacao.get(name)

	cavando = true
	for _, p in ipairs(corte(digger, pos, altura, largura)) do
		local pick = digger:get_wielded_item()
		if not eh_picareta(pick) then break end -- quebrou de tanto usar
		local node = core.get_node(p)
		local def = core.registered_nodes[node.name]
		if def and node.name ~= "air" and node.name ~= "ignore"
				and def.pointable ~= false and (def.liquidtype or "none") == "none"
				and core.get_dig_params(def.groups or {}, pick:get_tool_capabilities()).diggable
				and not core.is_protected(p, name)
				and not tem_itens(p) then
			(def.on_dig or core.node_dig)(p, node, digger)
		end
	end
	cavando = false
end)

---------------------------------------------------------------------------
-- Comando (o painel usa este mesmo comando)
---------------------------------------------------------------------------

core.register_chatcommand("escavacao", {
	params = "[<altura> <largura> | on | off]",
	description = "Modo de escavacao: a picareta quebra altura x largura de uma vez (1 a " .. MAX
		.. "). Sem nada, liga/desliga",
	privs = { server = true },
	func = function(name, param)
		if not core.get_player_by_name(name) then
			return false, "Entre no jogo para usar."
		end
		param = param:trim()
		local on, altura, largura = not ligado[name], nil, nil
		if param == "on" or param == "off" then
			on = param == "on"
		elseif param ~= "" then
			altura, largura = param:match("^(%d+)[%sx]+(%d+)$")
			altura, largura = tonumber(altura), tonumber(largura)
			if not altura or altura < 1 or altura > MAX or largura < 1 or largura > MAX then
				return false, ("Altura e largura precisam ser números inteiros de 1 a %d."):format(MAX)
			end
			on = true
		end
		escavacao.set(name, on, altura, largura)
		if not on then return true, "Escavação desligada: a picareta quebra um bloco por vez." end
		local _, a, l = escavacao.get(name)
		return true, ("Escavação ligada: %d de altura x %d de largura."):format(a, l)
	end,
})
