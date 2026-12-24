// Planet generation. SSmapping generates one planet at a time, so whatever goes wrong with one must not hold up the next.

/datum/planet_type/desert/unit_test
	mapgen = /datum/planetGenerator/desert/unit_test

/datum/planetGenerator/desert/unit_test
	var/turf/bad_turf // Populating this turf runtimes
	var/list/populated = list() // How many times each turf was populated, as turf = count

/datum/planetGenerator/desert/unit_test/populate_turf(turf/gen_turf, created_features, created_mobs, planet_loot, planet_faction = null)
	populated[gen_turf]++
	if(gen_turf == bad_turf)
		throw EXCEPTION("This turf can't be populated")

// A planet that can't get past its population stage, as making its climate always runtimes
/datum/planet_type/desert/unit_test/no_climate
	climate_type = /datum/climate/unit_test_broken

/datum/climate/unit_test_broken/New()
	throw EXCEPTION("This climate can't be made")

/datum/unit_test/planet_generation
	abstract_type = /datum/unit_test/planet_generation
	uses_test_area = FALSE

// Starts a planet and skips to populating its first few turfs. Null if the map is busy with one of its own.
/datum/unit_test/planet_generation/proc/start_planet(planet_type)
	if(SSmapping.generating)
		return null
	SSmapping.spawn_planet(planet_type, TRUE, 50)
	SSmapping.current_stage = 3
	SSmapping.population_queue = SSmapping.population_queue.Copy(1, 11)
	SSmapping.current_mapgen.vent_count = 0
	return SSmapping.current_planet

// Fires SSmapping until it is done with the planet, or enough times to be sure it never will be
/datum/unit_test/planet_generation/proc/finish_planet()
	for(var/i in 1 to 50)
		if(!SSmapping.generating)
			return TRUE
		try
			SSmapping.fire()
		catch
	return !SSmapping.generating

/datum/unit_test/planet_generation/proc/remove_planet(datum/planet_type/planet)
	if(SSmapping.current_planet == planet)
		SSmapping.generating = FALSE
	SSmapping.planets -= planet
	daynight_v_lvls -= planet.v
	climates -= planet.climate

// A turf that runtimes is skipped, and the planet is still finished
/datum/unit_test/planet_generation/bad_turf/start()
	var/datum/planet_type/planet = start_planet(/datum/planet_type/desert/unit_test)
	if(!planet)
		return
	var/datum/planetGenerator/desert/unit_test/generator = SSmapping.current_mapgen
	var/list/queue = SSmapping.population_queue
	generator.bad_turf = queue[3]

	var/finished = finish_planet()
	var/listed = (planet in SSmapping.planets)
	remove_planet(planet)
	TEST_ASSERT(finished, "One bad turf kept the planet generating forever, which blocks every later planet")
	TEST_ASSERT(listed, "One bad turf made the whole planet get given up on")
	for(var/turf/T in queue)
		TEST_ASSERT_EQUAL(generator.populated[T], 1, "Wrong number of times turf [queue.Find(T)] was populated.")

// A planet that can't be finished is given up on
/datum/unit_test/planet_generation/stuck/start()
	var/datum/planet_type/planet = start_planet(/datum/planet_type/desert/unit_test/no_climate)
	if(!planet)
		return
	var/finished = finish_planet()
	var/listed = (planet in SSmapping.planets)
	remove_planet(planet)
	TEST_ASSERT(finished, "A planet that can't be finished kept generating forever, which blocks every later planet")
	TEST_ASSERT(!listed, "A planet that was never finished is still listed")

// A ruin or camp placed on a planet uses that planet's rock, even while another planet is generating
/datum/unit_test/planet_generation/mineral_replacement/start()
	var/datum/planet_type/planet = start_planet(/datum/planet_type/desert/unit_test)
	if(!planet)
		return
	var/datum/virtual_z/vz = planet.v
	SSmapping.current_mapgen = new /datum/planetGenerator/snow(50)

	var/turf/T = locate(vz.x_min + 10, vz.y_min + 10, vz.z())
	T = T.ChangeTurf(/turf/unsimulated/mineral)
	// Without ore: rock that rolls gibtonite turns into another type of turf
	var/datum/sector_modifier/old_modifier = sector_modifier
	var/datum/sector_modifier/no_ore = new
	no_ore.ore_chance_multiplier = 0
	sector_modifier = no_ore
	vz.post_process_ruin_turfs(new /datum/map_element/ruin, list(T))
	sector_modifier = old_modifier
	T = locate(vz.x_min + 10, vz.y_min + 10, vz.z())
	remove_planet(planet)
	SSmapping.current_mapgen = null
	var/datum/biome/cave/desert_cave = SSmapping.biomes[/datum/biome/cave/desert]
	TEST_ASSERT_EQUAL(T.type, desert_cave.closed_turf_types[1], "A ruin on a desert planet did not get the desert's rock.")

// Urban planets: ruined buildings have girders, and none are built over a mob
/datum/unit_test/planet_generation/urban_buildings/start()
	var/datum/virtual_z/vz = map.addVLevel(80, fill_turf_type = /turf/unsimulated/floor/planetary/wasteland)
	vz.planet = new /datum/planet_type/urban
	var/area/planet/urban/city = new
	var/list/mobs = list()
	for(var/turf/T in vz.get_turfs())
		city.contents += T
		if(!((T.x + T.y) % 5))
			mobs += allocate(/mob/living/simple_animal/cockroach, T)
	var/datum/planetGenerator/urban/generator = new(80)
	generator.vent_count = 0

	var/walls = 0
	var/girders = 0
	for(var/attempt in 1 to 5) // The roads leave no room for a building about once in 15 times
		generator.post_process(vz)
		for(var/turf/T in vz.get_turfs())
			if(istype(T, /turf/simulated/wall))
				walls++
			if(locate(/obj/structure/girder) in T)
				girders++
		if(walls && girders)
			break
		for(var/turf/T in vz.get_turfs())
			T.ChangeTurf(/turf/unsimulated/floor/planetary/wasteland)
	TEST_ASSERT(walls, "No building was made, so there is nothing to check")
	TEST_ASSERT(girders, "None of the buildings have a girder")
	for(var/mob/M in mobs)
		if(istype(M.loc, /turf/simulated/wall))
			TEST_FAIL("[M] was walled in at [M.x],[M.y]")
			break
