// Mecha equipment: pile bunker, a melee weapon that drives a stake into whatever stands in front of the exosuit.

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker
	name = "\improper PB-4 \"Hammerfall\" Pile Bunker"
	desc = "A hydraulic breech that drives an armour-piercing stake into whatever the exosuit is facing, walls and bulkheads included. The pilot arms it, the next blow lands instantly, and it must be armed again after every strike. An Assault Boost that has only just ended lends the stake its momentum. Holds four stakes, refilled from the exosuit's cell."
	icon_state = "mecha_pile_bunker"
	range = MELEE
	equip_cooldown = MECHA_PILE_BUNKER_COOLDOWN
	origin_tech = Tc_MATERIALS + "=4;" + Tc_COMBAT + "=4"
	max_projectiles = MECHA_PILE_BUNKER_MAGAZINE
	projectile_energy_cost = MECHA_PILE_BUNKER_STAKE_COST
	var/arming = FALSE
	/// Tells each wind-up's timer apart, so one from a cancelled wind-up cannot finish a later one.
	var/arming_id = 0
	var/arming_frame = 1
	var/armed = FALSE
	var/mob/living/armed_by
	var/datum/global_iterator/pr_pile_bunker

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/New()
	..()
	pr_pile_bunker = new /datum/global_iterator/mecha_pile_bunker(list(src), FALSE)
	update_arm_button()

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/Destroy()
	disarm(TRUE)
	QDEL_NULL(pr_pile_bunker)
	..()

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/can_attach(obj/mecha/combat/M, override = FALSE)
	if(..() && !istype(M, /obj/mecha/combat/honker) && !istype(M, /obj/mecha/combat/roswell))
		return TRUE
	return FALSE

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/attach(obj/mecha/M)
	extra_spells = list(new /spell/mech/pile_bunker/arm(M, src))
	..()

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/detach(atom/moveto = null)
	disarm(TRUE)
	..()

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/on_pilot_vacate(mob/living/pilot)
	disarm(TRUE)

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/start_cooldown(delay_mult = 1)
	..()
	for(var/spell/mech/S in extra_spells)
		S.start_equipment_cooldown()

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/refresh_ready_state()
	..()
	for(var/spell/mech/S in extra_spells)
		S.refresh_equipment_cooldown()

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/set_ready_state(state)
	..()
	for(var/spell/mech/S in extra_spells)
		S.refresh_equipment_cooldown(state)

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/proc/update_stake_icon()
	icon_state = projectiles ? initial(icon_state) : "[initial(icon_state)]_empty"
	update_arm_button()

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/proc/update_arm_button()
	for(var/spell/mech/pile_bunker/arm/S in extra_spells)
		S.update_state()

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/get_equip_info()
	if(!chassis)
		return
	return "[..()] - <a href='?src=\ref[src];arm=1'>[(armed || arming) ? "Disarm" : "Arm"]</a>"

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/Topic(href, href_list)
	if(..())
		return TRUE
	if(href_list["arm"])
		toggle_arm()

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/alt_action()
	toggle_arm()

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/rearm()
	var/stakes_before = projectiles
	..()
	if(projectiles > stakes_before)
		playsound(chassis, 'sound/mecha/pilebunker_rearm.ogg', 50, 1)
	update_stake_icon()

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/proc/empty_click()
	if(world.time - chassis.last_message <= OCCUPANT_MESSAGE_INTERVAL)
		return
	playsound(chassis, 'sound/mecha/pilebunker_empty.ogg', 50, 1)
	occupant_message("<span class='warning'>The magazine is empty.</span>")

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/proc/toggle_arm()
	if(armed || arming)
		disarm()
	else
		arm()

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/proc/arm()
	if(!chassis || !chassis.occupant || chassis.state || crit_fail)
		return FALSE
	if(projectiles <= 0)
		empty_click()
		return FALSE
	if(!is_ready())
		occupant_message("<span class='warning'>The hydraulics are still recharging.</span>", TRUE)
		return FALSE
	if(!chassis.has_charge(MECHA_PILE_BUNKER_ARMED_DRAIN))
		occupant_message("<span class='warning'>The hydraulics have too little power to cycle.</span>", TRUE)
		return FALSE
	arming = TRUE
	arming_id++
	arming_frame = 1
	update_arm_button()
	if(chassis.selected != src)
		chassis.equip_module(src)
	playsound(chassis, 'sound/mecha/pilebunker_arm.ogg', 50, 1)
	occupant_message("The hydraulics whine as the breech cycles shut.")
	var/list/frame_starts = MECHA_PILE_BUNKER_ARM_FRAME_STARTS
	for(var/frame in 2 to frame_starts.len)
		addtimer(new /callback(src, nameof(src::step_arming()), arming_id, frame), frame_starts[frame])
	addtimer(new /callback(src, nameof(src::finish_arming()), chassis.occupant, arming_id), MECHA_PILE_BUNKER_ARM_TIME)
	update_equip_info()
	return TRUE

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/proc/step_arming(id, frame)
	if(!arming || id != arming_id)
		return
	arming_frame = frame
	update_arm_button()

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/proc/finish_arming(mob/living/pilot, id)
	if(!arming || id != arming_id)
		return
	arming = FALSE
	if(!chassis || chassis.occupant != pilot || pilot.stat != CONSCIOUS || projectiles <= 0 || !chassis.has_charge(MECHA_PILE_BUNKER_ARMED_DRAIN))
		update_arm_button()
		update_equip_info()
		return
	armed = TRUE
	armed_by = pilot
	update_arm_button()
	pr_pile_bunker.start()
	chassis.visible_message("<span class='warning'>\The [chassis]'s pile bunker locks with a heavy clunk.</span>")
	occupant_message("The bunker locks shut, a stake chambered.")
	update_equip_info()

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/proc/disarm(silent = FALSE)
	var/was_armed = armed || arming
	armed = FALSE
	arming = FALSE
	armed_by = null
	update_arm_button()
	if(pr_pile_bunker)
		pr_pile_bunker.stop()
	if(was_armed && !silent)
		occupant_message("The bunker's hydraulics ease off and the stake settles.")
	update_equip_info()

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/proc/can_strike(atom/target)
	if(target.flags & INVULNERABLE)
		return FALSE
	if(istype(target, /turf/simulated/wall/invulnerable))
		return FALSE
	if(istype(target, /turf/simulated/wall))
		var/turf/simulated/wall/W = target
		return W.can_dismantle()
	if(isliving(target) || istype(target, /obj/mecha))
		return TRUE
	if(isobj(target))
		var/obj/O = target
		if(!isturf(O.loc))
			return FALSE
		return O.can_mech_drill() || (O.breakable_flags & BREAKABLE_WEAPON)
	return FALSE

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/action(atom/target)
	if(!target || !chassis)
		return
	if(projectiles <= 0)
		empty_click()
		return
	if(!armed)
		occupant_message("<span class='warning'>[arming ? "The breech is still cycling." : "The bunker's breech is cold. Arm it first."]</span>", TRUE)
		return
	//Sheets or rods dropped by an earlier stake lie on the wall's tile; the stake goes through to the wall.
	if(isitem(target) && iswall(target.loc) && can_strike(target.loc))
		target = target.loc
	if(!action_checks(target) || get_dist(chassis, target) != 1 || !chassis.Adjacent(target))
		return
	if(!can_strike(target))
		occupant_message("<span class='warning'>The stake finds nothing it can bite into.</span>", TRUE)
		return
	strike(target)

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/on_boost_impact(atom/target, thrust, assault)
	if(assault && armed && chassis.occupant)
		action(target)

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/proc/get_combo_thrust()
	var/obj/item/mecha_parts/mecha_equipment/booster/B = chassis.get_equipment(/obj/item/mecha_parts/mecha_equipment/booster)
	return B ? B.booster.get_recent_assault_thrust(MECHA_PILE_BUNKER_COMBO_WINDOW) : 0

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/proc/get_strike_dir(atom/target)
	var/strike_dir = get_dir(chassis, target)
	if(strike_dir & (strike_dir - 1))
		return chassis.dir
	return strike_dir

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/proc/strike(atom/target)
	var/mob/living/pilot = chassis.occupant
	var/combo = get_combo_thrust()
	var/turf/T = get_turf(target)
	var/strike_dir = get_strike_dir(target)
	projectiles--
	update_stake_icon()
	disarm(TRUE)
	start_cooldown()
	playsound(T, 'sound/mecha/pilebunker_strike.ogg', 100, 1)
	spark(T)
	anim(location = T, a_icon = 'icons/mecha/mecha_equipment.dmi', a_icon_state = "mecha_pile_strike", sleeptime = MECHA_PILE_BUNKER_STRIKE_TIME, direction = strike_dir)
	shake_camera(pilot, 3, 1)
	chassis.visible_message("<span class='danger'>\The [chassis] drives a stake into \the [target]!</span>", "You hear a heavy thud.")
	occupant_message("<span class='danger'>The stake slams home in \the [target]!</span>")
	//An exosuit target is logged in strike_mech.
	if(!istype(target, /obj/mecha))
		add_attacklogs(pilot, target, "staked", src, "from [chassis]", isliving(target))
	if(combo)
		occupant_message("<span class='danger'>The boost's momentum drives the stake in harder.</span>")
	log_message("Pile bunker struck [target][combo ? " with a boost combo of [round(combo * 100, 1)]% thrust" : ""].")
	var/multiplier = 1 + MECHA_PILE_BUNKER_COMBO_BONUS * combo
	if(isliving(target))
		strike_mob(target, pilot, strike_dir, MECHA_PILE_BUNKER_MOB_DAMAGE * multiplier)
	else if(istype(target, /obj/mecha))
		strike_mech(target, pilot, MECHA_PILE_BUNKER_MECH_DAMAGE * multiplier)
	else if(isobj(target))
		strike_obj(target, pilot, MECHA_PILE_BUNKER_OBJ_DAMAGE * multiplier)
	else
		strike_wall(target)
	update_equip_info()

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/proc/strike_mob(mob/living/L, mob/living/pilot, strike_dir, damage)
	L.apply_damage(damage, BRUTE, LIMB_CHEST, 0, sharp = 1, used_weapon = src)
	shake_camera(L, 5, 1)
	if(!L.anchored)
		var/distance = rand(MECHA_PILE_BUNKER_THROW_MIN, MECHA_PILE_BUNKER_THROW_MAX)
		L.throw_at(get_ranged_target_turf(L, strike_dir, distance), distance, 1)

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/proc/strike_mech(obj/mecha/M, mob/living/pilot, damage)
	if(M.occupant)
		shake_camera(M.occupant, 5, 1)
	M.log_message("Staked by [src]. Attacker - [pilot]")
	M.log_attacked_by(pilot, "staked", src)
	M.take_flat_damage(damage)
	M.check_for_internal_damage(list(MECHA_INT_TEMP_CONTROL, MECHA_INT_TANK_BREACH, MECHA_INT_CONTROL_LOST))

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/proc/strike_obj(obj/O, mob/living/pilot, damage)
	if(istype(O, /obj/structure/window))
		var/obj/structure/window/W = O
		W.shatter()
	else if(istype(O, /obj/structure/grille))
		var/obj/structure/grille/G = O
		G.health = 0
		G.healthcheck(TRUE)
	else if(istype(O, /obj/machinery/door/airlock))
		var/obj/machinery/door/airlock/A = O
		A.bashed_in(pilot)
	else if(istype(O, /obj/machinery/door/window))
		var/obj/machinery/door/window/D = O
		D.health = 0
		D.try_break()
	else if(istype(O, /obj/structure/closet/crate/secure/loot))
		O.mech_drill_act(2)
	else if(istype(O, /obj/structure/closet/statue))
		var/obj/structure/closet/statue/S = O
		S.health -= damage
		if(S.health <= 0)
			S.shatter(locate(/mob) in S)
	else if(istype(O, /obj/structure/closet))
		var/obj/structure/closet/C = O
		C.health -= damage
		if(C.health <= 0)
			C.burst_open()
	else if(O.breakable_flags & BREAKABLE_WEAPON)
		O.take_damage(damage)
	else
		O.mech_drill_act(2)

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/proc/strike_wall(turf/simulated/wall/W)
	var/turf/simulated/wall/r_wall/R = W
	if(istype(R) && R.has_cover())
		R.remove_cover()
	else
		W.dismantle_wall(FALSE)

/datum/global_iterator/mecha_pile_bunker

/datum/global_iterator/mecha_pile_bunker/process(obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P)
	if(!P.armed)
		return stop()
	if(!P.chassis || !P.chassis.occupant || P.chassis.occupant != P.armed_by || P.armed_by.stat != CONSCIOUS)
		P.disarm(TRUE)
		return
	if(!P.chassis.has_charge(MECHA_PILE_BUNKER_ARMED_DRAIN))
		P.disarm()
		P.occupant_message("<span class='warning'>The bunker's hydraulics sag as the power gives out.</span>")
		return
	P.chassis.use_power(MECHA_PILE_BUNKER_ARMED_DRAIN)

/spell/mech/pile_bunker/arm

/spell/mech/pile_bunker/arm/New(obj/mecha/M, obj/item/mecha_parts/mecha_equipment/ME)
	..()
	update_state()
	name = "Arm Pile Bunker"
	desc = "Cycles the pile bunker's breech; the next melee blow lands instantly. Press again to stand it down. Draws [MECHA_PILE_BUNKER_ARMED_DRAIN] charge a second while armed. Stake: [MECHA_PILE_BUNKER_MOB_DAMAGE] brute to a living target, [MECHA_PILE_BUNKER_MECH_DAMAGE] to an exosuit, [MECHA_PILE_BUNKER_COOLDOWN / (1 SECONDS)]s before the next."

/spell/mech/pile_bunker/arm/cast(list/targets, mob/user)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = linked_equipment
	P?.toggle_arm()
	return TRUE

/spell/mech/pile_bunker/arm/proc/update_state()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = linked_equipment
	if(!P)
		return
	if(P.projectiles <= 0)
		hud_state = "mecha_pile_bunker_empty"
	else if(P.arming)
		hud_state = "mecha_pile_bunker_arming[P.arming_frame]"
	else if(P.armed)
		hud_state = "mecha_pile_bunker_armed"
	else
		hud_state = "mecha_pile_bunker_unarmed"
	connected_button?.update_charge(TRUE)
