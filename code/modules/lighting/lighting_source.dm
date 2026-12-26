// This is where the fun begins.
// These are the main datums that emit light.

var/list/all_light_sources = list()

/datum/light_source
	var/atom/top_atom        // The atom we're emitting light from (for example a mob if we're from a flashlight that's being held).
	var/atom/source_atom     // The atom that we belong to.

	var/turf/source_turf     // The turf under the above.
	var/light_power    // Intensity of the emitter light.
	var/light_range      // The range of the emitted light.
	var/light_color    // The colour of the light, string, decomposed by parse_light_color()

	// Variables for keeping track of the colour.
	var/lum_r
	var/lum_g
	var/lum_b

	// The lumcount values used to apply the light.
	var/tmp/applied_lum_r
	var/tmp/applied_lum_g
	var/tmp/applied_lum_b

	var/list/datum/lighting_corner/effect_str     // List used to store how much we're affecting corners.
	var/list/turf/affecting_turfs

	var/applied = FALSE // Whether we have applied our light yet or not.

	var/vis_update      // Whether we should smartly recalculate visibility. and then only update tiles that became (in)visible to us.
	var/needs_update    // Whether we are queued for an update.
	var/destroyed       // Whether we are destroyed and need to stop emitting light.
	var/force_update
	
	var/lowpriority=FALSE

#ifdef OPENDREAM_LIGHTS_EXIST
	var/client_light    // The light OpenDream draws for us, see update_client_light()
	var/turf/reached_from // Where we were, and how far we reached, when we last found the turfs we reach
	var/reached_range
#endif

/datum/light_source/New(var/atom/owner, var/atom/top, var/lowp=FALSE)
	lowpriority=lowp
	all_light_sources += src
	source_atom = owner // Set our new owner.
	if (!source_atom.light_sources)
		source_atom.light_sources = list()

	source_atom.light_sources += src // Add us to the lights of our owner.
	top_atom = top
	if (top_atom != source_atom)
		if (!top.light_sources)
			top.light_sources     = list()

		top_atom.light_sources += src

	source_turf = top_atom
	light_power = source_atom.light_power
	light_range = source_atom.light_range
	light_color = source_atom.light_color

	parse_light_color()

	effect_str      = list()
	affecting_turfs = list()

	update()

	return ..()

// Kill ourselves.
/datum/light_source/proc/destroy()
	if(destroyed)
		log_debug("[src] had destroy() called after already being destroyed! coords: [get_coordinates_string(src)], area: [get_area(src)]")
		return
	destroyed = TRUE
	all_light_sources -= src
	force_update()
	if(source_atom)
		if(!source_atom.light_sources)
			log_debug("[src] was not in its source atom's light_sources when destroy() was called! coords: [get_coordinates_string(src)], area: [get_area(src)]")
			return
		source_atom.light_sources -= src

	if(top_atom)
		if(!top_atom.light_sources)
			log_debug("[src] was not in its top atom's light_sources when destroy() was called! coords: [get_coordinates_string(src)], area: [get_area(src)]")
			return
		top_atom.light_sources    -= src

#ifdef LIGHTING_INSTANT_UPDATES
/datum/light_source/proc/effect_update()
	if (check() || destroyed || force_update)
		remove_lum()
		if (!destroyed)
			apply_lum()

	else if (vis_update)	// We smartly update only tiles that became (in) visible to use.
		smart_vis_update()

	vis_update   = FALSE
	force_update = FALSE
	needs_update = FALSE
#else

// Call it dirty, I don't care.
// This is here so there's no performance loss on non-instant updates from the fact that the engine can also do instant updates.
// If you're wondering what's with the "BYOND" argument: BYOND won't let me have a () macro that has no arguments :|.
#define effect_update(BYOND)            \
	if (!needs_update)                  \
	{                                   \
		if(lowpriority)					\
			lighting_update_lights_lowpriority+= src;  \
		else							\
			lighting_update_lights+= src;  \
		needs_update            = TRUE; \
	}
#endif

