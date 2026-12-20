// Mecha equipment: mech drill (split out of tools.dm).

#define MECHDRILL_SAND_SPEED 2
#define MECHDRILL_ROCK_SPEED 3
/obj/item/mecha_parts/mecha_equipment/tool/drill
	name = "\improper Exosuit-Mounted Drill"
	desc = "This is the drill that'll pierce the heavens! (Can be attached to: Combat and Mining Exosuits)"
	icon_state = "mecha_drill"
	equip_cooldown = 45
	energy_drain = 10
	force = 15
	var/dig_walls = 0 //probably a better way to do this through bitflags but I don't really know how

/obj/item/mecha_parts/mecha_equipment/tool/drill/proc/effects_pre(atom/target)
	playsound(target, 'sound/items/surgicaldrill.ogg', 100, 1)
	if(!istype(target, /mob/living))
		spark(target)

/obj/item/mecha_parts/mecha_equipment/tool/drill/proc/effects_post(atom/target)
	playsound(target, 'sound/mecha/mechdrill.ogg', 100, 1)
	if(!istype(target, /mob/living))
		spark(target)
	else
		playsound(target, pick('sound/effects/squelch1.ogg', 'sound/effects/flesh_squelch.ogg'), 100, 1)

/obj/item/mecha_parts/mecha_equipment/tool/drill/action(atom/target)
	if(!action_checks(target))
		return
	if(isobj(target))
		if(!target.can_mech_drill())
			return
	set_ready_state(0)
	chassis.visible_message("<span class='red'><b>[chassis] starts to drill [target]!</b></span>", "You hear a drill.")
	occupant_message("<span class='red'><b>You start to drill [target]!</b></span>")
	var/C = chassis.loc
	var/T = target.loc	//why were these backwards? we may never know -Pete & Bauds, years apart

	if(istype(target, /turf/simulated/wall/invulnerable))
		occupant_message("<span class='red'>[target] is too durable to drill through.</span>")
		chassis.use_power(energy_drain)
		start_cooldown() //the cooldown is what makes the drill ready again

	else if(istype(target, /turf/simulated/wall))
		if(dig_walls)
			effects_pre(target)
			var/delay = istype(target, /turf/simulated/wall/r_wall) ? 10 : 2
			start_cooldown(delay)
			addtimer(new /callback(src, nameof(src::drill_wall_finished()), target, C), equip_cooldown * delay)
		else
			effects_pre(target)
			start_cooldown()
			addtimer(new /callback(src, nameof(src::drill_undrillable_finished()), target, C), equip_cooldown)

	else if(istype(target, /obj/structure/girder))
		effects_pre(target)
		start_cooldown()
		addtimer(new /callback(src, nameof(src::drill_girder_finished()), target, C), equip_cooldown)

	else if(istype(target, /turf/unsimulated/mineral))
		var/delay_mult = 1/MECHDRILL_ROCK_SPEED
		start_cooldown(delay_mult)
		addtimer(new /callback(src, nameof(src::drill_mineral_finished()), target, C), equip_cooldown * delay_mult)

	else if(istype(target, /turf/unsimulated/floor/asteroid)) //Digging for sand
		var/delay_mult = 1/MECHDRILL_SAND_SPEED
		start_cooldown(delay_mult)
		addtimer(new /callback(src, nameof(src::drill_sand_finished()), target, C), equip_cooldown * delay_mult)

	else
		effects_pre(target)
		start_cooldown()
		addtimer(new /callback(src, nameof(src::drill_target_finished()), target, C, T, chassis.occupant), equip_cooldown)
	return 1

/// TRUE while a timed drill action is still allowed to finish.
/obj/item/mecha_parts/mecha_equipment/tool/drill/proc/drill_still_placed(atom/target, turf/chassis_loc)
	return chassis && !QDELETED(target) && chassis_loc == chassis.loc && src == chassis.selected

/obj/item/mecha_parts/mecha_equipment/tool/drill/proc/drill_wall_finished(atom/target, turf/chassis_loc)
	set_ready_state(1)
	if(drill_still_placed(target, chassis_loc))
		log_message("Drilled through [target]")
		occupant_message("<span class='red'><b>Your powerful drill screeches as it tears through the last of \the [target], leaving nothing but a girder!</b></span>")
		chassis.visible_message("<span class='red'><b>[chassis] drills through \the [target]!</b></span>", "You hear a drill tearing through plating.")
		effects_post(target)
		//target.ex_act(3) //Why
		target.mech_drill_act(3)
	if(chassis)
		chassis.use_power(energy_drain)

/obj/item/mecha_parts/mecha_equipment/tool/drill/proc/drill_undrillable_finished(atom/target, turf/chassis_loc)
	set_ready_state(1)
	if(drill_still_placed(target, chassis_loc))
		occupant_message("<span class='red'>[target] is too durable to drill through.</span>")
	if(chassis)
		chassis.use_power(energy_drain)

