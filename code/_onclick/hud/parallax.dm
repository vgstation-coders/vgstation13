/*
 * This file handles all parallax-related business once the parallax itself is initialized with the rest of the HUD
 */
#define PARALLAX_IMAGE_WIDTH 8
#define PARALLAX_IMAGE_TILES (PARALLAX_IMAGE_WIDTH**2)
#define GRID_WIDTH 3

var/list/parallax_on_clients = list()
var/parallax_initialized = 0
var/space_color = "#050505"
var/list/parallax_icon[(GRID_WIDTH**2)*3]
var/list/cult_parallax[(GRID_WIDTH**2)]

/obj/abstract/screen/parallax
	var/base_offset_x = 0
	var/base_offset_y = 0
	mouse_opacity = 0
	icon = 'icons/turf/space.dmi'
	icon_state = "blank"
	name = "space parallax"
	screen_loc = "CENTER,CENTER"
	blend_mode = BLEND_ADD
	layer = AREA_LAYER
	plane = SPACE_PARALLAX_PLANE
	globalscreen = 1
	var/parallax_speed = 0

/obj/abstract/screen/parallax/cult
	plane = ABOVE_PARALLAX_PLANE

/obj/abstract/screen/plane_master/parallax_master
	plane = SPACE_PARALLAX_PLANE
	blend_mode = BLEND_MULTIPLY
	color = list(
	1,0,0,0,
	0,1,0,0,
	0,0,1,0,
	0,0,0,0,
	0,0,0,1)

/obj/abstract/screen/plane_master/parallax_spacemaster //Turns space white, causing the parallax to only show in areas with opacity. Somehow
	plane = SPACE_BACKGROUND_PLANE
	color = list(
	0,0,0,0,
	0,0,0,0,
	0,0,0,0,
	1,1,1,1)

/obj/abstract/screen/plane_master/parallax_spacemaster/initialize(mapload)
	. = ..()
	overlays += image(icon = 'icons/mob/screen1.dmi', icon_state = "blank")
	if(universe)
		universe.convert_parallax(src)

/obj/abstract/screen/plane_master/parallax_dustmaster
	plane = SPACE_DUST_PLANE
	color = list(0,0,0,0)

/datum/hud/proc/update_parallax_existence()
	if(!parallax_initialized)
		return
	initialize_parallax()
	update_parallax()
	update_parallax_values()

/datum/hud/proc/initialize_parallax()
	var/client/C = mymob.client

	if(!C.parallax_master)
		C.parallax_master = new /obj/abstract/screen/plane_master/parallax_master
	if(!C.parallax_spacemaster)
		C.parallax_spacemaster = new /obj/abstract/screen/plane_master/parallax_spacemaster
	if(!C.parallax_dustmaster)
		C.parallax_dustmaster = new /obj/abstract/screen/plane_master/parallax_dustmaster
	if(!C.parallax_planet)
		C.parallax_planet = new

	if(!C.parallax.len)
		for(var/obj/abstract/screen/parallax/bgobj in parallax_icon)
			var/obj/abstract/screen/parallax/parallax_layer = new /obj/abstract/screen/parallax
			parallax_layer.appearance = bgobj.appearance
			parallax_layer.base_offset_x = bgobj.base_offset_x
			parallax_layer.base_offset_y = bgobj.base_offset_y
			parallax_layer.parallax_speed = bgobj.parallax_speed
			parallax_layer.screen_loc = bgobj.screen_loc
			C.parallax += parallax_layer
			if(bgobj.parallax_speed)
				C.parallax_movable += parallax_layer

	if(!C.parallax_offset.len)
		C.parallax_offset["horizontal"] = 0
		C.parallax_offset["vertical"] = 0

	C.screen |= C.parallax_dustmaster

