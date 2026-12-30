// A shuttle and the shuttles docked to it are planned, checked and moved as one. See code/datums/shuttle_move.dm.
// These tests make a ship with a shuttle docked aboard in vLevels of their own, so they run on every map.

/datum/unit_test/shuttle_move_plan
	abstract_type = /datum/unit_test/shuttle_move_plan
	uses_test_area = FALSE
	var/datum/virtual_z/here // Where the ship starts
	var/datum/virtual_z/there
	var/datum/virtual_z/hyperspace
	var/ship_type = /datum/shuttle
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
	ship = make_shuttle("unit test ship", block(locate(T.x - 1, T.y - 2, T.z), locate(T.x + 1, T.y, T.z)), T, NORTH, ship_type)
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

/datum/unit_test/shuttle_move_plan/proc/make_shuttle(name, list/hull, turf/port_turf, port_dir, shuttle_type = /datum/shuttle)
	var/datum/shuttle/S = allocate(shuttle_type)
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

// What becomes of the docked shuttle is up to the ship's docking_link_policy(), asked on each leg of a flight. See code/datums/docking.dm.
/datum/shuttle/unit_test_links
	var/policy // The default if null
	var/list/policy_by_port = list() // For flights that end at a port in it, instead of policy

/datum/shuttle/unit_test_links/docking_link_policy(datum/shuttle/S, obj/docking_port/D)
	return (D && policy_by_port[D]) || policy || ..()

/datum/unit_test/shuttle_move_plan/links
	abstract_type = /datum/unit_test/shuttle_move_plan/links
	ship_type = /datum/shuttle/unit_test_links
	var/datum/shuttle/unit_test_links/linked_ship // The ship, typed

/datum/unit_test/shuttle_move_plan/links/New()
	..()
	linked_ship = ship
	ship.transit_port = make_port(spot(hyperspace), SOUTH)

// Sends the ship into hyperspace on a flight to D
/datum/unit_test/shuttle_move_plan/links/proc/leave_for(obj/docking_port/destination/D)
	ship.destination_port = D
	if(!ship.move_to_dock(ship.transit_port))
		TEST_FAIL("The ship didn't move into hyperspace")

/datum/unit_test/shuttle_move_plan/links/proc/give_parking_spot()
	docked.parking_port = make_port(spot(there, -10, 10), EAST)

// Fails unless the docked shuttle was let go in hyperspace and dropped out at its own parking spot
/datum/unit_test/shuttle_move_plan/links/proc/check_parked(situation)
	if(docked.current_port != docked.parking_port || get_turf(docked.linked_port) != docked.parking_port.get_docking_turf())
		TEST_FAIL("The docked shuttle isn't at its parking spot [situation]")
	if(bay.docked_with)
		TEST_FAIL("The bay is still taken [situation]")

// Docks the shuttle alongside the ship through a request, where the bay was. That's the bay from now on.
/datum/unit_test/shuttle_move_plan/links/proc/dock_alongside()
	RETURN_TYPE(/datum/shuttle_dock_request)
	ship.docking_ports_aboard -= bay
	docked.linked_port.undock()
	var/datum/shuttle_dock_request/R = link_alongside(docked, ship, get_turf(bay))
	bay = R.dest
	return R

// Docks S alongside host through a request. S is east of host already, its docking port next to T on host's hull.
/datum/unit_test/shuttle_move_plan/links/proc/link_alongside(datum/shuttle/S, datum/shuttle/host, turf/T)
	RETURN_TYPE(/datum/shuttle_dock_request)
	var/datum/shuttle_dock_request/R = new(S, host)
	R.dest = allocate(/obj/docking_port/destination/dock_request, T)
	R.dest.dir = EAST
	R.state = SDR_STATE_DOCKED
	S.temporary_destinations += R.dest
	S.linked_port.dock(R.dest)
	S.current_port = R.dest
	S.active_dock = R
	host.visiting_requests += R
	return R

// Let go before the ship leaves, though there's room for it where the flight ends
/datum/unit_test/shuttle_move_plan/links/release/start()
	give_parking_spot()
	linked_ship.policy = DOCK_LINK_RELEASE
	leave_for(make_port(spot(there), SOUTH))
	check_docked(FALSE, "after the ship left without it")

