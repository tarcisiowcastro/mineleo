local storage = core.get_mod_storage()

-- Desligado por padrao (o dia e a noite se alternam); o admin pode
-- ligar com /dia_fixo on e o estado persiste entre reinicios.
local enabled = storage:get_string("enabled_v2") == "true"

-- Hora do dia fixo (0 a 24): mineleo.dia_fixo_hora (padrao 12 = meio-dia).
local function noon()
	local h = tonumber(core.settings:get("mineleo.dia_fixo_hora")) or 12
	return (math.max(0, math.min(24, h)) / 24) % 1
end
local timer = 0

core.register_globalstep(function(dtime)
	if not enabled then
		return
	end
	timer = timer + dtime
	if timer < 5 then
		return
	end
	timer = 0
	core.set_timeofday(noon())
end)

core.register_on_joinplayer(function()
	if enabled then
		core.set_timeofday(noon())
	end
end)

core.register_chatcommand("dia_fixo", {
	params = "<on|off>",
	description = "Liga ou desliga o dia fixo (sem param, mostra o estado)",
	privs = { server = true },
	func = function(_, param)
		if param == "on" then
			enabled = true
			storage:set_string("enabled_v2", "true")
			core.set_timeofday(noon())
			return true, "Dia fixo ligado"
		elseif param == "off" then
			enabled = false
			storage:set_string("enabled_v2", "false")
			return true, "Dia fixo desligado (o tempo volta a correr)"
		end
		return true, "Dia fixo esta " .. (enabled and "ligado" or "desligado") .. ". Use /dia_fixo on|off"
	end,
})
