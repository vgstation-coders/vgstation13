/mob/living/simple_animal/hostile
	faction = "hostile"
	stop_automated_movement_when_pulled = 0
	environment_smash_flags = SMASH_LIGHT_STRUCTURES | SMASH_CONTAINERS	//defines are in simple_animal_defines.dm

	var/atom/target // /vg/ edit:  Removed type specification so spiders can target doors.
	var/attack_same = 0 //Set us to 1 to allow us to attack our own faction, or 2, to only ever attack our own faction
	var/ranged = 0
	var/doubleshot = 0
	var/rapid = 0
	var/projectiletype
	var/projectilesound
	var/casingtype
	var/move_to_delay = 2 //delay for the movement when chasing a target. higher = slower movement.
	var/list/friends = list()
	var/vision_range = 9 //How big of an area to search for targets in, a vision of 9 attempts to find targets as soon as they walk into screen view

	var/aggro_vision_range = 9 //If a mob is aggro, we search in this radius. Defaults to 9 to keep in line with original simple mob aggro radius
	var/idle_vision_range = 9 //If a mob is just idling around, it's vision range is limited to this. Defaults to 9 to keep in line with original simple mob aggro radius
	var/ranged_message = "fires" //Fluff text for ranged mobs
	var/ranged_cooldown = 0 //What the starting cooldown is on ranged attacks
	var/ranged_cooldown_cap = 3 //What ranged attacks, after being used are set to, to go back on cooldown, defaults to 3 life() ticks
	var/retreat_distance = null //If our mob runs from players when they're too close, set in tile distance. By default, mobs do not retreat.
	var/minimum_distance = 1 //Minimum approach distance, so ranged mobs chase targets down, but still keep their distance set in tiles to the target, set higher to make mobs keep distance
	var/search_objects = 0 //If we want to consider objects when searching around, set this to 1. If you want to search for objects while also ignoring mobs until hurt, set it to 2. To completely ignore mobs, even when attacked, set it to 3
	var/ai_search_objects_suspended = FALSE
	var/list/wanted_objects = list() //A list of objects that will be checked against to attack, should we have search_objects enabled
	var/stat_attack = 0 //Mobs with stat_attack to 1 will attempt to attack things that are unconscious, Mobs with stat_attack set to 2 will attempt to attack the dead.
	var/stat_exclusive = 0 //Mobs with this set to 1 will exclusively attack things defined by stat_attack, stat_attack 2 means they will only attack corpses
	var/attack_faction = null //Put a faction string here to have a mob only ever attack a specific faction
	var/friendly_fire = 0 //If set to 1, they won't hesitate to shoot their target even if a friendly is in the way.
	var/armor_modifier = 1 //The higher this is, the more effect armor has on melee attacks

	var/list/target_rules = list()

	var/hostile_interest = 2 //How many AI action intervals will we wait in the same spot trying to chase something before giving up?
	var/atom/lastloc //Where we were the last time the chase was checked.
	var/interest_since = 0 //Since when we have been at lastloc without a reason to stay interested.
	var/interest_checked = 0
	var/interest_holding = FALSE //Whether the last interest check was for a mob holding its distance.
	var/interest_from = 0 //When the tree's finder last took a target: legacy's decisions came every action interval from there.
	var/interest_spent = FALSE //Set when a mob holding its distance gave up: legacy left hostile_interest at zero until it moved.
	var/interest_smashed = FALSE //Set while interest_since is the time of a smash.

	var/can_ventcrawl = FALSE // If the mob can ventcrawl
	var/avoids_poisonous = FALSE
	var/mob/living/simple_animal/hostile/asteroid/hivelord/hivelord = null
	var/atom/pending_ai_target = null

/mob/living/simple_animal/hostile/New()
	..()
	initialize_rules()

