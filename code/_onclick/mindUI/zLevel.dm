#define ZMAP_UI_SIZE 260
#define ZMAP_UI_PADDING 5

// vLevel type colors for the map display
#define ZMAP_COLOR_TRANSIT   "#FFC800" // Yellow - shuttles in motion
#define ZMAP_COLOR_PARKING   "#6464FF" // Blue - parked shuttles
#define ZMAP_COLOR_PLANET    "#32C832" // Green - planetary surfaces
#define ZMAP_COLOR_PROTECTED "#C83232" // Red - protected areas (centcomm, dungeons, etc)
#define ZMAP_COLOR_SPACE     "#969696" // Gray - space areas (station, derelict, etc)
#define ZMAP_COLOR_CURRENT   "#FFFFFF" // White - current location highlight

////////////////////////////////////////////////////////
//													  //
//					   Z-LEVEL MAP					  //
//													  //
////////////////////////////////////////////////////////
// Displays a simple map of all virtual z-levels on a z-level, its host (a /datum/zLevel)
// Clicking any of the virtual z-levels will teleport the user to its center
// Admins can access this via the map button in the Level Manager UI

/datum/mind_ui/window/zlevel_map
	x = "CENTER"
	y = "CENTER"
	single_instance = TRUE
	element_types_to_spawn = list(
		/obj/abstract/mind_ui_element/zmap_base,
		/obj/abstract/mind_ui_element/zmap_legend,
		/obj/abstract/mind_ui_element/hoverable/close/zlevel_map,
		/obj/abstract/mind_ui_element/hoverable/movable/move/zlevel_map,
		)
	var/datum/virtual_z/marked_vz // The one that "You are here" was last drawn for

/datum/mind_ui/window/zlevel_map/GetState(var/mob/user)
	return admin_state

/datum/mind_ui/window/zlevel_map/Display()
	..()
	if (!gcDestroyed)
		RebuildMap()

/datum/mind_ui/window/zlevel_map/Refresh()
	..()
	if (!gcDestroyed)
		RebuildMap()

// Moves "You are here" along when the viewer changes level. That isn't left to /event/v_transition, which flying ghosts don't cause.
/datum/mind_ui/window/zlevel_map/OnTrackedMoved(var/atom/movable/mover)
	..()
	if (gcDestroyed)
		return
	var/mob/viewer = GetUser()
	if (viewer?.get_virtual_z() != marked_vz)
		Refresh()

/datum/mind_ui/window/zlevel_map/proc/RebuildMap()
	ClearElements(/obj/abstract/mind_ui_element/hoverable/virtual_z_display)
	var/datum/zLevel/z_to_show = host
	if(!istype(z_to_show))
		return
	// Determine viewer's current vLevel for highlighting
	var/mob/viewer = GetUser()
	marked_vz = viewer?.get_virtual_z()
	for(var/datum/virtual_z/vz in z_to_show.virtual_z_levels)
		AddElement(new /obj/abstract/mind_ui_element/hoverable/virtual_z_display(null, src, vz, vz == marked_vz))

//------------------------------------------------------------

/obj/abstract/mind_ui_element/zmap_base
	icon = 'icons/ui/zlevel_map/260x260.dmi'
	icon_state = "base"
	layer = MIND_UI_BACK
	offset_x = -ZMAP_UI_SIZE/2
	offset_y = -ZMAP_UI_SIZE/2

/obj/abstract/mind_ui_element/zmap_legend
	layer = MIND_UI_FRONT
	offset_x = ZMAP_UI_SIZE/2
	offset_y = ZMAP_UI_SIZE/2 - 70

/obj/abstract/mind_ui_element/zmap_legend/initialize(mapload, var/datum/mind_ui/P)
	. = ..(mapload, P)

	var/icon/legend = new /icon('icons/ui/zlevel_map/1x1.dmi', "pixel")
	legend.Scale(80, 60)
	legend.Blend(rgb(0, 0, 0, 180), ICON_MULTIPLY) // Semi-transparent black background

	var/list/legend_entries = list(
		list("Transit", ZMAP_COLOR_TRANSIT),
		list("Parking", ZMAP_COLOR_PARKING),
		list("Planet", ZMAP_COLOR_PLANET),
		list("Protected", ZMAP_COLOR_PROTECTED),
		list("Space", ZMAP_COLOR_SPACE)
	)

	var/y_pos = 50
	for(var/list/entry in legend_entries)
		var/icon/swatch = new /icon('icons/ui/zlevel_map/1x1.dmi', "pixel")
		swatch.Scale(8, 8)
		swatch.Blend(entry[2], ICON_MULTIPLY)
		legend.Blend(swatch, ICON_OVERLAY, 4, y_pos - 6)

		// Each label is its own maptext, so that it lines up with its swatch. Maptext has no line height in pixels.
		var/image/label = image(icon = null)
		label.maptext = {"<span style="font-family:'Small Fonts';font-size:7px;color:white;-dm-text-outline:1px black;">[entry[1]]</span>"}
		label.maptext_x = 15
		label.maptext_y = y_pos - 8
		label.maptext_width = 65
		label.maptext_height = 12
		overlays += label

		y_pos -= 10

	icon = legend

	UpdateUIScreenLoc()

