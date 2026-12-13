// Mecha equipment: gravitational catapult (split out of tools.dm).

/obj/item/mecha_parts/mecha_equipment/gravcatapult
	name = "\improper Gravitational Catapult"
	desc = "An exosuit mounted Gravitational Catapult."
	icon_state = "mecha_teleport"
	origin_tech = Tc_BLUESPACE + "=2;" + Tc_MAGNETS + "=3"
	equip_cooldown = 10
	energy_drain = 100
	range = MELEE|RANGED
	equipment_slot = MECHA_SLOT_SPECIAL
	var/atom/movable/locked
	var/mode = 1 //1 - gravsling 2 - gravpush

	var/last_fired = 0  //Concept stolen from guns.
	var/fire_delay = 10 //Used to prevent spam-brute against humans.

/obj/item/mecha_parts/mecha_equipment/gravcatapult/action(atom/movable/target)
	if(world.time >= last_fired + fire_delay)
		last_fired = world.time
	else
		if (world.time % 3)
			occupant_message("<span class='warning'>[src] is not ready to fire again!")
		return 0

	switch(mode)
		if(1)
			if(!action_checks(target) && !locked)
				return
			if(!locked)
				if(!istype(target) || target.anchored)
					occupant_message("Unable to lock on [target]")
					return
				locked = target
				occupant_message("Locked on [target]")
				send_byjax(chassis.occupant,"exosuit.browser","\ref[src]",src.get_equip_info())
				return
			else if(target!=locked)
				if(locked in view(chassis))
					locked.throw_at(target, 14, 1.5)
					locked = null
					send_byjax(chassis.occupant,"exosuit.browser","\ref[src]",src.get_equip_info())
					set_ready_state(0)
					chassis.use_power(energy_drain)
					start_cooldown()
				else
					locked = null
					occupant_message("Lock on [locked] disengaged.")
					send_byjax(chassis.occupant,"exosuit.browser","\ref[src]",src.get_equip_info())
		if(2)
			if(!action_checks(target))
				return
			var/list/atoms = list()
			if(isturf(target))
				atoms = range(target,3)
			else
				atoms = orange(target,3)
			for(var/atom/movable/A in atoms)
				if(A.anchored)
					continue
				spawn(0)
					var/iter = 5-get_dist(A,target)
					for(var/i=0 to iter)
						step_away(A,target)
						sleep(2)
			set_ready_state(0)
			chassis.use_power(energy_drain)
			start_cooldown()
	return

/obj/item/mecha_parts/mecha_equipment/gravcatapult/get_equip_info()
	return "[..()] [mode==1?"([locked||"Nothing"])":null] \[<a href='?src=\ref[src];mode=1'>S</a>|<a href='?src=\ref[src];mode=2'>P</a>\]"

/obj/item/mecha_parts/mecha_equipment/gravcatapult/get_tgui_controls()
	return list(
		"readouts" = list(
			tgui_readout("Mode", mode == 1 ? "Gravsling" : "Gravpush"),
			tgui_readout("Locked", locked ? "[locked]" : "None", mode == 1 && !locked),
		),
		"buttons" = list(
			tgui_button("mode_1", "Gravsling", "magnet", list("mode" = "1"), mode == 1),
			tgui_button("mode_2", "Gravpush", "magnet", list("mode" = "2"), mode == 2),
		),
	)

/obj/item/mecha_parts/mecha_equipment/gravcatapult/Topic(href, href_list)
	if(..())
		return TRUE
	if(href_list["mode"])
		mode = text2num(href_list["mode"])
		send_byjax(chassis.occupant,"exosuit.browser","\ref[src]",src.get_equip_info())
	return

/obj/item/mecha_parts/mecha_equipment/gravcatapult/alt_action()
	if(mode == 1)
		mode = 2
		to_chat(chassis.occupant, "<span class='notice'>Push mode activated.</span>")
	else
		mode = 1
		to_chat(chassis.occupant, "<span class='notice'>Pull mode activated.</span>")