// Taken through hyperspace, then let go before the ship lands. It needs no room there, and drops out where the ship is on the overmap.
/datum/unit_test/shuttle_move_plan/links/release_on_arrival/start()
	give_parking_spot()
	shuttles += ship // carrier() looks for it there. Destroy() takes it out again.
	ship.overmap_ship = allocate(/datum/overmap_object/ship, ship)
	docked.overmap_ship = allocate(/datum/overmap_object/ship, docked)
	docked.overmap_ship.set_parking_port(docked.parking_port)
	linked_ship.policy = DOCK_LINK_RELEASE_ON_ARRIVAL
	var/obj/docking_port/destination/D = make_port(spot(there), SOUTH)
	obstruct(D, 4, 0)
	leave_for(D)
	check_docked(TRUE, "in hyperspace")
	TEST_ASSERT(docked.in_hyperspace(), "The docked shuttle doesn't count as in hyperspace along with the ship")
	ship.overmap_ship.x = 7
	ship.overmap_ship.y = 3
	TEST_ASSERT(ship.move_to_dock(D), "The ship didn't arrive")
	check_parked("after the ship arrived")
	var/datum/overmap_object/deep_space = docked.overmap_ship.deep_space
	TEST_ASSERT(deep_space.x == 7 && deep_space.y == 3, "The docked shuttle dropped out of hyperspace at [deep_space.x], [deep_space.y], not where the ship was")

// One without a parking spot gets one when it's let go in hyperspace, or it would be stranded there
/datum/unit_test/shuttle_move_plan/links/no_parking_spot/start()
	var/obj/docking_port/destination/planet = make_port(spot(there), SOUTH)
	linked_ship.policy = DOCK_LINK_CARRY
	linked_ship.policy_by_port[planet] = DOCK_LINK_RELEASE_ON_ARRIVAL
	leave_for(make_port(spot(here, -4), SOUTH))
	check_docked(TRUE, "in hyperspace")
	ship.destination_port = planet
	TEST_ASSERT(ship.move_to_dock(planet), "The ship didn't arrive")
	TEST_ASSERT_NOTNULL(docked.parking_port, "The docked shuttle got no parking spot")
	check_parked("after it was let go without having one")
	var/datum/virtual_z/vz = docked.parking_port.get_virtual_z()
	TEST_ASSERT(vz.level_type == VZ_PARKING && vz.linked_shuttle == docked, "The docked shuttle's parking spot isn't in a parking vLevel of its own")

// The policy goes by where the flight ends now, not by where it was headed when the ship left
/datum/unit_test/shuttle_move_plan/links/new_destination/start()
	give_parking_spot()
	var/obj/docking_port/destination/planet = make_port(spot(there), SOUTH)
	var/obj/docking_port/destination/space = make_port(spot(here, -4), SOUTH)
	linked_ship.policy = DOCK_LINK_CARRY
	linked_ship.policy_by_port[planet] = DOCK_LINK_RELEASE_ON_ARRIVAL
	leave_for(planet)
	check_docked(TRUE, "in hyperspace")
	ship.destination_port = space
	TEST_ASSERT(ship.move_to_dock(space), "The ship didn't arrive at its new destination")
	check_docked(TRUE, "after the ship changed course to somewhere it comes along to")

	leave_for(space)
	ship.destination_port = planet
	TEST_ASSERT(ship.move_to_dock(planet), "The ship didn't arrive at the planet")
	check_parked("after the ship changed course to the planet")