/datum/hud/proc/initialize_cult_parallax()
	var/client/C = mymob.client
	for(var/obj/abstract/screen/parallax/bgobj in cult_parallax)
		var/obj/abstract/screen/parallax/parallax_layer = new /obj/abstract/screen/parallax
		parallax_layer.appearance = bgobj.appearance
		parallax_layer.base_offset_x = bgobj.base_offset_x
		parallax_layer.base_offset_y = bgobj.base_offset_y
		parallax_layer.parallax_speed = bgobj.parallax_speed
		parallax_layer.screen_loc = bgobj.screen_loc
		C.parallax_cult += parallax_layer
		if(bgobj.parallax_speed)
			C.parallax_movable += parallax_layer

#define STARLIGHT_DEFAULT	0
#define STARLIGHT_DIM		1	//dimmed stars
#define STARLIGHT_REDSHIFT	2	//stars dimmed and red only
#define STARLIGHT_CULT		3	//no more stars, only runes and pulsating red background

/datum/hud/proc/update_parallax()
	var/client/C = mymob.client
	if(C.prefs.get_pref(/datum/preference_setting/toggle/space_parallax))
		parallax_on_clients |= C
		for(var/obj/abstract/screen/parallax/bgobj in C.parallax)
			C.screen |= bgobj
		var/starlight = STARLIGHT_DEFAULT
		var/datum/faction/bloodcult/cult = find_active_faction_by_type(/datum/faction/bloodcult)
		if (cult)
			switch(cult.stage)
				if (BLOODCULT_STAGE_READY)
					starlight = STARLIGHT_DIM
				if (BLOODCULT_STAGE_ECLIPSE)
					starlight = STARLIGHT_REDSHIFT
				if (BLOODCULT_STAGE_NARSIE)
					starlight = STARLIGHT_CULT
		else if (sun.eclipse == ECLIPSE_ONGOING)//random eclipse event
			starlight = STARLIGHT_DIM
		else if (universe.name == "Hell Rising")//in case some admin summons narsie without there being a cult around
			starlight = STARLIGHT_CULT

		// The orbited planet is not on the stars' plane, so it gets the same light as a colour of its own
		switch(starlight)
			if (STARLIGHT_DIM)
				animate(C.parallax_master, color = list(
					0.2,0,0,0,
					0,0.2,0,0,
					0,0,0.2,0,
					0,0,0,0,
					0,0,0,1), time = 10 SECONDS)
				animate(C.parallax_planet, color = "#333333", time = 10 SECONDS)
			if (STARLIGHT_REDSHIFT)
				animate(C.parallax_master, color = list(
					0.2,0,0,0,
					0,0,0,0,
					0,0,0,0,
					0,0,0,0,
					0,0,0,1), time = 10 SECONDS)
				animate(C.parallax_planet, color = "#330000", time = 10 SECONDS)
			if (STARLIGHT_CULT)
				animate(C.parallax_master, color = list(
					1,0,0,0,
					0,0,0,0,
					0,0,0,0,
					0,0,0,0,
					0,0,0,1), time = 10 SECONDS)
				animate(C.parallax_planet, color = "#ff0000", time = 10 SECONDS)
				if(!C.parallax_cult.len)
					initialize_cult_parallax()
				for(var/obj/abstract/screen/parallax/bgobj in C.parallax_cult)
					C.screen |= bgobj
			else
				animate(C.parallax_master, color = list(
					1,0,0,0,
					0,1,0,0,
					0,0,1,0,
					0,0,0,0,
					0,0,0,1), time = 10 SECONDS)
				animate(C.parallax_planet, color = "#ffffff", time = 10 SECONDS)
				for(var/obj/abstract/screen/parallax/bgobj in C.parallax_cult)
					C.screen -= bgobj

		C.screen |= C.parallax_master
		C.screen |= C.parallax_spacemaster
		if(C.prefs.get_pref(/datum/preference_setting/toggle/space_dust))
			switch(starlight)
				if (STARLIGHT_REDSHIFT)
					C.parallax_dustmaster.color = list(
					0.2,0,0,0,
					0,0.2,0,0,
					0,0,0.2,0,
					0,0,0,1)
				if (STARLIGHT_CULT)
					C.parallax_dustmaster.color = list(
					0.1,0,0,0,
					0,0.1,0,0,
					0,0,0.1,0,
					0,0,0,1)
				else
					C.parallax_dustmaster.color = list(
					1,0,0,0,
					0,1,0,0,
					0,0,1,0,
					0,0,0,1)
		else
			C.parallax_dustmaster.color = list(0,0,0,0)
	else
		for(var/obj/abstract/screen/parallax/bgobj in C.parallax)
			C.screen -= bgobj
		C.screen -= C.parallax_planet
		parallax_on_clients -= C
		C.screen -= C.parallax_master
		C.screen -= C.parallax_spacemaster
		C.parallax_dustmaster.color = list(0,0,0,0)

