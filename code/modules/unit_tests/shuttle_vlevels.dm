// Several vLevels share one z-level, so shuttles have to go by the vLevel they're on and heading to.

/datum/unit_test/shuttle_vlevels
	abstract_type = /datum/unit_test/shuttle_vlevels
	uses_test_area = FALSE

/datum/unit_test/shuttle_vlevels/proc/centre(datum/virtual_z/vz)
	return locate(round((vz.x_min + vz.x_max) / 2), round((vz.y_min + vz.y_max) / 2), vz.z())

/obj/docking_port/shuttle/vlevel_test

// Things that can't leave a vLevel keep the shuttle from leaving it, even if it would land on the same z-level.
/datum/unit_test/shuttle_vlevels/forbidden_cargo/start()
	var/datum/virtual_z/here = map.addVLevel(20)
	var/datum/virtual_z/there = map.addVLevel(20)
	if(here.z() != there.z()) // The first one took the last free place on its z-level
		here = there
		there = map.addVLevel(20)
	TEST_ASSERT_EQUAL(here.z(), there.z(), "The test vLevels don't share a z-level")
	var/turf/spot = centre(here)
	var/area/old_area = spot.loc
	var/area/shuttle/hull = new
	hull.contents += spot

	var/datum/shuttle/S = new
	S.linked_port = allocate(/obj/docking_port/shuttle/vlevel_test, spot)
	S.linked_areas = list(hull)
	var/obj/docking_port/destination/near = allocate(/obj/docking_port/destination, get_step(spot, EAST))
	var/obj/docking_port/destination/far = allocate(/obj/docking_port/destination, centre(there))

	TEST_ASSERT(!S.forbid_movement(far), "An empty shuttle can't leave its vLevel")
	var/mob/living/simple_animal/mouse/mouse = allocate(/mob/living/simple_animal/mouse, spot)
	mouse.locked_to_v = here
	TEST_ASSERT_EQUAL(S.forbid_movement(far), mouse, "A mob locked to its vLevel doesn't keep the shuttle there")
	TEST_ASSERT(!S.forbid_movement(near), "A mob locked to its vLevel keeps the shuttle from moving within it")
	mouse.locked_to_v = null
	var/obj/item/weapon/disk/nuclear/disk = allocate(/obj/item/weapon/disk/nuclear, spot)
	TEST_ASSERT_EQUAL(S.forbid_movement(far), disk, "The nuclear authentication disk doesn't keep the shuttle on its vLevel")
	S.cant_leave_zlevel = list()
	TEST_ASSERT(!S.forbid_movement(far), "The disk holds back a shuttle that may carry it")

	S.linked_port = null
	S.linked_areas = list()
	old_area.contents += spot
	qdel(S)
	del(hull) // qdel() can't handle areas

// A shuttle whose hull would stick out into the vLevel next door isn't moved.
/datum/unit_test/shuttle_vlevels/hull_too_big/start()
	var/datum/shuttle/S
	for(var/datum/shuttle/candidate in shuttles)
		if(candidate.linked_port && candidate.linked_area && candidate.current_port && !candidate.moving)
			S = candidate
			break
	TEST_ASSERT(S, "Found no shuttle to move")
	var/obj/docking_port/destination/home = S.current_port
	var/list/size = S.get_size()
	var/span = 2 * max(size[1], size[2]) + 10
	var/datum/virtual_z/vz = map.addVLevel(span)
	var/datum/virtual_z/neighbour = map.addVLevel(10)
	var/obj/docking_port/destination/dock = allocate(/obj/docking_port/destination, centre(vz))
	dock.dir = turn(S.linked_port.dir, 180)

	// The turf the shuttle's own port would land on
	var/turf/shared = dock.get_docking_turf()
	var/turf/inside = shared
	for(var/area/A in S.linked_areas) // Another turf of the hull, so it's the hull that sticks out and not the port
		for(var/turf/T in A)
			if(T != get_turf(S.linked_port))
				inside = locate(shared.x + T.x - S.linked_port.x, shared.y + T.y - S.linked_port.y, shared.z)
				break
	inside.v = neighbour
	var/moved = S.move_to_dock(dock, ignore_innacuracy = 1)
	inside.v = vz
	TEST_ASSERT(!moved, "[S.name] moved to where part of it is on another vLevel")
	TEST_ASSERT(S.move_to_dock(dock, ignore_innacuracy = 1), "[S.name] can't move to where it fits")
	S.move_to_dock(home, ignore_innacuracy = 1)

