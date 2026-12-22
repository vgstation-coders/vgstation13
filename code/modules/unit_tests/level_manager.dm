/datum/unit_test/level_manager
	abstract_type = /datum/unit_test/level_manager
	uses_test_area = FALSE

// The Level Manager's entry for a vLevel
/datum/unit_test/level_manager/proc/get_vlevel_data(datum/level_manager/manager, datum/virtual_z/V)
	var/list/data = manager.ui_data(null)
	for(var/list/z_data in data["zLevels"])
		for(var/list/v_data in z_data["vLevels"])
			if(v_data["ref"] == "\ref[V]")
				return v_data

/datum/unit_test/level_manager/counts_mobs/start()
	var/datum/virtual_z/V = map.addVLevel(30)
	var/datum/level_manager/manager = allocate(/datum/level_manager)
	var/list/v_data = get_vlevel_data(manager, V)
	TEST_ASSERT_NOTNULL(v_data, "A new vLevel isn't listed.")
	TEST_ASSERT_EQUAL(v_data["processingMobs"] + v_data["pausedMobs"], 0, "Mobs are listed on an empty vLevel.")

	var/turf/T = locate(V.x_min + 15, V.y_min + 15, V.z())
	allocate(/mob/living/simple_animal/mouse, T)
	allocate(/mob/living/simple_animal/mouse, allocate(/obj/structure/closet, T))
	v_data = get_vlevel_data(manager, V)
	TEST_ASSERT_EQUAL(v_data["processingMobs"] + v_data["pausedMobs"], 2, "The wrong number of mobs is listed on a vLevel, one of them in a locker.")
	TEST_ASSERT_EQUAL(v_data["players"], 0, "Mobs without a client are listed as players.")

// A z-level made here is set up like the map's own
/datum/unit_test/level_manager/creates_zlevels/start()
	var/datum/level_manager/manager = allocate(/datum/level_manager)
	var/datum/zLevel/Z = manager.create_zlevel(/datum/zLevel/space, "level manager test level")
	TEST_ASSERT_EQUAL(Z.z, world.maxz, "The z-level isn't the newest one in the world.")
	TEST_ASSERT_EQUAL(map.zLevels[Z.z], Z, "The z-level isn't listed under its number.")
	TEST_ASSERT_NOTNULL(Z.base_turf, "The z-level has no base turf.")
	TEST_ASSERT_EQUAL(Z.virtual_z_levels.len, 1, "The z-level doesn't have one vLevel.")
	var/turf/T = locate(round(world.maxx / 2), round(world.maxy / 2), Z.z)
	var/datum/virtual_z/V = Z.virtual_z_levels[1]
	TEST_ASSERT_EQUAL(T.v, V, "The z-level's turfs aren't on its vLevel.")
	TEST_ASSERT_EQUAL(map.getVLevel(V.id), V, "The z-level's vLevel can't be found by its id.")

// An edge can only be crosswrapped to a level that its id leads to, and not to its own
/datum/unit_test/level_manager/crosswrap_choices/start()
	var/datum/virtual_z/V = map.addVLevel(30)
	var/datum/level_manager/manager = allocate(/datum/level_manager)
	var/list/choices = manager.get_crosswrap_choices(V)
	var/list/ids = list()
	for(var/choice in choices)
		if(choice == "None")
			continue
		ids += choices[choice]
		TEST_ASSERT_NOTNULL(map.getVLevel(choices[choice]), "[choice] can't be found by its id.")
	TEST_ASSERT(ids.len, "There are no levels to choose from.")
	TEST_ASSERT(!(V.id in ids), "A level can be crosswrapped to itself.")
