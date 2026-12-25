// The day/night cycle and the weather, on a small vLevel of the tests' own: 20x20 tiles of /area/surface on asteroid floor.
/datum/unit_test/day_night
	abstract_type = /datum/unit_test/day_night
	uses_test_area = FALSE

/datum/unit_test/day_night/proc/outdoor_vlevel()
	var/global/datum/virtual_z/made
	if(!made)
		made = map.addVLevel(20, fill_turf_type = /turf/unsimulated/floor/asteroid)
		var/area/surface/outdoors = new
		for(var/turf/T in made.get_turfs())
			outdoors.contents += T
	return made

// Planets join the cycle mid-round, and the MC only looks at SS_NO_FIRE when it starts
/datum/unit_test/day_night/subsystem_fires/start()
	if(SSDayNight.flags & SS_NO_FIRE)
		TEST_FAIL("SSDayNight has SS_NO_FIRE, so planets generated later would never see their time of day change")

// The cycle moves on the time of an active level that is due, and lights it
/datum/unit_test/day_night/time_advances/start()
	var/datum/virtual_z/vz = outdoor_vlevel()
	var/old_active = vz.active
	vz.active = TRUE
	vz.current_timeOfDay = TOD_SUNSET
	vz.next_firetime = 0
	// One turf, as relighting more can go on in later ticks
	var/turf/T = locate(vz.x_min + 5, vz.y_min + 5, vz.z())
	vz.daynight_turfs = alist()
	vz.daynight_turfs[T] = TRUE
	var/list/old_levels = daynight_v_lvls
	daynight_v_lvls = list(vz)

	SSDayNight.fire()

	daynight_v_lvls = old_levels
	vz.active = old_active
	TEST_ASSERT_EQUAL(vz.current_timeOfDay, TOD_NIGHTTIME, "A level at sunset did not go on to the night.")
#ifndef OPENDREAM_SKY_EXISTS // There the level's sky is the light, and its turfs have none
	TEST_ASSERT_EQUAL(T.light_color, TOD_NIGHTTIME, "The level was not lit for the night.")
#endif

// A roofed room drawn on blueprints gets no weather or daylight, and gets them back when it is erased
/datum/unit_test/day_night/drawn_room/start()
	var/datum/virtual_z/vz = outdoor_vlevel()
	var/turf/T = locate(vz.x_min + 10, vz.y_min + 10, vz.z())
	if(!IsEven(T.x))
		T = get_step(T, EAST)
	if(!IsEven(T.y))
		T = get_step(T, NORTH)
	var/area/outdoors = T.loc

	var/datum/climate/weather_unit_test/climate = allocate(/datum/climate/weather_unit_test)
	climate.v = vz
	climate.weather_image = allocate(/obj/effect/weather_holder/temperate, climate)
	climates += climate
	daynight_v_lvls += vz
	climate.register_weather_turf(T)
	vz.add_daylight_turfs(list(T))

	var/area/station/custom/room = new
	T.set_area(room)
	if(climate.weather_turfs[T] || (climate.weather_image in T.vis_contents))
		TEST_FAIL("The weather still falls in the room")
	if(vz.daynight_turfs[T] || T.light_power)
		TEST_FAIL("The daylight still shines in the room")

	T.set_area(outdoors)
	if(!climate.weather_turfs[T] || !(climate.weather_image in T.vis_contents))
		TEST_FAIL("The weather did not come back after the room was erased")
	if(!vz.daynight_turfs[T])
		TEST_FAIL("The turf did not go back into the day/night cycle after the room was erased")
#ifndef OPENDREAM_SKY_EXISTS
	if(!T.light_power)
		TEST_FAIL("The daylight did not come back after the room was erased")
#endif

	climate.unregister_weather_turf(T)
	climates -= climate
	daynight_v_lvls -= vz

// Snow on one level must not set off the emergency teleporters of another
/datum/unit_test/day_night/snow_alarms_own_level/start()
	var/datum/virtual_z/here = outdoor_vlevel()
	var/datum/virtual_z/elsewhere
	for(var/datum/virtual_z/vz in map.getAllVLevels())
		if(vz != here)
			elsewhere = vz
			break
	var/obj/machinery/teleport/hub/emergency/hub = allocate(/obj/machinery/teleport/hub/emergency, locate(here.x_min + 5, here.y_min + 5, here.z()))
	hub.embeacon = hub // It would pick one of the map's beacons, and there may be none

	var/datum/climate/weather_unit_test/climate = allocate(/datum/climate/weather_unit_test)
	var/datum/weather/snow/storm = allocate(/datum/weather/snow, climate)
	storm.precip_intensity = WEATHER_SEVERE
	climate.v = elsewhere
	storm.light_modifier = elsewhere.weather_mod // Don't relight the map
	storm.execute()
	TEST_ASSERT(!hub.emergency, "A blizzard on [elsewhere.name] set off a teleporter on another level")
	climate.v = here
	storm.light_modifier = here.weather_mod
	storm.execute()
	TEST_ASSERT(hub.emergency, "A blizzard did not set off a teleporter on its own level")

// Weather as bright as the last one leaves the lights alone
/datum/unit_test/day_night/unchanged_weather_light/start()
	var/datum/virtual_z/vz = outdoor_vlevel()
	var/datum/climate/weather_unit_test/climate = allocate(/datum/climate/weather_unit_test)
	climate.v = vz
	var/datum/weather/W = allocate(/datum/weather, climate)
	vz.current_timeOfDay = TOD_DAYTIME
	vz.weather_mod = 0.5
	vz.current_light_power = 1

	W.light_modifier = 0.5
	W.execute()
	TEST_ASSERT_EQUAL(vz.current_light_power, 1, "The level was relit for weather that is as bright as the last.")
	W.light_modifier = 1
	W.execute()
	TEST_ASSERT_EQUAL(vz.weather_mod, 1, "The level did not take the new weather's light modifier.")
	TEST_ASSERT_EQUAL(vz.current_light_power, SSDayNight.get_light_power(vz), "The level was not relit for brighter weather.")
