//SCP-173, nothing more need be said
/mob/living/simple_animal/scp_173
	name = "SCP-173"
	desc = "It's some kind of hastily-painted human-size stone sculpture. Just looking at it makes you feel nervous."
	icon = 'icons/mob/scp.dmi'
	icon_state = "sculpture"
	icon_living = "sculpture"
	icon_dead = "sculpture"
	health = 500
	maxHealth = 500
	emote_hear = list("makes a faint scraping sound")
	emote_see = list("twitches slightly", "shivers")
	response_help  = "touches the"
	response_disarm = "pushes the"
	response_harm   = "hits the"
	meat_type = null
	see_in_dark = 8 //Needs to see in darkness to snap in darkness
	mob_property_flags = MOB_SUPERNATURAL|MOB_CONSTRUCT
	status_flags = CANSTUN|CANKNOCKDOWN|CANPARALYSE|CANPUSH|UNPACIFIABLE

	var/response_snap = "snapped the neck of" //Past tense because it "happened before you could see it"
	var/response_snap_target = "In the blink of an eye, something grabs you and snaps your neck!"
	var/snap_sound = list('sound/scp/firstpersonsnap.ogg','sound/scp/firstpersonsnap2.ogg','sound/scp/firstpersonsnap3.ogg')
	var/scare_sound = list('sound/scp/scare1.ogg','sound/scp/scare2.ogg','sound/scp/scare3.ogg','sound/scp/scare4.ogg')	//Boo
	var/hibernate = 0 //Disables SCP until toggled back to 0
	var/scare_played = 0 //Did we rape everyone's ears yet ?
	var/obj/machinery/atmospherics/unary/vent_pump/entry_vent //Graciously stolen from spider code
	var/turf/target_turf

	var/scare_cooldown
	var/scare_cooldown_time = 5 SECONDS
	blooded = FALSE

/mob/living/simple_animal/scp_173/New()
	. = ..()
	// The old Life() never called the base Life(), so the statue never took the
	// random wander step; it only strolls through handle_idle().
	set_ai_tree(bt_scp_tree(), wander_root = FALSE)

/mob/living/simple_animal/scp_173/death(var/gibbed = FALSE)
	if(!gibbed)
		gib()

//Check if any human mob can see SPC-173, including darkness exception
/mob/living/simple_animal/scp_173/proc/check_los()

	var/observed = 0

	//If SCP-173 is in darkness, nothing can see it
	var/turf/T = get_turf(src)
	var/in_darkness = 0
	if(istype(T, /turf/simulated)) //Simulated turfs only
		var/turf/simulated/sim = T
		if(!sim.affecting_lights || !sim.affecting_lights.len) //Check if lights are affecting us (otherwise darkness, obviously)
			in_darkness = 1

	//Humans can observe SCP-173. If a single human observes him, he's observed for everyone
	//Note that humans have a 180 degrees field of vision for the purposes of this proc
	for(var/mob/living/carbon/human/H in view(7, src))
		if(H.stat)
			continue
		var/x_diff = H.x - src.x
		var/y_diff = H.y - src.y
		if(y_diff != 0) //If we are not on the same vertical plane (up/down), mob is either above or below src
			if(y_diff < 0 && H.dir == NORTH) //Mob is below src and looking up
				observed = 1
				break
			else if(y_diff > 0 && H.dir == SOUTH) //Mob is above src and looking down
				observed = 1
				break
		if(x_diff != 0) //If we are not on the same horizontal plane (left/right), mob is either left or right of src
			if(x_diff < 0 && H.dir == EAST) //Mob is left of src and looking right
				observed = 1
				break
			else if(x_diff > 0 && H.dir == WEST) //Mob is right of src and looking left
				observed = 1
				break

	if(observed && !in_darkness) //Is someone looking at us, given that they can see us ?
		return 0 //Try again when we get a chance
	return 1 //Success, let's move

/// Nearest conscious human SCP-173 can see, or null.
/mob/living/simple_animal/scp_173/proc/find_nearest_conscious_human()
	var/mob/living/carbon/human/best = null
	for(var/mob/living/carbon/human/H in view(7, src))
		if(H.stat != CONSCIOUS)
			continue
		if(!best || get_dist(src, H) < get_dist(src, best))
			best = H
	return best

