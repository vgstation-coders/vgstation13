// A shuttle and the shuttles docked to it are planned, checked and moved as one. See code/datums/shuttle_move.dm.
// These tests make a ship with a shuttle docked aboard in vLevels of their own, so they run on every map.

/datum/unit_test/shuttle_move_plan
	abstract_type = /datum/unit_test/shuttle_move_plan
	uses_test_area = FALSE
	var/datum/virtual_z/here // Where the ship starts
	var/datum/virtual_z/there
	var/datum/virtual_z/hyperspace
	var/datum/shuttle/ship // 3x3, its docking port in the middle of its north side
	var/datum/shuttle/docked // 3x2, docked to the bay
	var/obj/docking_port/destination/home
	var/obj/docking_port/destination/bay // Aboard the ship, on its east side
	var/list/hull_areas = list()
	var/list/v_transitions = list() // Every v_transition heard: list(from_v, to_v)
	var/list/port_events = list() // The vLevels the docked shuttle was said to depart from and arrive at, in order

/datum/unit_test/shuttle_move_plan/New()
	..()
	var/global/list/vlevels // vLevels can't be given back, so the tests share them
	if(!vlevels)
		vlevels = list(map.addVLevel(40), map.addVLevel(40), map.addVLevel(40))
	here = vlevels[1]
	there = vlevels[2]
	hyperspace = vlevels[3]

	var/turf/T = spot(here)
	ship = make_shuttle("unit test ship", block(locate(T.x - 1, T.y - 2, T.z), locate(T.x + 1, T.y, T.z)), T, NORTH)
	home = make_port(T, SOUTH)
	ship.linked_port.dock(home)
	ship.current_port = home

	bay = allocate(/obj/docking_port/destination, locate(T.x + 1, T.y - 1, T.z))
	bay.dir = EAST
	bay.areaname = "unit test bay"
	ship.docking_ports_aboard = list(bay)
	T = locate(T.x + 2, T.y - 1, T.z)
	docked = make_shuttle("unit test shuttle", block(T, locate(T.x + 2, T.y + 1, T.z)), T, WEST)
	docked.linked_port.dock(bay)
	docked.current_port = bay

/datum/unit_test/shuttle_move_plan/delete_allocated()
	for(var/area/A in hull_areas)
		for(var/turf/T in A.contents)
			T.ChangeTurf(/turf/space)
			T.set_area(get_space_area())
	..()
	for(var/area/A in hull_areas)
		del(A) // qdel() can't handle areas
	hull_areas.Cut()

// The turf the ship's docking port is on, or lands on, in vz
/datum/unit_test/shuttle_move_plan/proc/spot(datum/virtual_z/vz, dx = 0, dy = 0)
	return locate(vz.x_min + 20 + dx, vz.y_min + 20 + dy, vz.z())

/datum/unit_test/shuttle_move_plan/proc/make_area(list/turfs)
	var/area/shuttle/A = new
	hull_areas += A
	for(var/turf/T in turfs)
		T.set_area(A)
	return A

/datum/unit_test/shuttle_move_plan/proc/make_shuttle(name, list/hull, turf/port_turf, port_dir)
	var/datum/shuttle/S = allocate(/datum/shuttle)
	S.name = name
	for(var/turf/T in hull)
		T.ChangeTurf(/turf/simulated/floor/plating)
	S.linked_area = make_area(hull)
	S.linked_areas = list(S.linked_area)
	for(var/turf/T in S.linked_area)
		T.turf_flags |= SHUTTLE_TURF
	var/obj/docking_port/shuttle/P = allocate(/obj/docking_port/shuttle, port_turf)
	P.dir = port_dir
	P.link_to_shuttle(S)
	return S

// A port that puts the ship's docking port on T. The ship doesn't turn if port_dir is SOUTH.
/datum/unit_test/shuttle_move_plan/proc/make_port(turf/T, port_dir)
	var/obj/docking_port/destination/D = allocate(/obj/docking_port/destination, get_step(T, turn(port_dir, 180)))
	D.dir = port_dir
	D.areaname = "unit test dock [allocated.len]"
	return D

