// A vLevel's id is what the rest of the game knows it by, so it must lead back to that vLevel and no other.
/datum/unit_test/vlevel_ids
	abstract_type = /datum/unit_test/vlevel_ids
	uses_test_area = FALSE

/datum/unit_test/vlevel_ids/proc/check_all()
	var/list/seen = list()
	for(var/datum/virtual_z/vz in map.getAllVLevels())
		if(map.getVLevel(vz.id) != vz)
			var/datum/virtual_z/found = map.getVLevel(vz.id)
			TEST_FAIL("[vz.name]'s id [vz.id] leads to [found ? found.name : "nothing"]")
		if(seen["[vz.id]"])
			TEST_FAIL("[vz.name] and [seen["[vz.id]"]] share id [vz.id]")
		seen["[vz.id]"] = vz.name

// Every vLevel of the map, and new ones on whichever z-level they are put
/datum/unit_test/vlevel_ids/round_trip/start()
	map.addVLevel(20)
	map.addVLevel(20, system = TRUE)
	check_all()
	TEST_ASSERT_NULL(map.getVLevel(0), "Id 0 leads to a vLevel")
	TEST_ASSERT_NULL(map.getVLevel(map.next_vlevel_id), "An id that wasn't given out yet leads to a vLevel")

// A long round makes over a hundred vLevels
/datum/unit_test/vlevel_ids/past_a_hundred/start()
	var/old_next = map.next_vlevel_id
	map.next_vlevel_id = max(old_next, 100)
	for(var/i in 1 to 3)
		map.addVLevel(10)
		map.addVLevel(10, system = TRUE)
	check_all()

// Maps refer to their own z-levels' vLevels by the z-level's number, as in getVLevel(map.zMainStation)
/datum/unit_test/vlevel_ids/base_levels/start()
	for(var/z in 1 to map.zLevels.len)
		var/datum/zLevel/level = map.zLevels[z]
		if(istype(level, /datum/zLevel/dynamic))
			continue
		var/datum/virtual_z/vz = map.getVLevel(z)
		TEST_ASSERT_EQUAL(vz?.parent_z, level, "Id [z] doesn't lead to the vLevel of z-level [z].")
	TEST_ASSERT_NOTNULL(map.getVLevel(map.zMainStation), "The main station's id leads to no vLevel")