/*
 * Behavior tree leaves. Life() used to do the player/hibernate/LoS gates and
 * then pick target vs idle; the tree now owns that decision and calls the same
 * action procs (handle_target/handle_idle).
 */

/datum/bt_node/ai_behavior/scp_action
/datum/bt_node/ai_behavior/scp_action/proc/get_scp(datum/ai_controller/controller)
	var/mob/living/simple_animal/scp_173/scp = controller.pawn
	if(!istype(scp, /mob/living/simple_animal/scp_173) || QDELETED(scp))
		return null
	return scp

/// Fails while a player controls SCP-173 or it is hibernating. The statue's whole
/// AI (the sight check, the snap, the search for a victim) ran once per 2 s
/// Life() tick, so the gate also lets the tree through once every 2 s.
/datum/bt_node/ai_behavior/scp_action/scp_active_gate
	var/datum/ai_interval/think_interval = null

/datum/bt_node/ai_behavior/scp_action/scp_active_gate/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/simple_animal/scp_173/scp = get_scp(controller)
	if(!scp)
		return AI_BEHAVIOR_FAILED
	if(!think_interval)
		think_interval = new
	if(!think_interval.due(seconds_per_tick, 2 SECONDS))
		return AI_BEHAVIOR_FAILED
	if(scp.mind || scp.client || scp.key || scp.ckey)
		return AI_BEHAVIOR_FAILED
	if(scp.hibernate)
		return AI_BEHAVIOR_FAILED
	return AI_BEHAVIOR_SUCCEEDED

/// Fails while a human can see SCP-173 (darkness still counts as unobserved).
/datum/bt_node/ai_behavior/scp_action/scp_los_gate
/datum/bt_node/ai_behavior/scp_action/scp_los_gate/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/simple_animal/scp_173/scp = get_scp(controller)
	if(!scp || !scp.check_los())
		return AI_BEHAVIOR_FAILED
	return AI_BEHAVIOR_SUCCEEDED

/// Snaps the neck of a conscious human sharing SCP-173's turf.
/datum/bt_node/ai_behavior/scp_action/scp_snap_adjacent
/datum/bt_node/ai_behavior/scp_action/scp_snap_adjacent/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/simple_animal/scp_173/scp = get_scp(controller)
	if(!scp)
		return AI_BEHAVIOR_FAILED
	for(var/mob/living/carbon/human/M in get_turf(scp))
		if(M.stat == CONSCIOUS && scp.check_los())
			scp.snap_neck(M)
			return AI_BEHAVIOR_SUCCEEDED
	return AI_BEHAVIOR_FAILED

/// Dashes to the nearest conscious human.
/datum/bt_node/ai_behavior/scp_action/scp_chase
/datum/bt_node/ai_behavior/scp_action/scp_chase/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/simple_animal/scp_173/scp = get_scp(controller)
	if(!scp)
		return AI_BEHAVIOR_FAILED
	var/mob/living/carbon/human/target = scp.find_nearest_conscious_human()
	if(!target)
		return AI_BEHAVIOR_FAILED
	scp.handle_target(target)
	return AI_BEHAVIOR_SUCCEEDED

/// When nobody is around: random stroll or vent travel. handle_idle() may sleep
/// while sliding into a vent, so it runs in the async action context.
/datum/bt_node/ai_behavior/scp_action/scp_idle
/datum/bt_node/ai_behavior/scp_action/scp_idle/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/simple_animal/scp_173/scp = get_scp(controller)
	if(!scp)
		return AI_BEHAVIOR_FAILED
	if(scp.find_nearest_conscious_human())
		return AI_BEHAVIOR_FAILED
	return AI_BEHAVIOR_ASYNC

/datum/bt_node/ai_behavior/scp_action/scp_idle/async_perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/simple_animal/scp_173/scp = get_scp(controller)
	if(!scp)
		return AI_BEHAVIOR_FAILED
	scp.handle_idle()
	return AI_BEHAVIOR_SUCCEEDED

/// Player gate, sight gate, then snap -> chase -> idle.
/proc/bt_scp_tree()
	return list(
		BT_DESC_TYPE = /datum/bt_node/composite/sequence,
		BT_DESC_CHILDREN = list(
			list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/scp_action/scp_active_gate),
			list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/scp_action/scp_los_gate),
			list(
				BT_DESC_TYPE = /datum/bt_node/composite/selector,
				BT_DESC_CHILDREN = list(
					list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/scp_action/scp_snap_adjacent),
					list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/scp_action/scp_chase),
					list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/scp_action/scp_idle),
				),
			),
		),
	)

