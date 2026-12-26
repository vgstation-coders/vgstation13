// Mecha equipment: cable layer (split out of medical_tools.dm).

/obj/item/mecha_parts/mecha_equipment/tool/cable_layer
	name = "\improper Cable Layer"
	icon_state = "mecha_wire"
	var/turf/old_turf
	var/obj/structure/cable/last_piece
	var/obj/item/stack/cable_coil/cable
	var/max_cable = 1000
	active = FALSE
	toggleable = TRUE

/obj/item/mecha_parts/mecha_equipment/tool/cable_layer/New()
	cable = new(src)
	cable.amount = 0
	..()

/obj/item/mecha_parts/mecha_equipment/tool/cable_layer/can_attach(obj/mecha/working/M)
	if(..())
		if(istype(M))
			return 1
	return 0

/obj/item/mecha_parts/mecha_equipment/tool/cable_layer/attach()
	..()
	chassis.register_event(/event/moved, src, nameof(src::layCable()))

/obj/item/mecha_parts/mecha_equipment/tool/cable_layer/detach()
	chassis.unregister_event(/event/moved, src, nameof(src::layCable()))
	return ..()

/obj/item/mecha_parts/mecha_equipment/tool/cable_layer/Destroy()
	if(chassis) //Not while it lies detached, or in a wreck
		chassis.unregister_event(/event/moved, src, nameof(src::layCable()))
	return ..()

/obj/item/mecha_parts/mecha_equipment/tool/cable_layer/action(var/obj/item/stack/cable_coil/target)
	if(!action_checks(target))
		return
	var/result = load_cable(target)
	var/message
	if(isnull(result))
		message = "<span class='red'>Unable to load [target] - no cable found.</span>"
	else if(!result)
		message = "Reel is full."
	else
		message = "[result] meters of cable successfully loaded."
		send_byjax(chassis.occupant,"exosuit.browser","\ref[src]",src.get_equip_info())
	occupant_message(message)
	return

/obj/item/mecha_parts/mecha_equipment/tool/cable_layer/Topic(href,href_list)
	if(..())
		return TRUE
	if(href_list["toggle"])
		set_active(!active)
		occupant_message("[src] [active?"a":"dea"]ctivated.")
		log_message("[active?"A":"Dea"]ctivated.")
		return
	if(href_list["cut"])
		if(cable && cable.amount)
			var/m = round(input(chassis.occupant,"Please specify the length of cable to cut","Cut cable",min(cable.amount,30)) as num, 1)
			m = clamp(m, 0, cable ? cable.amount : 0)
			if(m && chassis)
				use_cable(m)
				var/obj/item/stack/cable_coil/CC = new /obj/item/stack/cable_coil(get_turf(chassis))
				CC.amount = m
		else
			occupant_message("There's no more cable on the reel.")
	return

/obj/item/mecha_parts/mecha_equipment/tool/cable_layer/get_equip_info()
	var/output = ..()
	if(output)
		return "[output] \[Cable: [cable ? cable.amount : 0] m\][(cable && cable.amount) ? "- <a href='?src=\ref[src];toggle=1'>[active?"Dea":"A"]ctivate</a>|<a href='?src=\ref[src];cut=1'>Cut</a>" : null]"
	return

/obj/item/mecha_parts/mecha_equipment/tool/cable_layer/get_tgui_controls()
	var/cable_amount = cable ? cable.amount : 0
	return list(
		"readouts" = list(
			tgui_readout("Cable", "[cable_amount] m", cable_amount <= 0),
			tgui_readout("Laying", active ? "On" : "Off"),
		),
		"buttons" = list(
			tgui_button("cut", "Cut cable", "scissors", list("cut" = 1), FALSE, cable_amount <= 0),
		),
	)

/obj/item/mecha_parts/mecha_equipment/tool/cable_layer/proc/load_cable(var/obj/item/stack/cable_coil/CC)
	if(istype(CC) && CC.amount)
		var/cur_amount = cable? cable.amount : 0
		var/to_load = max(max_cable - cur_amount,0)
		if(to_load)
			to_load = min(CC.amount, to_load)
			if(!cable)
				cable = new /obj/item/stack/cable_coil(src)
				cable.amount = 0
			cable.amount += to_load
			CC.use(to_load)
			return to_load
		else
			return 0
	return

/obj/item/mecha_parts/mecha_equipment/tool/cable_layer/proc/use_cable(amount)
	if(!cable || cable.amount<1)
		set_active(FALSE)
		occupant_message("Cable depleted, [src] deactivated.")
		log_message("Cable depleted, [src] deactivated.")
		return
	if(cable.amount < amount)
		occupant_message("No enough cable to finish the task.")
		return
	cable.use(amount)
	update_equip_info()
	return 1

/obj/item/mecha_parts/mecha_equipment/tool/cable_layer/proc/reset()
	last_piece = null

/obj/item/mecha_parts/mecha_equipment/tool/cable_layer/proc/dismantleFloor(var/turf/new_turf)
	if(istype(new_turf, /turf/simulated/floor))
		var/turf/simulated/floor/T = new_turf
		if(!T.is_plating())
			if(!T.broken && !T.burnt)
				new T.floor_tile.type(T)
			T.make_plating()
	return !new_turf.intact

/obj/item/mecha_parts/mecha_equipment/tool/cable_layer/proc/layCable(atom/movable/mover)
	var/turf/new_turf = mover.loc
	if(!active || !istype(new_turf) || !dismantleFloor(new_turf))
		return reset()
	var/fdirn = turn(chassis.dir,180)
	for(var/obj/structure/cable/LC in new_turf)		// check to make sure there's not a cable there already
		if(LC.d1 == fdirn || LC.d2 == fdirn)
			return reset()
	if(!use_cable(1))
		return reset()
	var/obj/structure/cable/NC = new /obj/structure/cable(new_turf)
	NC.color = "#FF0000"
	NC.d1 = 0
	NC.d2 = fdirn
	NC.update_icon()

	var/datum/powernet/PN
	if(last_piece && last_piece.d2 != chassis.dir)
		last_piece.d1 = min(last_piece.d2, chassis.dir)
		last_piece.d2 = max(last_piece.d2, chassis.dir)
		last_piece.update_icon()
		PN = last_piece.powernet

	if(!PN)
		PN = new()
	NC.powernet = PN
	PN.cables += NC
	NC.mergeConnectedNetworks(NC.d2)

	//NC.mergeConnectedNetworksOnTurf()
	last_piece = NC
	return 1

/obj/item/mecha_parts/mecha_equipment/tool/cable_layer/alt_action()
	set_active(!active)
	occupant_message("[src] [active?"a":"dea"]ctivated.")
	log_message("[active?"A":"Dea"]ctivated.")