#undef STARLIGHT_DEFAULT
#undef STARLIGHT_DIM
#undef STARLIGHT_REDSHIFT
#undef STARLIGHT_CULT

/datum/hud/proc/update_parallax_values()
	var/client/C = mymob.client
	if(!parallax_initialized)
		return
	update_planet_backdrop()
	var/list/everything_in_sight = trange(C.view,get_turf(C.eye))
	if(!(locate(/turf/space) in everything_in_sight) && !(locate(/turf/simulated/floor/glass) in everything_in_sight))
		return

	//ACTUALLY MOVING THE PARALLAX
	var/turf/posobj = get_turf(C.eye)

	if(!C.previous_turf || (C.previous_turf.z != posobj.z))
		C.previous_turf = posobj

	//Doing it this way prevents parallax layers from "jumping" when you change Z-Levels.
	var/offsetx = C.parallax_offset["horizontal"] + posobj.x - C.previous_turf.x
	var/offsety = C.parallax_offset["vertical"] + posobj.y - C.previous_turf.y
	C.parallax_offset["horizontal"] = offsetx
	C.parallax_offset["vertical"] = offsety

	C.previous_turf = posobj

	for(var/obj/abstract/screen/parallax/bgobj in C.parallax_movable)
		var/accumulated_offset_x = bgobj.base_offset_x - round(offsetx * bgobj.parallax_speed * C.prefs.get_pref(/datum/preference_setting/numerical/parallax_speed))
		var/accumulated_offset_y = bgobj.base_offset_y - round(offsety * bgobj.parallax_speed * C.prefs.get_pref(/datum/preference_setting/numerical/parallax_speed))

		//This part makes the Parallax wrap around
		while(accumulated_offset_x > PARALLAX_IMAGE_WIDTH*WORLD_ICON_SIZE)
			accumulated_offset_x -= PARALLAX_IMAGE_WIDTH*WORLD_ICON_SIZE*GRID_WIDTH //3x3 grid, 15 tiles * 64 icon_size * 3 grid size
		while(accumulated_offset_x < -(PARALLAX_IMAGE_WIDTH*WORLD_ICON_SIZE*2))
			accumulated_offset_x += PARALLAX_IMAGE_WIDTH*WORLD_ICON_SIZE*GRID_WIDTH

		while(accumulated_offset_y > PARALLAX_IMAGE_WIDTH*WORLD_ICON_SIZE)
			accumulated_offset_y -= PARALLAX_IMAGE_WIDTH*WORLD_ICON_SIZE*GRID_WIDTH
		while(accumulated_offset_y < -(PARALLAX_IMAGE_WIDTH*WORLD_ICON_SIZE*2))
			accumulated_offset_y += PARALLAX_IMAGE_WIDTH*WORLD_ICON_SIZE*GRID_WIDTH

		bgobj.screen_loc = "CENTER:[accumulated_offset_x],CENTER:[accumulated_offset_y]"