/mob/living/simple_animal/scp_173/proc/handle_target(var/atom/target)

	if(scare_cooldown > world.time)
		return

	if(!istype(target)) //Sanity
		return

	if(!check_los())
		return

	canmove = 0
	//Send the warning that SCP is homing in
	target_turf = get_turf(target)
	if(!scare_played && ishuman(target)) //Let's minimize the spam
		playsound(src, pick(scare_sound), 100, 1, -1)
		scare_played = 1
		spawn(50)
			scare_played = 0

	//Rampage along a path to get to them, in the blink of an eye
	var/turf/next_turf = get_step_towards(src, target)
	var/num_turfs = get_dist(src,target)
	spawn()
		while(get_turf(src) != target_turf && num_turfs > 0)
			if(!check_los()) //Something is looking at us now
				break
			if(!next_turf.Cross(src, next_turf)) //We can't pass through our planned path
				break
			for(var/obj/structure/window/W in next_turf)
				W.shatter()
				sleep(5)
			for(var/obj/structure/table/O in next_turf)
				O.ex_act(1)
				sleep(5)
			for(var/obj/structure/closet/C in next_turf)
				C.ex_act(1)
				sleep(5)
			for(var/obj/structure/grille/G in next_turf)
				G.ex_act(1)
				sleep(5)
			for(var/obj/machinery/door/airlock/A in next_turf)
				if(A.welded || A.locked) //Snowflakey code to take in account bolts and welding
					break
				A.open()
				sleep(5)
			for(var/obj/machinery/door/D in next_turf)
				D.open()
				sleep(5)
			if(!next_turf.Cross(src, next_turf)) //Once we cleared everything we could, check one last time if we can pass
				break
			forceMove(next_turf)
			dir = get_dir(src, target)
			next_turf = get_step(src, get_dir(next_turf,target))
			num_turfs--
		target_turf = null
		canmove = 1

	scare_cooldown = world.time + scare_cooldown_time

/mob/living/simple_animal/scp_173/proc/handle_idle()

	if(!check_los())
		return

	if(scare_cooldown > world.time)
		return

	scare_cooldown = world.time + scare_cooldown_time
	//If we're not strangling anyone, take a stroll
	if(prob(25)) //1 in 4 chance of checking out something new
		var/list/turfs = new/list()
		for(var/turf/T in view(7, src))
			if(!istype(T, /turf/simulated/floor))
				continue
			turfs += T
		var/turf/target_turf = safepick(turfs)
		if(!target_turf)
			return
		//Move to our new resting point with celerity
		var/turf/next_turf = get_step_towards(src, target_turf)
		var/num_turfs = get_dist(src, target_turf)
		spawn()
			while(get_turf(src) != target_turf && num_turfs > 0)
				if(!check_los()) //Something is looking at us now
					break
				if(!next_turf.Cross(src, next_turf)) //We can't pass through our planned path
					break
				for(var/obj/structure/window/W in next_turf)
					W.shatter()
					sleep(5)
				for(var/obj/structure/table/O in next_turf)
					O.ex_act(1)
					sleep(5)
				for(var/obj/structure/closet/C in next_turf)
					C.ex_act(1)
					sleep(5)
				for(var/obj/structure/grille/G in next_turf)
					G.ex_act(1)
					sleep(5)
				for(var/obj/machinery/door/airlock/A in next_turf)
					if(A.welded || A.locked) //Snowflakey code to take in account bolts and welding
						break
					A.open()
					sleep(5)
				for(var/obj/machinery/door/D in next_turf)
					D.open()
					sleep(5)
				if(!next_turf.Cross(src, next_turf)) //Once we cleared everything we could, check one last time if we can pass
					break
				forceMove(next_turf)
				dir = get_dir(src, target_turf)
				next_turf = get_step(src, get_dir(next_turf,target_turf))
				num_turfs--
		//Coding note : This is known to allow SCP to end up on tiles that contain obstructing structures (doors, machinery, etc)
		//Although he CAN'T pass through them during normal movement. Will look into a fix soon

	//Do we have a vent ? Good, let's take a look
	for(entry_vent in view(1, src))
		if(prob(90)) //10 % chance to consider a vent, to try and avoid constant vent switching
			return
		visible_message("<span class='danger'>\The [src] starts trying to slide itself into the vent!</span>")
		sleep(50) //Let's stop SCP-173 for five seconds to do his parking job
		if(entry_vent.network && entry_vent.network.normal_members.len)
			var/list/vents = list()
			for(var/obj/machinery/atmospherics/unary/vent_pump/temp_vent in entry_vent.network.normal_members)
				if(!temp_vent.welded)
					vents.Add(temp_vent)
			if(!vents.len)
				entry_vent = null
				return
			if(!check_los()) //Someone started looking at us
				entry_vent = null
				return
			var/obj/machinery/atmospherics/unary/vent_pump/exit_vent = pick(vents)
			spawn()
				visible_message("<span class='danger'>\The [src] suddenly disappears into the vent!</span>")
				var/travel_time = round(get_dist(loc, exit_vent.loc)/2)
				loc = entry_vent
				spawn(travel_time)
					if(!exit_vent || exit_vent.welded)
						forceMove(get_turf(entry_vent))
						entry_vent = null
						visible_message("<span class='danger'>\The [src] suddenly appears from the vent!</span>")
						return

					forceMove(get_turf(exit_vent))
					entry_vent = null
					visible_message("<span class='danger'>\The [src] suddenly appears from the vent!</span>")
		else
			entry_vent = null


