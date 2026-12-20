-- Estrelas cadentes: de noite, de vez em quando, uma estrela risca o ceu e
-- cai perto do jogador. Quem achar a estrela faz um pedido e ganha moedas.

minetest.register_craftitem("mundo_vivo:estrela", {
	description = "Estrela Cadente\nClique para fazer um pedido!",
	inventory_image = "mundo_vivo_estrela.png",
	wield_image = "mundo_vivo_estrela.png",
	light_source = 10,
	groups = { not_in_creative_inventory = 1 },
	on_use = function(itemstack, user)
		if not user or not user:is_player() then
			return
		end
		local j = user:get_player_name()
		local p = user:get_pos()
		mundo_vivo.brilho({ x = p.x, y = p.y + 1.5, z = p.z }, 60, 2, "#FFF6A0")
		local desejos = mundo_vivo.dados.natal.desejos
		minetest.chat_send_player(j, minetest.colorize("#FFF6A0", "✨ Você fez um pedido para a estrela" ..
			(desejos and #desejos > 0 and (": \"" .. mundo_vivo.texto(desejos, { jogador = j, vila = mundo_vivo.nome_vila(p) }) .. "\"") or "!")))
		mundo_vivo.dar_moedas(j, 8, "pedido para a estrela")
		mundo_vivo.contar(j, "estrelas")
		itemstack:take_item(1)
		return itemstack
	end,
})

local function riscar_ceu(player)
	local p = player:get_pos()
	local ang = math.random() * math.pi * 2
	local inicio = { x = p.x + math.cos(ang) * 60, y = p.y + 70, z = p.z + math.sin(ang) * 60 }
	local vel = { x = -math.cos(ang) * 25, y = -12, z = -math.sin(ang) * 25 }
	minetest.add_particlespawner({
		amount = 120, time = 1.6,
		minpos = inicio, maxpos = inicio,
		minvel = vel, maxvel = vel,
		minexptime = 0.4, maxexptime = 0.8, minsize = 3, maxsize = 5, glow = 14,
		texture = "default_cloud.png^[colorize:#FFF6A0:255",
		playername = player:get_player_name(),
	})
	-- onde cai: 12 a 30 blocos do jogador
	local d = math.random(12, 30)
	local alvo = { x = p.x + math.cos(ang) * d, y = p.y, z = p.z + math.sin(ang) * d }
	minetest.after(2.5, function()
		local chao = mundo_vivo.chao(alvo, 15, 25)
		if not chao then
			return
		end
		minetest.add_item({ x = chao.x, y = chao.y + 0.5, z = chao.z }, "mundo_vivo:estrela")
		minetest.add_particlespawner({
			amount = 200, time = 60,
			minpos = { x = chao.x - 0.3, y = chao.y, z = chao.z - 0.3 },
			maxpos = { x = chao.x + 0.3, y = chao.y + 0.5, z = chao.z + 0.3 },
			minvel = { x = -0.2, y = 1, z = -0.2 }, maxvel = { x = 0.2, y = 3, z = 0.2 },
			minexptime = 1, maxexptime = 2, minsize = 1, maxsize = 2, glow = 14,
			texture = "default_cloud.png^[colorize:#FFF6A0:255",
		})
		local j = player:get_player_name()
		if minetest.get_player_by_name(j) then
			minetest.chat_send_player(j, minetest.colorize("#FFF6A0",
				("✨ Uma ESTRELA CADENTE caiu para o %s, a uns %d passos! Corra pegar e faça um pedido!")
					:format(mundo_vivo.direcao(chao.x - p.x, chao.z - p.z), d)))
		end
	end)
end

local relogio = 0
minetest.register_globalstep(function(dtime)
	relogio = relogio + dtime
	if relogio < 60 then
		return
	end
	relogio = 0
	if not cerebro.e_noite() then
		return
	end
	for _, player in ipairs(minetest.get_connected_players()) do
		local p = player:get_pos()
		-- so ao ar livre e na superficie
		if p.y > -5 and p.y < 200 and math.random() < 0.12 then
			local luz = minetest.get_natural_light and minetest.get_natural_light(vector.round(p), 0.5) or 15
			if luz >= 14 then
				riscar_ceu(player)
			end
		end
	end
end)
