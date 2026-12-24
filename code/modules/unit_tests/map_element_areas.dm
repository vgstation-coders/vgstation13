// A map element's tiles go into areas of exactly the types in its map, and its bare /area tiles stay in space,
// even when the map has areas of subtypes that locate() would find first.
/datum/unit_test/map_element_areas
	uses_test_area = FALSE

/datum/unit_test/map_element_areas/start()
	new /area/vault/spy_sat/deployment

	var/datum/map_element/ME = new
	ME.file_path = "maps/randomvaults/spy_satellite.dmm" // Has both /area and /area/vault/spy_sat, and is small
	ME.assign_dimensions()
	var/datum/virtual_z/vz = map.addMapElementVLevel(ME, buffer_size = 0)
	TEST_ASSERT(length(ME.load(vz.x_min - 1, vz.y_min - 1, vz.z())), "The test map didn't load")

	var/space_tiles = 0
	var/vault_tiles = 0
	for(var/turf/T in vz.get_turfs())
		if(T.loc.type == /area)
			space_tiles++
		else if(T.loc.type == /area/vault/spy_sat)
			vault_tiles++
		else
			TEST_FAIL("[T.x],[T.y] ([T.type]) is in [T.loc.type]")
	TEST_ASSERT(space_tiles, "None of the test map's tiles are in space")
	TEST_ASSERT(vault_tiles, "None of the test map's tiles are in its own area")

	TEST_ASSERT_EQUAL(get_area_of_type(/area), get_space_area(), "get_area_of_type(/area) isn't space")
	var/area/A = get_area_of_type(/area/vault/spy_sat)
	TEST_ASSERT_EQUAL(A.type, /area/vault/spy_sat, "get_area_of_type() found a subtype")

	var/turf/moved = locate(vz.x_min, vz.y_min, vz.z())
	moved.set_area(/area/vault/spy_sat)
	TEST_ASSERT_EQUAL(moved.loc, A, "set_area() put a turf into a subtype")