//Planet backdrop: a ship parked in a planet's orbit sees the planet behind the stars.
//The surface stays still while its clouds drift and the sun circles it. Each moving part is a flat map
//slid sideways by a layer filter and bent onto the ball by a displacement filter; clients animate the slide.
//
//BYOND shrinks the whole map to make room for a screen icon that reaches past the view. It counts from the tile in screen_loc
//and ignores pixel offsets and transforms, so the planet hangs from the view's bottom left tile, and no icon in it is bigger
//than the 15 tiles (480 pixels) from there. The surface is drawn in pieces, and the moving parts are drawn small and scaled up.

#define PLANET_BACKDROP_SIZE 576 // Icon size of icons/turf/planet_backdrops.dmi
#define PLANET_PIECE_SIZE 288 // The surface is drawn in pieces this big
#define PLANET_PART_SIZE 480 // Icon size of icons/turf/planet_parts.dmi
#define PLANET_PART_SCALE (PLANET_BACKDROP_SIZE / PLANET_PART_SIZE)
#define PLANET_BACKDROP_X 3 // Where the planet's centre sits, in tiles from the middle of the screen
#define PLANET_BACKDROP_Y -3
#define PLANET_BACKDROP_SPEED 0.06 // Drifts much slower than the stars as the eye moves, so it looks far away
#define PLANET_MAP_SCROLL (572 / PLANET_PART_SCALE) // Sliding a map of icons/turf/planet_maps.dmi from -this to +this takes it once round the planet
#define PLANET_CLOUD_LAP (40 MINUTES)
#define PLANET_DAY (30 MINUTES)

/obj/abstract/screen/parallax/planet
	name = "planet"
	blend_mode = BLEND_OVERLAY // Covers what is behind it, where the star layers add
	plane = ABOVE_PARALLAX_PLANE // Over the stars and the space dust, so neither shows through it
	layer = AREA_LAYER - 0.5 // Under the cult's sky and the space hallucination on the same plane
	var/planet_state = null // Icon state in icons/turf/planet_backdrops.dmi

/obj/abstract/screen/parallax/planet/proc/set_planet(state)
	if(state == planet_state)
		return
	planet_state = state
	// Every client's planet shows the same moving parts, so everybody sees the same clouds and time of day
	var/static/list/surface_by_state = list()
	var/static/list/parts_by_state = list()
	if(!parts_by_state[state])
		surface_by_state[state] = make_surface(state)
		parts_by_state[state] = make_parts(state)
	overlays = surface_by_state[state]
	vis_contents.Cut()
	vis_contents += parts_by_state[state]

/// The planet's still surface, in pieces spread out by pixel offsets
/obj/abstract/screen/parallax/planet/proc/make_surface(state)
	. = list()
	var/icon/surface = icon('icons/turf/planet_backdrops.dmi', state)
	for(var/x = 0 to PLANET_BACKDROP_SIZE - 1 step PLANET_PIECE_SIZE)
		for(var/y = 0 to PLANET_BACKDROP_SIZE - 1 step PLANET_PIECE_SIZE)
			var/icon/piece = new(surface)
			piece.Crop(x + 1, y + 1, x + PLANET_PIECE_SIZE, y + PLANET_PIECE_SIZE)
			var/image/I = image(piece)
			I.pixel_x = x
			I.pixel_y = y
			. += I

