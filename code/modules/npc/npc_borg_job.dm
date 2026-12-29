/datum/npc_borg_job
	var/datum/npc_borg_brain/brain
	var/mob/living/silicon/robot/body
	var/job_id = null
	var/job_name = "Idle"

/datum/npc_borg_job/New(var/datum/npc_borg_brain/new_brain)
	brain = new_brain
	if(brain)
		body = brain.body
	..()

/datum/npc_borg_job/Destroy()
	brain = null
	body = null
	return ..()

/datum/npc_borg_job/proc/work()
	return

/datum/npc_borg_job/proc/can_run_here()
	return TRUE

/datum/npc_borg_job/proc/halts_on_emag()
	return FALSE

/datum/npc_borg_job/proc/allow_unsafe_actions()
	return FALSE

/datum/npc_borg_job/proc/on_brain_state_changed()
	return

/datum/npc_borg_job/proc/is_active()
	return FALSE
