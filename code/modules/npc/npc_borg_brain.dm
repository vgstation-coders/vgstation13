/datum/npc_borg_brain
	var/mob/living/silicon/robot/body
	var/datum/npc_actor/actor
	var/datum/npc_borg_job/job
	var/halted = FALSE
	var/halt_reason = null
	var/paused = FALSE
	var/next_run_time = 0
	var/last_think_ms = 0
	var/tick_count = 0
	var/think_count = 0
	var/last_error = "-"

/datum/npc_borg_brain/New(var/mob/living/silicon/robot/new_body, var/job_type)
	body = new_body
	actor = new /datum/npc_actor(body)
	actor.owner = src
	if(job_type)
		job = new job_type(src)
	..()

/datum/npc_borg_brain/Destroy()
	halt("brain deleted")
	QDEL_NULL(job)
	QDEL_NULL(actor)
	body = null
	return ..()

/datum/npc_borg_brain/proc/is_schedulable()
	return !halted && !paused && body && !body.gcDestroyed && (!job || job.is_active())

/datum/npc_borg_brain/proc/start()
	if(!body || body.gcDestroyed || halted)
		return FALSE
	body.register_event(/event/living_login, src, nameof(src::on_login()))
	body.register_event(/event/death, src, nameof(src::on_death()))
	if(SSnpc_units)
		SSnpc_units.sync_unit(src)
	if(job)
		job.on_brain_state_changed()
	return TRUE

/datum/npc_borg_brain/proc/on_login(mob/user)
	halt("client joined; handing over the shell")

/datum/npc_borg_brain/proc/on_death(mob/user, body_destroyed)
	halt("chassis destroyed")

/datum/npc_borg_brain/proc/halt(var/reason)
	if(halted)
		return
	halted = TRUE
	halt_reason = reason
	if(SSnpc_units)
		SSnpc_units.units -= src
		SSnpc_units.refresh_scheduling()
	if(body && !body.gcDestroyed)
		body.unregister_event(/event/living_login, src, nameof(src::on_login()))
		body.unregister_event(/event/death, src, nameof(src::on_death()))
	if(job)
		job.on_brain_state_changed()
	log_game("[NPC_TRACE_PREFIX] unit [body ? body.name : "?"] stopped: [reason]")

/datum/npc_borg_brain/proc/set_paused(var/new_paused)
	paused = new_paused ? TRUE : FALSE
	if(!paused)
		next_run_time = 0
	if(SSnpc_units)
		SSnpc_units.sync_unit(src)
	if(job)
		job.on_brain_state_changed()

/datum/npc_borg_brain/proc/tick()
	tick_count++
	next_run_time = 0
	var/t0 = REALTIMEOFDAY
	if(!halted)
		if(!body || body.gcDestroyed)
			halt("chassis gone")
		else if(body.client)
			halt("client joined; handing over the shell")
		else if(body.stat == DEAD)
			halt("chassis destroyed")
		else if(body.emagged && job && job.halts_on_emag())
			halt("chassis emagged")
		else if(!paused && body.get_cell() && !body.lockdown && !body.incapacitated() && (!job || job.can_run_here()))
			if(!body.attack_delayer.blocked())
				think_count++
				if(job)
					job.work()
				if(actor && actor.last_error && actor.last_error != "-")
					last_error = actor.last_error
	last_think_ms = (REALTIMEOFDAY - t0) * NPC_TICK_TO_MS