// This proc will cause the light source to update the top atom, and add itself to the update queue.
/datum/light_source/proc/update(var/atom/new_top_atom)
	// This top atom is different.
	if (new_top_atom && new_top_atom != top_atom)
		if(top_atom != source_atom) // Remove ourselves from the light sources of that top atom.
			top_atom.light_sources -= src

		top_atom = new_top_atom

		if (top_atom != source_atom)
			if(!top_atom.light_sources)
				top_atom.light_sources = list()

			top_atom.light_sources += src // Add ourselves to the light sources of our new top atom.

#ifdef OPENDREAM_LIGHTS_EXIST
		force_update = TRUE // OpenDream's light stays on the old top atom until we update, even if both are on the same turf
#endif

	effect_update(null)

// Will force an update without checking if it's actually needed.
/datum/light_source/proc/force_update()
	force_update = 1

	effect_update(null)

// Will cause the light source to recalculate turfs that were removed or added to visibility only.
/datum/light_source/proc/vis_update()
	vis_update = 1

	effect_update(null)

// Will check if we actually need to update, and update any variables that may need to be updated.
/datum/light_source/proc/check()
	if (!source_atom || !light_range || !light_power)
		destroy()
		return 1

	if (!top_atom)
		top_atom = source_atom
		. = 1

	if (istype(top_atom, /turf))
		if (source_turf != top_atom)
			source_turf = top_atom
			. = 1
	else if (top_atom.loc != source_turf)
		source_turf = top_atom.loc
		. = 1

	if (source_atom.light_power != light_power)
		light_power = source_atom.light_power
		. = 1

	if (source_atom.light_range != light_range)
		light_range = source_atom.light_range
		. = 1

	if (light_range && light_power && !applied)
		. = 1

	if (source_atom.light_color != light_color)
		light_color = source_atom.light_color
		parse_light_color()
		. = 1

// Decompile the hexadecimal colour into lumcounts of each perspective.
/datum/light_source/proc/parse_light_color()
	if (light_color)
		lum_r = GetRedPart   (light_color) / 255
		lum_g = GetGreenPart (light_color) / 255
		lum_b = GetBluePart  (light_color) / 255
	else
		lum_r = 1
		lum_g = 1
		lum_b = 1

// Macro that applies light to a new corner.
// It is a macro in the interest of speed, yet not having to copy paste it.
// If you're wondering what's with the backslashes, the backslashes cause BYOND to not automatically end the line.
// As such this all gets counted as a single line.
// The braces and semicolons are there to be able to do this on a single line.

#define APPLY_CORNER(C)              \
	. = LUM_FALLOFF(C, source_turf); \
                                     \
	. *= light_power;                \
                                     \
	effect_str[C] = .;               \
                                     \
	C.update_lumcount                \
	(                                \
		. * applied_lum_r,           \
		. * applied_lum_g,           \
		. * applied_lum_b            \
	);

// I don't need to explain what this does, do I?
#define REMOVE_CORNER(C)             \
	. = -effect_str[C];              \
	C.update_lumcount                \
	(                                \
		. * applied_lum_r,           \
		. * applied_lum_g,           \
		. * applied_lum_b            \
	);

// This is the define used to calculate falloff.
#define LUM_FALLOFF(C, T) (1 - CLAMP01(sqrt((C.x - T.x) ** 2 + (C.y - T.y) ** 2 + LIGHTING_HEIGHT) / max(1, light_range)))

/datum/light_source/proc/apply_lum()
	var/static/update_gen = 1
	applied = 1

	// Keep track of the last applied lum values so that the lighting can be reversed
	applied_lum_r = lum_r
	applied_lum_g = lum_g
	applied_lum_b = lum_b


	if (sun && (sun.eclipse == ECLIPSE_ONGOING) && (top_atom.z == map.zMainStation))
		applied_lum_r *= sun.eclipse_color_red
		applied_lum_g *= sun.eclipse_color_green
		applied_lum_b *= sun.eclipse_color_blue

#ifdef OPENDREAM_LIGHTS_EXIST
	update_client_light()
	reach_turfs()