/// The moving parts of a planet, bottom to top: clouds, sunlight, what glows at night, atmosphere
/obj/abstract/screen/parallax/planet/proc/make_parts(state)
	. = list()
	var/static/list/part_states = icon_states('icons/turf/planet_parts.dmi')
	var/static/list/maps = icon_states('icons/turf/planet_maps.dmi')
	// Atmosphere colours, as the planets were drawn
	var/static/list/atmospheres = list(
		"earth" = "#6eaaff", "beach2" = "#8cc8ff", "jungle2" = "#78e1be", "snow" = "#bee1ff",
		"desert" = "#ffaa6e", "lava" = "#ff6432", "barren" = "#ebc396", "xeno1" = "#aa8cff")
	// The sunlight map turned round, so it glows where the night is: red-hot lava
	var/static/list/night_glow = list(-1,0,0, 0,-0.47,0, 0,0,-0.2, 1,0.47,0.2)
	if("clouds_[state]" in maps)
		. += new /obj/abstract/screen/parallax/planet_part(null, "clouds_[state]", "mask", PLANET_CLOUD_LAP)
	. += new /obj/abstract/screen/parallax/planet_part/sunlight(null, "sun", "mask", PLANET_DAY)
	if("glow_[state]" in part_states)
		. += new /obj/abstract/screen/parallax/planet_part/light(null, "sun", "glow_[state]", PLANET_DAY, night_glow)
	if(("air_[state]" in part_states) && atmospheres[state])
		. += new /obj/abstract/screen/parallax/planet_part/light(null, "air", "air_[state]", PLANET_DAY, atmospheres[state])

/// A moving part of the planet: a map from icons/turf/planet_maps.dmi slid once round the planet every period, cut to a mask
/obj/abstract/screen/parallax/planet_part
	icon = 'icons/turf/planet_parts.dmi'
	icon_state = "blank"
	blend_mode = BLEND_OVERLAY
	plane = FLOAT_PLANE
	layer = AREA_LAYER - 0.4

/obj/abstract/screen/parallax/planet_part/initialize(mapload, map, mask, period, map_color)
	. = ..()
	var/slide = map_color ? filter(type = "layer", icon = filter_icon('icons/turf/planet_maps.dmi', map), x = -PLANET_MAP_SCROLL, color = map_color) : filter(type = "layer", icon = filter_icon('icons/turf/planet_maps.dmi', map), x = -PLANET_MAP_SCROLL)
	filters = list(
		slide,
		filter(type = "displace", icon = filter_icon('icons/turf/planet_parts.dmi', "displace"), size = 127 / PLANET_PART_SCALE),
		filter(type = "alpha", icon = filter_icon('icons/turf/planet_parts.dmi', mask)),
	)
	// Scales about the middle of the icon, so it also moves to the middle of the planet
	var/shift = (PLANET_BACKDROP_SIZE - PLANET_PART_SIZE) / 2
	transform = matrix(PLANET_PART_SCALE, 0, shift, 0, PLANET_PART_SCALE, shift)
	animate(filters[1], x = PLANET_MAP_SCROLL, time = period, loop = -1)
	animate(x = -PLANET_MAP_SCROLL, time = 0)

/// Filters take an /icon, not an icon state: make each once
/obj/abstract/screen/parallax/planet_part/proc/filter_icon(file, state)
	var/static/list/icons = list()
	var/key = "[file]:[state]"
	if(!icons[key])
		icons[key] = icon(file, state)
	return icons[key]

/// Darkens the night side, and leaves the space around the planet alone
/obj/abstract/screen/parallax/planet_part/sunlight
	blend_mode = BLEND_MULTIPLY
	layer = AREA_LAYER - 0.3
	appearance_flags = NO_CLIENT_COLOR | RESET_COLOR // A planet dimmed by update_parallax() must not dim the white around this

/obj/abstract/screen/parallax/planet_part/sunlight/initialize(mapload)
	. = ..()
	filters += filter(type = "layer", icon = filter_icon('icons/turf/planet_parts.dmi', "white"), flags = FILTER_UNDERLAY)

/// Light added on top: the atmosphere's rim and halo on the sunlit side, or what glows at night
/obj/abstract/screen/parallax/planet_part/light
	blend_mode = BLEND_ADD
	layer = AREA_LAYER - 0.2

