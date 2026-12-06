-- Capa: um pano preso nas costas do boneco que balanca de verdade.
--
-- Parado ela cai e oscila de leve; andando/correndo levanta para tras
-- conforme a velocidade e tremula; caindo ou voando sobe bastante. A cor,
-- o emblema e a borda dourada se escolhem no inventario (botao Capa).
-- Fica salva no jogador.
--
-- Ajuste fino (admin, priv server), se ficar fora do lugar:
--   /capa_ajuste <altura> <distancia> [inverter]
-- altura e distancia em decimos de bloco a partir do quadril (padrao 6.4 e
-- -1.3); "inverter" troca o lado para onde ela levanta. Fica gravado.

local F = minetest.formspec_escape
local storage = minetest.get_mod_storage()
local KEY = "i3_mineleo:capa"

local EMBLEMAS = {
	{ "Nenhum", nil, nil },
	{ "Mese", "default_mese_crystal.png", "default:mese_crystal" },
	{ "Diamante", "default_diamond.png", "default:diamond" },
	{ "Espada", "default_tool_diamondsword.png", "default:sword_diamond" },
	{ "Maçã", "default_apple.png", "default:apple" },
	{ "Rosa", "flowers_rose.png", "flowers:rose" },
	{ "Ouro", "default_gold_ingot.png", "default:gold_ingot" },
	{ "Tocha", "default_torch_on_floor.png", "default:torch" },
}

local function conf()
	return tonumber(storage:get_string("y")) or 6.4,
		tonumber(storage:get_string("z")) or 1.3,
		storage:get_string("inv") == "1"
end

---------------------------------------------------------------------------
-- Preferencias e textura
---------------------------------------------------------------------------

local cache = {}

local function prefs(player)
	local name = player:get_player_name()
	if not cache[name] then
		local p = minetest.deserialize(player:get_meta():get_string(KEY))
		cache[name] = type(p) == "table" and p or {}
	end
	return cache[name]
end

local function save(player)
	local p = prefs(player)
	player:get_meta():set_string(KEY, next(p) and minetest.serialize(p) or "")
end

local function esc(t)
	return (t:gsub("%^", "\\^"):gsub(":", "\\:"))
end

local function textura(p)
	if not p.cor then return nil end
	local tex = "(wool_white.png^[resize:16x32^[colorize:" .. p.cor .. ":200)"
	local emb = p.emblema and EMBLEMAS[p.emblema] and EMBLEMAS[p.emblema][2]
	if emb then
		tex = tex .. "^([combine:16x32:4,6=" .. esc(emb .. "^[resize:8x8") .. ")"
	end
	if p.borda then
		tex = tex .. "^([combine:16x32:0,29=" .. esc("default_gold_block.png^[resize:16x3") ..
			":0,0=" .. esc("default_gold_block.png^[resize:16x1") .. ")"
	end
	return tex
end
i3_mineleo.capa_textura = textura
i3_mineleo.capa_cor = function(player) return prefs(player).cor end

---------------------------------------------------------------------------
-- Entidade
---------------------------------------------------------------------------

minetest.register_entity("i3_mineleo:capa", {
	initial_properties = {
		visual = "mesh",
		mesh = "i3_mineleo_capa.obj",
		textures = { "blank.png" },
		physical = false,
		pointable = false,
		static_save = false,
		backface_culling = false,
		visual_size = { x = 1, y = 1, z = 1 },
		collisionbox = { 0, 0, 0, 0, 0, 0 },
	},
	on_step = function(self)
		if not self.object:get_attach() then self.object:remove() end
	end,
})

local capas = {} -- nome -> { obj, ang, t }

local function tirar_capa(name)
	local c = capas[name]
	if c and c.obj and c.obj:get_pos() then c.obj:remove() end
	capas[name] = nil
end

local function anexar(c, player, ang)
	local y, z, inv = conf()
	local sinal = (z < 0) and 1 or -1
	if inv then sinal = -sinal end
	c.obj:set_attach(player, "Body", { x = 0, y = y, z = z }, { x = sinal * ang, y = 0, z = 0 })
end