/mob/living/simple_animal/hostile/proc/use_hostile_tree(tree_type)
	var/tree = tree_type
	if(!tree)
		if(istype(src, /mob/living/simple_animal/hostile/retaliate))
			// A ranged retaliator (the combat drone, the snowman) keeps its gun:
			// the melee tree has no use_ability leaf.
			if(ranged_mode())
				tree = bt_ranged_hostile_tree(/datum/target_source/enemies/retaliate, retreat_distance = retreat_distance ? retreat_distance : 0)
			else
				tree = bt_hostile_combat_tree(/datum/target_source/enemies/retaliate)
		else if(ranged_mode())
			tree = bt_ranged_hostile_tree(retreat_distance = retreat_distance ? retreat_distance : 0)
		else
			tree = bt_basic_hostile_tree()
	var/datum/ai_controller/controller = set_ai_tree(tree)
	if(pending_ai_target && !QDELETED(pending_ai_target))
		controller.blackboard[BB_TARGET] = pending_ai_target
	pending_ai_target = null
	return controller

/// Creates the controller on demand for a mob that gets a target before its first Life().
/mob/living/simple_animal/hostile/proc/ensure_ai_controller()
	if(!ai_controller && !stat && !QDELETED(src))
		use_hostile_tree()
	return ai_controller

/mob/living/simple_animal/hostile/proc/is_legacy_idle()
	return !ai_has_target()

/mob/living/simple_animal/hostile/proc/is_legacy_engaged()
	return !!ai_has_target()

/mob/living/simple_animal/hostile/proc/get_target()
	if(ai_controller)
		return ai_controller.blackboard[BB_TARGET]
	return target

/mob/living/simple_animal/hostile/Destroy()
	QDEL_LIST_NULL(target_rules)
	if(hivelord)
		if(src in hivelord.broods)
			hivelord.broods.Remove(src)
		hivelord = null
	..()

/mob/living/simple_animal/hostile/proc/initialize_rules()
	target_rules.Add(new /datum/fuzzy_ruling/is_mob)
	target_rules.Add(new /datum/fuzzy_ruling/is_obj{weighting = 0.5})
	var/datum/fuzzy_ruling/distance/D = new /datum/fuzzy_ruling/distance
	D.set_source(src)
	target_rules.Add(D)

/mob/living/simple_animal/hostile/whisper()
	return FALSE

/mob/living/simple_animal/hostile/Life()
	if(timestopped)
		return 0 //under effects of time magick
	if(!client || deny_client_move) //Ventcrawling stuff
		if(can_ventcrawl && istype(target,/obj/machinery/atmospherics/unary/vent_pump))
			var/obj/machinery/atmospherics/unary/vent_pump/entry_vent = target
			if(Adjacent(entry_vent) && !entry_vent.welded && entry_vent.network && entry_vent.network.normal_members.len)
				var/list/vents = list()
				for(var/obj/machinery/atmospherics/unary/vent_pump/temp_vent in entry_vent.network.normal_members)
					if(!temp_vent.welded)
						vents.Add(temp_vent)
				if(!vents.len)
					return
				var/obj/machinery/atmospherics/unary/vent_pump/exit_vent = pick(vents)
				if(prob(50))
					visible_message("<span class='notice'>[src] scrambles into the ventillation ducts!</span>")
				LoseAggro()
				spawn(rand(20,60))
					var/travel_time = round(get_dist(loc, exit_vent.loc) / 2)
					forceMove(exit_vent)
					spawn(travel_time)

						if(!exit_vent)
							forceMove(entry_vent)
							return

						if(prob(50))
							visible_message("<span class='notice'>You hear something squeezing through the ventilation ducts.</span>",2)
						sleep(travel_time)

						if(!exit_vent)
							forceMove(entry_vent)
							return
						forceMove(exit_vent.loc)
	// Every hostile mob is driven by a behavior tree. The controller is
	// created lazily on the first Life tick so subtype New() has already run and
	// set up ranged/retreat/search vars; mobs with a custom tree already have one.
	ensure_ai_controller()
	. = ..()
	//Cooldowns
	if(ranged)
		ranged_cooldown = max(0,ranged_cooldown-1)

	if(istype(loc, /obj/item/device/mobcapsule))
		return 0
	if(!.)
		walk(src, 0)
		stop_chase()
		return 0
	if((client && !deny_client_move) || integratedpai)
		return 0
	if(!stat)
		if(size > SIZE_TINY && istype(loc, /obj/item/weapon/holder)) //If somebody picked us up and we're big enough to fight!
			var/mob/living/L = loc.loc
			if(!istype(L) || (L.faction != src.faction && CanAttack(L))) //If we're not being held by a mob, OR we're being held by a mob who isn't from our faction AND we're being held by a mob whom we consider a valid target!
				qdel(loc)
			else
				return 0
		if(is_pacified())
			return 0
		// The behavior tree owns target acquisition, movement and attacks. Idle
		// confinement escape is not a decision and stays here: mobs that break
		// structures still try to get out of walls while they have no target.
		if((environment_smash_flags & SMASH_LIGHT_STRUCTURES) && is_legacy_idle())
			EscapeConfinement()