// The ship can't set a course, but the docked shuttle comes along on a move that can't be refused
/datum/unit_test/shuttle_move_plan/links/block/start()
	var/obj/docking_port/destination/D = make_port(spot(there), SOUTH)
	var/obj/machinery/computer/shuttle_control/unit_test/console = allocate(/obj/machinery/computer/shuttle_control/unit_test, spot(here, 10, 10))
	linked_ship.policy_by_port[D] = DOCK_LINK_BLOCK
	TEST_ASSERT(!ship.links_block_travel(home, console), "The docked shuttle keeps the ship from going where it doesn't block")
	TEST_ASSERT(!console.announced.len, "The crew was told of a block when there was none")
	ship.travel_to(D, console)
	TEST_ASSERT(findtext(jointext(console.announced, " "), "while the unit test shuttle is docked"), "The crew wasn't told why it can't set a course. The console said: [jointext(console.announced, " ")]")
	TEST_ASSERT(!ship.destination_port, "The ship set a course while the docked shuttle blocks it")
	TEST_ASSERT(!ship.overmap_can_plot(D, null, console), "The ship could plot a course while the docked shuttle blocks it")

	leave_for(D)
	check_docked(TRUE, "in hyperspace, after a move it couldn't stop")
	TEST_ASSERT(!ship.links_block_travel(D, console), "The docked shuttle strands the ship in hyperspace")

// One docked alongside the ship is let go when it leaves, unless the policy says otherwise
/datum/unit_test/shuttle_move_plan/links/alongside_released/start()
	var/datum/shuttle_dock_request/R = dock_alongside()
	leave_for(make_port(spot(there), SOUTH))
	TEST_ASSERT(R.state == SDR_STATE_ENDED && !docked.active_dock && !ship.visiting_requests.len, "The shuttle docked alongside is still linked to the ship after it left")
	TEST_ASSERT_EQUAL(get_turf(docked.linked_port), spot(here, 2, -1), "The shuttle docked alongside didn't stay where it was")

// Carried, it stays docked, and the port made for it moves and turns with the ship
/datum/unit_test/shuttle_move_plan/links/alongside_carried/start()
	var/datum/shuttle_dock_request/R = dock_alongside()
	linked_ship.policy = DOCK_LINK_CARRY
	var/obj/docking_port/destination/D = make_port(spot(there), WEST)
	leave_for(D)
	check_alongside(R, hyperspace, "in hyperspace")
	TEST_ASSERT(docked.in_hyperspace(), "The shuttle docked alongside doesn't count as in hyperspace along with the ship")
	TEST_ASSERT(ship.move_to_dock(D), "The ship didn't arrive")
	check_alongside(R, there, "after the ship turned and landed")
	TEST_ASSERT_EQUAL(bay.dir, SOUTH, "The port made for the dock didn't turn with the ship")

/datum/unit_test/shuttle_move_plan/links/alongside_carried/proc/check_alongside(datum/shuttle_dock_request/R, datum/virtual_z/vz, situation)
	check_docked(TRUE, situation)
	if(R.state != SDR_STATE_DOCKED || docked.active_dock != R || !(R in ship.visiting_requests))
		TEST_FAIL("The shuttle docked alongside is no longer linked to the ship [situation]")
	if(bay.get_virtual_z() != vz || !ship.has_area(get_area(bay)))
		TEST_FAIL("The port made for the dock isn't on the ship [situation]")

// A round-end jump lets go of everything, whatever the policy
/datum/unit_test/shuttle_move_plan/links/release_all/start()
	linked_ship.policy = DOCK_LINK_BLOCK
	ship.release_docked_shuttles("the ship is making a jump")
	check_docked(FALSE, "after the ship let go of everything")
	docked.linked_port.dock(bay)
	docked.current_port = bay
	var/datum/shuttle_dock_request/R = dock_alongside()
	ship.release_docked_shuttles("the ship is making a jump")
	TEST_ASSERT(R.state == SDR_STATE_ENDED && !ship.docked_shuttles().len, "The ship didn't let go of the shuttle docked alongside")

// The doors at the dock close when the shuttle docked there is let go, though its crew was told at departure that it comes along
/datum/unit_test/shuttle_move_plan/links/closes_doors/start()
	give_parking_spot()
	var/datum/shuttle_dock_request/R = dock_alongside()
	R.pa = allocate(/obj/docking_port/shuttle/dynamic, get_turf(docked.linked_port))
	R.pa.linked_shuttle = docked
	var/obj/machinery/door/unpowered/shuttle/door = allocate(/obj/machinery/door/unpowered/shuttle, spot(here, 3, -1))
	door.setDensity(FALSE)
	linked_ship.policy = DOCK_LINK_RELEASE_ON_ARRIVAL
	var/obj/docking_port/destination/D = make_port(spot(there), SOUTH)
	leave_for(D)
	sleep(2 SECONDS)
	TEST_ASSERT(!door.density, "The door at the dock closed while the docked shuttle came along")
	TEST_ASSERT(ship.move_to_dock(D), "The ship didn't arrive")
	sleep(2 SECONDS)
	TEST_ASSERT(door.density, "The door at the dock is still open after the docked shuttle was let go")

