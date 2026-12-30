// Wall-mounted star map: the overmap's chart and a ship's course, read only. The TGUI side is StarMapDisplay.tsx.
// Built like a station holomap: a frame from metal, then the circuitboard, cable and a glass screen.

/obj/machinery/star_map
	name = "star map"
	desc = "A wall display charting the sector, and where in it you are."
	icon = 'icons/obj/star_map.dmi'
	icon_state = "star_map"
	anchored = 1
	density = 0
	use_power = MACHINE_POWER_USE_IDLE
	idle_power_usage = 10
	active_power_usage = 10
	dir = NORTH

	use_auto_lights = 1
	light_color = "#4F8FE6"
	light_power_on = 1
	light_range_on = 2

	machine_flags = SCREWTOGGLE | FIXED2WORK | CROWDESTROY

	layer = ABOVE_WINDOW_LAYER

	/// The chart on the screen, drawn above lighting so it glows in the dark
	var/image/screen

/obj/machinery/star_map/initialize(mapload)
	. = ..()
	flow_flags |= ON_BORDER
	component_parts = 0
	screen = image(icon, "star_map_screen")
	screen.plane = ABOVE_LIGHTING_PLANE
	screen.layer = ABOVE_LIGHTING_LAYER
	update_icon()

/obj/machinery/star_map/Destroy()
	screen = null
	return ..()

/// The ship whose course this map shows: the one it's mounted on, else the sector's own (the Odyssey), if any
/obj/machinery/star_map/proc/get_ship()
	var/datum/overmap/OM = SSovermap?.overmap
	if(!OM)
		return null
	var/area/A = get_area(src)
	for(var/datum/shuttle/S in shuttles)
		if(S.overmap_ship && (A in S.linked_areas))
			return S.overmap_ship
	return OM.home_ship()

/// The place on the chart this map is at, for maps with no ship to follow: the station, or a site it's on
/obj/machinery/star_map/proc/get_here()
	var/datum/virtual_z/vz = get_virtual_z()
	return vz?.overmap_poi

/obj/machinery/star_map/attack_hand(mob/user)
	if(!is_operational() || !anchored)
		return
	add_fingerprint(user)
	tgui_interact(user)

/obj/machinery/star_map/attack_paw(mob/user)
	attack_hand(user)

/obj/machinery/star_map/attack_ai(mob/user)
	attack_hand(user)

/obj/machinery/star_map/attack_ghost(mob/user)
	tgui_interact(user)

/obj/machinery/star_map/tgui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		if(!isobserver(user))
			flick("star_map_activate", src)
		ui = new(user, src, "StarMapDisplay", name)
		ui.set_autoupdate(TRUE)
		ui.open()

/obj/machinery/star_map/ui_assets(mob/user)
	return list(/datum/asset/spritesheet/overmap)

/obj/machinery/star_map/ui_state(mob/user)
	return default_state

/obj/machinery/star_map/ui_status(mob/user, datum/ui_state/state)
	if(!is_operational() || !anchored)
		return UI_CLOSE
	return ..()

/obj/machinery/star_map/ui_data(mob/user)
	var/datum/overmap_object/ship/ship = get_ship()
	return list("overmap" = overmap_chart_payload(ship, here = ship ? null : get_here()))

/obj/machinery/star_map/power_change()
	. = ..()
	update_icon()

/obj/machinery/star_map/update_icon()
	overlays.len = 0
	if(stat & BROKEN)
		icon_state = "star_mapb"
		kill_moody_light()
	else if((stat & (FORCEDISABLE|NOPOWER)) || !anchored)
		icon_state = "star_map0"
		kill_moody_light()
	else
		icon_state = "star_map"
		overlays += screen
		update_moody_light('icons/lighting/moody_lights.dmi', "overlay_holomap")

	switch(dir)
		if(NORTH)
			pixel_x = 0
			pixel_y = WORLD_ICON_SIZE
		if(SOUTH)
			pixel_x = 0
			pixel_y = -1*WORLD_ICON_SIZE
		if(EAST)
			pixel_x = WORLD_ICON_SIZE
			pixel_y = 0
		if(WEST)
			pixel_x = -1*WORLD_ICON_SIZE
			pixel_y = 0

	if(panel_open)
		overlays += "star_map-panel"

/obj/machinery/star_map/proc/set_broken()
	stat |= BROKEN
	update_icon()

/obj/machinery/star_map/ex_act(severity)
	switch(severity)
		if(1)
			qdel(src)
		if(2)
			if(prob(50))
				qdel(src)
			else
				set_broken()
		if(3)
			if(prob(25))
				set_broken()

/obj/machinery/star_map/crowbarDestroy(mob/user, obj/item/tool/crowbar/C)
	user.visible_message("[user] begins to pry out \the [src] from the wall.", "You begin to pry out \the [src] from the wall...")
	if(do_after(user, src, 40))
		user.visible_message("[user] detaches \the [src] from the wall.", "You detach \the [src] from the wall.")
		C.playtoolsound(src, 50)
		new /obj/item/mounted/frame/star_map(loc)
		for(var/obj/I in src)
			qdel(I)
		new /obj/item/weapon/circuitboard/star_map(loc)
		new /obj/item/stack/cable_coil(loc, 5)
		new /obj/item/stack/sheet/glass/glass(loc, 1)
		return 1
	return 0

/obj/item/weapon/circuitboard/star_map
	icon = 'icons/obj/module.dmi'
	name = "star map module"
	icon_state = "card_mod"
	desc = "Charting circuits for wall-mounted star maps."
	board_type = OTHER

// Construction: the holomap's frame and steps, with this circuitboard and result

/obj/item/mounted/frame/star_map
	name = "star map frame"
	desc = "A wall display charting the sector."
	icon = 'icons/obj/star_map.dmi'
	icon_state = "star_map_frame0"
	flags = FPRINT
	mount_reqs = list("nospace")

/obj/item/mounted/frame/star_map/do_build(turf/on_wall, mob/user)
	new /obj/machinery/station_map_frame/star_map(get_turf(src), get_dir(user, on_wall))
	qdel(src)

/obj/machinery/station_map_frame/star_map
	name = "star map frame"
	desc = "A wall display charting the sector."
	icon = 'icons/obj/star_map.dmi'
	icon_state = "star_map_frame0"
	construct_type = /datum/construction/reversible/station_map/star_map

/datum/construction/reversible/station_map/star_map
	result = /obj/machinery/star_map
	base_icon = "star_map_frame"
	decon = /obj/item/mounted/frame/star_map

/datum/construction/reversible/station_map/star_map/New(atom)
	// The first step takes the circuitboard: ours instead of the holomap's
	var/list/first_step = steps[steps.len]
	var/list/next = first_step[Co_NEXTSTEP]
	next[Co_KEY] = /obj/item/weapon/circuitboard/star_map
	..()

/datum/construction/reversible/station_map/star_map/spawn_result(mob/user)
	var/obj/machinery/star_map/S = new result(get_turf(holder))
	S.dir = holder.dir
	S.update_icon()
	QDEL_NULL(holder)
