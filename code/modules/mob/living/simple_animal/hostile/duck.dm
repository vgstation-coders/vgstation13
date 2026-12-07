/mob/living/simple_animal/hostile/roboduck
	name = "robot duck"
	desc = "A strange automaton in the shape of a rubber duck."
	icon_state = "Duck_lord"
	icon_living = "Duck_lord_friendly"
	response_help = "hugs"
	icon_dead = null //Explodes on death
	health = 1000
	maxHealth = 1000
	min_oxy = 0
	max_oxy = 0
	min_tox = 0
	max_tox = 0
	min_co2 = 0
	max_co2 = 0
	min_n2 = 0
	max_n2 = 0
	minbodytemp = 0
	ranged = 1
	ranged_cooldown_cap = 10
	projectiletype = /obj/item/projectile/bullet/midbullet/lawgiver
	projectilesound = 'sound/weapons/gatling_fire.ogg'
	friendly_fire = TRUE
	melee_damage_lower = 10
	melee_damage_upper = 20
	attack_sound = 'sound/weapons/circsawhit.ogg'
	stat_attack = DEAD
	vision_range = 12
	var/angered
	var/list/enemies = list()
	var/dying
	/// world.time before which teleport_near() will not teleport again (one per old 2 s Life() tick).
	var/next_teleport_time = 0

/mob/living/simple_animal/hostile/roboduck/examine(mob/user)
	..()
	to_chat(user, angered?"<span class = 'warning'>It is actively hunting something, and seems to be malfunctioning.</span>":"<span class = 'notice'>It looks incredibly friendly!</span>")

/mob/living/simple_animal/hostile/roboduck/New()
	..()
	update_icon()

/mob/living/simple_animal/hostile/roboduck/Destroy()
	new /datum/artifact_postmortem_data(src,TRUE)//we only archive those that were excavated
	..()

/mob/living/simple_animal/hostile/roboduck/update_icon()
	if(angered)
		icon_state = "[initial(icon_state)]_hostile"
	else
		icon_state = "[initial(icon_state)]_friendly"

/mob/living/simple_animal/hostile/roboduck/Aggro()
	..()
	if(!angered && do_flick(src, "[initial(icon_state)]_angered"))
		playsound(src, 'sound/misc/quacktivated.ogg', 40, TRUE)
		angered = TRUE
		update_icon()

/mob/living/simple_animal/hostile/roboduck/LoseAggro()
	..()
	if(angered && do_flick(src, "[initial(icon_state)]_calming"))
		playsound(src, 'sound/misc/roboquack.ogg', 40, TRUE)
		angered = FALSE
		update_icon()

/mob/living/simple_animal/hostile/roboduck/bullet_act(var/obj/item/projectile/Proj)
	if(dying)
		return
	do_teleport(src, get_turf(src), 3, asoundout = 'sound/misc/roboquack.ogg')
	.=..()
	if(Proj.firer)
		enemies.Add(Proj.firer)

/mob/living/simple_animal/hostile/roboduck/attackby(obj/W, mob/user)
	.=..()
	if(user)
		enemies.Add(user)

/mob/living/simple_animal/hostile/roboduck/attack_hand(mob/user)
	.=..()
	if(user && user.a_intent != I_HELP)
		enemies.Add(user)

/mob/living/simple_animal/hostile/roboduck/ex_act()
	return

// The duck only fights mobs that made themselves its enemies. Legacy ListTargets()
// returned that list whole, with no vision_range scan, so an enemy far outside the
// 12-tile default was still acquired and then teleported next to (MoveToTarget()).
// Read the list at any range, and keep far targets valid: the duck teleports back
// to them (roboduck_teleport).
/datum/target_source/enemies/duck

/datum/target_source/enemies/duck/find_targets(datum/ai_controller/controller, mob/living/pawn, search_range)
	var/mob/living/simple_animal/hostile/roboduck/duck = pawn
	if(!istype(duck))
		return list()
	var/list/candidates = list()
	for(var/atom/candidate in duck.enemies.Copy())
		if(candidate == pawn || QDELETED(candidate))
			continue
		if(!duck.isValidTarget(candidate))
			continue
		// CanAttack() is also the duck's own filter: it trims entries that stopped
		// being attackable from the enemies list.
		if(duck.CanAttack(candidate))
			candidates += candidate
	return candidates

/datum/target_source/enemies/duck/is_reachable_target(datum/ai_controller/controller, mob/living/pawn, atom/existing, search_range)
	return !isnull(existing) && !QDELETED(existing)

/mob/living/simple_animal/hostile/roboduck/use_hostile_tree(tree_type)
	if(!tree_type)
		tree_type = bt_with_target_finder(
			list(bt_target_gate(list(
				BT_DESC_TYPE = /datum/bt_node/composite/selector,
				BT_DESC_CHILDREN = list(
					list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/roboduck_teleport),
					bt_ranged_combat_selector(),
				),
			))),
			bt_target_finder(/datum/target_source/enemies/duck),
		)
	return ..(tree_type)