local function aplicar(player)
	local name = player:get_player_name()
	local tex = textura(prefs(player))
	if not tex then
		tirar_capa(name)
		return
	end
	local c = capas[name]
	if not (c and c.obj and c.obj:get_pos()) then
		local obj = minetest.add_entity(player:get_pos(), "i3_mineleo:capa")
		if not obj then return end
		c = { obj = obj, ang = 8, t = math.random() * 10 }
		capas[name] = c
	end
	c.obj:set_properties({ textures = { tex } })
	anexar(c, player, c.ang)
end
i3_mineleo.aplicar_capa = aplicar

minetest.register_on_joinplayer(function(player)
	minetest.after(2, function(n)
		local p = minetest.get_player_by_name(n)
		if p then aplicar(p) end
	end, player:get_player_name())
end)

minetest.register_on_leaveplayer(function(player)
	local name = player:get_player_name()
	tirar_capa(name)
	cache[name] = nil
end)

minetest.register_on_respawnplayer(function(player)
	minetest.after(0.5, function(n)
		local p = minetest.get_player_by_name(n)
		if p then aplicar(p) end
	end, player:get_player_name())
end)

-- Animacao: angulo alvo pela velocidade, suavizado, com tremulacao.
local timer = 0
minetest.register_globalstep(function(dtime)
	timer = timer + dtime
	if timer < 0.08 then return end
	local dt = timer
	timer = 0
	for name, c in pairs(capas) do
		local player = minetest.get_player_by_name(name)
		if not player or not (c.obj and c.obj:get_pos()) then
			capas[name] = nil
			if player then aplicar(player) end
		else
			local v = player:get_velocity() or { x = 0, y = 0, z = 0 }
			local parent = player:get_attach()
			if parent then v = parent:get_velocity() or v end
			local h = math.sqrt(v.x * v.x + v.z * v.z)
			c.t = c.t + dt
			local alvo = 6 + math.min(h, 9) * 6.5
			if v.y < -2 then alvo = alvo + math.min(-v.y, 12) * 3.5 end
			if v.y > 2 then alvo = alvo * 0.6 end
			local onda
			if h > 0.5 then
				onda = math.sin(c.t * (7 + h)) * (2 + math.min(h, 8) * 0.9)
			else
				onda = math.sin(c.t * 1.6) * 2.2
			end
			alvo = math.max(2, math.min(85, alvo + onda))
			c.ang = c.ang + (alvo - c.ang) * math.min(1, dt * 6)
			if not c.ult or math.abs(c.ang - c.ult) > 0.6 then
				c.ult = c.ang
				anexar(c, player, c.ang)
			end
		end
	end
end)

---------------------------------------------------------------------------
-- Vista no painel do inventario
---------------------------------------------------------------------------

