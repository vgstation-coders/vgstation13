var/datum/subsystem/mob/SSmob

/// How many tiles past a vault's edge a living player wakes its mobs. Wider than the view, so they are running before anyone sees them.
#define VAULT_WAKE_RANGE 20

/datum/subsystem/mob
	name          = "Mob"
	wait          = 2 SECONDS
	flags         = SS_NO_INIT | SS_KEEP_TIMING
	priority      = SS_PRIORITY_MOB
	display_order = SS_DISPLAY_MOB

	var/list/currentrun
	var/paused = 0 // Count of mobs skipped due to inactive virtual z-levels or idle vaults
	/// Footprints of the vaults with no living player near them this run, indexed by z-level. Null if there are none.
	var/list/idle_vault_bounds


/datum/subsystem/mob/New()
	NEW_SS_GLOBAL(SSmob)


/datum/subsystem/mob/stat_entry()
	..("P:[mob_list.len] | Paused:[paused]")


/datum/subsystem/mob/fire(resumed = FALSE)
	if (!resumed)
		currentrun = mob_list.Copy()
		paused = 0
		update_vlevels()
		idle_vault_bounds = get_idle_vault_bounds()

	while (currentrun.len)
		var/mob/M = currentrun[currentrun.len]
		currentrun.len--

		if (!M || M.gcDestroyed || M.timestopped)
			continue

		// Skip processing non-player mobs on virtual z-levels without players, or in vaults no player is near
		if(istype(M,/mob/living))
			if (is_paused(M))
				paused++
				continue

		M.Life()

		if (MC_TICK_CHECK)
			return

/// Works out which vLevels run: those with a living player on them, now or within VZ_PAUSE_DELAY, and those that never pause.
/datum/subsystem/mob/proc/update_vlevels()
	for(var/client/C in clients)
		if(!isliving(C.mob))
			continue
		var/datum/virtual_z/V = C.mob.get_virtual_z()
		if(V)
			V.last_occupied = world.time

	// On maps where the crew lives on a ship, the ship is the station: it keeps running with everyone off it
	var/datum/virtual_z/ship_v = map.ship_shuttle?.linked_port?.get_virtual_z()
	if(ship_v)
		ship_v.last_occupied = world.time

	for(var/datum/virtual_z/V in map.vLevels)
		V.update_status()
	for(var/datum/virtual_z/V in map.systemVLevels)
		V.update_status()

/// Whether the mob is skipped: it has no player, and is on a paused vLevel or in a vault no player is near.
/datum/subsystem/mob/proc/is_paused(mob/living/L)
	if(L.client)
		return FALSE
	var/turf/T = get_turf(L)
	if(T?.v && !T.v.active)
		return TRUE
	return idle_vault_bounds && in_idle_vault(L)

/**
 * Returns the footprints of the vaults that no living player is within VAULT_WAKE_RANGE of, as a list indexed by z-level
 * holding lists of list(x1, y1, x2, y2). Returns null if every vault has a player near it.
 *
 * Space vaults share the station's vLevels, which never pause, so this does for them what vLevel pausing does for planets.
 */
/datum/subsystem/mob/proc/get_idle_vault_bounds()
	var/list/player_turfs = list()
	for(var/client/C in clients)
		if(!isliving(C.mob))
			continue
		var/turf/T = get_turf(C.mob)
		if(T)
			player_turfs += T

	var/list/idle
	for(var/datum/map_element/vault/V in existing_vaults)
		var/list/B = V.pause_bounds
		if(!B)
			continue
		var/z = B[5]
		var/x1 = B[1] - VAULT_WAKE_RANGE
		var/y1 = B[2] - VAULT_WAKE_RANGE
		var/x2 = B[3] + VAULT_WAKE_RANGE
		var/y2 = B[4] + VAULT_WAKE_RANGE
		var/player_near = FALSE
		for(var/turf/T as anything in player_turfs)
			if(T.z == z && T.x >= x1 && T.x <= x2 && T.y >= y1 && T.y <= y2)
				player_near = TRUE
				break
		if(player_near)
			continue
		if(!idle)
			idle = new /list(world.maxz)
		var/list/on_z = idle[z]
		if(!on_z)
			on_z = list()
			idle[z] = on_z
		on_z[++on_z.len] = B
	return idle

/// Whether the mob stands inside one of the vaults in idle_vault_bounds.
/datum/subsystem/mob/proc/in_idle_vault(mob/living/L)
	var/turf/T = isturf(L.loc) ? L.loc : get_turf(L)
	if(!T || T.z > idle_vault_bounds.len)
		return FALSE
	var/list/on_z = idle_vault_bounds[T.z]
	if(!on_z)
		return FALSE
	var/x = T.x
	var/y = T.y
	for(var/list/B as anything in on_z)
		if(x >= B[1] && x <= B[3] && y >= B[2] && y <= B[4])
			return TRUE
	return FALSE

#undef VAULT_WAKE_RANGE
