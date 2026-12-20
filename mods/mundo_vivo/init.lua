-- mundo_vivo: novidades para a familia brincar.
-- Tudo roda no servidor, sem IA externa. Os textos ficam em dados/.

mundo_vivo = {}
mundo_vivo.storage = minetest.get_mod_storage()

local MP = minetest.get_modpath("mundo_vivo")

local function carregar(nome)
	local ok, t = pcall(dofile, MP .. "/dados/" .. nome .. ".lua")
	if ok and type(t) == "table" then
		return t
	end
	minetest.log("error", "[mundo_vivo] nao consegui carregar dados/" .. nome .. ".lua: " .. tostring(t))
	return {}
end

mundo_vivo.dados = {
	natal = carregar("natal"),
	quiz = carregar("quiz"),
	aventura = carregar("aventura"),
}

for _, arquivo in ipairs({ "util", "moedas", "npc_simples", "tesouro", "quiz", "loja",
		"estrelas", "natal", "lago", "navio", "auto" }) do
	dofile(MP .. "/" .. arquivo .. ".lua")
end

minetest.log("action", "[mundo_vivo] carregado")
