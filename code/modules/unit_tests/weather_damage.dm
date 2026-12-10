// Weather datums need a parent climate to be created. This one skips the real weather system setup.
/datum/climate/weather_unit_test/New()
	return

// Rain damage on exposed limbs depends on species: greys (ACID4WATER) are burned by plain rain
// and unharmed by acid rain, everyone else the other way round. Toxic rain hurts everyone.
/datum/unit_test/weather_species_damage/start()
	// Well away from the map edge: near it (run_loc_bottom_left included), space transitions carry mobs off to another z-level once a round is on
	var/turf/centre = locate(100, 100, 1)
	var/datum/climate/weather_unit_test/C = allocate(/datum/climate/weather_unit_test)

	// species, weather type, expected damage ("burn", "tox" or null for none)
	var/list/cases = list(
		list("Human", /datum/weather/cloudy/rain, null),
		list("Human", /datum/weather/cloudy/rain/acid, "burn"),
		list("Human", /datum/weather/cloudy/rain/toxic, "tox"),
		list("Grey", /datum/weather/cloudy/rain, "burn"),
		list("Grey", /datum/weather/cloudy/rain/heavy, "burn"),
		list("Grey", /datum/weather/cloudy/rain/monsoon, "burn"),
		list("Grey", /datum/weather/cloudy/storm, "burn"),
		list("Grey", /datum/weather/cloudy/storm/dry, null),
		list("Grey", /datum/weather/cloudy/rain/acid, null),
		list("Grey", /datum/weather/cloudy/rain/heavy/acid, null),
		list("Grey", /datum/weather/cloudy/rain/toxic, "tox"),
	)
	for(var/list/entry in cases)
		var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, centre, entry[1])
		var/weather_type = entry[2]
		var/datum/weather/W = allocate(weather_type, C)
		var/burn_before = H.getFireLoss()
		var/tox_before = H.getToxLoss()
		H.apply_weather_effects(W)
		var/burned = H.getFireLoss() > burn_before
		var/poisoned = H.getToxLoss() > tox_before
		var/expected = entry[3]
		if(burned != (expected == "burn"))
			TEST_FAIL("[entry[1]] in [weather_type]: expected [expected == "burn" ? "" : "no "]burn damage, burn went [burn_before] -> [H.getFireLoss()]")
		if(poisoned != (expected == "tox"))
			TEST_FAIL("[entry[1]] in [weather_type]: expected [expected == "tox" ? "" : "no "]toxin damage, toxin went [tox_before] -> [H.getToxLoss()]")
		H.clear_weather_effects()
		qdel(W)
		qdel(H)

// A mob inside something (a mech, a locker) is sheltered from the weather on the turf it's on.
// Most maps have no outdoor climate, so this makes its own: an open-surface area on the test turf and acid rain over it.
/datum/unit_test/weather_shelter/start()
	var/turf/outside = locate(100, 100, 1) // away from the map edge, see above
	var/area/old_area = outside.loc
	var/area/surface/jungle/open_area = new
	open_area.contents += outside

	var/datum/climate/weather_unit_test/climate = allocate(/datum/climate/weather_unit_test)
	climate.v = outside.get_virtual_z()
	climate.current_weather = new /datum/weather/cloudy/rain/acid(climate)
	// First in the list, so it wins over any real climate this map has on the same level
	climates.Insert(1, climate)

	var/mob/living/carbon/human/exposed = allocate(/mob/living/carbon/human, outside, "Human")
	var/mob/living/carbon/human/sheltered = allocate(/mob/living/carbon/human, outside, "Human")
	var/obj/structure/closet/locker = allocate(/obj/structure/closet, outside)
	sheltered.forceMove(locker)

	exposed.handle_weather()
	sheltered.handle_weather()
	if(exposed.getFireLoss() <= 0)
		TEST_FAIL("A human standing in acid rain took no burn damage, so the shelter check below proves nothing")
	if(sheltered.getFireLoss() > 0)
		TEST_FAIL("A human inside a locker took [sheltered.getFireLoss()] burn damage from acid rain on the turf outside")

	// Undo the climate and the area change before anything else uses this turf
	qdel(exposed)
	qdel(sheltered)
	climates -= climate
	qdel(climate.current_weather)
	climate.current_weather = null
	old_area.contents += outside
