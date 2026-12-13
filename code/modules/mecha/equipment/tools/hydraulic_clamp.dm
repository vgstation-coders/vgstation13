// Mecha equipment: hydraulic clamp (split out of tools.dm).

/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp
	name = "\improper Hydraulic Clamp"
	icon_state = "mecha_clamp"
	equip_cooldown = 15
	energy_drain = 10
	var/dam_force = 20
	var/obj/lifting //the object held anchored while the loading cooldown runs

/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp/Destroy()
	//The loading timer dies with the clamp, so let go of the object here.
	if(lifting && !lifting.gcDestroyed)
		lifting.anchored = 0
	lifting = null
	..()

/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp/can_attach(obj/mecha/working/M as obj)
	if(..())
		if(istype(M))
			return 1
	return 0

/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp/attach(obj/mecha/M as obj)
	..()
	if(istype(chassis, /obj/mecha/working))
		var/obj/mecha/working/W = chassis
		W.hydraulic_clamp = src
	return

/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp/detach()
	if(istype(chassis, /obj/mecha/working))
		var/obj/mecha/working/W = chassis
		W.hydraulic_clamp = null
	..()

/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp/action(atom/target)
	if(!action_checks(target))
		return
	if(!istype(chassis, /obj/mecha/working))
		return
	var/obj/mecha/working/W = chassis

	if(istype(target,/obj/machinery/power/supermatter))
		var/obj/machinery/power/supermatter/supermatter = target
		if(supermatter.damage) //is it overheating
			occupant_message("<span class='danger'>The supermatter is fluctuating too wildly to safely lift!</span>")
			return
	if(istype(target, /obj/structure/bed))
		occupant_message("<span class='warning'>Safety features prevent this action.</span>")
		return //no picking up rollerbeds
	var/list/living_in_target = target.search_contents_for(/mob/living)
	if(living_in_target.len) //no picking up lockers with people in them
		occupant_message("<span class='warning'>Safety features prevent this action.</span>")
		return

	if(istype(target,/obj))
		var/obj/O = target
		if (istype(O, /obj/machinery/door/firedoor))
			var/obj/machinery/door/firedoor/FD = O
			if (!FD.operating)
				playsound(FD, 'sound/mecha/hydraulic.ogg', 100, 1)
				FD.force_open(chassis.occupant, src)
			return
		if(!O.anchored)
			if(istype(O, /obj/item/stack/ore) && W.ore_box)
				var/count = 0
				for(var/obj/item/stack/ore/I in get_turf(target))
					if(W.ore_box.try_add_ore(I))
						qdel(I)
						count += I.amount
				if(count)
					log_message("Loaded [count] ore into compatible ore box.")
					occupant_message("<span class='notice'>[count] ore successfully loaded into cargo compartment.</span>")
					chassis.visible_message("[chassis] scoops up the ore from the ground and loads it into cargo compartment.")
			else if(W.cargo.len < W.cargo_capacity)
				occupant_message("You lift [target] and start to load it into cargo compartment.")
				chassis.visible_message("[chassis] lifts [target] and starts to load it into cargo compartment.")
				playsound(chassis, 'sound/mecha/hydraulic.ogg', 100, 1)
				set_ready_state(0)
				chassis.use_power(energy_drain)
				O.anchored = 1 //Why
				lifting = O
				var/T = chassis.loc
				start_cooldown()
				addtimer(new /callback(src, nameof(src::clamp_load_finished()), O, T), equip_cooldown)
			else
				occupant_message("<span class='red'>Not enough room in cargo compartment.</span>")
		else
			if(!istype(O,/obj/structure/rack/crate_shelf)) //To avoid another tab, we exit here if we're not an anchored crate shelf!
				occupant_message("<span class='red'>[target] is firmly secured.</span>")
				return
			//Crate shelf direct unloading
			if(!W.cargo.len) //Nothing in the cargo bay? No unloading needed!
				return
			var/total_crates = 0
			var/obj/crate_to_load
			var/list/crate_list = list()
			for(var/obj/structure/closet/crate/counted_crate in W.cargo) //Count the amount of crates in the mech cargo
				total_crates++
				var/name_attempt = counted_crate.name //Brace yourself for the 6 roundstart "crate" crates on box!
				var/exists = crate_list[name_attempt]
				if(exists) //If a crate already exists with the same name, generate a number for it so they don't stack in one list entry
					var/count_trial = 2
					while(crate_list[name_attempt])
						name_attempt = "[counted_crate.name] #[count_trial]"
						count_trial++
				crate_list[name_attempt] = counted_crate
				crate_to_load = counted_crate
			if(!total_crates) //No crates found in the mech cargo
				return
			if(total_crates >= 2) //If there's more than one crate, pick the one to unload
				var/response = input(chassis.occupant,"Which crate to unload?", "[src]", "Cancel") as null|anything in crate_list
				if(response == "Cancel" || !response)
					return
				if(!W.Adjacent(O)) //Moved away somehow
					return
				crate_to_load = crate_list[response]
			occupant_message("You lift [crate_to_load] and start to load it into [O].")
			chassis.visible_message("[chassis] lifts [crate_to_load] and starts to load it into [O].")
			playsound(chassis, 'sound/mecha/hydraulic.ogg', 100, 1)
			set_ready_state(0)
			chassis.use_power(energy_drain)
			start_cooldown()
			addtimer(new /callback(src, nameof(src::clamp_unload_finished()), O, crate_to_load), equip_cooldown)

	else if(istype(target,/mob/living))
		var/mob/living/M = target
		if(M.stat == DEAD)
			return
		if(chassis.occupant.a_intent == I_HURT)
			if(istype(chassis, /obj/mecha/working/clarke))
				to_chat(chassis.occupant, "<span class='warning'>WARNING: OSHA regulations prohibit use of \the [src] in that way.</span>")
				return
			playsound(chassis, 'sound/mecha/hydraulic.ogg', 100, 1)
			playsound(target, pick('sound/effects/squelch1.ogg', 'sound/effects/flesh_squelch.ogg'), 100, 1)
			M.take_overall_damage(dam_force)
			if(!M)
				return //we killed some sort of simple animal and the corpse was deleted.
			M.adjustOxyLoss(round(dam_force/2))
			M.updatehealth()
			occupant_message("<span class='warning'>You squeeze [target] with [src.name]. Something cracks.</span>")
			chassis.visible_message("<span class='warning'>[chassis] squeezes [target].</span>")
			M.attack_log +="\[[time_stamp()]\]<font color='orange'> Mech Squeezed by [chassis.occupant.name] ([chassis.occupant.ckey]) with [src.name]</font>"
			chassis.occupant.attack_log += "\[[time_stamp()]\]<font color='red'> Mech Squeezed [M.name] ([M.ckey]) with [src.name]</font>"
			log_attack("<font color='red'>[chassis.occupant.name] ([chassis.occupant.ckey]) mech squeezed [M.name] ([M.ckey]) with [src.name]</font>" )
		else
			step_away(M,chassis)
			occupant_message("You push [target] out of the way.")
			chassis.visible_message("[chassis] pushes [target] out of the way.")
		set_ready_state(0)
		chassis.use_power(energy_drain)
		start_cooldown()
	return 1