// At departure its crew is told whether it comes along on this flight. One that skips hyperspace has nowhere to take it first.
/datum/unit_test/shuttle_move_plan/links/departure_notice/start()
	dock_alongside()
	var/obj/machinery/computer/shuttle_control/unit_test/console = allocate(/obj/machinery/computer/shuttle_control/unit_test, spot(here, 10, 10))
	docked.control_consoles += console
	linked_ship.policy = DOCK_LINK_RELEASE_ON_ARRIVAL
	ship.use_transit = TRANSIT_ALWAYS
	ship.destination_port = make_port(spot(there), SOUTH)
	check_notice(console, "will take us along", "on a flight through hyperspace")
	ship.transit_delay = 0
	check_notice(console, "will release us", "on a flight that skips hyperspace")
	ship.transit_delay = initial(ship.transit_delay)
	TEST_ASSERT(ship.move_to_dock(ship.transit_port), "The ship didn't move into hyperspace")
	check_notice(console, "will release us", "on a flight that starts in hyperspace, after a failed landing")

/datum/unit_test/shuttle_move_plan/links/departure_notice/proc/check_notice(obj/machinery/computer/shuttle_control/unit_test/console, notice, situation)
	console.announced.Cut()
	ship.docking_departure_scheduled(ship.destination_port)
	var/said = jointext(console.announced, " ")
	if(!findtext(said, notice))
		TEST_FAIL("The docked shuttle's crew should be told that the ship [notice] [situation]. The console said: [said || "nothing"]")

// A shuttle docked to one that stays behind stays docked to it
/datum/unit_test/shuttle_move_plan/links/nested_stays/start()
	var/turf/T = spot(here, 5, -1)
	var/datum/shuttle/nested = make_shuttle("nested unit test shuttle", list(T), T, WEST)
	var/datum/shuttle_dock_request/R = link_alongside(nested, docked, spot(here, 4, -1))
	linked_ship.policy = DOCK_LINK_CARRY
	var/obj/docking_port/destination/D = make_port(spot(there), SOUTH)
	obstruct(D, 4, 0)
	TEST_ASSERT(ship.move_to_dock(D), "The ship didn't move")
	check_docked(FALSE, "after the ship went where it had no room")
	TEST_ASSERT(R.state == SDR_STATE_DOCKED && nested.active_dock == R && get_turf(nested.linked_port) == T, "The shuttle docked to it was let go, though neither of them moved")

// In hyperspace, a shuttle docked alongside is on the chart where the ship is
/datum/unit_test/shuttle_move_plan/links/charted/start()
	dock_alongside()
	linked_ship.policy = DOCK_LINK_CARRY
	leave_for(make_port(spot(there), SOUTH))
	var/datum/overmap/OM = allocate(/datum/overmap)
	ship.overmap_ship = allocate(/datum/overmap_object/ship, ship)
	OM.add_object(ship.overmap_ship)
	// The tests share this vLevel, so it's only the ship's own for a moment
	var/old_type = hyperspace.level_type
	hyperspace.level_type = VZ_TRANSIT
	hyperspace.linked_shuttle = ship
	var/datum/overmap_object/docked_at = OM.object_for_port(bay)
	var/datum/overmap_object/ship_at = OM.object_for_port(ship.transit_port)
	hyperspace.level_type = old_type
	hyperspace.linked_shuttle = null
	TEST_ASSERT_EQUAL(docked_at, ship.overmap_ship, "The port of the shuttle docked alongside isn't charted where the ship is")
	TEST_ASSERT_NULL(ship_at, "The ship's own hyperspace port is on the chart")