//////////////HOSTILE MOB TARGETTING AND AGGRESSION////////////


/mob/living/simple_animal/hostile/proc/FindTarget()
	// The tree owns target acquisition. Gameplay code (cult spells, aggro
	// propagation) still calls this to grab a target immediately, so ask the
	// controller's acquisition node instead of running a second scan.
	if(ensure_ai_controller())
		return ai_controller.find_target_now()
	return null

/// Callers such as alien FindPrey() need the full candidate list.
/mob/living/simple_animal/hostile/proc/ListTargets()
	var/list/L = new()
	if(!search_objects)
		L.Add(ohearers(vision_range, src))
		for(var/obj/mecha/M in mechas_list)
			if(get_dist(M, src) <= vision_range && can_see(src, M, vision_range))
				L.Add(M)
	else
		L.Add(oview(vision_range, src))
	return L

/mob/living/simple_animal/hostile/proc/isValidTarget(var/atom/A)//we should have made that proc long ago instead of expanding CanAttack()
	if(isliving(A))
		var/mob/living/L = A
		if(L.pacify_aura)
			return FALSE
	if(istype(A,/mob/living/simple_animal))
		var/mob/living/simple_animal/SA=A
		if(SA.is_poisonous && avoids_poisonous )
			return FALSE
	return !loneliness_affected(A)

/mob/living/simple_animal/hostile/CanAttack(var/atom/the_target)//Can we actually attack a possible target?
	if(see_invisible < the_target.invisibility)//Target's invisible to us, forget it
		return 0
	if(isliving(the_target) && search_objects < 2)
		var/mob/living/L = the_target
		//WE ONLY ATTACK LIVING MOBS UNLESS SPECIFIED OTHERWISE
		if(L.stat > stat_attack || (L.stat != stat_attack && stat_exclusive == 1))
			return 0
		//WE DON'T ATTACK INVULNERABLE MOBS (such as etheral jaunting mobs, or passengers of the adminbus)
		if(L.flags & INVULNERABLE)
			return 0
		//WE DON'T ATTACK MOMMI
		if(isMoMMI(L))
			return 0
		//WE DON'T OUR OWN FACTION UNLESS SPECIFIED OTHERWISE
		if((L.faction == src.faction && !attack_same) || (L.faction != src.faction && attack_same == 2) || (L.faction != attack_faction && attack_faction))
			return 0
		//IF OUR FACTION IS A REFERENCE TO A SPECIFIC MOB THEN WE DON'T ATTACK HIM (examples include viscerator grenades, staff of animation mimics, asteroid monsters)
		if((faction == "\ref[L]") && !attack_same)
			return 0
		//IF WE ARE GOLD SLIME+PLASMA MONSTERS THEN WE DON'T ATTACK SLIMES/SLIME PEOPLE/ADAMANTINE GOLEMS
		if(faction == "slimesummon")
			if(isslime(L))
				return 0
			if(ishuman(L))
				var/mob/living/carbon/human/H = L
				if((isslimeperson(H)) || (isgolem(H)))
					return 0
		//IF WE ARE MOBS SPAWNED BY THE ADMINBUS THEN WE DON'T ATTACK TEST DUMMIES OR IAN (wait what? man that's snowflaky as fuck)
		if((istype(L,/mob/living/simple_animal/corgi/Ian) || istype(L,/mob/living/carbon/human/dummy)) && (faction == "adminbus mob"))
			return 0
		//WE DON'T ATTACK OUR FRIENDS (used by lazarus injectors, and rabid slimes)

		for(var/datum/weakref/ref in friends)
			if (ref.get() == L)
				return 0

		//don't attack things which pacify (eg pillows, capybaras, or pacification beacon holders)
		if(L.pacify_aura)
			return 0
		return 1
	if(isobj(the_target))
		//if(the_target.type in wanted_objects)
		if(is_type_in_list(the_target,wanted_objects))
			return 1
		if(istype(the_target, /obj/mecha) && search_objects < 2)
			var/obj/mecha/M = the_target
			if(M.occupant)//Just so we don't attack empty mechs
				if(CanAttack(M.occupant))
					return 1
		if(!(environment_smash_flags & OPEN_DOOR_SMART) && (environment_smash_flags & (OPEN_DOOR_STRONG | OPEN_DOOR_WEAK)) && istype(the_target, /obj/machinery/door/airlock))
			var/obj/machinery/door/airlock/A = the_target
			if(!A.density || A.operating || A.locked || A.welded)
				return 0
			return 1
		if(istype(the_target, /obj/structure/emergency_shield))
			return 1
	return 0