/obj/item/mecha_parts/mecha_equipment/tool/drill/proc/drill_girder_finished(atom/target, turf/chassis_loc)
	set_ready_state(1)
	if(drill_still_placed(target, chassis_loc))
		log_message("Drilled through [target]")
		occupant_message("<span class='red'><b>Your drill destroys \the [target]!</b></span>")
		chassis.visible_message("<span class='red'><b>[chassis] destroys \the [target]!</b></span>", "You hear a drill breaking something.")
		effects_post(target)
		target.mech_drill_act(2)
	if(chassis)
		chassis.use_power(energy_drain)

/obj/item/mecha_parts/mecha_equipment/tool/drill/proc/drill_mineral_finished(atom/target, turf/chassis_loc)
	set_ready_state(1)
	if(drill_still_placed(target, chassis_loc))
		for(var/turf/unsimulated/mineral/M in range(chassis,1))
			if(get_dir(chassis,M)&chassis.dir && M.mining_difficulty < MINE_DIFFICULTY_DENSE)
				M.GetDrilled(safety_override = TRUE, driller = src)
		log_message("Drilled through [target]")
		if(istype(chassis, /obj/mecha/working))
			var/obj/mecha/working/W = chassis
			if(W.hydraulic_clamp && W.ore_box)
				var/count = 0
				for(var/obj/item/stack/ore/ore in range(chassis,1))
					if(get_dir(chassis,ore)&chassis.dir && W.ore_box.try_add_ore(ore))
						qdel(ore)
						count += ore.amount
				if(count)
					occupant_message("<span class='notice'>[count] ore successfully loaded into cargo compartment.</span>")
	if(chassis)
		chassis.use_power(energy_drain)

/obj/item/mecha_parts/mecha_equipment/tool/drill/proc/drill_sand_finished(atom/target, turf/chassis_loc)
	set_ready_state(1)
	if(drill_still_placed(target, chassis_loc))
		var/count = 0
		var/obj/structure/ore_box/ore_box
		var/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp/hydraulic_clamp
		if(istype(chassis, /obj/mecha/working))
			var/obj/mecha/working/W = chassis
			ore_box = W.ore_box
			hydraulic_clamp = W.hydraulic_clamp
		for(var/turf/unsimulated/floor/asteroid/M in range(chassis,1)) //Get a 3x3 area around the mech
			if(get_dir(chassis,M)&chassis.dir || istype(src, /obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill)) //Only dig frontmost 1x3 unless the drill is diamond
				M.gets_dug()
				if(hydraulic_clamp && ore_box)
					for(var/obj/item/stack/ore/glass/sandore in get_turf(M))
						if (ore_box.try_add_ore(sandore))
							qdel(sandore)
							count += sandore.amount
		log_message("Drilled through [target]")
		if(count)
			occupant_message("<span class='notice'>[count] sand successfully loaded into cargo compartment.</span>")
	if(chassis)
		chassis.use_power(energy_drain)

/// user is the pilot who started drilling. They may have climbed out since, so the chassis occupant is not read here.
/obj/item/mecha_parts/mecha_equipment/tool/drill/proc/drill_target_finished(atom/target, turf/chassis_loc, turf/target_loc, mob/user)
	set_ready_state(1)
	if(drill_still_placed(target, chassis_loc) && target.loc == target_loc) //also check that our target hasn't moved
		effects_post(target)
		if(istype(target, /mob/living) && user)
			var/mob/living/M = target
			M.attack_log +="\[[time_stamp()]\]<font color='orange'> Mech Drilled by [user.name] ([user.ckey]) with [src.name]</font>"
			user.attack_log += "\[[time_stamp()]\]<font color='red'> Mech Drilled [M.name] ([M.ckey]) with [src.name]</font>"
			log_attack("<font color='red'>[user.name] ([user.ckey]) mech drilled [M.name] ([M.ckey]) with [src.name]</font>" )
			M.assaulted_by(user)
		log_message("Drilled through [target]")
		occupant_message("<span class='red'><b>You drill into \the [target].</b></span>")
		chassis.visible_message("<span class='red'><b>[chassis] drills into \the [target]!</b></span>", "You hear a drill breaking something.")
		target.mech_drill_act(2)
	if(chassis)
		chassis.use_power(energy_drain)

/obj/item/mecha_parts/mecha_equipment/tool/drill/can_attach(obj/mecha/M as obj)
	if(..())
		if((istype(M, /obj/mecha/working) || istype(M, /obj/mecha/combat)) && !istype(M, /obj/mecha/working/clarke))
			return 1
	return 0

/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill
	name = "\improper Exosuit-Mounted Diamond Drill"
	desc = "This is an upgraded version of the drill that'll pierce the heavens! (Can be attached to: Combat and Mining Exosuits)"
	icon_state = "mecha_diamond_drill"
	origin_tech = Tc_MATERIALS + "=4;" + Tc_ENGINEERING + "=3"
	equip_cooldown = 15
	force = 15
	dig_walls = 1

	//OBJECT
	//ORIENTED
	//PROGRAMMING

#undef MECHDRILL_SAND_SPEED
#undef MECHDRILL_ROCK_SPEED