/datum/hud/proc/update_planet_backdrop()
	var/client/C = mymob.client
	if(!C || !parallax_initialized)
		return
	var/turf/T = get_turf(C.eye)
	var/datum/virtual_z/vz = T?.get_virtual_z()
	var/state = null
	if(C.prefs.get_pref(/datum/preference_setting/toggle/space_parallax))
		state = vz?.orbit_backdrop()
	if(!state || !C.parallax_planet) // initialize_parallax() makes the planet
		C.screen -= C.parallax_planet
		return
	C.parallax_planet.set_planet(state)
	var/speed = PLANET_BACKDROP_SPEED * C.prefs.get_pref(/datum/preference_setting/numerical/parallax_speed)
	var/drift_x = round((T.x - (vz.x_min + vz.x_max) / 2) * WORLD_ICON_SIZE * speed)
	var/drift_y = round((T.y - (vz.y_min + vz.y_max) / 2) * WORLD_ICON_SIZE * speed)
	// screen_loc places the planet's bottom left corner. CENTER-7 is the bottom left tile of the view, and the middle of the view is 7.5 tiles from there.
	var/offset = 7.5 * WORLD_ICON_SIZE - PLANET_BACKDROP_SIZE / 2
	C.parallax_planet.screen_loc = "CENTER-7:[offset + PLANET_BACKDROP_X * WORLD_ICON_SIZE - drift_x],CENTER-7:[offset + PLANET_BACKDROP_Y * WORLD_ICON_SIZE - drift_y]"
	C.screen |= C.parallax_planet

#undef PLANET_BACKDROP_SIZE
#undef PLANET_PIECE_SIZE
#undef PLANET_PART_SIZE
#undef PLANET_PART_SCALE
#undef PLANET_BACKDROP_X
#undef PLANET_BACKDROP_Y
#undef PLANET_BACKDROP_SPEED
#undef PLANET_MAP_SCROLL
#undef PLANET_CLOUD_LAP
#undef PLANET_DAY

//Parallax generation code below

#define PARALLAX4_ICON_NUMBER 20
#define PARALLAX3_ICON_NUMBER 14
#define PARALLAX2_ICON_NUMBER 10

/proc/create_global_parallax_icons()
	var/list/plane1 = list()
	var/list/plane2 = list()
	var/list/plane3 = list()
	var/list/pixel_x = list()
	var/list/pixel_y = list()
	var/index = 1
	for(var/i = 0 to (PARALLAX_IMAGE_TILES-1))
		for(var/j = 1 to GRID_WIDTH**2)
			plane1 += rand(1,26)
			plane2 += rand(1,26)
			plane3 += rand(1,26)
		pixel_x += WORLD_ICON_SIZE * (i%PARALLAX_IMAGE_WIDTH)
		pixel_y += WORLD_ICON_SIZE * round(i/PARALLAX_IMAGE_WIDTH)

	for(var/i in 0 to ((GRID_WIDTH**2)-1))
		var/obj/abstract/screen/parallax/parallax_layer = new /obj/abstract/screen/parallax

		var/list/L = list()
		for(var/j in 1 to PARALLAX_IMAGE_TILES)
			if(plane1[j+i*PARALLAX_IMAGE_TILES] <= PARALLAX4_ICON_NUMBER)
				var/image/I = image('icons/turf/space_parallax4.dmi',"[plane1[j+i*PARALLAX_IMAGE_TILES]]")
				I.pixel_x = pixel_x[j]
				I.pixel_y = pixel_y[j]
				L += I

		parallax_layer.overlays = L
		parallax_layer.parallax_speed = 0
		parallax_layer.calibrate_parallax(i+1)
		parallax_icon[index] = parallax_layer
		index++

	for(var/i in 0 to ((GRID_WIDTH**2)-1))
		var/obj/abstract/screen/parallax/parallax_layer = new /obj/abstract/screen/parallax

		var/list/L = list()
		for(var/j in 1 to PARALLAX_IMAGE_TILES)
			if(plane2[j+i*PARALLAX_IMAGE_TILES] <= PARALLAX3_ICON_NUMBER)
				var/image/I = image('icons/turf/space_parallax3.dmi',"[plane2[j+i*PARALLAX_IMAGE_TILES]]")
				I.pixel_x = pixel_x[j]
				I.pixel_y = pixel_y[j]
				L += I

		parallax_layer.overlays = L
		parallax_layer.parallax_speed = 0.5
		parallax_layer.calibrate_parallax(i+1)
		parallax_icon[index] = parallax_layer
		index++

	for(var/i in 0 to ((GRID_WIDTH**2)-1))
		var/obj/abstract/screen/parallax/parallax_layer = new /obj/abstract/screen/parallax
		var/list/L = list()
		for(var/j in 1 to PARALLAX_IMAGE_TILES)
			if(plane3[j+i*PARALLAX_IMAGE_TILES] <= PARALLAX2_ICON_NUMBER)
				var/image/I = image('icons/turf/space_parallax2.dmi',"[plane3[j+i*PARALLAX_IMAGE_TILES]]")
				I.pixel_x = pixel_x[j]
				I.pixel_y = pixel_y[j]
				L += I

		parallax_layer.overlays = L
		parallax_layer.parallax_speed = 1
		parallax_layer.calibrate_parallax(i+1)
		parallax_icon[index] = parallax_layer
		index++

	create_cult_parallax_icons()

	parallax_initialized = 1