/mob/living/simple_animal/hostile/proc/GiveTarget(var/new_target)//Step 4, give us our selected target
	if(new_target ? ensure_ai_controller() : ai_controller)
		pending_ai_target = null
		// Legacy gave a player-controlled mob its target and aggro; a dead or parked one takes nothing.
		if(new_target && ai_controller.ai_status == AI_STATUS_OFF && !client)
			return
		target = new_target
		ai_controller.target_acquirer = null
		if(new_target)
			if(ai_controller.ai_status != AI_STATUS_OFF)
				ai_controller.set_blackboard_key(BB_TARGET, new_target)
			ai_target_acquired(new_target)
			Aggro()
		else
			ai_controller.clear_blackboard_key(BB_TARGET)
			ai_controller.cancel_current_plan()
		return
	pending_ai_target = new_target
	return

/mob/living/simple_animal/hostile/proc/ranged_mode() //Allows different ranged modes to be used, and potentially for a mob to ignore normal ranged behavior in pursuit of a target
	return ranged

/mob/living/simple_animal/hostile/proc/MoveToTarget()//Step 5, handle movement between us and our target
	// The tree owns movement, but gameplay callers (bible shades, cult backup)
	// expect a freshly aggroed pawn to start moving now. Seed the movement
	// adapter so the ticker takes over on the next world tick instead of waiting
	// for the next plan pass.
	if(!ensure_ai_controller() || !ai_controller.ai_movement)
		return
	var/atom/current = ai_controller.blackboard[BB_TARGET]
	if(!current || QDELETED(current) || !isturf(loc))
		return
	var/atom/anchor = ai_chase_anchor(current)
	if(!anchor || QDELETED(anchor) || !isturf(anchor.loc))
		return
	ai_controller.ai_movement.start_moving_towards(ai_controller, anchor)

/mob/living/simple_animal/hostile/adjustBruteLoss(var/damage)
	..(damage)
	if(stat || search_objects >= 3)//Not unconscious, and we don't ignore mobs
		return
	// A foraging hog should react to damage as quickly as an idle hog.
	var/was_idle = !ai_has_target() || ai_controller.stored_target_outranked()
	var/object_search_suspended = FALSE
	if(search_objects)//Turn off item searching and ignore whatever item we were looking at, we're more concerned with fight or flight
		object_search_suspended = TRUE
		ai_search_objects_suspended = !isnull(ai_controller)
		search_objects = 0
		target = null
		// The tree keeps its target on the blackboard, not in target.
		if(ai_controller)
			ai_controller.clear_blackboard_key(BB_TARGET)
	if(!ai_controller || ai_controller.ai_status == AI_STATUS_OFF)
		return
	// Off the idle schedule: a hit mob reacts on the next pass.
	ai_controller.wake()
	if(was_idle)
		Aggro()
	if(object_search_suspended)
		return
	if(was_idle)
		ai_controller.find_target_now()
	else if(prob(HOSTILE_DAMAGE_RETARGET_CHANCE))
		ai_controller.clear_blackboard_key(BB_TARGET)
		ai_controller.find_target_now()

/mob/living/simple_animal/hostile/proc/AttackTarget()
	// The tree drives attacks, but gameplay callers (admin verbs, item effects)
	// still want an immediate hit when the target is adjacent.
	if(!ai_controller)
		return 0
	var/atom/current_target = ai_controller.blackboard[BB_TARGET]
	if(!current_target || QDELETED(current_target) || !isturf(loc) || !current_target.Adjacent(src))
		return 0
	target = current_target
	AttackingTarget()
	target = null
	return 1

