// A turret control panel controls its own area by default, or the area a mapper names by name or by type path.
/datum/unit_test/turretid/start()
	var/area/arrivals = locate(/area/shuttle/arrival/station) // the arrival shuttle area should exist on every station
	TEST_ASSERT_NOTNULL(arrivals, "this map has no /area/shuttle/arrival/station")
	var/turf/centre = locate(/turf) in arrivals
	var/obj/machinery/turretid/turret_controller = allocate(/obj/machinery/turretid, centre)
	TEST_ASSERT_EQUAL(turret_controller.control_area, arrivals, "A turret control panel does not control the area it is in.")
	turret_controller.control_area = arrivals.name
	turret_controller.New()
	TEST_ASSERT_EQUAL(turret_controller.control_area, arrivals, "A turret control panel did not find its control area by name ([arrivals.name]).")
	turret_controller.control_area = "/area/shuttle/arrival/station"
	turret_controller.New()
	TEST_ASSERT_EQUAL(turret_controller.control_area, arrivals, "A turret control panel did not find its control area by type path.")