/proc/create_cult_parallax_icons()
	var/list/pixel_x = list()
	var/list/pixel_y = list()
	var/index = 1
	for(var/i = 0 to (PARALLAX_IMAGE_TILES-1))
		pixel_x += WORLD_ICON_SIZE * (i%PARALLAX_IMAGE_WIDTH)
		pixel_y += WORLD_ICON_SIZE * round(i/PARALLAX_IMAGE_WIDTH)

	for(var/i in 0 to ((GRID_WIDTH**2)-1))
		var/obj/abstract/screen/parallax/parallax_layer = new /obj/abstract/screen/parallax

		var/list/L = list()
		for(var/j in 1 to PARALLAX_IMAGE_TILES)
			var/image/I = image('icons/turf/space.dmi',"hell01")
			I.pixel_x = pixel_x[j]
			I.pixel_y = pixel_y[j]
			L += I

		parallax_layer.overlays = L
		parallax_layer.parallax_speed = 0.5
		parallax_layer.calibrate_parallax(i+1)
		cult_parallax[index] = parallax_layer
		index++

/proc/update_all_parallax()
	for(var/mob/player in player_list)
		if (player.hud_used)
			player.hud_used.update_parallax()
			CHECK_TICK

/obj/abstract/screen/parallax/proc/calibrate_parallax(var/i)
	if(!i)
		return

	/* Placement of screen objects
	1	2	3
	4	5	6
	7	8	9
	*/

	base_offset_x = -PARALLAX_IMAGE_WIDTH*WORLD_ICON_SIZE/2
	base_offset_y = -PARALLAX_IMAGE_WIDTH*WORLD_ICON_SIZE/2

//TODO: switch to grid size defines... somehow
	switch(i)
		if(1,4,7) //1 mod grid_size
			base_offset_x -= WORLD_ICON_SIZE*PARALLAX_IMAGE_WIDTH
		if(3,6,9) //0 mod grid_size
			base_offset_x += WORLD_ICON_SIZE*PARALLAX_IMAGE_WIDTH
	switch(i)
		if(1,2,3) //round(i/grid_size) = 0
			base_offset_y += WORLD_ICON_SIZE*PARALLAX_IMAGE_WIDTH
		if(7,8,9) //round(i/grid_size) = 2
			base_offset_y -= WORLD_ICON_SIZE*PARALLAX_IMAGE_WIDTH

	screen_loc = "CENTER:[base_offset_x],CENTER:[base_offset_y]"

#undef PARALLAX4_ICON_NUMBER
#undef PARALLAX3_ICON_NUMBER
#undef PARALLAX2_ICON_NUMBER
#undef PARALLAX_IMAGE_WIDTH
#undef PARALLAX_IMAGE_TILES