/mob/living/simple_animal/hostile/proc/AttackingTarget()
	if(can_ventcrawl && istype(target,/obj/machinery/atmospherics/unary/vent_pump))
		Goto(get_turf(target),move_to_delay)
	else
		UnarmedAttack(target, Adjacent(target))

/mob/living/simple_animal/hostile/proc/Aggro()
	vision_range = aggro_vision_range

/mob/living/simple_animal/hostile/proc/LoseAggro()
	stop_automated_movement = 0
	vision_range = idle_vision_range
	search_objects = initial(search_objects)

/mob/living/simple_animal/hostile/proc/LoseTarget()
	walk(src, 0)
	target = null
	stop_chase()
	LoseAggro()
	if(ai_controller)
		var/atom/old_target = ai_controller.blackboard[BB_TARGET]
		ai_controller.clear_blackboard_key(BB_TARGET)
		ai_controller.cancel_current_plan()
		if(old_target)
			ai_target_lost(old_target)

/mob/living/simple_animal/hostile/proc/LostTarget()
	walk(src, 0)
	stop_chase()
	LoseAggro()
	if(ai_controller)
		var/atom/old_target = ai_controller.blackboard[BB_TARGET]
		ai_controller.clear_blackboard_key(BB_TARGET)
		ai_controller.cancel_current_plan()
		if(old_target)
			ai_target_lost(old_target)

/// Gives up after standing still for hostile_interest action intervals: a chase out of sight of its target, or a mob `holding` its distance; returns TRUE if it did.
/mob/living/simple_animal/hostile/proc/ai_lose_interest(atom/anchor, holding = FALSE)
	var/window = hostile_interest * AI_ACTION_INTERVAL
	var/drains = !anchor.Adjacent(src) && !(environment_smash_flags & OPEN_DOOR_SMART)
	var/lapsed = world.time - interest_checked > window
	// Legacy smashed after every Life(), and what it hit renewed its interest; a mob that stands its ground never reaches the tree's smash leaf.
	if(holding && round((world.time - interest_from) / AI_ACTION_INTERVAL) > round((interest_checked - interest_from) / AI_ACTION_INTERVAL))
		DestroySurroundings()
	var/stuck = drains && loc == lastloc && !lapsed
	interest_checked = world.time
	interest_holding = holding && drains
	if(stuck && !(holding ? ai_hold_spent() : world.time - interest_since >= window))
		return FALSE
	lastloc = loc
	interest_smashed = FALSE
	// Legacy saw that a holder had moved on its next Life(), and counted from there.
	interest_since = (interest_holding && !lapsed) ? interest_from + CEILING(max(last_moved - interest_from, 0), AI_ACTION_INTERVAL) : world.time
	if(!stuck || (!holding && can_see(src, anchor, vision_range)))
		return FALSE
	interest_spent = holding
	LoseTarget()
	// Legacy's smash on the tick of the drop hit all round, and what it hit let the mob take a target again.
	if(holding)
		DestroySurroundings()
	return TRUE

/// Whether a mob holding its distance is giving up on this pass; legacy checked that before it shot.
/mob/living/simple_animal/hostile/proc/ai_hold_spent()
	return interest_holding && loc == lastloc && world.time + AI_PASS_SLACK >= interest_since + hostile_interest * AI_ACTION_INTERVAL

/// Legacy dropped a new target at once while hostile_interest was spent, until the mob moved or the target stood next to it.
/mob/living/simple_animal/hostile/proc/ai_interest_spent(atom/candidate)
	// A smash renewed it, and legacy looked for a target again on its next Life().
	var/renewed = interest_smashed && world.time + AI_PASS_SLACK >= interest_since + AI_ACTION_INTERVAL
	if(interest_spent && loc == lastloc && !candidate.Adjacent(src) && !renewed)
		return TRUE
	interest_spent = FALSE
	// Legacy's acquiring tick was its first interest check; one that had smashed and not moved counted on from the smash.
	// Its count stood still while it had no target, so no more than that one tick is held against it.
	interest_since = (interest_smashed && loc == lastloc) ? max(interest_since, world.time - AI_ACTION_INTERVAL) : world.time
	interest_smashed = FALSE
	lastloc = loc
	interest_from = interest_checked = world.time
	return FALSE

