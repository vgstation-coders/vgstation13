// Mecha equipment: safety clamp (split out of tools.dm).

//This is pretty much just for the death-ripley so that it is harmless
/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp
	name = "\improper KILL CLAMP"
	icon_state = "mecha_clamp"
	equip_cooldown = 15
	energy_drain = 0
	var/dam_force = 0
	var/obj/mecha/working/ripley/cargo_holder
	var/obj/lifting //the object held anchored while the loading cooldown runs

/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp/Destroy()
	//The loading timer dies with the clamp, so let go of the object here.
	if(lifting && !lifting.gcDestroyed)
		lifting.anchored = 0
	lifting = null
	..()

/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp/can_attach(obj/mecha/working/ripley/M as obj)
	if(..())
		if(istype(M))
			return 1
	return 0

/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp/attach(obj/mecha/M as obj)
	..()
	cargo_holder = M
	return

/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp/action(atom/target)
	//this whole thing is seriously fucking stupid and should be a child of the clamp
	if(!action_checks(target))
		return
	if(!cargo_holder)
		return
	if(istype(target,/obj))
		var/obj/O = target
		if(!O.anchored)
			if(cargo_holder.cargo.len < cargo_holder.cargo_capacity)
				chassis.occupant_message("You lift [target] and start to load it into cargo compartment.")
				chassis.visible_message("[chassis] lifts [target] and starts to load it into cargo compartment.")
				set_ready_state(0)
				chassis.use_power(energy_drain)
				O.anchored = 1
				lifting = O
				var/T = chassis.loc
				start_cooldown()
				addtimer(new /callback(src, nameof(src::safety_clamp_load_finished()), O, T), equip_cooldown)
			else
				chassis.occupant_message("<span class='red'>Not enough room in cargo compartment.</span>")
		else
			chassis.occupant_message("<span class='red'>[target] is firmly secured.</span>")

	else if(istype(target,/mob/living))
		var/mob/living/M = target
		if(M.stat>1)
			return
		if(chassis.occupant.a_intent == I_HURT)
			chassis.occupant_message("<span class='warning'>You obliterate [target] with [src.name], leaving blood and guts everywhere.</span>")
			chassis.visible_message("<span class='warning'>[chassis] destroys [target] in an unholy fury.</span>")
		if(chassis.occupant.a_intent == I_DISARM)
			chassis.occupant_message("<span class='warning'>You tear [target]'s limbs off with [src.name].</span>")
			chassis.visible_message("<span class='warning'>[chassis] rips [target]'s arms off.</span>")
		else
			step_away(M,chassis)
			chassis.occupant_message("You smash into [target], sending them flying.")
			chassis.visible_message("[chassis] tosses [target] like a piece of paper.")
		set_ready_state(0)
		chassis.use_power(energy_drain)
		start_cooldown()
	return 1

/// Finishes loading an object into the cargo compartment after the cooldown.
/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp/proc/safety_clamp_load_finished(obj/O, turf/chassis_loc)
	set_ready_state(1)
	if(lifting == O)
		lifting = null
	if(QDELETED(O) || !cargo_holder)
		return
	//The clamp only lifts loose objects, so loose is what a failed lift puts back.
	if(!chassis)
		O.anchored = 0
		return
	if(chassis_loc == chassis.loc && src == chassis.selected)
		cargo_holder.cargo += O
		O.forceMove(chassis)
		O.anchored = 0
		chassis.occupant_message("<span class='notice'>[O] successfully loaded.</span>")
		chassis.log_message("Loaded [O]. Cargo compartment capacity: [cargo_holder.cargo_capacity - cargo_holder.cargo.len]")
	else
		chassis.occupant_message("<span class='red'>You must hold still while handling objects.</span>")
		O.anchored = 0
