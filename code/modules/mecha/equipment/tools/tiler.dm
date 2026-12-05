// Mecha equipment: floor tiler (split out of tools.dm).

/obj/item/mecha_parts/mecha_equipment/tool/tiler
	name = "\improper Automatic Floor Tiler"
	desc = "An exosuit-mounted Automatic Floor Tiler. (Can be attached to: Any exosuit)"
	icon_state = "mecha_tiler"
	origin_tech = Tc_MATERIALS + "=3;" + Tc_ENGINEERING + "=3;" + Tc_MAGNETS + "=2;" + Tc_POWERSTORAGE + "=2"
	equip_cooldown = 10
	energy_drain = 50
	range = 0
	var/plating_active = FALSE
	var/tiling_active = FALSE

/obj/item/mecha_parts/mecha_equipment/tool/tiler/Topic(href,href_list)
	if(..())
		return TRUE
	if(href_list["toggle_plating"])
		plating_active = !plating_active
	if(href_list["toggle_tiling"])
		tiling_active = !tiling_active
	update_equip_info()

/obj/item/mecha_parts/mecha_equipment/tool/tiler/alt_action()
	if(plating_active || tiling_active)
		plating_active = 0
		tiling_active = 0
	else
		plating_active = 1
		tiling_active = 1
	to_chat(chassis.occupant, "Plating and tiling modes [plating_active?"enabled":"disabled"]")
	update_equip_info()

/obj/item/mecha_parts/mecha_equipment/tool/tiler/get_equip_info()
	return "[..()] \[<a href='?src=\ref[src];toggle_plating=0'>[plating_active ? "Deactivate" : "Activate"] automatic plating</a>\]\[<a href='?src=\ref[src];toggle_tiling=0'>[tiling_active ? "Deactivate" : "Activate"] automatic tiling</a>\]"

/obj/item/mecha_parts/mecha_equipment/tool/tiler/get_tgui_controls()
	return list(
		"readouts" = list(
			tgui_readout("Plating", plating_active ? "On" : "Off"),
			tgui_readout("Tiling", tiling_active ? "On" : "Off"),
		),
		"buttons" = list(
			tgui_button("plating", "Toggle plating", "layer-group", list("toggle_plating" = 1), plating_active),
			tgui_button("tiling", "Toggle tiling", "border-all", list("toggle_tiling" = 1), tiling_active),
		),
	)

/obj/item/mecha_parts/mecha_equipment/tool/tiler/on_mech_step()
	var/turf/T = get_turf(src)
	if(T.is_plating() && tiling_active)
		T.ChangeTurf(/turf/simulated/floor)
		playsound(T, 'sound/weapons/Genhit.ogg', 50, 1)
		return
	if(!plating_active)
		return
	var/canbuild = T.canBuildPlating()
	if(istype(T, /turf/simulated/floor/foamedmetal))
		canbuild = BUILD_IGNORE
	if(canbuild == BUILD_SUCCESS)
		var/obj/structure/lattice/L = locate(/obj/structure/lattice) in T
		if(!istype(L))
			return
		qdel(L)
	else if(canbuild != BUILD_IGNORE)
		return

	playsound(T, 'sound/weapons/Genhit.ogg', 50, 1)
	if(T.air)
		var/datum/gas_mixture/GM = T.air
		if(GM.pressure > HALF_ATM)
			T.ChangeTurf(/turf/simulated/floor/plating)
			return
	T.ChangeTurf(/turf/simulated/floor/plating/airless)
