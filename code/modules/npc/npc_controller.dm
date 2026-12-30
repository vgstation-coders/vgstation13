/datum/npc_controller
	// Shared scheduling base for SAMMI and borg-brain controllers.
	var/mob/living/silicon/robot/body = null
	var/next_run_time = 0
	var/last_think_ms = 0

/datum/npc_controller/New(var/mob/living/silicon/robot/new_body)
	if(new_body)
		body = new_body
	if(SSnpc_units)
		SSnpc_units.sync_unit(src)
	..()

/datum/npc_controller/Destroy()
	if(SSnpc_units)
		SSnpc_units.units -= src
		SSnpc_units.refresh_scheduling()
	return ..()

/datum/npc_controller/proc/is_schedulable()
	return FALSE

/datum/npc_controller/proc/tick()
	return