#else
	FOR_DVIEW(var/turf/T, light_range, source_turf, INVISIBILITY_LIGHTING)
		apply_lum_to_turf(T,update_gen)

		if(istype(T,/turf/portal))
			var/turf/portal/P = T
			if(P.target_turf)
				apply_lum_to_turf(P.target_turf,update_gen)

	update_gen++
#endif

#ifdef OPENDREAM_LIGHTS_EXIST
// On OpenDream, OpenDream works out how much light each tile gets from the lights we give it, with real shadows and light
// bouncing off the floor. Its clients draw that, and get_lumcount() reads it, so the game sees what players see. Nothing here
// works light out by corners.
/datum/light_source/proc/update_client_light()
	if (!isturf(source_turf)) // Inside something that is itself inside something, like a worn backpack, so it lights no turfs
		client_light = opendream_light(client_light) // Removes it
		return

	var/range = client_light_range()
	var/power = light_power
	if (eclipsed())
		power *= sun.eclipse_rate

	// Lights on a wall are in the tile in front of it
	var/offset_x = 0
	var/offset_y = 0
	if (top_atom == source_atom && !isturf(top_atom))
		var/list/offset = source_atom.client_light_offset()
		offset_x = clamp(offset[1], -13, 13)
		offset_y = clamp(offset[2], -13, 13)

	client_light = opendream_light(client_light, top_atom, range, power, rgb(applied_lum_r * 255, applied_lum_g * 255, applied_lum_b * 255), offset_x, offset_y)

/datum/light_source/proc/eclipsed()
	return sun && (sun.eclipse == ECLIPSE_ONGOING) && (top_atom.z == map.zMainStation) && !source_atom.get_cult_power()

/datum/light_source/proc/client_light_range()
	return eclipsed() ? max(1.4, light_range * sun.eclipse_rate) : light_range

// The tiles we light make a turf visible in the dark: the turfs we can see whose nearest corner the lighting here would
// have lit. They keep us in their affecting_lights.
#define LIGHT_REACHES(T, range) ((abs(T.x - source_turf.x) - 0.5) ** 2 + (abs(T.y - source_turf.y) - 0.5) ** 2 + LIGHTING_HEIGHT < (range) ** 2)

/datum/light_source/proc/reach_turfs(var/force = FALSE)
	var/range = client_light_range()
	if (!force && source_turf == reached_from && range == reached_range)
		return // Only our power or color changed

	reached_from = source_turf
	reached_range = range
	var/list/turf/reached = list()
	if (range * range > LIGHTING_HEIGHT + 0.5) // Or we don't reach even our own turf's corners
		FOR_DVIEW(var/turf/T, light_range, source_turf, INVISIBILITY_LIGHTING)
			if (!LIGHT_REACHES(T, range))
				continue

			reached += T
			if (istype(T, /turf/portal))
				var/turf/portal/P = T
				if (P.target_turf)
					reached += P.target_turf

	for (var/turf/T in reached - affecting_turfs)
		if (!T.affecting_lights)
			T.affecting_lights = list()
		T.affecting_lights += src
		if (T.lighting_overlay && !T.lighting_overlay.luminosity)
			T.lighting_overlay.luminosity = 1

	for (var/turf/T in affecting_turfs - reached)
		unreach_turf(T)

	affecting_turfs = reached

/datum/light_source/proc/unreach_turf(var/turf/T)
	if (!T.affecting_lights)
		return

	T.affecting_lights -= src
	if (!T.affecting_lights.len && T.lighting_overlay && T.lighting_overlay.luminosity == 1)
		T.lighting_overlay.luminosity = 0

#undef LIGHT_REACHES

// Where in our tile our light comes from, in pixels
/atom/proc/client_light_offset()
	return list(pixel_x, pixel_y)

/obj/machinery/light/client_light_offset()
	return list((dir & EAST) ? 13 : (dir & WEST) ? -13 : 0, (dir & NORTH) ? 13 : (dir & SOUTH) ? -13 : 0)

/obj/machinery/light/floor/client_light_offset()
	return list(pixel_x, pixel_y)
#endif

