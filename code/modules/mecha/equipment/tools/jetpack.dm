// Mecha equipment: exosuit jetpack (split out of tools.dm).

/obj/item/mecha_parts/mecha_equipment/jetpack
	name = "\improper Exosuit-Mounted Jetpack"
	desc = "Using directed ion bursts and cunning solar wind reflection technique, this device enables controlled space flight."
	icon_state = "mecha_jetpack"
	origin_tech = Tc_MATERIALS + "=5;" + Tc_ENGINEERING + "=5;" + Tc_MAGNETS + "=4"
	equip_cooldown = 5
	energy_drain = 75
	active = FALSE
	toggleable = TRUE
	var/wait = 0
	var/datum/effect/system/trail/ion_trail

/obj/item/mecha_parts/mecha_equipment/jetpack/can_attach(obj/mecha/M as obj)
	if(!M.get_equipment(src.type))
		return ..()

/obj/item/mecha_parts/mecha_equipment/jetpack/attach(obj/mecha/M as obj)
	..()
	if(!ion_trail)
		ion_trail = new /datum/effect/system/trail()
	ion_trail.set_up(chassis)
	linked_spell = new /spell/mech/jetpack(M, src)
	return

/obj/item/mecha_parts/mecha_equipment/jetpack/proc/toggle()
	if(!chassis)
		return
	active ? turn_off() : turn_on()
	return active

/obj/item/mecha_parts/mecha_equipment/jetpack/activate()
	toggle()

/spell/mech/jetpack/cast(list/targets, mob/user)
	linked_equipment.activate()

/obj/item/mecha_parts/mecha_equipment/jetpack/proc/turn_on()
	set_active(TRUE)
	ion_trail.start()
	occupant_message("Jetpack Activated.")
	log_message("Jetpack Activated.")

/obj/item/mecha_parts/mecha_equipment/jetpack/proc/turn_off()
	set_active(FALSE)
	ion_trail.stop()
	occupant_message("Jetpack Deactivated.")
	log_message("Jetpack Deactivated.")

/obj/item/mecha_parts/mecha_equipment/jetpack/on_mech_domove(direction)
	if(!action_checks())
		return FALSE
	var/move_result = 0
	if(chassis.hasInternalDamage(MECHA_INT_CONTROL_LOST))
		move_result = step_rand(chassis)
	else if(chassis.dir!=direction)
		chassis.dir = direction
		move_result = 1
	else
		move_result	= step(chassis,direction)
		if(chassis.occupant)
			for(var/obj/effect/speech_bubble/B in range(1, chassis))
				if(B.parent == chassis.occupant)
					B.forceMove(chassis.loc)
	if(move_result)
		wait = 1
		chassis.use_power(energy_drain)
		if(!chassis.pr_inertial_movement.active())
			chassis.pr_inertial_movement.start(list(chassis,direction))
		else
			chassis.pr_inertial_movement.set_process_args(list(chassis,direction))
		addtimer(new /callback(src, nameof(src::jetpack_thrust_finished())), equip_cooldown)
		return 1
	return TRUE

/// Clears the movement debounce once the jetpack cooldown has elapsed.
/obj/item/mecha_parts/mecha_equipment/jetpack/proc/jetpack_thrust_finished()
	wait = 0

/obj/item/mecha_parts/mecha_equipment/jetpack/action_checks()
	if(!active || wait)
		return 0
	if(energy_drain && !chassis.has_charge(energy_drain))
		return 0
	if(crit_fail)
		return 0
	if(chassis.check_for_support())
		return 0
	return 1

/obj/item/mecha_parts/mecha_equipment/jetpack/get_equip_info()
	if(!chassis)
		return
	return "<span style=\"color:[active?"#0f0":"#f00"];\">*</span>&nbsp;[src.name] \[<a href=\"?src=\ref[src];toggle=1\">Toggle</a>\]"

/obj/item/mecha_parts/mecha_equipment/jetpack/Topic(href,href_list)
	if(..())
		return TRUE
	if(href_list["toggle"])
		toggle()