/// Legacy reset hostile_interest whenever it smashed something, spent or not.
/mob/living/simple_animal/hostile/proc/ai_renew_interest()
	interest_since = world.time
	interest_smashed = TRUE

//////////////END HOSTILE MOB TARGETTING AND AGGRESSION////////////

/mob/living/simple_animal/hostile/death(var/gibbed = FALSE)
	LoseAggro()
	target = null
	walk(src, 0)
	stop_chase()
	if(hivelord)
		if(src in hivelord.broods)
			hivelord.broods.Remove(src)
		hivelord = null
	..(gibbed)

/mob/living/simple_animal/hostile/inherit_mind(mob/living/simple_animal/from)
	..()

	var/mob/living/simple_animal/hostile/H = from
	if(istype(H))
		for (var/datum/weakref/ref in H.friends)
			var/already_friend = FALSE
			var/mob/M = ref.get()
			for (var/datum/weakref/reff in friends)
				if (M == reff.get())
					already_friend = TRUE
			if (!already_friend)
				friends += makeweakref(M)

/mob/living/simple_animal/hostile/proc/OpenFire(var/atom/ttarget)
	set waitfor = 0

	var/target_turf = get_turf(ttarget)
	if(rapid)
		spawn()
			TryToShoot(target_turf, ttarget)
			sleep(1)
			TryToShoot(target_turf, ttarget)
			sleep(1)
			TryToShoot(target_turf, ttarget)
	else if(doubleshot)
		spawn()
			TryToShoot(target_turf, ttarget)
			sleep(1)
			TryToShoot(target_turf, ttarget)
	else
		TryToShoot(target_turf, ttarget)

/mob/living/simple_animal/hostile/proc/TryToShoot(var/atom/target_turf, atom/target)
	if(!target)
		target = src.target

	if(Shoot(target_turf, src.loc, src))
		ranged_cooldown = ranged_cooldown_cap
		if(ranged_message)
			visible_message("<span class='warning'><b>[src]</b> [ranged_message] at [target]!</span>", 1)
		if(ckey)
			add_attacklogs(src, target, "[ranged_message ? ranged_message : "shot"] at")
		if(casingtype)
			new casingtype(get_turf(src),1)// empty casing

/mob/living/simple_animal/hostile/proc/Shoot(var/atom/target_turf, var/atom/start, var/mob/user, var/bullet = 0)
	if(target_turf == start)
		return 0
	if(!istype(target_turf, /turf))
		return 0
	var/atom/original_atom
	if (!target)
		original_atom = target_turf
	else
		original_atom = target

	//Friendly Fire check (don't bother if the mob is controlled by a player)
	if(!friendly_fire && !ckey)
		var/obj/item/projectile/friendlyCheck/fC = new /obj/item/projectile/friendlyCheck(user.loc)
		fC.current = target
		var/turf/T = get_turf(user)
		fC.original = original_atom
		fC.target = target_turf
		fC.current = T
		fC.starting = T
		fC.yo = target_turf.y - start.y
		fC.xo = target_turf.x - start.x

		var/atom/potentialImpact = fC.process()
		if(potentialImpact && !CanAttack(potentialImpact))
			qdel(fC)
			return 0
		qdel(fC)
	//Friendly Fire check - End

	var/obj/item/projectile/A = create_projectile(user)

	if(!A)
		return 0

	if(projectilesound)
		playsound(user, projectilesound, 100, 1)

	A.current = target_turf

	var/turf/T = get_turf(src)
	A.original = original_atom
	A.target = target_turf
	A.current = T
	A.starting = T
	A.yo = target_turf.y - start.y
	A.xo = target_turf.x - start.x
	spawn()
		A.OnFired()
		A.process()

	return 1

/mob/living/simple_animal/hostile/proc/create_projectile(var/mob/user)
	// Some mobs (grey soldiers) set their projectiletype from Life(); a shot that
	// happens before the first Life tick must not runtime on a null type.
	if(!projectiletype)
		return null
	return new projectiletype(user.loc)