// Extending a shuttle past the empty space in its transit area gets it a bigger one.
/datum/unit_test/shuttle_vlevels/outgrown_transit/start()
	var/datum/shuttle/S
	for(var/datum/shuttle/candidate in shuttles)
		if(candidate.linked_port && candidate.linked_area && candidate.current_port && !candidate.moving)
			S = candidate
			break
	TEST_ASSERT(S, "Found no shuttle to check")
	var/obj/docking_port/destination/original = S.transit_port
	S.transit_port = null // Or it may get its current one back
	var/obj/docking_port/destination/transit/snug = generate_transit_area(S)
	S.transit_port = snug
	S.refit_transit_area()
	TEST_ASSERT_EQUAL(S.transit_port, snug, "A shuttle that still fits its transit area got another")

	var/old_buffer = S.transit_buffer
	S.transit_buffer = 2 * S.get_transit_buffer() + 1 // Needing more space around it is like having grown
	S.refit_transit_area()
	S.transit_buffer = old_buffer
	var/obj/docking_port/destination/bigger = S.transit_port
	S.transit_port = original
	TEST_ASSERT(bigger && bigger != snug, "A shuttle that outgrew its transit area kept it")
	TEST_ASSERT(QDELETED(snug), "The outgrown transit port is still there")
	qdel(bigger)

// A landing zone that fails to find a spot deletes itself without a runtime.
/datum/unit_test/shuttle_vlevels/failed_landing_zone/start()
	var/datum/landing_zone/LZ = new(null, null)
	TEST_ASSERT(QDELETED(LZ), "A landing zone without a shuttle or planet didn't delete itself")
	TEST_ASSERT_NULL(LZ.turf_list, "A landing zone that failed in New() didn't finish Destroy()")

/obj/machinery/planet_scanner/shuttle/vlevel_test
	var/datum/shuttle/test_shuttle

/obj/machinery/planet_scanner/shuttle/vlevel_test/get_shuttle()
	return test_shuttle

/obj/machinery/planet_scanner/shuttle/vlevel_test/get_available_power()
	return 1000

// A scan that finishes while another planet is generating waits for it instead of coming up with nothing.
/datum/unit_test/shuttle_vlevels/scan_during_generation/start()
	var/obj/machinery/planet_scanner/shuttle/vlevel_test/scanner = allocate(/obj/machinery/planet_scanner/shuttle/vlevel_test, centre(map.addVLevel(20)))
	var/was_generating = SSmapping.generating
	var/was_scanning = SSmapping.scanning
	SSmapping.generating = TRUE
	scanner.scanning = TRUE
	SSmapping.scanning = TRUE
	scanner.current_scan_energy = scanner.required_scan_energy
	scanner.process_scanning()
	var/still_scanning = scanner.scanning && !scanner.waiting_for_generation && SSmapping.scanning
	scanner.scanning = FALSE
	scanner.waiting_for_generation = FALSE
	SSmapping.generating = was_generating
	SSmapping.scanning = was_scanning
	TEST_ASSERT(still_scanning, "The scan finished while another planet was generating")

// The scanner lists planets with a beacon in nullspace around, and its destinations use the same landing zones as the consoles.
/datum/unit_test/shuttle_landing_conflict/scanner_destination
	uses_test_area = FALSE

/datum/unit_test/shuttle_landing_conflict/scanner_destination/start()
	var/datum/shuttle/S
	for(var/datum/shuttle/candidate in shuttles)
		if(candidate.linked_port && candidate.linked_area && candidate.current_port)
			S = candidate
			break
	TEST_ASSERT(S, "Found no shuttle to add a destination to")
	var/list/size = S.get_size()
	var/datum/virtual_z/vz = make_flat_planet(max(size[1], size[2]), 1)
	var/obj/machinery/planet_scanner/shuttle/vlevel_test/scanner = allocate(/obj/machinery/planet_scanner/shuttle/vlevel_test, locate(vz.x_min + 1, vz.y_min + 1, vz.z()))
	scanner.test_shuttle = S

	var/obj/item/device/gps/planetary/lost = new(null)
	SSmapping.planets += vz.planet
	var/list/listed = scanner.get_planet_list_data()
	SSmapping.planets -= vz.planet
	qdel(lost)
	TEST_ASSERT(length(listed), "The scanner lists no planets while a beacon is in nullspace")

	TEST_ASSERT(scanner.add_destination(null, vz.planet), "The scanner found nowhere to land on an empty planet")
	var/datum/landing_zone/LZ = vz.shuttle_landing_zones[S]
	TEST_ASSERT(LZ?.docking_port, "The scanner's destination has no landing zone")
	TEST_ASSERT(LZ.docking_port in S.docking_ports, "The landing zone isn't one of the shuttle's destinations")
	LZ.docking_port.unlink_from_shuttle(S)
	vz.shuttle_landing_zones -= S
	qdel(LZ)