/// Finishes loading an object into the cargo compartment after the cooldown.
/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp/proc/clamp_load_finished(obj/O, turf/chassis_loc)
	set_ready_state(1)
	if(lifting == O)
		lifting = null
	if(QDELETED(O))
		return
	//The clamp only lifts loose objects, so loose is what a failed lift puts back.
	if(!chassis)
		O.anchored = 0
		return
	var/list/oh_shit_new_living_in_target = O.search_contents_for(/mob/living)
	if(oh_shit_new_living_in_target.len)
		O.anchored = 0
		occupant_message("<span class='warning'>Safety features prevent this action.</span>")
		return
	if(istype(chassis, /obj/mecha/working) && chassis_loc == chassis.loc && src == chassis.selected)
		var/obj/mecha/working/W = chassis
		if(istype(O.loc,/obj/structure/rack/crate_shelf)) //Loading a crate from a crate shelf
			var/obj/structure/rack/crate_shelf/shelf = O.loc
			shelf.force_unload(O)
		W.cargo += O
		O.forceMove(chassis)
		if(!W.ore_box && istype(O, /obj/structure/ore_box))
			W.ore_box = O
		O.anchored = 0 //Why?
		occupant_message("<span class='notice'>[O] successfully loaded.</span>")
		log_message("Loaded [O]. Cargo compartment capacity: [W.cargo_capacity - W.cargo.len]")
	else
		occupant_message("<span class='red'>You must hold still while handling objects.</span>")
		O.anchored = 0

/// Finishes unloading a crate onto a crate shelf after the cooldown.
/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp/proc/clamp_unload_finished(atom/target, obj/crate_to_load)
	set_ready_state(1)
	if(!chassis || QDELETED(target) || QDELETED(crate_to_load))
		return
	if(!istype(chassis, /obj/mecha/working))
		return
	var/obj/mecha/working/W = chassis
	if(W != crate_to_load.loc) //Protection against hitting the unload button while unloading
		return
	if(!W.Adjacent(target)) //Moved away somehow
		return
	var/obj/structure/rack/crate_shelf/shelf = target
	shelf.force_load(crate_to_load) //Force the crate into the shelf
	W.cargo -= crate_to_load //Remove the shelf from the cargo hold list
	W.log_message("Unloaded [crate_to_load]. Cargo compartment capacity: [W.cargo_capacity - W.cargo.len]")
	occupant_message("<span class='notice'>[crate_to_load] successfully unloaded.</span>")