/obj/abstract/mind_ui_element/hoverable/virtual_z_display
	layer = MIND_UI_FRONT
	icon = 'icons/ui/zlevel_map/1x1.dmi'
	icon_state = "pixel"
	element_flags = MINDUI_FLAG_TOOLTIP
	var/datum/virtual_z/v

/obj/abstract/mind_ui_element/hoverable/virtual_z_display/initialize(mapload, var/datum/mind_ui/P, var/datum/virtual_z/vz, var/is_current = FALSE)
	. = ..()
	v = vz

	var/usable_size = ZMAP_UI_SIZE - 2 * ZMAP_UI_PADDING
	var/scale_x = usable_size / world.maxx
	var/scale_y = usable_size / world.maxy
	offset_x = -ZMAP_UI_SIZE/2 + floor((v.x_min-1) * scale_x) + ZMAP_UI_PADDING
	offset_y = -ZMAP_UI_SIZE/2 + floor((v.y_min-1) * scale_y) + ZMAP_UI_PADDING
	var/new_width = max(round(v.size_x * scale_x), 1)
	var/new_height = max(round(v.size_y * scale_y), 1)

	var/type_desc
	var/type_color
	var/vz_type = v.level_type
	switch(vz_type)
		if(VZ_TRANSIT)
			type_desc = "Shuttle Transit Area"
			type_color = ZMAP_COLOR_TRANSIT
		if(VZ_PARKING)
			type_desc = "Shuttle Parking Area"
			type_color = ZMAP_COLOR_PARKING
		if(VZ_PLANET)
			type_desc = "Planet Surface"
			type_color = ZMAP_COLOR_PLANET
		if(VZ_PROTECTED)
			type_desc = "Protected Area"
			type_color = ZMAP_COLOR_PROTECTED
		else
			type_desc = "Space Area"
			type_color = ZMAP_COLOR_SPACE

	var/icon/ico = new /icon(icon, icon_state)
	ico.Scale(new_width, new_height)
	ico.Blend(type_color, ICON_MULTIPLY)

	if(is_current)
		var/icon/border = new /icon(icon, icon_state)
		border.Scale(new_width, new_height)
		border.Blend(ZMAP_COLOR_CURRENT, ICON_MULTIPLY)
		var/icon/interior = new /icon(icon, icon_state)
		var/interior_width = max(new_width - 2, 1)
		var/interior_height = max(new_height - 2, 1)
		interior.Scale(interior_width, interior_height)
		border.Blend(interior, ICON_SUBTRACT, 2, 2)
		ico.Blend(border, ICON_OVERLAY)

	icon = ico

	tooltip_title = "[v.name] ([v.id])[is_current ? " (You are here)" : ""]"
	tooltip_content = "[type_desc] of size [v.size_x]x[v.size_y] located at [v.x_min],[v.y_min] on [v.parent_z.z]."

	UpdateUIScreenLoc()

/obj/abstract/mind_ui_element/hoverable/virtual_z_display/OnClick(var/mob/user, var/params)
	var/center_x = round((v.x_min + v.x_max) / 2)
	var/center_y = round((v.y_min + v.y_max) / 2)
	var/turf/T = locate(center_x, center_y, v.parent_z.z)
	if(T && user)
		user.forceMove(T) // Changing level redraws the map, which deletes this element
		log_admin("[key_name(user)] jumped to vZ-[v.id] ([v.name]) at [center_x],[center_y],[v.parent_z.z].")
		message_admins("<span class='notice'>[key_name_admin(user)] jumped to vZ-[v.id] ([v.name]).</span>", 1)

//------------------------------------------------------------

/obj/abstract/mind_ui_element/hoverable/close/zlevel_map
	offset_x = ZMAP_UI_SIZE/2 - 8
	offset_y = ZMAP_UI_SIZE/2 - 8

/obj/abstract/mind_ui_element/hoverable/movable/move/zlevel_map
	offset_x = -ZMAP_UI_SIZE/2 - 8
	offset_y = ZMAP_UI_SIZE/2 - 8

#undef ZMAP_UI_SIZE
#undef ZMAP_UI_PADDING
#undef ZMAP_COLOR_TRANSIT
#undef ZMAP_COLOR_PARKING
#undef ZMAP_COLOR_PLANET
#undef ZMAP_COLOR_PROTECTED
#undef ZMAP_COLOR_SPACE
#undef ZMAP_COLOR_CURRENT
