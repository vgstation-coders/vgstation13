// Mecha equipment: radiation collector array (split out of tools.dm).

/obj/item/mecha_parts/mecha_equipment/tool/collector
	name = "\improper Exosuit-Mounted Radiation Collector Array"
	desc = "An exosuit-mounted Radiation Collector Array. (Can be attached to: Any exosuit)"
	icon_state = "mecha_collector"
	origin_tech = Tc_PLASMATECH + "=3;" + Tc_MAGNETS + "=2;" + Tc_POWERSTORAGE + "=4"
	equip_cooldown = 10
	energy_drain = 0
	range = MELEE
	active = FALSE
	var/obj/machinery/power/rad_collector/mech/collector

/obj/item/mecha_parts/mecha_equipment/tool/collector/initialize(mapload)
	. = ..()
	collector = new(src)
	collector.connected_module = src

/obj/item/mecha_parts/mecha_equipment/tool/collector/Destroy()
	QDEL_NULL(collector)
	..()

/obj/item/mecha_parts/mecha_equipment/tool/collector/action(atom/target)
	var/obj/item/weapon/tank/plasma/plas = target
	if(istype(plas))
		if(collector.P)
			occupant_message("There is already a tank in the radiation collector array.")
			return
		plas.forceMove(collector)
		collector.P = target
		occupant_message("You insert \the [target] into the radiation collector array.")
		update_equip_info()

/obj/item/mecha_parts/mecha_equipment/tool/collector/Topic(href,href_list)
	if(..())
		return TRUE
	if(href_list["toggle"])
		collector.toggle_power()
		occupant_message("Radiation collector array [collector.active ? "activated" : "deactivated"].")
	if(href_list["eject"])
		collector.eject()
	update_equip_info()

/obj/item/mecha_parts/mecha_equipment/tool/collector/get_equip_info()
	if(!collector.P)
		return "[..()] No tank loaded."
	if(collector.P.air_contents[GAS_PLASMA] <= 0)
		return "[..()] ERROR: Tank empty. \[<a href='?src=\ref[src];eject=0'>eject tank</a>\]"
	return "[..()] \[<a href='?src=\ref[src];toggle=0'>[collector.active ? "Deactivate" : "Activate"] radiation collector array</a>\]\[<a href='?src=\ref[src];eject=0'>eject tank</a>\]"

/obj/item/mecha_parts/mecha_equipment/tool/collector/get_tgui_controls()
	var/has_tank = collector.P ? TRUE : FALSE
	var/plasma = has_tank ? collector.P.air_contents[GAS_PLASMA] : 0
	return list(
		"readouts" = list(
			tgui_readout("Tank", has_tank ? "[collector.P]" : "None", !has_tank),
			tgui_readout("Plasma", has_tank ? "[round(plasma, 0.1)] mol" : "N/A", has_tank && plasma <= 0),
			tgui_readout("Array", collector.active ? "On" : "Off"),
		),
		"buttons" = list(
			tgui_button("toggle", "Toggle array", "power-off", list("toggle" = 1), collector.active, !has_tank || plasma <= 0),
			tgui_button("eject", "Eject tank", "eject", list("eject" = 1), FALSE, !has_tank),
		),
	)
