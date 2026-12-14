// Mecha equipment: mounted rapid-construction device (split out of tools.dm).

/obj/item/mecha_parts/mecha_equipment/tool/red
	name = "\improper Exosuit-Mounted RED"
	desc = "An exosuit-mounted Rapid Engineering Device. (Can be attached to: Any exosuit)"
	icon_state = "mecha_rcd"
	origin_tech = Tc_MATERIALS + "=4;" + Tc_BLUESPACE + "=3;" + Tc_MAGNETS + "=4;" + Tc_POWERSTORAGE + "=4"
	equip_cooldown = 10
	energy_drain = 250
	range = MELEE|RANGED
	var/device = 0	//0 - RCD, 1 - RPD
	var/mode = 0 //0 - deconstruct, 1 - wall or floor, 2 - airlock.
	var/disabled = 0 //malf
	var/obj/item/device/rcd/rpd/mech/RPD
	var/obj/item/device/rcd/matter/engineering/mech/RCD
	var/obj/item/tool/wrench/socket/sock

/obj/item/mecha_parts/mecha_equipment/tool/red/initialize(mapload)
	. = ..()
	RPD = new(src)
	RCD = new(src)
	sock = new(src)
	red_tool_list += src

/obj/item/mecha_parts/mecha_equipment/tool/red/Destroy()
	QDEL_NULL(RPD)
	QDEL_NULL(RCD)
	QDEL_NULL(sock)
	red_tool_list -= src
	..()

/obj/item/mecha_parts/mecha_equipment/tool/red/action(atom/target)
	if(istype(target,/area/shuttle)||istype(target, /turf/space/transit))//>implying these are ever made -Sieve
		disabled = 1
	else
		disabled = 0
	if(!istype(target, /turf) && !istype(target, /obj/machinery/door/airlock) && !istype(target, /obj/machinery/atmospherics) && !istype(target, /obj/item/pipe))
		target = get_turf(target)
	if(!action_checks(target) || disabled || get_dist(chassis, target)>3)
		return
	var/obj/item/device/rcd/R = RCD
	if(device)
		R = RPD
		if((istype(target, /obj/machinery/atmospherics) && !istype(R.selected, /datum/rcd_schematic/paint_pipes)) || (istype(target, /obj/item/pipe) && !istype(R.selected, /datum/rcd_schematic/decon_pipes)))
			target.attackby(sock, chassis.occupant)
			return
		if(!R.selected)
			return
		R.busy  = TRUE // Busy to prevent switching schematic while it's in use.
		var/t = R.selected.attack(target, chassis.occupant)
		if(!t) // No errors
			chassis.use_power(energy_drain/5)
		else
			occupant_message("<span class='warning'>\The [src]'s error light flickers[istext(t) ? ": [t]" : "."]</span>")
	else
		if(!R.selected_schem)
			return
		R.busy  = TRUE
		var/c = R.selected_schem.build(target, chassis.occupant)
		if(c) //why is it the other way around
			chassis.use_power(energy_drain)
		else
			occupant_message("<span class='warning'>\The [src]'s error light flickers.</span>")

	R.busy = FALSE

/obj/item/mecha_parts/mecha_equipment/tool/red/Topic(href,href_list)
	if(..())
		return TRUE
	if(href_list["RCDmenu"])
		RCD.attack_self(chassis.occupant)
	if(href_list["RPDmenu"])
		RPD.attack_self(chassis.occupant)
	if(href_list["swap"])
		device = !device
	update_equip_info()

/obj/item/mecha_parts/mecha_equipment/tool/red/get_equip_info()
	if(device)
		return "[..()] \[<a href='?src=\ref[src];RPDmenu=0'>Open piping interface</a>\]\[<a href='?src=\ref[src];swap=0'>Switch to construction mode</a>\]"
	else
		return "[..()] \[<a href='?src=\ref[src];RCDmenu=0'>Open construction menu</a>\]\[<a href='?src=\ref[src];swap=0'>Switch to piping mode</a>\]"

/obj/item/mecha_parts/mecha_equipment/tool/red/get_tgui_controls()
	return list(
		"readouts" = list(
			tgui_readout("Mode", device ? "Piping (RPD)" : "Construction (RCD)"),
			tgui_readout("Schematic", device ? (RPD.selected ? "[RPD.selected]" : "None") : (RCD.selected_schem ? "[RCD.selected_schem]" : "None")),
		),
		"buttons" = list(
			tgui_button("menu", device ? "Piping interface" : "Construction menu", "wrench", device ? list("RPDmenu" = 1) : list("RCDmenu" = 1)),
			tgui_button("swap", "Swap mode", "sync", list("swap" = 1)),
		),
	)

/obj/item/mecha_parts/mecha_equipment/tool/red/alt_action()
	var/obj/item/device/rcd/activeDevice = device ? RPD : RCD
	activeDevice.attack_self(chassis.occupant)
