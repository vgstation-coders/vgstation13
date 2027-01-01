var/datum/subsystem/weather/SSweather
var/list/climates = list()
var/list/precip_state_to_texture = list()

/datum/subsystem/weather
	name          = "Weather"
	wait          = SS_WAIT_WEATHER
	flags         = SS_NO_INIT | SS_KEEP_TIMING
	priority      = SS_PRIORITY_WEATHER
	display_order = SS_DISPLAY_WEATHER

/datum/subsystem/weather/New()
	NEW_SS_GLOBAL(SSweather)

/datum/subsystem/weather/fire(resumed = FALSE)
	if(!climates.len)
		return

	for(var/datum/climate/C in climates)
		C.tick()

// Gets the climate from a specified virtual z-level
/datum/subsystem/weather/proc/get_climate(var/datum/virtual_z/vz)
	for(var/datum/climate/C in climates)
		if(C.v == vz)
			return C
		if(vz in C.additional_v)
			return C
	return null

// A shuttle moved: the turfs it landed on are under its roof, and the ground it left gets the weather again.
// The ground beside a diagonal wall stays outdoors.
/datum/subsystem/weather/proc/shuttle_moved(datum/shuttle_move/move)
	var/datum/climate/from_climate = get_climate(move.from_vz)
	var/datum/climate/to_climate = get_climate(move.to_vz)
	for(var/turf/old_turf in move.turfs)
		var/turf/T = move.turfs[old_turf]
		if(locate(/obj/structure/shuttle/diag_wall) in T)
			continue
		from_climate?.unregister_weather_turf(T)
		to_climate?.unregister_weather_turf(T)
		for(var/obj/effect/weather_holder/WH in T.vis_contents)
			T.vis_contents -= WH
	if(from_climate)
		for(var/turf/old_turf in move.turfs)
			from_climate.register_weather_turf(old_turf, TRUE)

// Gets the climate from a specific turf
/datum/subsystem/weather/proc/get_climate_from_turf(var/turf/T)
	if(!T)
		return null
	var/datum/virtual_z/vz = T.get_virtual_z()
	if(!vz)
		return null
	return get_climate(vz)

// Sets a climate on a specific virtual z-level
/datum/subsystem/weather/proc/set_climate(var/datum/climate/climate_type, var/datum/virtual_z/vz = null, var/datum/zLevel/zLevel = null, var/random_start = FALSE)
	if(zLevel)
		if(!istype(zLevel))
			zLevel = map.zLevels[zLevel]
		vz = zLevel.virtual_z_levels[1]
	if(!vz)
		CRASH("Failed to set climate: virtual_z was null.")
	if(!climate_type)
		CRASH("Failed to set climate: climate_type was null.")
	var/datum/climate/C = new climate_type(vz,random_start)
	climates += C

	// Last remnant of hard-coding required to keep the snow falling in Snaxi
	var/list/turf/turfs = vz.get_turfs()
	if(turfs)
		for(var/turf/unsimulated/floor/snow/S in turfs)
			C.register_weather_turf(S)
	return C

// Ends a climate, and takes its weather off every turf
/datum/subsystem/weather/proc/remove_climate(var/datum/climate/C)
	climates -= C
#ifdef OPENDREAM_WEATHER_EXISTS
	for(var/datum/virtual_z/vz in list(C.v) + C.additional_v)
		if(vz.opendream_sky)
			opendream_weather(vz.opendream_sky, null)
	for(var/turf/T in C.weather_turfs)
		T.opendream_exposed = FALSE
#endif

	C.clear_forecast()
	if(C.current_weather)
		qdel(C.current_weather)
	if(C.weather_image)
		//Removes it from every turf's vis_contents at once; doing it turf by turf takes over half a minute on a full z-level.
		C.weather_image.vis_locs.Cut()
		qdel(C.weather_image)
	qdel(C)

// Restart a specific climate in case it gets corrupted
/datum/subsystem/weather/proc/restart_climate(var/datum/climate/C)
	if(!C || !istype(C))
		return FALSE

	var/climate_type = C.type
	var/datum/virtual_z/vz = C.v
	var/list/datum/virtual_z/additional_v = C.additional_v.Copy()

	remove_climate(C)

	var/datum/climate/new_climate = new climate_type(vz, FALSE)
	climates += new_climate

	var/list/turf/turfs = vz.get_turfs()
	if(!turfs)
		return FALSE
	for(var/turf/T in turfs)
		new_climate.register_weather_turf(T)
		
	for(var/datum/virtual_z/a_vz in additional_v)
		new_climate.add_vlevel(a_vz)

	return TRUE
