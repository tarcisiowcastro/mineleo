-- village_populate: mg_villages already computes a full population per
-- village (name, bed position, occupation) for its own bookkeeping, but
-- never spawns anything for it unless a "mob_world_interaction" provider
-- mod is installed (there isn't one that fits our mob stack). This mod
-- reads that same data and spawns an actual working_villages villager on
-- each bed, so generated villages end up with visible residents instead
-- of empty houses.
--
-- Runs automatically: once ~30s after startup (covers villages that were
-- already generated before this mod existed) and then every 5 minutes
-- (covers villages mg_villages generates from then on, as players
-- explore new terrain). Also exposed as /povoar_vilas for an on-demand
-- pass. Idempotent via mod storage: a village already populated is never
-- re-spawned into on a later pass or after a server restart.

local storage = minetest.get_mod_storage()

local function village_key(v)
	return tostring(v.vx) .. ":" .. tostring(v.vz)
end

local function is_populated(key)
	return storage:get_int("done_" .. key) == 1
end

local function mark_populated(key)
	storage:set_int("done_" .. key, 1)
end

local genders = { "working_villages:villager_male", "working_villages:villager_female" }

-- The stock villagers have no default job.  An empty job slot means their
-- coroutine never starts, which leaves every generated resident frozen.
-- This deliberately modest job gives all residents a useful, safe routine:
-- they collect loose resources, make short trips around their own home and
-- rest at night.  It does not dig, build, or alter player creations.
local RESIDENT_JOB = "village_populate:resident"

working_villages.register_job(RESIDENT_JOB, {
	description = "morador da vila",
	long_description = "Cuida da vila, recolhe recursos próximos e segue uma rotina diária.",
	inventory_image = "default_paper.png",
	jobfunc = function(self)
		local home = self:get_job_data("home") or self.object:get_pos()
		self:set_job_data("home", home)

		while true do
			local time = minetest.get_timeofday()
			if time < 0.20 or time > 0.78 then
				self:set_displayed_action("descansando em casa")
				self:go_to(home)
				self:delay(80)
			else
				self:set_displayed_action("cuidando da vila")
				-- Pick up dropped resources before starting another local errand.
				self:collect_nearest_item_by_condition(function()
					return true
				end, { x = 8, y = 3, z = 8 })

				local target = {
					x = home.x + math.random(-7, 7),
					y = home.y,
					z = home.z + math.random(-7, 7),
				}
				self:set_displayed_action("fazendo tarefas pela vila")
				self:go_to(target)
				self:delay(50)
			end
		end
	end,
})

local function give_resident_job(entity, home)
	if not entity or not entity.get_inventory then
		return false
	end
	local inv = entity:get_inventory()
	if not inv or not inv:is_empty("job") then
		return false
	end
	-- Assign the slot and start the coroutine ourselves. Inventory callbacks
	-- are only guaranteed for player actions, not for Lua-side inventory edits.
	inv:set_stack("job", 1, ItemStack(RESIDENT_JOB))
	if inv:get_stack("job", 1):get_name() ~= RESIDENT_JOB then
		return false
	end
	entity:set_job_data("home", vector.new(home))
	entity.job_thread = coroutine.create(working_villages.registered_jobs[RESIDENT_JOB].jobfunc)
	entity:set_displayed_action("acordando para a rotina")
	entity:set_state_info("Estou cuidando da vila.")
	return true
end

local function spawn_resident(pos, label)
	local spawn_pos = { x = pos.x + 0.5, y = pos.y + 0.5, z = pos.z + 0.5 }
	local obj = minetest.add_entity(spawn_pos, genders[math.random(2)], "")
	if not obj then
		return false
	end
	local entity = obj:get_luaentity()
	if not entity then
		obj:remove()
		return false
	end
	entity.owner_name = "working_villages:self_employed"
	if label and label ~= "" then
		obj:set_nametag_attributes({ text = label })
	end
	-- Let on_activate finish creating the detached inventory before assigning
	-- the job. This also keeps the behaviour correct across Luanti versions.
	minetest.after(0, function()
		if obj:get_luaentity() == entity then
			give_resident_job(entity, spawn_pos)
			entity:update_infotext()
		end
	end)
	return true
end

-- Existing villages were marked populated by older releases, so they will
-- never pass through spawn_resident again. Repair idle residents as their
-- map blocks load, without creating another NPC or changing named jobs.
local function activate_idle_residents()
	local repaired = 0
	for _, player in ipairs(minetest.get_connected_players()) do
		for _, obj in ipairs(minetest.get_objects_inside_radius(player:get_pos(), 128)) do
			local entity = obj:get_luaentity()
			if entity and (entity.name == genders[1] or entity.name == genders[2]) then
				if give_resident_job(entity, obj:get_pos()) then
					repaired = repaired + 1
					entity:update_infotext()
				end
			end
		end
	end
	if repaired > 0 then
		minetest.log("action", "[village_populate] activated " .. repaired .. " idle resident(s)")
	end
end

-- spawns residents for a single village table (as stored in
-- mg_villages.all_villages), staggered one per game step so a
-- village with many beds doesn't spawn everything in the same tick
local function populate_village(v, on_done)
	local key = village_key(v)
	if is_populated(key) then
		if on_done then on_done(0) end
		return
	end

	local beds = {}
	local bpos_list = v.to_add_data and v.to_add_data.bpos
	if bpos_list then
		for _, bpos in ipairs(bpos_list) do
			if bpos.beds then
				for _, bed in ipairs(bpos.beds) do
					if bed.x and bed.first_name then
						table.insert(beds, bed)
					end
				end
			end
		end
	end

	mark_populated(key)
	if #beds == 0 then
		if on_done then on_done(0) end
		return
	end

	local spawned = 0
	for i, bed in ipairs(beds) do
		minetest.after(i * 0.2, function()
			local label = (bed.title and (bed.title .. " ") or "") .. bed.first_name
			if spawn_resident({ x = bed.x, y = bed.y, z = bed.z }, label) then
				spawned = spawned + 1
			end
			if i == #beds and on_done then
				on_done(spawned)
			end
		end)
	end
end

local function populate_all(requester)
	if not mg_villages.all_villages then
		return
	end

	local villages = {}
	for _, v in pairs(mg_villages.all_villages) do
		table.insert(villages, v)
	end

	local villages_done, residents_done = 0, 0
	local pending = #villages
	if pending == 0 then
		if requester then
			minetest.chat_send_player(requester, "Nenhuma vila conhecida ainda.")
		end
		return
	end

	for _, v in ipairs(villages) do
		populate_village(v, function(spawned)
			if spawned > 0 then
				villages_done = villages_done + 1
				residents_done = residents_done + spawned
			end
			pending = pending - 1
			if pending == 0 then
				minetest.log("action", "[village_populate] populated " .. villages_done ..
					" village(s) with " .. residents_done .. " resident(s)")
				if requester then
					minetest.chat_send_player(requester, "Povoadas " .. villages_done ..
						" vila(s) com " .. residents_done .. " morador(es).")
				end
			end
		end)
	end
end

minetest.register_chatcommand("povoar_vilas", {
	description = "Spawna moradores em toda vila do mg_villages que ainda esteja vazia.",
	privs = { server = true },
	func = function(name)
		populate_all(name)
		return true, "Processando..."
	end,
})

-- mineleo.vilas_intervalo: minutos entre passadas automaticas (0 = so manual)
local function periodic_pass()
	activate_idle_residents()
	local minutos = tonumber(minetest.settings:get("mineleo.vilas_intervalo")) or 5
	if minutos > 0 then
		populate_all(nil)
	end
	minetest.after(math.max(1, minutos) * 60, periodic_pass)
end

minetest.after(30, periodic_pass)

minetest.register_on_joinplayer(function()
	-- Entities only exist while their map block is loaded. Run just after the
	-- player arrives so legacy villagers near the player wake up promptly.
	minetest.after(3, activate_idle_residents)
end)