i3_mineleo.register_view("capa", function(out, player, data, s, x, w, H)
	local p = prefs(player)
	out[#out + 1] = ("label[%.2f,0.6;%s]"):format(x, F("Capa"))
	out[#out + 1] = ("button[%.2f,0.2;2.2,0.85;cp_voltar;%s]"):format(x + w - 2.2, F("Voltar"))
	out[#out + 1] = ("button[%.2f,1.15;2.6,0.9;cp_capa_sem;%s]"):format(x, F("Sem capa"))
	out[#out + 1] = ("style[cp_capa_borda;%s]"):format(i3_mineleo.fundo(p.borda and "#8D939B" or nil))
	out[#out + 1] = ("button[%.2f,1.15;3.0,0.9;cp_capa_borda;%s]"):format(x + 2.75, F("Borda dourada"))

	-- Cores
	out[#out + 1] = ("label[%.2f,2.45;%s]"):format(x, F("Cor:"))
	local cores = i3_mineleo.CORES
	local cols = math.max(1, math.floor((w - 3.2 + 0.1) / 1.0))
	for i = 2, #cores do
		local k = i - 1
		local cx = x + ((k - 1) % cols) * 1.0
		local cy = 2.75 + math.floor((k - 1) / cols) * 1.0
		local id = "cp_capa_cor_" .. i
		if p.cor == cores[i][2] then
			out[#out + 1] = ("box[%.2f,%.2f;1,1;#FFFFFF]"):format(cx - 0.05, cy - 0.05)
		end
		out[#out + 1] = ("image_button[%.2f,%.2f;0.9,0.9;%s;%s;]"):format(cx, cy,
			F("blank.png^[noalpha^[colorize:" .. cores[i][2] .. ":255"), id)
		out[#out + 1] = ("tooltip[%s;%s]"):format(id, F(cores[i][1]))
	end
	local rows = math.ceil((#cores - 1) / cols)

	-- Emblemas
	local ey = 2.95 + rows * 1.0
	out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(x, ey, F("Emblema:"))
	local ecols = math.max(1, math.floor((w - 3.2 + 0.1) / 1.25))
	for i, e in ipairs(EMBLEMAS) do
		local cx = x + ((i - 1) % ecols) * 1.25
		local cy = ey + 0.3 + math.floor((i - 1) / ecols) * 1.25
		local id = "cp_capa_emb_" .. i
		if (p.emblema or 1) == i then
			out[#out + 1] = ("box[%.2f,%.2f;1.2,1.2;#FFD54F]"):format(cx - 0.05, cy - 0.05)
		end
		if e[3] and minetest.registered_items[e[3]] then
			out[#out + 1] = ("item_image_button[%.2f,%.2f;1.1,1.1;%s;%s;]"):format(cx, cy, F(e[3]), id)
		else
			out[#out + 1] = ("button[%.2f,%.2f;1.1,1.1;%s;X]"):format(cx, cy, id)
		end
		out[#out + 1] = ("tooltip[%s;%s]"):format(id, F(e[1]))
	end

	-- Previa da capa
	local tex = textura(p)
	if tex then
		out[#out + 1] = ("image[%.2f,2.75;2.6,5.2;%s]"):format(x + w - 2.7, F(tex))
	else
		out[#out + 1] = ("label[%.2f,3.2;%s]"):format(x + w - 2.9, F("Escolha uma cor"))
	end
	out[#out + 1] = ("label[%.2f,%.2f;%s]"):format(x, H - 0.6,
		F("A capa balança quando você anda, corre ou cai."))
end)

i3_mineleo.register_fields(function(player, s, f)
	if s.view ~= "capa" then return false end
	local p = prefs(player)
	local mudou = false
	if f.cp_capa_sem then
		cache[player:get_player_name()] = {}
		mudou = true
	elseif f.cp_capa_borda then
		p.borda = not p.borda or nil
		if not p.cor then p.cor = "#7B1F2B" end
		mudou = true
	else
		for k in pairs(f) do
			local ci = tonumber(k:match("^cp_capa_cor_(%d+)$"))
			if ci and i3_mineleo.CORES[ci] and i3_mineleo.CORES[ci][2] then
				p.cor = i3_mineleo.CORES[ci][2]
				mudou = true
				break
			end
			local ei = tonumber(k:match("^cp_capa_emb_(%d+)$"))
			if ei and EMBLEMAS[ei] then
				p.emblema = ei > 1 and ei or nil
				if not p.cor then p.cor = "#7B1F2B" end
				mudou = true
				break
			end
		end
	end
	if mudou then
		save(player)
		aplicar(player)
		return true
	end
	return false
end)

minetest.register_chatcommand("capa_ajuste", {
	params = "<altura> <distancia> [inverter]",
	description = "Ajusta onde a capa fica nas costas (decimos de bloco a partir do quadril)",
	privs = { server = true },
	func = function(name, param)
		local y, z, inv = param:match("^%s*(%-?[%d%.]+)%s+(%-?[%d%.]+)%s*(%a*)%s*$")
		if not y then
			local cy, cz, ci = conf()
			return false, ("Uso: /capa_ajuste <altura> <distancia> [inverter]. Agora: %.1f %.1f%s")
				:format(cy, cz, ci and " inverter" or "")
		end
		storage:set_string("y", y)
		storage:set_string("z", z)
		storage:set_string("inv", inv == "inverter" and "1" or "")
		for _, pl in ipairs(minetest.get_connected_players()) do aplicar(pl) end
		return true, "Capa ajustada para todos."
	end,
})