/// Legacy MoveToTarget() teleported the duck next to its target on every Life()
/// tick (2 s) while the target was at or beyond vision_range. The leaf does the
/// same, at most once per AI_ACTION_INTERVAL counting the acquisition teleport,
/// and always fails so the ranged stance runs on the same pass (it never holds
/// RUNNING ahead of use_ability).
/datum/bt_node/ai_behavior/roboduck_teleport

/datum/bt_node/ai_behavior/roboduck_teleport/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/simple_animal/hostile/roboduck/duck = controller.pawn
	var/atom/target = controller.blackboard[BB_TARGET]
	if(istype(duck) && target && world.time + AI_PASS_SLACK >= duck.next_teleport_time)
		duck.teleport_near(target)
	return AI_BEHAVIOR_FAILED

/mob/living/simple_animal/hostile/roboduck/CanAttack(var/atom/the_target) //Only attack those who have made themselves our enemies
	if(!(the_target in enemies))
		return FALSE
	if(the_target.gcDestroyed)
		enemies.Remove(the_target)
		return 0
	.=..()
	if(!.)
		enemies.Remove(the_target)

/mob/living/simple_animal/hostile/roboduck/ai_target_acquired(atom/the_target)
	teleport_near(the_target)

/// Teleports to a clear turf in view of a target at or beyond vision_range, as
/// the legacy MoveToTarget() did. Returns TRUE on a teleport; the next one waits
/// AI_ACTION_INTERVAL (one per old Life() tick).
/mob/living/simple_animal/hostile/roboduck/proc/teleport_near(atom/the_target)
	if(dying || !the_target || !isturf(loc) || get_dist(src, the_target) < vision_range)
		return FALSE
	var/turf/target_turf = get_turf(the_target)
	if(!target_turf)
		return FALSE
	var/list/L = view(target_turf, 4)
	var/list/LL = list()
	for(var/turf/T in L)
		if(T.density || (locate(/obj/machinery/door) in T.contents) || (locate(/obj/structure/window) in T.contents))
			continue
		LL.Add(T)
	if(!LL.len)
		return FALSE
	next_teleport_time = world.time + AI_ACTION_INTERVAL
	var/turf/T = get_turf(pick(LL)) //A turf in view of the target, without dense structures that could impede movement
	do_teleport(src, T, 1, asoundout = 'sound/misc/roboquack.ogg')
	return TRUE

/mob/living/simple_animal/hostile/roboduck/OpenFire()
	set waitfor = 0
	if(dying)
		return
	playsound(src, 'sound/misc/quacktivated.ogg', 40, 5, 4)
	do_flick(src, "[initial(icon_state)]_gunfetti_start", 5)
	icon_state = "[initial(icon_state)]_gunfetti_loop"
	var/volleys = rand(2,5)
	for(var/i = 0,i < volleys, i++)
		for(var/direction in alldirs)
			sleep(1)
			if(gcDestroyed || dying)
				return
			var/turf/destination = get_ranged_target_turf(get_turf(src), direction, 10)
			TryToShoot(destination)
	do_flick(src, "[initial(icon_state)]_gunfetti_end", 5)
	update_icon()

/mob/living/simple_animal/hostile/roboduck/AttackingTarget()
	if(isliving(target))
		var/mob/living/L = target
		if(!L.isDead())
			return ..()
		do_flick(src, "[initial(icon_state)]_dinnertime_start", 6)
		icon_state = "[initial(icon_state)]_dinnertime_loop"
		playsound(src, 'sound/effects/gib2.ogg', 50, 1)
		L.forceMove(get_turf(src))
		if(ishuman(L))
			var/mob/living/carbon/human/H = L
			var/datum/organ/external/head/head_organ = H.get_organ(LIMB_HEAD) //So they're not permanently removed from the game
			if(head_organ)
				head_organ.explode()
		for(var/i = 0 to L.size)
			if(prob(20))
				new /obj/item/weapon/bikehorn/rubberducky/quantum(get_turf(L))
			else
				new /obj/item/weapon/bikehorn/rubberducky(get_turf(L))
		adjustBruteLoss(-50*L.size)
		enemies.Remove(L)
		L.gib()
		do_flick(src, "[initial(icon_state)]_dinnertime_end", 6)
		return
	..()

/mob/living/simple_animal/hostile/roboduck/death(var/gibbed = 0)
	if(!dying)
		canmove = 0
		walk(src,0)
		dying = TRUE
		visible_message("<span class = 'warning'>Something cracks and breaks within \the [src], as it begins to implode!</span>")
		for(var/mob/living/M in view(src))
			M.playsound_local(get_turf(src), get_sfx("explosion"), 100, 1, get_rand_frequency(), falloff = 5,source = src)
			if(!M.client)
				continue
			var/int_distance = get_dist(M, src)
			shake_camera(M, 5, 2/int_distance)
		playsound(src, 'sound/misc/roboquack_death.ogg', 40, TRUE, falloff = 5)
		var/matrix/death_animation = matrix()
		death_animation.Scale(0,0)
		death_animation.Turn(120)
		animate(src, transform = death_animation, time = 5 SECONDS, easing = QUAD_EASING)
		spawn(5 SECONDS)
			..(TRUE)
			robogibs(get_turf(src))
			qdel(src)
