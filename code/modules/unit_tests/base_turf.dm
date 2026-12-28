// What a destroyed floor turns into: its area's base turf, else its vLevel's, else its z-level's.
/datum/unit_test/base_turf
	uses_test_area = FALSE

/datum/unit_test/base_turf/start()
	for(var/datum/zLevel/Z in map.zLevels)
		if(!Z.base_turf)
			TEST_FAIL("Z-level [Z.z] ([Z.name]) has no base turf")

	// A level that is linked to its whole z-level has the z-level's base turf
	var/datum/zLevel/station = map.zLevels[map.zMainStation]
	for(var/datum/virtual_z/linked in station.virtual_z_levels)
		if(!istype(station, /datum/zLevel/dynamic) && linked.size_x == world.maxx && linked.size_y == world.maxy)
			TEST_ASSERT_EQUAL(linked.base_turf, station.base_turf, "[linked.name] has another base turf than its z-level")

	var/datum/virtual_z/vz = map.addVLevel(10)
	var/turf/T = locate(vz.x_min + 5, vz.y_min + 5, vz.z())
	TEST_ASSERT_NULL(T.loc:base_turf_type, "The new level's area has a base turf of its own")
	T.ChangeTurf(/turf/simulated/floor)
	TEST_ASSERT_EQUAL(T.get_underlying_turf(), /turf/space, "Wrong turf under a floor on a new level")
	vz.base_turf = /turf/unsimulated/floor/planetary/grass
	TEST_ASSERT_EQUAL(T.get_underlying_turf(), /turf/unsimulated/floor/planetary/grass, "The level's base turf isn't used")
	T.ChangeTurf(T.get_underlying_turf())
	if(!istype(T, /turf/unsimulated/floor/planetary/grass))
		TEST_FAIL("A destroyed floor became [T.type]")

	var/area/A = new
	A.base_turf_type = /turf/unsimulated/floor/planetary/concrete
	A.contents += T
	TEST_ASSERT_EQUAL(T.get_underlying_turf(), /turf/unsimulated/floor/planetary/concrete, "The area's base turf doesn't come first")
	get_space_area().contents += T
