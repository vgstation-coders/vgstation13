// A role that ghosts can take whenever its conditions are met. Adding a subtype is enough to list it in the Ghost Roles window.
/datum/ghost_role
	var/name
	/// One line shown under the name
	var/desc
	/// How long has_place() results are reused for
	var/place_cache_time = 5 SECONDS
	/// z-level => list(world.time the result expires at, result)
	var/list/place_cache = list()

/// Why this ghost can't take the role right now, or null if they can. The window hides roles that return something.
/datum/ghost_role/proc/unavailable_reason(var/mob/dead/observer/O)
	if(!O.client)
		return "You have to be connected."
	if(!world.has_round_started())
		return "The game has not started yet."
	return null

/datum/ghost_role/proc/take(var/mob/dead/observer/O)
	return

/// Whether there is anywhere for a ghost on this z-level to spawn. Call has_place_cached() instead: open windows ask again and again.
/datum/ghost_role/proc/has_place(var/z)
	return TRUE

/datum/ghost_role/proc/has_place_cached(var/z)
	var/list/cached = place_cache["[z]"]
	if(!cached || world.time >= cached[1])
		cached = list(world.time + place_cache_time, has_place(z))
		place_cache["[z]"] = cached
	return cached[2]

/// Tells a ghost who died as a mouse or similar too recently how long they still have to wait
/datum/ghost_role/proc/cooldown_reason(var/mob/dead/observer/O)
	if(!O.client.time_died_as_mouse)
		return null
	var/wait = mouse_respawn_time * 600 - (world.time - O.client.time_died_as_mouse)
	if(wait < 0)
		return null
	return "You may only spawn again as this role more than [mouse_respawn_time] minutes after your death. You have [time2text(wait, "mm:ss")] left."

/datum/ghost_role/mouse
	name = "Mouse"
	desc = "Scurry out of a vent on this level and live off crumbs."

/datum/ghost_role/mouse/unavailable_reason(var/mob/dead/observer/O)
	if(!config.respawn_as_mouse)
		return "Respawning as mouse is disabled."
	. = ..() || cooldown_reason(O)
	if(!. && !has_place_cached(O.z))
		return "Unable to find any unwelded vents to spawn mice at."

/datum/ghost_role/mouse/has_place(var/z)
	for(var/obj/machinery/atmospherics/unary/vent_pump/vent in atmos_machines)
		if(!vent.welded && vent.z == z && vent.canSpawnMice == 1)
			return TRUE
	return FALSE

/datum/ghost_role/mouse/take(var/mob/dead/observer/O)
	O.become_mouse()

/datum/ghost_role/mommi
	name = "MoMMI"
	desc = "Keep the station running as a maintenance robot that stays out of the crew's business."

/datum/ghost_role/mommi/unavailable_reason(var/mob/dead/observer/O)
	if(!config.respawn_as_mommi)
		return "Respawning as MoMMI is disabled."
	. = ..() || cooldown_reason(O)
	if(.)
		return
	if(jobban_isbanned(O, "Mobile MMI"))
		return "You are banned from playing as a MoMMI."
	if(!has_place_cached())
		return "Unable to find any MoMMI Spawners ready to build a MoMMI in the universe. Please try again."

/datum/ghost_role/mommi/has_place(var/z)
	for(var/obj/machinery/mommi_spawner/spawner in machines)
		if(spawner.canSpawn())
			return TRUE
	return FALSE

/datum/ghost_role/mommi/take(var/mob/dead/observer/O)
	O.become_mommi()

/datum/ghost_role/hobo
	name = "Space Hobo"
	desc = "Survive in a shack out on the asteroid."

/datum/ghost_role/hobo/unavailable_reason(var/mob/dead/observer/O)
	if(!config.respawn_as_hobo)
		return "Respawning as Space Hobo is disabled."
	. = ..() || cooldown_reason(O)
	if(!. && hoboamount >= hobostart.len)
		return "The world has enough of these as is."

/datum/ghost_role/hobo/take(var/mob/dead/observer/O)
	O.become_hobo()

/datum/ghost_role/planet_resident
	name = "Planet Resident"
	desc = "Settle on an explored planet as one of its natives."

/datum/ghost_role/planet_resident/unavailable_reason(var/mob/dead/observer/O)
	. = ..()
	if(.)
		return
	var/wait = planet_residents.respawn_wait(O.client)
	if(wait > 0)
		return "You may only spawn again as this role more than [mouse_respawn_time] minutes after your death. You have [time2text(wait, "mm:ss")] left."
	return planet_residents.unavailable_reason()

/datum/ghost_role/planet_resident/take(var/mob/dead/observer/O)
	O.become_planet_resident()

/datum/ghost_role/pai
	name = "pAI"
	desc = "Submit a personality that crew members can download to a personal AI card."

/datum/ghost_role/pai/unavailable_reason(var/mob/dead/observer/O)
	. = ..()
	if(!. && !paiController.check_recruit(O))
		return "Not available. You may have been pAI-banned."

/datum/ghost_role/pai/take(var/mob/dead/observer/O)
	O.pai_signup()
