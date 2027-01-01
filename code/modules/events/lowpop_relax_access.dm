/datum/event/relaxed_access_lowpop
	endWhen = 2 //because we don't want it to end naturally, unless there's more players that join
	oneShot = 1 //redundant, but might as well put it here for extra insurance.
	var/ending=FALSE
	
	
/datum/event/relaxed_access_lowpop/can_start(var/list/active_with_role)
	return 0

/datum/event/relaxed_access_lowpop/start()
	command_alert(/datum/command_alert/relax_access_start)
	..()

/datum/event/relaxed_access_lowpop/tick()
	if(!ending)
		endWhen=activeFor+2 //do not end normally
		//check for crew
		var/clientcount=0
		for(var/client/C in clients)
			//only count clients if they've a mob and they're not in centcomm (because clients are placed at centcomm for the loading screen)
			if(C.mob && (C.mob.z != map.zCentcomm))
				if(istype(C.mob,/mob/dead)) //check if they're a player who got owned or just a neverplayer obsgang
					if(C.mob.mind.current && !istype(C.mob.mind.current,/mob/dead)) //check previous body
						clientcount++
				else
					clientcount++
		if(clientcount>config.lowpop_access_relaxation_end_threshold)
			endWhen=activeFor+30 //give a minute for crew to leave the areas.
			command_alert(/datum/command_alert/relax_access_end)
			ending=TRUE
	..()