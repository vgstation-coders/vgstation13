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

	else if(istype(target, /turf/simulated/wall))
		if(dig_walls)
			effects_pre(target)
			var/delay = istype(target, /turf/simulated/wall/r_wall) ? 10 : 2
			if(do_after_cooldown(target, delay) && C == chassis.loc && src == chassis.selected)
				log_message("Drilled through [target]")
				occupant_message("<span class='red'><b>Your powerful drill screeches as it tears through the last of \the [target], leaving nothing but a girder!</b></span>")
				chassis.visible_message("<span class='red'><b>[chassis] drills through \the [target]!</b></span>", "You hear a drill tearing through plating.")
				effects_post(target)
				//target.ex_act(3) //Why
				target.mech_drill_act(3)
		else
			effects_pre(target)
			if(do_after_cooldown(target, 1) && C == chassis.loc && src == chassis.selected)
				occupant_message("<span class='red'>[target] is too durable to drill through.</span>")

	else if(istype(target, /obj/structure/girder))
		effects_pre(target)
		if(do_after_cooldown(target) && C == chassis.loc && src == chassis.selected)
			log_message("Drilled through [target]")
			occupant_message("<span class='red'><b>Your drill destroys \the [target]!</b></span>")
			chassis.visible_message("<span class='red'><b>[chassis] destroys \the [target]!</b></span>", "You hear a drill breaking something.")
			effects_post(target)
			target.mech_drill_act(2)

	else if(istype(target, /turf/unsimulated/mineral))
		if(do_after_cooldown(target, 1/MECHDRILL_ROCK_SPEED) && C == chassis.loc && src == chassis.selected)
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

	else if(istype(target, /turf/unsimulated/floor/asteroid)) //Digging for sand
		if(do_after_cooldown(target, 1/MECHDRILL_SAND_SPEED) && C == chassis.loc && src == chassis.selected)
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

	else
		effects_pre(target)
		if(do_after_cooldown(target, 1) && C == chassis.loc && src == chassis.selected && target.loc == T) //also check that our target hasn't moved
			effects_post(target)
			if(istype(target, /mob/living))
				var/mob/living/M = target
				M.attack_log +="\[[time_stamp()]\]<font color='orange'> Mech Drilled by [chassis.occupant.name] ([chassis.occupant.ckey]) with [src.name]</font>"
				chassis.occupant.attack_log += "\[[time_stamp()]\]<font color='red'> Mech Drilled [M.name] ([M.ckey]) with [src.name]</font>"
				log_attack("<font color='red'>[chassis.occupant.name] ([chassis.occupant.ckey]) mech drilled [M.name] ([M.ckey]) with [src.name]</font>" )
				M.assaulted_by(chassis.occupant)
			log_message("Drilled through [target]")
			occupant_message("<span class='red'><b>You drill into \the [target].</b></span>")
			chassis.visible_message("<span class='red'><b>[chassis] drills into \the [target]!</b></span>", "You hear a drill breaking something.")
			target.mech_drill_act(2)

	chassis.use_power(energy_drain)
	return 1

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