//This performs an immediate neck snap check, meant to avoid people cheesing SCP-173 by just running faster than Life() refresh
/mob/living/simple_animal/scp_173/proc/check_snap_neck()
	//See if we're able to strangle anyone
	for(var/mob/living/carbon/human/M in get_turf(src))
		if(M.stat == CONSCIOUS && check_los())
			snap_neck(M)
			break

/mob/living/simple_animal/scp_173/forceMove(atom/destination, step_x = 0, step_y = 0, no_tp = FALSE, harderforce = FALSE, glide_size_override = 0)

	..()
	check_snap_neck()

/mob/living/simple_animal/scp_173/proc/snap_neck(var/mob/living/target)

	if(!check_los())
		return

	if(target && ishuman(target))
		//To prevent movement cheese, SCP snaps necks the second it ends up on the same turf as someone
		//Or in other terms, if SCP decides it had a clean shot for a neck snap at the moment this proc fired, you're good as dead
		target.apply_damage(rand(120, 150), BRUTE, LIMB_HEAD)
		playsound(target.loc, pick(snap_sound), 100, 1, -1)

		//Warn everyone
		visible_message("<span class='danger'>[src] [response_snap] [target]!</span>")
		to_chat(target, "<span class='alert'><b>[response_snap_target]</b> Your vision fades away...</span>")

		//Logging stuff
		target.attack_log += text("\[[time_stamp()]\] <font color='red'>Has had his neck snapped by [src]!</font>")
		log_admin("[target] ([target.ckey]) has had his neck snapped by an active [src].")
		message_admins("ALERT: <A HREF='?_src_=holder;adminplayerobservecoodjump=1;X=[target.x];Y=[target.y];Z=[target.z]'>[target.real_name]</a> has had his neck snapped by an active [src].")


/mob/living/simple_animal/scp_173/to_bump(atom/movable/AM as mob)
	if(!check_los())
		snap_neck(AM)
	..()

/mob/living/simple_animal/scp_173/Bumped(atom/movable/AM as mob, yes)
	if(!check_los())
		snap_neck(AM)

// player control funstuffs below
/mob/living/simple_animal/scp_173/movement_tally_multiplier()
	. = ..()
	. *= 0.1

/mob/living/simple_animal/scp_173/ClickOn(var/atom/A, var/params)
	if(check_los())
		if(Adjacent(A) && is_type_in_list(A,ventcrawl_machinery))
			handle_ventcrawl(A)
		else if(A in view(7, src))
			handle_target(A)

/mob/living/simple_animal/scp_173/Move(NewLoc, Dir, step_x, step_y, glide_size_override)
	if(mind || client || key || ckey) // AI movement already checks LoS
		if(!check_los())
			return
	..()

/mob/living/simple_animal/scp_173/verb/ventcrawl()
	set name = "Crawl through Vent"
	set desc = "Enter an air vent and crawl through the pipe system."
	set category = "Object"
	var/pipe = start_ventcrawl()
	if(pipe)
		handle_ventcrawl(pipe)

/mob/living/simple_animal/scp_173/can_ventcrawl()
	return TRUE