// Puts something no shuttle may crush where dx, dy from the ship's docking port ends up when the ship flies to D
/datum/unit_test/shuttle_move_plan/proc/obstruct(obj/docking_port/destination/D, dx, dy)
	var/turf/landing = D.get_docking_turf()
	var/rotation = ship.rotation_to(D)
	var/c = round(cos(rotation), 1)
	var/s = round(sin(rotation), 1)
	make_area(list(locate(landing.x + c * dx + s * dy, landing.y - s * dx + c * dy, landing.z)))

/datum/unit_test/shuttle_move_plan/proc/heard_v_transition(atom/movable/user, datum/virtual_z/from_v, datum/virtual_z/to_v)
	v_transitions += list(list(from_v, to_v))

/datum/unit_test/shuttle_move_plan/proc/heard_port_event(datum/virtual_z/vz, datum/shuttle/shuttle)
	port_events += vz

// Fails if either hull lost turfs, or the docked shuttle isn't where came_along says it should be: at the bay, or adrift where it started
/datum/unit_test/shuttle_move_plan/proc/check_docked(came_along, situation)
	var/list/ship_hull = ship.hull_turfs()
	var/list/docked_hull = docked.hull_turfs()
	if(ship_hull.len != 9 || docked_hull.len != 6)
		TEST_FAIL("The ship has [ship_hull.len] of its 9 turfs left and the docked shuttle [docked_hull.len] of its 6 [situation]")
	for(var/turf/T in ship_hull + docked_hull)
		if(!istype(T, /turf/simulated/floor/plating) || !(T.turf_flags & SHUTTLE_TURF))
			TEST_FAIL("Part of a hull is [T.type] [situation]")
			break
	if(came_along)
		if(docked.current_port != bay || bay.docked_with != docked.linked_port)
			TEST_FAIL("The docked shuttle was let go [situation]")
		if(get_turf(docked.linked_port) != bay.get_docking_turf())
			TEST_FAIL("The docked shuttle isn't at the bay [situation]")
	else
		if(docked.current_port || docked.linked_port.docked_with || bay.docked_with)
			TEST_FAIL("The docked shuttle wasn't let go [situation]")
		if(get_turf(docked.linked_port) != spot(here, 2, -1))
			TEST_FAIL("The docked shuttle was let go somewhere else than where it was [situation]")

// The docked shuttle comes along when the ship turns, lands where the plan said, and is told of the move once
/datum/unit_test/shuttle_move_plan/turning/start()
	var/obj/docking_port/destination/D = make_port(spot(there), WEST)
	var/mob/living/simple_animal/mouse/passenger = allocate(/mob/living/simple_animal/mouse, spot(here, 4, 0))
	passenger.register_event(/event/v_transition, src, nameof(src::heard_v_transition()))
	docked.register_event(/event/shuttle_departed, src, nameof(src::heard_port_event()))
	docked.register_event(/event/shuttle_arrived, src, nameof(src::heard_port_event()))

	var/datum/shuttle_move_plan/plan = ship.plan_move(D)
	TEST_ASSERT(!plan.problem, "The ship can't move to open space: [plan.problem]")
	TEST_ASSERT(!plan.left_behind.len, "The docked shuttle can't come along to open space: [plan.left_behind[docked]]")
	TEST_ASSERT_EQUAL(plan.footprint.len, 15, "The plan covers the wrong number of turfs")
	check_docked(TRUE, "after only planning a move")

	TEST_ASSERT(ship.move_to_dock(D), "The ship didn't move")
	TEST_ASSERT_EQUAL(ship.current_port, D, "The ship isn't docked where it went")
	TEST_ASSERT_EQUAL(ship.linked_port.dir, EAST, "The ship didn't turn")
	check_docked(TRUE, "after the ship turned")
	for(var/turf/T in ship.hull_turfs() + docked.hull_turfs())
		TEST_ASSERT(plan.footprint[T], "A shuttle landed outside the plan")
	TEST_ASSERT_EQUAL(get_area(passenger), docked.linked_area, "The docked shuttle's passenger didn't come along")

	TEST_ASSERT_EQUAL(v_transitions.len, 1, "The passenger was told that it changed vLevel the wrong number of times")
	TEST_ASSERT(v_transitions[1][1] == here && v_transitions[1][2] == there, "The passenger was told of the wrong vLevels")
	TEST_ASSERT(port_events.len == 2 && port_events[1] == here && port_events[2] == there, "The docked shuttle should leave one vLevel and arrive at the other, once")

