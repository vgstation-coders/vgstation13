// The crew monitors list everyone wearing suit sensors, wherever they are and whatever they are inside
/datum/unit_test/crew_monitor
	abstract_type = /datum/unit_test/crew_monitor

// A small vLevel of the tests' own, made once and shared, since a vLevel can't be deleted. It has no players, so it is inactive.
/datum/unit_test/crew_monitor/proc/test_vlevel()
	var/global/datum/virtual_z/made
	if(!made)
		map.addVLevel(30) // One of the two isn't in the corner of its z-level, where its coordinates would match the world's
		made = map.addVLevel(30)
		made.name = "crew monitor test level"
		made.gps_allowed = TRUE
	made.active = FALSE
	return made

/datum/unit_test/crew_monitor/proc/make_crew(atom/location)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, location)
	var/obj/item/clothing/under/U = allocate(/obj/item/clothing/under/color/grey, H)
	H.equip_to_slot(U, slot_w_uniform)
	U.sensor_mode = 3
	return H

// The coordinates shown are the ones within the vLevel, shifted by a random offset of up to a tenth of its size
/datum/unit_test/crew_monitor/proc/check_coordinate(datum/virtual_z/V, shown, wanted, what)
	if(!isnum(shown) || abs(shown - wanted) > V.size_x / 10)
		TEST_FAIL("[what] is [isnull(shown) ? "null" : shown], but the crew member is at [wanted] on their vLevel")

/datum/unit_test/crew_monitor/crew_in_container/start()
	var/datum/virtual_z/V = test_vlevel()
	var/turf/T = locate(V.x_min + 14, V.y_min + 14, V.z())
	var/obj/structure/closet/locker = allocate(/obj/structure/closet, T)
	var/mob/living/carbon/human/H = make_crew(locker)

	var/obj/machinery/computer/crew/console = allocate(/obj/machinery/computer/crew)
	console.scanCrew()
	TEST_ASSERT(console.is_vlevel_valid(V), "A level nobody is active on isn't listed, though there is crew on it.")

	var/mob/living/user = allocate(/mob/living/carbon/human)
	console.holomap_z["\ref[user]"] = V.id
	var/list/crew = console.ui_data(user)["detectedCrew"]
	TEST_ASSERT_EQUAL(length(crew), 1, "The console doesn't list the one crew member, in a locker, on the level.")
	var/list/shown = crew[1]
	check_coordinate(V, shown["see_x"], 15, "The console's x")
	check_coordinate(V, shown["see_y"], 15, "The console's y")
	TEST_ASSERT_EQUAL(shown["see_z"], V.id, "The console shows the wrong level.")

	// An offset can bring a coordinate to 0, which is as good as any other. Entries are list(x, y, ...).
	var/list/entry = console.entries["[V.id]"][1]
	entry[1] = 0
	crew = console.ui_data(user)["detectedCrew"]
	shown = crew[1]
	TEST_ASSERT_EQUAL(shown["see_x"], 0, "The console hides a coordinate of 0.")

	var/obj/item/device/pcmc/pcmc = allocate(/obj/item/device/pcmc)
	var/list/numbers
	for(var/list/member in pcmc.get_crew())
		var/list/parts = splittext(member["location_text"], "(")
		var/list/found = splittext(replacetext(parts[parts.len], ")", ""), ", ")
		if(found.len == 3 && text2num(found[3]) == V.id)
			numbers = found
	TEST_ASSERT_NOTNULL(numbers, "The PCMC doesn't list the crew member with coordinates.")
	check_coordinate(V, text2num(numbers[1]), 15, "The PCMC's x")
	check_coordinate(V, text2num(numbers[2]), 15, "The PCMC's y")
	TEST_ASSERT(!QDELETED(H), "The crew member was deleted during the test.")