/datum/light_source/proc/apply_lum_to_turf(var/turf/T,var/update_gen)
	if (!T.lighting_corners_initialised)
		T.generate_missing_corners()

	if (sun && (sun.eclipse == ECLIPSE_ONGOING) && (top_atom.z == map.zMainStation) && !source_atom.get_cult_power())
		for (var/datum/lighting_corner/C in T.get_corners())
			if (C.update_gen == update_gen)
				continue

			C.update_gen = update_gen
			C.affecting += src

			if (!C.active)
				effect_str[C] = 0
				continue

			var/old_range = light_range
			var/old_power = light_power
			if (light_range > 0)
				light_range = max(1.4, light_range * sun.eclipse_rate)
			light_power *= sun.eclipse_rate
			APPLY_CORNER(C)
			light_range = old_range
			light_power = old_power
	else
		for (var/datum/lighting_corner/C in T.get_corners())
			if (C.update_gen == update_gen)
				continue

			C.update_gen = update_gen
			C.affecting += src

			if (!C.active)
				effect_str[C] = 0
				continue

			APPLY_CORNER(C)

	if (!T.affecting_lights)
		T.affecting_lights = list()

	T.affecting_lights += src
	affecting_turfs    += T

/datum/light_source/proc/remove_lum()
	applied = FALSE

#ifdef OPENDREAM_LIGHTS_EXIST
	// Otherwise apply_lum() follows, which only changes what did change
	if (destroyed)
		client_light = opendream_light(client_light) // Removes it
		for (var/turf/T in affecting_turfs)
			unreach_turf(T)
		affecting_turfs.Cut()
		reached_from = null
#else
	for (var/turf/T in affecting_turfs)
		if (!T.affecting_lights)
			T.affecting_lights = list()
		else
			T.affecting_lights -= src

	affecting_turfs.Cut()

	for (var/datum/lighting_corner/C in effect_str)
		REMOVE_CORNER(C)
		C.affecting -= src

	effect_str.Cut()
#endif

/datum/light_source/proc/recalc_corner(var/datum/lighting_corner/C)
	if (effect_str.Find(C)) // Already have one.
		REMOVE_CORNER(C)

	APPLY_CORNER(C)

/datum/light_source/proc/smart_vis_update()
#ifdef OPENDREAM_LIGHTS_EXIST
	reach_turfs(TRUE) // OpenDream sees for itself what stops light
#else
	var/list/datum/lighting_corner/corners = list()
	var/list/turf/turfs                    = list()
	FOR_DVIEW(var/turf/T, light_range, source_turf, 0)
		if (!T.lighting_corners_initialised)
			T.generate_missing_corners()
		corners |= T.get_corners()
		turfs   += T
		var/turf/portal/P = locate(/turf/portal) in T
		if(P && isturf(P.loc))
			var/turf/TP = P.loc
			if (!TP.lighting_corners_initialised)
				TP.generate_missing_corners()
			corners |= TP.get_corners()
			turfs   += TP
		P = locate(/turf/portal) in T.vis_locs
		if(P && isturf(P.loc))
			var/turf/TP = P.loc
			if (!TP.lighting_corners_initialised)
				TP.generate_missing_corners()
			corners |= TP.get_corners()
			turfs   += TP

	var/list/L = turfs - affecting_turfs // New turfs, add us to the affecting lights of them.
	affecting_turfs += L
	for (var/turf/T in L)
		if (!T.affecting_lights)
			T.affecting_lights = list(src)
		else
			T.affecting_lights += src

	L = affecting_turfs - turfs // Now-gone turfs, remove us from the affecting lights.
	affecting_turfs -= L
	for (var/turf/T in L)
		if(T.affecting_lights)
			T.affecting_lights.Remove(src)

	for (var/datum/lighting_corner/C in corners - effect_str) // New corners
		C.affecting += src
		if (!C.active)
			effect_str[C] = 0
			continue

		APPLY_CORNER(C)

	for (var/datum/lighting_corner/C in effect_str - corners) // Old, now gone, corners.
		REMOVE_CORNER(C)
		C.affecting -= src
		effect_str -= C
#endif

#undef effect_update
#undef LUM_FALLOFF
#undef REMOVE_CORNER
#undef APPLY_CORNER