// A docked shuttle that has no room where the ship turns to is let go before the ship leaves
/datum/unit_test/shuttle_move_plan/no_room_turned/start()
	var/obj/docking_port/destination/D = make_port(spot(there), WEST)
	obstruct(D, 4, 0)
	var/datum/shuttle_move_plan/plan = ship.plan_move(D)
	TEST_ASSERT(!plan.problem, "Something in the docked shuttle's way keeps the ship from moving: [plan.problem]")
	TEST_ASSERT(plan.left_behind[docked], "The plan doesn't see that the docked shuttle has no room")
	TEST_ASSERT(ship.move_to_dock(D), "The ship didn't move")
	check_docked(FALSE, "after the ship went where it had no room")

// Heading into hyperspace, that goes for where the flight ends too. Otherwise the shuttle would be stranded in hyperspace.
/datum/unit_test/shuttle_move_plan/no_room_after_transit/start()
	var/obj/docking_port/destination/D = make_port(spot(there), WEST)
	obstruct(D, 4, 0)
	obstruct(D, 0, 0) // The ship can't land there now either, but that may have changed once it arrives
	ship.transit_port = make_port(spot(hyperspace), SOUTH)
	ship.destination_port = D
	TEST_ASSERT(ship.move_to_dock(ship.transit_port), "The ship didn't move into hyperspace")
	check_docked(FALSE, "after the ship set off for somewhere it had no room")

// With room at the end of the flight it comes along, even to right where the ship set off from: the ship will be gone by then
/datum/unit_test/shuttle_move_plan/through_transit
	var/landing_x = -4 // Where the ship lands, from where it is. The docked shuttle lands on part of where the ship is.
	var/landing_dir = SOUTH

/datum/unit_test/shuttle_move_plan/through_transit/turned
	landing_x = 1
	landing_dir = WEST

/datum/unit_test/shuttle_move_plan/through_transit/start()
	var/obj/docking_port/destination/D = make_port(spot(here, landing_x), landing_dir)
	ship.transit_port = make_port(spot(hyperspace), SOUTH)
	ship.destination_port = D
	TEST_ASSERT(ship.move_to_dock(ship.transit_port), "The ship didn't move into hyperspace")
	check_docked(TRUE, "in hyperspace")
	TEST_ASSERT(ship.move_to_dock(D), "The ship didn't arrive")
	check_docked(TRUE, "after flying through hyperspace")

// A shuttle that's let go before the flight is still there at the end of it, so one that would land on it is let go too
/datum/unit_test/shuttle_move_plan/through_transit_onto_another/start()
	var/turf/T = spot(here, -1, -1)
	var/obj/docking_port/destination/other_bay = allocate(/obj/docking_port/destination, T)
	other_bay.dir = WEST
	ship.docking_ports_aboard += other_bay
	T = locate(T.x - 1, T.y, T.z)
	var/datum/shuttle/other = make_shuttle("other unit test shuttle", block(locate(T.x - 2, T.y, T.z), locate(T.x, T.y + 1, T.z)), T, EAST)
	other.linked_port.dock(other_bay)
	other.current_port = other_bay

	var/obj/docking_port/destination/D = make_port(spot(here, -4), SOUTH)
	obstruct(D, -4, 0)
	ship.transit_port = make_port(spot(hyperspace), SOUTH)
	ship.destination_port = D
	TEST_ASSERT(ship.move_to_dock(ship.transit_port), "The ship didn't move into hyperspace")
	TEST_ASSERT(!other.current_port && get_turf(other.linked_port) == T, "The other shuttle, which had no room, wasn't let go where it was")
	check_docked(FALSE, "after the ship set off for where it would land on the other shuttle")

