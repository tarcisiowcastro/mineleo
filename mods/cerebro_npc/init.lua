-- cerebro_npc: vida propria para os moradores das vilas.
--
-- Nada aqui usa IA externa nem internet. A "inteligencia" vem de:
--   * utilidade: cada morador da nota para cada acao possivel conforme as
--     vontades (fome, sono, vontade de conversar, animo), a hora, o perigo
--     por perto e a personalidade, e faz a de nota maior;
--   * personalidade: tracos sorteados que mudam essas notas e o jeito de falar;
--   * memoria: lembra de cada jogador (amizade e lembrancas);
--   * conversa: entende o chat por palavras-chave com peso e responde com
--     falas escritas de antemao (pasta dados/), misturadas com o que lembra.
--
-- REGRA FIXA (guarda.lua): nenhum morador destroi construcao nem corta arvore
-- perto de construcao. Toda escavacao de morador passa pelo guarda.

cerebro = {}
cerebro.storage = minetest.get_mod_storage()

local MP = minetest.get_modpath("cerebro_npc")

local function carregar(nome)
	local ok, t = pcall(dofile, MP .. "/dados/" .. nome .. ".lua")
	if ok and type(t) == "table" then
		return t
	end
	minetest.log("error", "[cerebro_npc] nao consegui carregar dados/" .. nome .. ".lua: " .. tostring(t))
	return {}
end

cerebro.dados = {
	pers = carregar("personalidades"),
	sociais = carregar("falas_sociais"),
	situacao = carregar("falas_situacao"),
	intencoes = carregar("intencoes"),
	missoes = carregar("missoes"),
	mundo = carregar("mundo"),
}

dofile(MP .. "/util.lua")
dofile(MP .. "/guarda.lua")
dofile(MP .. "/vilas.lua")
dofile(MP .. "/mente.lua")
dofile(MP .. "/conversa.lua")
dofile(MP .. "/missoes.lua")
dofile(MP .. "/festa.lua")
dofile(MP .. "/menu.lua")

minetest.log("action", "[cerebro_npc] carregado")
