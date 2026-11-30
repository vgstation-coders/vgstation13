// Weather datums need a parent climate to be created. This one skips the real weather system setup.
/datum/climate/weather_unit_test/New()
	return

// Rain damage on exposed limbs depends on species: greys (ACID4WATER) are burned by plain rain
// and unharmed by acid rain, everyone else the other way round. Toxic rain hurts everyone.
/datum/unit_test/weather_species_damage/start()
	var/turf/centre = locate(100, 100, 1)
	var/datum/climate/weather_unit_test/C = new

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
		var/mob/living/carbon/human/H = new(centre, entry[1])
		var/weather_type = entry[2]
		var/datum/weather/W = new weather_type(C)
		var/burn_before = H.getFireLoss()
		var/tox_before = H.getToxLoss()
		H.apply_weather_effects(W)
		var/burned = H.getFireLoss() > burn_before
		var/poisoned = H.getToxLoss() > tox_before
		var/expected = entry[3]
		if(burned != (expected == "burn"))
			fail("[entry[1]] in [weather_type]: expected [expected == "burn" ? "" : "no "]burn damage, burn went [burn_before] -> [H.getFireLoss()]")
		if(poisoned != (expected == "tox"))
			fail("[entry[1]] in [weather_type]: expected [expected == "tox" ? "" : "no "]toxin damage, toxin went [tox_before] -> [H.getToxLoss()]")
		H.clear_weather_effects()
		qdel(W)
		qdel(H)
	qdel(C)

// A mob inside something (a mech, a locker) is sheltered from the weather on the turf it's on.
// Needs an outdoor turf with a climate, so it only runs on maps that have one.
/datum/unit_test/weather_shelter/start()
	var/turf/outside = null
	for(var/datum/climate/C in climates)
		for(var/turf/T in C.weather_turfs)
			if(!T.density && isopensurface(get_area(T)))
				outside = T
				break
		if(outside)
			break
	if(!outside)
		world.log << "weather_shelter: no outdoor turf with a climate on this map, nothing to check"
		return

	var/datum/climate/climate = SSweather.get_climate_from_turf(outside)
	var/datum/weather/old_weather = climate.current_weather
	var/datum/weather/acid_rain = new /datum/weather/cloudy/rain/acid(climate)
	climate.current_weather = acid_rain

	var/mob/living/carbon/human/exposed = new(outside, "Human")
	var/mob/living/carbon/human/sheltered = new(outside, "Human")
	var/obj/structure/closet/locker = new(outside)
	sheltered.forceMove(locker)

	exposed.handle_weather()
	sheltered.handle_weather()
	if(exposed.getFireLoss() <= 0)
		fail("A human standing in acid rain at [outside] ([outside.x],[outside.y],[outside.z]) took no burn damage, so the shelter check below proves nothing")
	if(sheltered.getFireLoss() > 0)
		fail("A human inside a locker took [sheltered.getFireLoss()] burn damage from acid rain on the turf outside")

	climate.current_weather = old_weather
	qdel(acid_rain)
	qdel(exposed)
	qdel(sheltered)
	qdel(locker)