// A ship that can't move keeps the shuttle docked to it, though that has no room there either
/datum/unit_test/shuttle_move_plan/ship_blocked/start()
	var/obj/docking_port/destination/D = make_port(spot(there), SOUTH)
	obstruct(D, 0, 0)
	obstruct(D, 4, 0)
	TEST_ASSERT(!ship.move_to_dock(D), "The ship crushed something it may not")
	TEST_ASSERT_EQUAL(ship.current_port, home, "The ship isn't docked where it was")
	check_docked(TRUE, "after the ship failed to move")

// Shuttles that move together never land on where one of them still is
/datum/unit_test/shuttle_move_plan/overlap/start()
	ship.destroy_everything = TRUE
	docked.destroy_everything = TRUE
	TEST_ASSERT(!ship.move_to_dock(make_port(spot(here, -2), SOUTH)), "The ship landed on itself")
	check_docked(TRUE, "after the ship failed to land on itself")
	TEST_ASSERT(!ship.move_to_dock(make_port(spot(here, 4), SOUTH)), "The ship landed on the shuttle docked to it")
	check_docked(TRUE, "after the ship failed to land on it")
	TEST_ASSERT(ship.move_to_dock(make_port(spot(here, -4), SOUTH)), "The ship didn't move beside where it was")
	check_docked(FALSE, "after it would have landed on where the ship was")

// Docking alongside another shuttle takes open space, clear of the vLevel's edges and of where others are about to dock
/datum/unit_test/shuttle_move_plan/docking_alongside/start()
	var/turf/landing = spot(there)
	check_docking(landing, null, FALSE, FALSE, "in open space")
	check_docking(locate(there.x_min + TRANSITIONEDGE + 2, landing.y, landing.z), null, FALSE, FALSE, "just clear of the vLevel's edge")
	check_docking(locate(there.x_min + TRANSITIONEDGE + 1, landing.y, landing.z), null, TRUE, FALSE, "too close to the vLevel's edge")
	check_docking(landing, list(spot(there, 0, -1)), TRUE, FALSE, "where another shuttle is about to dock")
	check_docking(landing, list(spot(there, 4, 0)), FALSE, TRUE, "where another shuttle is about to dock beside the ship")

	var/turf/floor = spot(there, 4, 0)
	floor.ChangeTurf(/turf/simulated/floor/plating)
	check_docking(landing, null, FALSE, TRUE, "with a floor where the docked shuttle lands")
	floor.ChangeTurf(/turf/space)
	floor = spot(there, 0, -1)
	floor.ChangeTurf(/turf/simulated/floor/plating)
	check_docking(landing, null, TRUE, FALSE, "with a floor where the ship lands")
	// Once the dock is agreed on, the ship's own landing isn't checked again
	check_docking(landing, null, FALSE, FALSE, "with a floor where the ship lands at a dock it reserved", reserved = TRUE)
	floor.ChangeTurf(/turf/space)

/datum/unit_test/shuttle_move_plan/docking_alongside/proc/check_docking(turf/landing, list/reserved_turfs, ship_blocked, docked_blocked, situation, reserved = FALSE)
	var/list/blocked = list()
	for(var/turf/T in reserved_turfs)
		blocked[T] = TRUE
	var/datum/shuttle_move_plan/docking/plan = new(ship, list(), blocked)
	plan.reserved = reserved
	plan.map(get_turf(ship.linked_port), landing, 0)
	if(!plan.problem != !ship_blocked)
		TEST_FAIL("The ship [ship_blocked ? "can" : "can't"] dock [situation]: [plan.problem || "no problem"]")
	if(!plan.left_behind[docked] != !docked_blocked)
		TEST_FAIL("The docked shuttle [docked_blocked ? "can" : "can't"] come along [situation]: [plan.left_behind[docked] || "no problem"]")