/mob/living/simple_animal/hostile/UnarmedAttack(var/atom/A,var/proximity,var/params)
	if(istype(A,/mob/living/simple_animal/complex))
		unarmed_attack_mob(A)
	..()

/mob/living/simple_animal/hostile/proc/DestroySurroundings()
	if(environment_smash_flags & SMASH_LIGHT_STRUCTURES)
		EscapeConfinement()
		var/obj/blocker = path_barrier()
		if(blocker)
			ai_renew_interest()
			UnarmedAttack(blocker, TRUE)
			return
		var/list/smash_dirs = list(0)
		if(!target || !CanAttack(target))
			smash_dirs |= alldirs //if no target, attack everywhere
		else
			var/targdir = get_dir(src, target)
			smash_dirs |= widen_dir(targdir) //otherwise smash towards the target
		for(var/dir in smash_dirs)
			var/turf/T = get_step(src, dir)
			if(istype(T, /turf/simulated/wall) && Adjacent(T))
				UnarmedAttack(T, Adjacent(T))
			for(var/atom/A in T)
				var/static/list/destructible_objects = list(/obj/structure/window,
					 /obj/structure/closet,
					 /obj/structure/table,
					 /obj/structure/grille,
					 /obj/structure/girder,
					 /obj/structure/rack,
					 /obj/structure/railing,
					 /obj/structure/emergency_shield,
					 /obj/machinery/shieldwall,
					 /obj/machinery/door/table,
					 /obj/machinery/door/window,
					 /obj/item/tape,
					 /obj/item/toy/balloon/inflated/decoy,
					 /obj/machinery/door/airlock,
					 /obj/machinery/door/firedoor)
				if(is_type_in_list(A, destructible_objects) && Adjacent(A))
					if(istype(A, /obj/machinery/door/airlock))
						var/obj/machinery/door/airlock/AIR = A
						if(!AIR.density || AIR.locked || AIR.welded || AIR.operating)
							continue
					if(istype(A, /obj/machinery/door/firedoor))
						var/obj/machinery/door/firedoor/FIR = A
						if(!FIR.density || FIR.blocked || FIR.operating)
							continue
					ai_renew_interest() // don't lose interest while smashing shit!
					UnarmedAttack(A, Adjacent(A))
	return

/mob/living/simple_animal/hostile/proc/EscapeConfinement()
	if(locked_to)
		UnarmedAttack(locked_to, Adjacent(locked_to))
	if(!isturf(src.loc) && src.loc != null)//Did someone put us in something?
		var/atom/A = src.loc
		UnarmedAttack(A, Adjacent(A)) //Bang on it till we get out
	if(environment_smash_flags & SMASH_ASTEROID)
		for(var/turf/unsimulated/mineral/M in range(src, 1))
			UnarmedAttack(M, Adjacent(M))

/mob/living/simple_animal/hostile/proc/FindHidden(var/atom/hidden_target)
	if(IsHidingContainer(hidden_target ? hidden_target.loc : target.loc))
		return 1
	else
		return 0

/mob/living/simple_animal/hostile/proc/IsHidingContainer(var/atom/container)
	return istype(container, /obj/structure/closet) || istype(container, /obj/machinery/disposal) || istype(container, /obj/machinery/sleeper)

/mob/living/simple_animal/hostile/proc/ai_chase_anchor(var/atom/chase_target)
	if(!chase_target)
		return null
	if(isturf(chase_target.loc) || !(environment_smash_flags & SMASH_LIGHT_STRUCTURES))
		return chase_target
	if(!FindHidden(chase_target))
		return chase_target
	return chase_target.loc

//What to do immediately after deciding to retreat but before the walk action starts
/mob/living/simple_animal/hostile/proc/before_retreat()

//Let players use mobs' ranged attacks
/mob/living/simple_animal/hostile/Stat()
	..()

	if(ranged && statpanel("Status"))
		stat(null, "Ranged Attack: [ranged_cooldown <= 0 ? "READY" : "[100 - round((ranged_cooldown / ranged_cooldown_cap) * 100)]%"]")

/mob/living/simple_animal/hostile/RangedAttack(atom/A, params)
	if(ranged && ranged_cooldown <= 0)
		OpenFire(A)

	return ..()

/mob/living/simple_animal/hostile/get_armor_modifier(mob/living/target)
	return armor_modifier
