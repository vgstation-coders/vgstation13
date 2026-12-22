// Shuttles loaded from their own DMM by /datum/map_element/shuttle. See code/modules/randomMaps/shuttle_loader.dm.

// Fixture: the vox skipjack, so the loader gets a real shuttle to load even on maps that list no shuttle elements.
// Maps that already have the skipjack mapped in skip it.
/datum/map_element/shuttle/unit_test_vox
	name = "unit test vox skipjack"
	file_path = "maps/misc/voxshuttle.dmm"
	shuttle_datum_path = /datum/shuttle/vox

/datum/unit_test/shuttles
	abstract_type = /datum/unit_test/shuttles
	uses_test_area = FALSE // They load and fly the map's real shuttles, and the Odyssey has no test area

// Every shuttle element: the ones in map.load_shuttles must have loaded at init, and every other one must load mid-round.
// Each must end up docked in a parking vLevel of its own, survive a round trip through transit, and refuse to load twice.
/datum/unit_test/shuttles/load_all/start()
	var/list/checked_types = list()

	for(var/entry in map.load_shuttles)
		var/datum/map_element/shuttle/loaded
		for(var/datum/map_element/shuttle/ME in loaded_shuttle_elements)
			if(ME == entry || ME.type == entry)
				loaded = ME
				break
		if(!loaded)
			TEST_FAIL("[entry] is in map.load_shuttles but didn't load")
			continue
		checked_types |= loaded.type
		check_loaded_shuttle(loaded)

	for(var/element_type in subtypesof(/datum/map_element/shuttle))
		if(element_type in checked_types)
			continue
		var/datum/map_element/shuttle/element_path = element_type
		if(!initial(element_path.file_path))
			continue // Abstract parent
		var/shuttle_path = initial(element_path.shuttle_datum_path)
		if(!shuttle_path)
			TEST_FAIL("[element_type] has a file_path but no shuttle_datum_path")
			continue
		var/datum/shuttle/S = find_shuttle_datum(shuttle_path)
		if(!S)
			TEST_FAIL("[element_type]: no /datum/shuttle of type [shuttle_path] exists")
			continue
		if(shuttle_on_map(S))
			// A shuttle type can only exist once. This map already has it, or another element loaded it.
			world.log << "[type]: skipped [element_type], [S.name] is already on this map"
			continue

		var/datum/map_element/shuttle/ME = new element_type
		var/datum/shuttle/loaded_shuttle = load_shuttle(ME)
		if(loaded_shuttle != S)
			TEST_FAIL("[element_type]: load_shuttle() returned [loaded_shuttle ? loaded_shuttle.type : "null"] instead of [shuttle_path]")
			continue
		checked_types |= element_type
		check_loaded_shuttle(ME)

/datum/unit_test/shuttles/load_all/proc/shuttle_on_map(datum/shuttle/S)
	S.resolve_linked_areas()
	for(var/area/A in S.linked_areas)
		if(A.contents.len)
			return TRUE
	return FALSE

/datum/unit_test/shuttles/load_all/proc/count_turfs(datum/shuttle/S)
	var/count = 0
	for(var/turf/T in S.shuttle_contents())
		count++
	return count

/datum/unit_test/shuttles/load_all/proc/check_loaded_shuttle(datum/map_element/shuttle/ME)
	var/label = "[ME.type]"
	var/datum/shuttle/S = ME.shuttle
	if(!S)
		TEST_FAIL("[label]: has no shuttle datum")
		return
	if(S != find_shuttle_datum(ME.shuttle_datum_path))
		TEST_FAIL("[label]: loaded [S.type], not [ME.shuttle_datum_path]")
	if(!(S in shuttles))
		TEST_FAIL("[label]: [S.name] isn't in the shuttles list")

	// A parking vLevel of its own
	var/datum/virtual_z/vz = ME.parking_vz
	if(!vz)
		TEST_FAIL("[label]: has no parking vLevel")
		return
	if(map.getVLevel(vz.id) != vz)
		TEST_FAIL("[label]: parking vLevel id [vz.id] resolves to a different vLevel")
	if(vz.linked_shuttle != S)
		TEST_FAIL("[label]: parking vLevel isn't linked to [S.name]")
	for(var/datum/virtual_z/other in map.getAllVLevels())
		if(other == vz)
			continue
		if(other.id == vz.id)
			TEST_FAIL("[label]: parking vLevel shares id [vz.id] with [other.name]")
		if(other.parent_z == vz.parent_z && vz.x_min <= other.x_max && other.x_min <= vz.x_max && vz.y_min <= other.y_max && other.y_min <= vz.y_max)
			TEST_FAIL("[label]: parking vLevel overlaps [other.name]")

	// Docked at its start port if it has one, otherwise at a parking port it can fly back to
	if(!S.linked_port)
		TEST_FAIL("[label]: [S.name] has no docking port")
		return
	if(!ME.parking_port)
		TEST_FAIL("[label]: [S.name] has no parking port")
		return
	if(ME.start_port_type)
		if(!ME.start_port || S.current_port != ME.start_port)
			TEST_FAIL("[label]: [S.name] isn't docked at its start port ([ME.start_port_type])")
			return
		if(!(ME.start_port in S.docking_ports))
			TEST_FAIL("[label]: the start port isn't one of [S.name]'s destinations")
		if(!S.move_to_dock(ME.parking_port, ignore_innacuracy = TRUE) || S.current_port != ME.parking_port)
			TEST_FAIL("[label]: [S.name] couldn't move from its start port to its parking port")
			return
	else if(S.current_port != ME.parking_port)
		TEST_FAIL("[label]: [S.name] isn't docked at its parking port")
		return
	if(!(ME.parking_port in S.docking_ports))
		TEST_FAIL("[label]: the parking port isn't one of [S.name]'s destinations")
	if(ME.parking_port.get_virtual_z() != vz)
		TEST_FAIL("[label]: the parking port isn't in the parking vLevel")

	// Parked there, the whole hull is inside it, far enough from the edges that crew stepping outside don't drift away
	var/turf_count = 0
	var/min_edge = world.maxx
	for(var/turf/T in S.shuttle_contents())
		turf_count++
		if(T.z != vz.z())
			min_edge = -1
			continue
		min_edge = min(min_edge, T.x - vz.x_min, vz.x_max - T.x, T.y - vz.y_min, vz.y_max - T.y)
	if(!turf_count)
		TEST_FAIL("[label]: [S.name] has no turfs")
		return
	if(min_edge < 0)
		TEST_FAIL("[label]: [S.name] has turfs outside its parking vLevel")
	else if(min_edge <= TRANSITIONEDGE)
		TEST_FAIL("[label]: [S.name] is [min_edge] tiles from its parking vLevel's edge, within TRANSITIONEDGE ([TRANSITIONEDGE])")

	// A round trip through transit keeps the whole ship
	if(S.use_transit != NO_TRANSIT)
		if(!S.transit_port)
			TEST_FAIL("[label]: [S.name] has no transit port")
		else if(S.transit_port.get_virtual_z() == vz)
			TEST_FAIL("[label]: [S.name]'s transit port is in its parking vLevel")
		else if(!S.move_to_dock(S.transit_port, ignore_innacuracy = TRUE) || S.current_port != S.transit_port)
			TEST_FAIL("[label]: [S.name] couldn't move into transit")
		else if(!S.move_to_dock(ME.parking_port, ignore_innacuracy = TRUE) || S.current_port != ME.parking_port)
			TEST_FAIL("[label]: [S.name] couldn't move from transit back to its parking port")
		else
			var/turf_count_after = count_turfs(S)
			if(turf_count_after != turf_count)
				TEST_FAIL("[label]: [S.name] had [turf_count] turfs before the round trip and [turf_count_after] after")

	// A second copy is refused without allocating a vLevel
	var/vlevel_count = map.vLevels.len
	if(load_shuttle(ME.type))
		TEST_FAIL("[label]: loaded a second [S.name]")
	if(map.vLevels.len != vlevel_count)
		TEST_FAIL("[label]: a refused load left a vLevel behind")

	// Back where it started, for the tests that run after this one
	if(ME.start_port && (!S.move_to_dock(ME.start_port, ignore_innacuracy = TRUE) || S.current_port != ME.start_port))
		TEST_FAIL("[label]: [S.name] couldn't move back to its start port")

// When the ship (map.ship_shuttle, e.g. the Odyssey) departs, no shuttle may disappear: every shuttle that
// was docked to it must keep its machinery, structures and passengers, wherever the ship flies to.
// Each departure goes the way a real flight does: parking -> transit -> destination, then the transit
// level is cleaned up.
/datum/unit_test/shuttle_departure

/datum/unit_test/shuttle_departure/start()
	var/datum/shuttle/ship = map.ship_shuttle
	if(!ship || !ship.transit_port)
		return // This map has no ship that flies through transit

	// The ship's deep space parking spot, where other shuttles can dock with it
	var/obj/docking_port/destination/parking
	for(var/obj/docking_port/destination/D in ship.docking_ports)
		var/datum/virtual_z/vz = D.get_virtual_z()
		if(vz && vz.level_type == VZ_PARKING && vz.linked_shuttle == ship)
			parking = D
			break
	if(!parking)
		return

	// Remember where every shuttle started so we can put them back afterwards
	var/list/start_ports = list()
	for(var/datum/shuttle/S in shuttles)
		if(S.current_port)
			start_ports[S] = S.current_port

	var/list/destinations = list()
	for(var/obj/docking_port/destination/D in ship.docking_ports)
		if(D == parking || D == ship.transit_port)
			continue
		if(D.docked_with && D.docked_with != ship.linked_port) // The port the ship starts on is fair game
			continue
		destinations += D

	for(var/obj/docking_port/destination/D in destinations)
		if(!park_and_dock_everything(ship, parking))
			break
		var/list/before = snapshot_shuttles()
		var/list/docked = docked_shuttles(ship)
		var/list/passengers = board_passengers(ship)

		// Depart as pre_flight() and complete_flight() do, then clean up the transit level the way
		// move_to_dock() does 10 seconds after leaving it. Calling it directly saves sleeping in the test.
		var/datum/virtual_z/transit_vz = ship.transit_port.get_virtual_z()
		ship.destination_port = D // Set during a real flight: shuttles that can't come along to D are let go before we leave
		ship.moving = 1
		ship.move_to_dock(ship.transit_port)
		ship.move_to_dock(D)
		ship.destination_port = null
		ship.moving = 0
		ship.cleaup_transit_level(transit_vz)

		check_shuttles(before, "the [ship.name] flew to [D.areaname]")
		check_docked(docked, "the [ship.name] flew to [D.areaname]")
		for(var/mob/living/carbon/human/H in passengers)
			var/datum/shuttle/S = passengers[H]
			if(QDELETED(H) || H.isDead() || !S.has_area(get_area(H)))
				TEST_FAIL("A passenger of [S.name] [QDELETED(H) ? "was deleted" : (H.isDead() ? "died" : "was left behind")] when the [ship.name] flew to [D.areaname]")
			if(!QDELETED(H))
				qdel(H)

	// Put everything back where it was
	for(var/datum/shuttle/S in start_ports)
		var/obj/docking_port/destination/D = start_ports[S]
		if(S.current_port != D && !D.docked_with)
			S.move_to_dock(D)

// Moves the ship to its parking spot and docks every other shuttle that has a docking port on it.
/datum/unit_test/shuttle_departure/proc/park_and_dock_everything(datum/shuttle/ship, obj/docking_port/destination/parking)
	if(ship.current_port != parking && !ship.move_to_dock(parking))
		TEST_FAIL("Couldn't move the [ship.name] to [parking.areaname] to set up the test")
		return FALSE
	for(var/datum/shuttle/S in shuttles)
		if(S == ship || !S.linked_port || !S.linked_area)
			continue
		for(var/obj/docking_port/destination/D in S.docking_ports)
			if(D.docked_with || !ship.has_area(get_area(D)))
				continue
			// A shuttle let go here before the last departure is still in place: move_to_dock() docks it where it is
			if(S.current_port != D && !S.move_to_dock(D))
				TEST_FAIL("Couldn't dock [S.name] to the [ship.name] at [D.areaname] to set up the test")
			break
	return TRUE

// Every shuttle docked to the ship, associated with the dock it's at.
/datum/unit_test/shuttle_departure/proc/docked_shuttles(datum/shuttle/ship)
	var/list/docked = list()
	for(var/datum/shuttle/S in shuttles)
		if(S != ship && S.current_port && ship.has_area(get_area(S.current_port)))
			docked[S] = S.current_port
	return docked

// Each shuttle that was docked to the ship must have come along to its dock, be properly docked elsewhere (e.g. sent
// home before the ship left), or have been let go before the ship left because it couldn't come along. Keeping its
// contents isn't enough: a shuttle that failed to follow keeps them too, stranded in the ship's transit level.
/datum/unit_test/shuttle_departure/proc/check_docked(list/docked, reason)
	for(var/datum/shuttle/S in docked)
		var/obj/docking_port/destination/dock = docked[S]
		var/obj/docking_port/destination/P = S.current_port
		if(!P)
			var/datum/virtual_z/vz = S.linked_port.get_virtual_z()
			if(vz && vz.level_type == VZ_TRANSIT)
				TEST_FAIL("[S.name] was stranded in [vz.name] when [reason]")
			continue
		if(P.docked_with != S.linked_port || get_turf(S.linked_port) != P.get_docking_turf())
			TEST_FAIL("[S.name] was left behind instead of staying docked at [dock.areaname] when [reason]")

// Puts a human in every shuttle docked to the ship. Returns them, associated with their shuttle.
/datum/unit_test/shuttle_departure/proc/board_passengers(datum/shuttle/ship)
	var/list/passengers = list()
	for(var/datum/shuttle/S in shuttles)
		if(S == ship || !S.current_port || !ship.has_area(get_area(S.current_port)))
			continue
		for(var/turf/simulated/floor/F in S.shuttle_contents())
			if(F.density || F.has_dense_content())
				continue
			var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, F, "Human")
			passengers[H] = S
			break
	return passengers

// Counts the machinery and structures aboard every shuttle
/datum/unit_test/shuttle_departure/proc/snapshot_shuttles()
	var/list/counts = list()
	for(var/datum/shuttle/S in shuttles)
		if(!S.linked_area)
			continue
		var/count = 0
		for(var/obj/O in S.shuttle_contents())
			if(istype(O, /obj/machinery) || istype(O, /obj/structure))
				count++
		counts[S] = count
	return counts

/datum/unit_test/shuttle_departure/proc/check_shuttles(list/before, reason)
	var/list/after = snapshot_shuttles()
	for(var/datum/shuttle/S in before)
		if(after[S] < before[S])
			TEST_FAIL("[S.name] lost [before[S] - after[S]] of its [before[S]] machines and structures when [reason]")

// Only the Odyssey and Theseus ignore EMPs and kicks to their consoles (#39588). Every other shuttle can still be sent off
// by one, the emergency shuttle included.
/datum/unit_test/shuttle_console_glitches
	uses_test_area = FALSE

/datum/unit_test/shuttle_console_glitches/start()
	TEST_ASSERT(shuttles.len, "Found no shuttle to check")
	for(var/datum/shuttle/S in shuttles)
		var/ship = S == map.ship_shuttle // Only the Odyssey's shuttle, which Theseus shares, sets it
		if(S.console_glitch_flights == ship)
			TEST_FAIL("[S.name] ([S.type]) [ship ? "can" : "can't"] be sent off by an EMP or a kick to its console")

// No shuttle may get stuck because of a landing zone conflict. For every shuttle A that can fly to planets:
// A plots a course to a planet, then another shuttle B lands right where A planned to land.
// When A arrives it must still land on the planet instead of being stranded in transit.
/datum/unit_test/shuttle_landing_conflict
	var/list/start_ports = list()

/datum/unit_test/shuttle_landing_conflict/start()
	var/list/landers = find_landers()
	if(!landers.len)
		// Most maps have none (test_tiny's only transit shuttle, the escape shuttle, crushes whatever is in its way),
		// so bring in the vox skipjack fixture from the top of this file. load_all above has usually loaded it already.
		load_shuttle(/datum/map_element/shuttle/unit_test_vox)
		landers = find_landers()
	if(!landers.len)
		TEST_FAIL("Found no shuttle that flies through transit and can be blocked from landing")
		return

	// Any other shuttle can block, it only has to be put down on the planet. Each lander gets one blocker
	// (another lander if there is one), which keeps this to one test planet per lander.
	var/list/blockers = list()
	for(var/datum/shuttle/S in shuttles)
		if(S.linked_port && S.linked_area && S.current_port)
			blockers += S
	for(var/datum/shuttle/S in blockers)
		start_ports[S] = S.current_port

	for(var/datum/shuttle/A in landers)
		var/datum/shuttle/B
		for(var/datum/shuttle/S in landers + blockers)
			if(S != A)
				B = S
				break
		if(!B)
			TEST_FAIL("Found no second shuttle to block [A.name]'s landing zone with")
			continue
		check_pair(A, B)

	// Put everything back where it was
	for(var/datum/shuttle/S in start_ports)
		var/obj/docking_port/destination/D = start_ports[S]
		if(S.current_port != D && !D.docked_with)
			S.move_to_dock(D)

// Shuttles that fly through transit, i.e. the ones that land on planets. Shuttles with destroy_everything are left
// out: they crush whatever is in their way (the other shuttle included), so their landing can't be blocked.
/datum/unit_test/shuttle_landing_conflict/proc/find_landers()
	var/list/landers = list()
	for(var/datum/shuttle/S in shuttles)
		if(S.transit_port && S.linked_port && S.linked_area && S.current_port && !S.destroy_everything)
			landers += S
	return landers

/datum/unit_test/shuttle_landing_conflict/proc/check_pair(datum/shuttle/A, datum/shuttle/B)
	var/list/size_a = A.get_size()
	var/list/size_b = B.get_size()
	var/datum/virtual_z/planet_vz = make_flat_planet(max(size_a[1], size_a[2]), max(size_b[1], size_b[2]))

	// A plots a course to the planet, as the shuttle console does
	var/obj/docking_port/destination/planet_surface/a_port = planet_vz.get_shuttle_landing_zone(A, size_a)
	if(!a_port)
		TEST_FAIL("[A.name] couldn't find a landing zone on an empty planet")
		return
	a_port.link_to_shuttle(A)

	// A heads into transit
	if(A.current_port != A.transit_port)
		A.move_to_dock(A.transit_port)
	A.destination_port = a_port
	A.moving = 1

	// B lands exactly where A planned to land
	var/obj/docking_port/destination/b_port = new(get_turf(a_port))
	b_port.dir = a_port.dir
	if(!B.move_to_dock(b_port))
		TEST_FAIL("Couldn't land [B.name] in [A.name]'s landing zone to set up the test")
		A.destination_port = null
		A.moving = 0
		return

	// A arrives
	A.complete_flight()

	if(A.moving || A.destination_port)
		TEST_FAIL("[A.name] is still flying after arriving at a planet where [B.name] blocked its landing zone")
	if(A.current_port == A.transit_port)
		TEST_FAIL("[A.name] got stuck in transit because [B.name] landed in its landing zone")
	else if(A.current_port?.get_virtual_z() != planet_vz)
		TEST_FAIL("[A.name] didn't land on the planet after [B.name] landed in its landing zone")

	// Leave the planet so the next pair starts clean. Not every blocker has a transit port, so send it back home.
	B.move_to_dock(start_ports[B])
	if(A.current_port != A.transit_port)
		A.move_to_dock(A.transit_port)
	qdel(b_port)

// Makes a flat, empty planet with room for both shuttles to land side by side. It's surrounded by a ring of
// space as wide as the blocker is long, so the blocker stays inside this level whichever way it faces.
/datum/unit_test/shuttle_landing_conflict/proc/make_flat_planet(span_a, span_b)
	var/ring = span_b + 2
	var/surface = 2 * (span_a + span_b) + 2 * LANDING_ZONE_EDGE_BUFFER + 10
	var/size = surface + 2 * ring
	var/datum/virtual_z/vz = map.addVLevel(size)
	var/datum/planet_type/P = new
	P.default_baseturf = /turf/unsimulated/floor/planetary/concrete
	P.v = vz
	vz.planet = P
	vz.name = P.planet_name
	vz.level_type = VZ_PLANET
	var/area/planet/A = new
	A.planet = P
	A.v = vz
	for(var/turf/T in vz.get_turfs())
		var/rel_x = T.x - vz.x_min
		var/rel_y = T.y - vz.y_min
		if(rel_x < ring || rel_y < ring || rel_x >= size - ring || rel_y >= size - ring)
			continue
		T.ChangeTurf(/turf/unsimulated/floor/planetary/concrete)
		var/turf/new_turf = locate(T.x, T.y, T.z)
		A.contents += new_turf
		CHECK_TICK
	return vz

// Only the Odyssey compiles its shuttles.
#ifdef MAP_OVERRIDE
#if MAP_OVERRIDE == 19
// An EMP to one of the Odyssey's consoles mustn't fly it off (#39588), wherever the console was set to go.
// The same EMPs do fly it once the guard is off, so the ship was free to go.
/datum/unit_test/odyssey_console_glitch
	uses_test_area = FALSE

/datum/unit_test/odyssey_console_glitch/start()
	var/datum/shuttle/odyssey/S = odyssey_shuttle
	TEST_ASSERT(S && S.linked_port && S.current_port && !S.destination_port && !S.lockdown, "The ship isn't docked and free to fly")
	var/obj/machinery/computer/shuttle_control/console
	for(var/obj/machinery/computer/shuttle_control/C in S.control_consoles)
		if(C.is_operational())
			console = C
			break
	TEST_ASSERT_NOTNULL(console, "Found no working console linked to the ship")
	var/obj/docking_port/destination/D
	for(var/obj/docking_port/destination/dest in S.docking_ports)
		if(dest != S.current_port && !dest.docked_with && !dest.require_admin_permission)
			D = dest
			break
	TEST_ASSERT_NOTNULL(D, "The ship has nowhere to fly to")

	var/obj/docking_port/destination/start_port = S.current_port
	var/old_delay = S.pre_flight_delay
	var/old_cooldown = S.cooldown
	var/old_last_moved = S.last_moved
	S.pre_flight_delay = 1 MINUTES // A flight that starts is called off long before it leaves
	S.cooldown = 0
	S.last_moved = 0

	for(var/i in 1 to 20)
		console.selected_port = D
		console.emp_act(1)
		if(S.destination_port)
			TEST_FAIL("An EMP to [console] sent [S.name] off to [S.destination_port.areaname]")
			S.cancel_flight()
			break

	S.console_glitch_flights = TRUE
	for(var/i in 1 to 20)
		console.selected_port = D
		console.emp_act(1)
		if(S.destination_port)
			break
	S.console_glitch_flights = FALSE
	if(S.destination_port)
		S.cancel_flight()
	else
		TEST_FAIL("20 EMPs to [console] didn't send [S.name] off even with the guard off, so it can't tell whether the guard works")

	// Put everything back
	console.selected_port = null
	S.pre_flight_delay = old_delay
	S.cooldown = old_cooldown
	S.last_moved = old_last_moved
	if(S.current_port != start_port && !start_port.docked_with)
		S.move_to_dock(start_port)

// On the Odyssey, the Recall Jump starts by itself once nobody aboard has been able to call it for a while, e.g. because
// the bridge communications console lost its power to the blast that wrecked the engine. See check_comms_outage().
/datum/unit_test/odyssey_comms_outage_jump
	uses_test_area = FALSE

/datum/unit_test/odyssey_comms_outage_jump/start()
	var/datum/emergency_shuttle/odyssey/E = emergency_shuttle
	TEST_ASSERT(istype(E), "The emergency shuttle controller is [emergency_shuttle ? emergency_shuttle.type : "missing"], not the Odyssey's")
	TEST_ASSERT(!E.online && !E.departed && !E.shutdown, "The Recall Jump is already under way or disabled, can't check it starts")
	// Only the consoles aboard lose power. Central Command's and any at the home port keep working, as they do in a round.
	var/list/consoles = list()
	var/working_elsewhere = 0
	for(var/obj/machinery/computer/communications/C in machines)
		if(!isturf(C.loc) || (C.stat & (BROKEN|NOPOWER|FORCEDISABLE)))
			continue
		if(odyssey_shuttle.has_area(get_area(C)))
			consoles += C
		else
			working_elsewhere++
	TEST_ASSERT(consoles.len, "Found no working communications console aboard")
	if(!E.jump_caller_available())
		TEST_FAIL("A working communications console doesn't count as a way to call the Recall Jump")

	for(var/obj/machinery/computer/communications/C in consoles)
		C.stat |= NOPOWER
	var/obj/machinery/computer/communications/first = consoles[1]

	if(E.jump_caller_available())
		TEST_FAIL("With every console aboard unpowered, the Recall Jump can still be called ([working_elsewhere] working console\s off the ship)")
	E.comms_down_since = 0
	E.check_comms_outage()
	if(!E.comms_down_since)
		TEST_FAIL("No working communications console wasn't noticed")
	if(E.online)
		TEST_FAIL("The Recall Jump started as soon as the consoles lost power")

	E.comms_down_since = world.time - E.comms_outage_delay + 1
	E.check_comms_outage()
	if(E.online)
		TEST_FAIL("The Recall Jump started before the consoles had been down for [E.comms_outage_delay / 10] seconds")

	first.stat &= ~NOPOWER
	E.check_comms_outage()
	if(E.comms_down_since)
		TEST_FAIL("Powering a console back didn't end the outage")
	first.stat |= NOPOWER

	E.check_comms_outage()
	E.comms_down_since = world.time - E.comms_outage_delay

	// It's called like any crew call, so what refuses one refuses it too
	var/old_gamestart = ticker.gamestart_time
	ticker.gamestart_time = world.time / 10
	E.check_comms_outage()
	if(E.online)
		TEST_FAIL("The Recall Jump started during the start-of-round grace period")
	// Pretend the round started a second more than the grace period ago: when this test runs in the round's first tick,
	// a start exactly SHUTTLEGRACEPERIOD ago can still count as inside the grace period once rounding is involved.
	ticker.gamestart_time = world.time / 10 - SHUTTLEGRACEPERIOD - 1
	var/old_linked = map.linked_to_centcomm
	map.linked_to_centcomm = 0
	E.check_comms_outage()
	if(E.online)
		TEST_FAIL("The Recall Jump started with no link to Central Command")
	map.linked_to_centcomm = old_linked

	E.check_comms_outage()
	if(!E.online || E.direction != EMERGENCY_SHUTTLE_GOING_TO_STATION)
		TEST_FAIL("The Recall Jump didn't start after the consoles had been down for [E.comms_outage_delay / 10] seconds")
	ticker.gamestart_time = old_gamestart

	// Put everything back
	for(var/obj/machinery/computer/communications/C in consoles)
		C.stat &= ~NOPOWER
	E.online = 0
	E.direction = EMERGENCY_SHUTTLE_STANDBY
	E.endtime = null
	E.comms_down_since = 0
	odyssey_shuttle.bluespace_jump_state = 0 // JUMP_NONE
	for(var/area/hallway/A in areas)
		A.readyreset()
#endif
#endif

// find_landing_location() always lands the shuttle inside the edge buffer, in areas it may crush, on the spot with the most of it
// safe to land on (any mix of open ground and rock), then the least rock. Each planet here is concrete all over, edge buffer
// included, with everything else only inside the search window, so a search that strays into the buffer or misjudges a
// footprint finds a spot the test doesn't expect.
/datum/unit_test/shuttle_landing_spot
	var/datum/shuttle/shuttle // Any shuttle with a port: the search only reads its port's offset and direction
	var/list/made_areas = list() // Areas made for the test besides the planets', each with the planet area its turfs go back to

// Gives the turfs of the areas the test made back to their planet and deletes those areas, so none is left in the world
/datum/unit_test/shuttle_landing_spot/Destroy()
	for(var/area/made in made_areas)
		var/area/planet_area = made_areas[made]
		for(var/turf/T in made)
			planet_area.contents += T
		del(made) // qdel() can't handle areas
	made_areas = null
	..()

// Skips the real New(), which searches for a spot and deletes itself when there's none
/datum/landing_zone/unit_test/New(datum/virtual_z/test_vz)
	vz = test_vz

#define LZ_TEST_WINDOW 14 // The search window: the planet minus its edge buffer
#define LZ_TEST_WIDE 5 // The test shuttle's footprint. Not square, so swapping x and y shows.
#define LZ_TEST_HIGH 3
#define LZ_TEST_OPEN "open" // Concrete
#define LZ_TEST_WALL "wall"
#define LZ_TEST_GRASS "grass" // Open ground of another type than concrete
#define LZ_TEST_ROCK "rock" // Rock that can be mined
#define LZ_TEST_ICE "ice" // The rock walls of snow planets, which can't
#define LZ_TEST_SEA "sea" // Open sea
#define LZ_TEST_LAVA "lava"
#define LZ_TEST_OFFWORLD "offworld" // Concrete outside the planet's area
#define LZ_TEST_SHUTTLE "shuttle" // Concrete in a shuttle's area, which shuttles can't crush
#define LZ_TEST_CAMP "camp" // Concrete inside a planet residents' camp
#define LZ_TEST_CAMP_GROUNDS "camp grounds" // Concrete on its open grounds

/datum/unit_test/shuttle_landing_spot/start()
	for(var/datum/shuttle/S in shuttles)
		if(S.linked_port)
			shuttle = S
			break
	if(!shuttle)
		TEST_FAIL("Found no shuttle with a docking port to search for")
		return
	check_single_spot()
	check_least_rock()
	check_rock_over_walls()
	check_nowhere_safe()
	check_uncrushable()
	check_camp()
	check_still_valid()

// Only one spot is safe to land on: concrete with a row of grass on top, so mixed ground has to count. Open sea is on its
// left, walls on its right, lava right above it and concrete outside the planet's area right below it, so a footprint
// judged one turf off in any direction takes in one of them.
/datum/unit_test/shuttle_landing_spot/proc/check_single_spot()
	var/spot_x = 6 // The spot's bottom left corner, counting the window's turfs from 1
	var/spot_y = 5
	var/list/cells = list()
	for(var/x = 1 to LZ_TEST_WINDOW)
		for(var/y = 1 to LZ_TEST_WINDOW)
			var/kind = LZ_TEST_WALL
			if(x >= spot_x && x < spot_x + LZ_TEST_WIDE)
				if(y >= spot_y && y < spot_y + LZ_TEST_HIGH - 1)
					kind = LZ_TEST_OPEN
				else if(y == spot_y + LZ_TEST_HIGH - 1)
					kind = LZ_TEST_GRASS
				else if(y == spot_y + LZ_TEST_HIGH)
					kind = LZ_TEST_LAVA
				else if(y < spot_y)
					kind = LZ_TEST_OFFWORLD
			else if(x == spot_x - 1 && y >= spot_y && y < spot_y + LZ_TEST_HIGH)
				kind = LZ_TEST_SEA
			cells["[x],[y]"] = kind
	check_lands_at(cells, spot_x, spot_y, "the only spot safe to land on")

// Rock all over, but for a patch of open ground the shuttle's size with rock in one corner: that patch has the least rock.
/datum/unit_test/shuttle_landing_spot/proc/check_least_rock()
	var/spot_x = 4
	var/spot_y = 7
	var/list/cells = list()
	for(var/x = 1 to LZ_TEST_WINDOW)
		for(var/y = 1 to LZ_TEST_WINDOW)
			var/kind = LZ_TEST_ROCK
			if(x >= spot_x && x < spot_x + LZ_TEST_WIDE && y >= spot_y && y < spot_y + LZ_TEST_HIGH && !(x == spot_x && y == spot_y))
				kind = LZ_TEST_OPEN
			cells["[x],[y]"] = kind
	check_lands_at(cells, spot_x, spot_y, "the spot with the least rock")

// Rock walls all over, with a patch of rock the shuttle's size and, far from it, a patch of open ground with a rock wall
// in the middle. The rock is safe to land on and the rock walls aren't, so the rock wins.
/datum/unit_test/shuttle_landing_spot/proc/check_rock_over_walls()
	var/spot_x = 6
	var/spot_y = 3
	var/open_y = 10
	var/list/cells = list()
	for(var/x = 1 to LZ_TEST_WINDOW)
		for(var/y = 1 to LZ_TEST_WINDOW)
			var/kind = LZ_TEST_ICE
			if(x >= spot_x && x < spot_x + LZ_TEST_WIDE)
				if(y >= spot_y && y < spot_y + LZ_TEST_HIGH)
					kind = LZ_TEST_ROCK
				else if(y >= open_y && y < open_y + LZ_TEST_HIGH && !(x == spot_x + 2 && y == open_y + 1))
					kind = LZ_TEST_OPEN
			cells["[x],[y]"] = kind
	check_lands_at(cells, spot_x, spot_y, "the only spot of rock")

/datum/unit_test/shuttle_landing_spot/proc/check_lands_at(list/cells, spot_x, spot_y, what)
	var/datum/virtual_z/vz = make_planet(cells)
	if(!vz)
		return
	var/turf/expected = window_turf(vz, spot_x, spot_y)
	var/datum/landing_zone/unit_test/LZ = new(vz)
	for(var/i = 1 to 20) // Ties are picked at random, so a wrong tie shows up sooner or later
		var/list/found = LZ.find_landing_location(shuttle, LZ_TEST_WIDE, LZ_TEST_HIGH)
		var/turf/corner = found?["bottom_left"]
		if(corner != expected)
			TEST_FAIL("A [LZ_TEST_WIDE]x[LZ_TEST_HIGH] shuttle should land at [spot_x],[spot_y] in the search window, [what], but landed at [describe(vz, corner)]")
			return

// Wall rows every third row leave only two rows of open ground between them, and the top of the window is concrete outside
// the planet's area. A shuttle three turfs high still lands, across a single wall row rather than outside the planet. One two
// turfs high lands between the wall rows.
/datum/unit_test/shuttle_landing_spot/proc/check_nowhere_safe()
	var/planet_rows = 9
	var/list/cells = list()
	for(var/x = 1 to LZ_TEST_WINDOW)
		for(var/y = 1 to LZ_TEST_WINDOW)
			if(y > planet_rows)
				cells["[x],[y]"] = LZ_TEST_OFFWORLD
			else
				cells["[x],[y]"] = (y % 3 == 0) ? LZ_TEST_WALL : LZ_TEST_OPEN
	var/datum/virtual_z/vz = make_planet(cells)
	if(!vz)
		return

	var/datum/landing_zone/unit_test/LZ = new(vz)
	for(var/high = LZ_TEST_HIGH - 1 to LZ_TEST_HIGH)
		var/walls_expected = (high == LZ_TEST_HIGH) ? LZ_TEST_WIDE : 0
		for(var/i = 1 to 10)
			var/list/found = LZ.find_landing_location(shuttle, LZ_TEST_WIDE, high)
			var/turf/corner = found?["bottom_left"]
			if(!corner)
				TEST_FAIL("A [LZ_TEST_WIDE]x[high] shuttle didn't land on a planet of wall rows two turfs apart")
				break
			var/walls = 0
			var/offworld = 0
			for(var/turf/T in block(corner, locate(corner.x + LZ_TEST_WIDE - 1, corner.y + high - 1, corner.z)))
				if(!istype(T.loc, /area/planet))
					offworld++
				else if(istype(T, /turf/unsimulated/wall))
					walls++
			if(offworld || walls != walls_expected)
				TEST_FAIL("A [LZ_TEST_WIDE]x[high] shuttle landed at [describe(vz, corner)] on [walls] wall\s and [offworld] turf\s outside the planet, instead of [walls_expected] wall\s")
				break

// Two rows of planet surface along the bottom of the window, and another shuttle's area everywhere else but for a row of
// concrete outside the planet's area, the shuttle's width, right above them. The shuttle lands there, partly outside the planet,
// as it can't land on the other shuttle.
/datum/unit_test/shuttle_landing_spot/proc/check_uncrushable()
	var/spot_x = 7
	var/list/cells = list()
	for(var/x = 1 to LZ_TEST_WINDOW)
		for(var/y = 1 to LZ_TEST_WINDOW)
			var/kind = LZ_TEST_SHUTTLE
			if(y < LZ_TEST_HIGH)
				kind = LZ_TEST_OPEN
			else if(y == LZ_TEST_HIGH && x >= spot_x && x < spot_x + LZ_TEST_WIDE)
				kind = LZ_TEST_OFFWORLD
			cells["[x],[y]"] = kind
	check_lands_at(cells, spot_x, 1, "the only spot clear of the other shuttle")

// Walls all over, with three patches of concrete the shuttle's size. Two have one turf of a planet residents' camp in the
// middle, one its building and one its grounds, and the third has two walls. Nowhere is safe, but the shuttle lands on the
// walls rather than on the camp, though the camp patches have fewer turfs that aren't safe to land on.
/datum/unit_test/shuttle_landing_spot/proc/check_camp()
	var/spot_x = 5
	var/spot_y = 9
	var/list/patches = list(list(2, 2, LZ_TEST_CAMP), list(8, 2, LZ_TEST_CAMP_GROUNDS), list(spot_x, spot_y, LZ_TEST_WALL))
	var/list/cells = list()
	for(var/x = 1 to LZ_TEST_WINDOW)
		for(var/y = 1 to LZ_TEST_WINDOW)
			cells["[x],[y]"] = LZ_TEST_WALL
	for(var/list/patch in patches)
		for(var/x = patch[1] to patch[1] + LZ_TEST_WIDE - 1)
			for(var/y = patch[2] to patch[2] + LZ_TEST_HIGH - 1)
				cells["[x],[y]"] = LZ_TEST_OPEN
		cells["[patch[1] + 2],[patch[2] + 1]"] = patch[3]
	cells["[spot_x + 2],[spot_y]"] = LZ_TEST_WALL
	check_lands_at(cells, spot_x, spot_y, "the spot with the fewest walls clear of the camp")

// A landing zone on open ground stays good until something comes into it that isn't safe to land on. A room drawn there with
// blueprints is in an area shuttles may crush, but a new search would avoid it, so the next trip picks a new spot.
/datum/unit_test/shuttle_landing_spot/proc/check_still_valid()
	var/datum/virtual_z/vz = make_planet(list())
	if(!vz)
		return
	var/datum/landing_zone/unit_test/LZ = new(vz)
	var/list/found = LZ.find_landing_location(shuttle, LZ_TEST_WIDE, LZ_TEST_HIGH)
	var/turf/corner = found?["bottom_left"]
	if(!corner)
		TEST_FAIL("A [LZ_TEST_WIDE]x[LZ_TEST_HIGH] shuttle didn't land on a planet of open ground")
		return
	LZ.min_x = corner.x
	LZ.min_y = corner.y
	LZ.max_x = corner.x + LZ_TEST_WIDE - 1
	LZ.max_y = corner.y + LZ_TEST_HIGH - 1
	LZ.safe_turfs = found["safe_turfs"]
	LZ.docking_port = new(corner) // Where the port is doesn't matter here, only that there is one
	if(!LZ.is_still_valid(shuttle))
		TEST_FAIL("A landing zone on open ground wasn't valid right after it was picked")

	var/turf/T = locate(corner.x + 1, corner.y + 1, corner.z)
	var/area/planet_area = T.loc
	var/area/station/custom/room = new
	made_areas[room] = planet_area
	room.contents += T
	if(LZ.is_still_valid(shuttle))
		TEST_FAIL("A landing zone stayed valid with a room drawn with blueprints in it")
	planet_area.contents += T
	if(!LZ.is_still_valid(shuttle))
		TEST_FAIL("A landing zone wasn't valid again once the room was gone")
	qdel(LZ)

// A planet of concrete in one planet area, edge buffer included. cells gives what each turf of the search window is
// instead, keyed by "x,y" counting from 1.
/datum/unit_test/shuttle_landing_spot/proc/make_planet(list/cells)
	var/size = LZ_TEST_WINDOW + 2 * LANDING_ZONE_EDGE_BUFFER
	var/datum/virtual_z/vz = map.addVLevel(size)
	var/datum/planet_type/P = new
	P.default_baseturf = /turf/unsimulated/floor/planetary/concrete
	P.v = vz
	vz.planet = P
	vz.name = P.planet_name
	vz.level_type = VZ_PLANET
	var/area/planet/A = new
	A.planet = P
	A.v = vz
	var/area/shuttle/other_shuttle = new
	made_areas[other_shuttle] = A
	var/area/ruin/resident_camp/camp
	var/area/exposed_ruin/resident_camp/camp_grounds
	for(var/turf/T in vz.get_turfs())
		var/kind = cells["[T.x - vz.x_min - LANDING_ZONE_EDGE_BUFFER + 1],[T.y - vz.y_min - LANDING_ZONE_EDGE_BUFFER + 1]"] || LZ_TEST_OPEN
		var/new_type = /turf/unsimulated/floor/planetary/concrete
		switch(kind)
			if(LZ_TEST_WALL)
				new_type = /turf/unsimulated/wall
			if(LZ_TEST_GRASS)
				new_type = /turf/unsimulated/floor/planetary/grass
			if(LZ_TEST_ROCK)
				new_type = /turf/unsimulated/mineral
			if(LZ_TEST_ICE)
				new_type = /turf/unsimulated/wall/rock/ice
			if(LZ_TEST_SEA)
				new_type = /turf/unsimulated/beach/water
			if(LZ_TEST_LAVA)
				new_type = /turf/unsimulated/floor/planetary/lava
		T.ChangeTurf(new_type)
		var/turf/new_turf = locate(T.x, T.y, T.z)
		if(kind == LZ_TEST_OFFWORLD)
			if(istype(new_turf.loc, /area/planet) || !new_turf.loc.shuttle_can_crush)
				TEST_FAIL("Couldn't set up turfs outside the planet's area: the new vlevel is already in [new_turf.loc.type]")
				return null
		else if(kind == LZ_TEST_SHUTTLE)
			other_shuttle.contents += new_turf
		else if(kind == LZ_TEST_CAMP)
			if(!camp)
				camp = new
				made_areas[camp] = A
			camp.contents += new_turf
		else if(kind == LZ_TEST_CAMP_GROUNDS)
			if(!camp_grounds)
				camp_grounds = new
				made_areas[camp_grounds] = A
			camp_grounds.contents += new_turf
		else
			A.contents += new_turf
		CHECK_TICK
	return vz

// A turf of the search window, counting from 1
/datum/unit_test/shuttle_landing_spot/proc/window_turf(datum/virtual_z/vz, x, y)
	return locate(vz.x_min + LANDING_ZONE_EDGE_BUFFER + x - 1, vz.y_min + LANDING_ZONE_EDGE_BUFFER + y - 1, vz.z())

/datum/unit_test/shuttle_landing_spot/proc/describe(datum/virtual_z/vz, turf/T)
	if(!T)
		return "no spot"
	return "[T.x - vz.x_min - LANDING_ZONE_EDGE_BUFFER + 1],[T.y - vz.y_min - LANDING_ZONE_EDGE_BUFFER + 1] in the search window"

#undef LZ_TEST_WINDOW
#undef LZ_TEST_WIDE
#undef LZ_TEST_HIGH
#undef LZ_TEST_OPEN
#undef LZ_TEST_WALL
#undef LZ_TEST_GRASS
#undef LZ_TEST_ROCK
#undef LZ_TEST_ICE
#undef LZ_TEST_SEA
#undef LZ_TEST_LAVA
#undef LZ_TEST_OFFWORLD
#undef LZ_TEST_SHUTTLE
#undef LZ_TEST_CAMP
#undef LZ_TEST_CAMP_GROUNDS

// While a Vox raid's skipjack is docked to the ship (at the Odyssey's or Theseus's breaches), the raiders jam its engines:
// travel_to() refuses every destination. The jam lifts when the skipjack leaves or the raid runs out of time, and a skipjack
// with no raid behind it jams nothing. It never keeps the ship in hyperspace, and once the ship's Recall Jump has
// started the skipjack can't dock with it again, even on a flight it set off on just before.
/datum/unit_test/shuttle_raid_jam
	uses_test_area = FALSE // It flies the map's real ship, and only the Odyssey and Theseus have one: neither has a test area

// A raid without its setup: the real New() loads a second skipjack. The test docks the one that's already loaded.
/datum/faction/vox_shoal/unit_test/New()
	return

// A shuttle console that writes down what it's told instead of saying it
/obj/machinery/computer/shuttle_control/unit_test
	var/list/announced = list()

/obj/machinery/computer/shuttle_control/unit_test/announce(message)
	announced += message

/datum/unit_test/shuttle_raid_jam/start()
	var/datum/shuttle/ship = map.ship_shuttle
	if(!ship || !ship.transit_port)
		return // This map has no ship that flies through transit

	// Raiders dock with the ship in its deep space parking spot
	var/obj/docking_port/destination/parking
	for(var/obj/docking_port/destination/D in ship.docking_ports)
		var/datum/virtual_z/vz = D.get_virtual_z()
		if(vz && vz.level_type == VZ_PARKING && vz.linked_shuttle == ship)
			parking = D
			break
	if(!parking)
		return

	var/datum/shuttle/vox/skipjack = vox_shuttle
	if(!skipjack.linked_port)
		load_shuttle(/datum/map_element/shuttle/unit_test_vox) // The fixture at the top of this file
	TEST_ASSERT(skipjack.linked_port, "Couldn't load the vox skipjack")
	var/list/breaches = list()
	var/obj/docking_port/destination/skipjack_start = skipjack.current_port
	for(var/obj/docking_port/destination/D in skipjack.docking_ports)
		if(D.docked_with)
			continue
		if(ship.has_area(get_area(D)))
			breaches += D
		else if(!skipjack_start)
			skipjack_start = D
	if(!breaches.len)
		return // Raiders can't dock with this map's ship
	TEST_ASSERT(skipjack_start, "Found nowhere off the [ship.name] for the vox skipjack to wait")

	var/obj/docking_port/destination/ship_start = ship.current_port
	TEST_ASSERT(ship.current_port == parking || ship.move_to_dock(parking), "Couldn't move the [ship.name] to [parking.areaname] to set up the test")
	var/obj/docking_port/destination/destination
	for(var/obj/docking_port/destination/D in ship.docking_ports)
		if(D != parking && D != ship.transit_port && !D.docked_with)
			destination = D
			break

	var/datum/gamemode/old_mode = ticker.mode
	if(!ticker.mode)
		ticker.mode = new /datum/gamemode
	var/datum/faction/vox_shoal/raid = new /datum/faction/vox_shoal/unit_test
	ticker.mode.factions += raid
	var/old_lockdown = ship.lockdown
	ship.lockdown = TRUE // Once the jam lets travel_to() through, it stops at the lockdown check: nothing really flies
	// The console and the raider need a turf that neither shuttle covers or carries off: the skipjack's waiting dock is outside it
	var/turf/out_of_the_way = get_turf(skipjack_start)
	var/obj/machinery/computer/shuttle_control/unit_test/console = allocate(/obj/machinery/computer/shuttle_control/unit_test, out_of_the_way)

	if(!destination)
		TEST_FAIL("Found nowhere for the [ship.name] to fly to")
	else
		// Docked during a raid: jammed. Undocked: not.
		for(var/obj/docking_port/destination/breach in breaches)
			if(!skipjack.move_to_dock(breach))
				TEST_FAIL("Couldn't dock the vox skipjack at [breach.areaname]")
				continue
			check_jam(ship, destination, console, TRUE, "while the vox skipjack is docked at [breach.areaname] during a raid")
			if(!skipjack.move_to_dock(skipjack_start))
				TEST_FAIL("Couldn't move the vox skipjack away from [breach.areaname]")
				break
			check_jam(ship, destination, console, FALSE, "after the vox skipjack left [breach.areaname]")

		var/obj/docking_port/destination/first_breach = breaches[1]

		// Holding in hyperspace after a failed landing: jammed, but the crew can still pick a new destination
		if(skipjack.current_port == skipjack_start)
			if(!ship.move_to_dock(ship.transit_port))
				TEST_FAIL("Couldn't move the [ship.name] into hyperspace")
			else
				if(skipjack.move_to_dock(first_breach))
					check_jam(ship, destination, console, TRUE, "while holding in hyperspace with the vox skipjack docked at [first_breach.areaname]", refused = FALSE)
					skipjack.move_to_dock(skipjack_start)
				else
					TEST_FAIL("Couldn't dock the vox skipjack at [first_breach.areaname] in hyperspace")
				if(!ship.move_to_dock(parking))
					TEST_FAIL("Couldn't move the [ship.name] back to [parking.areaname] from hyperspace")

		// Once the Recall Jump has started, the skipjack it left behind can't dock again
		if(emergency_shuttle && skipjack.current_port == skipjack_start)
			var/old_departed = emergency_shuttle.departed
			var/old_skipjack_lockdown = skipjack.lockdown
			skipjack.lockdown = TRUE // Like the ship's: once travel_to() lets it through, nothing really flies
			emergency_shuttle.departed = 1
			for(var/obj/docking_port/destination/breach in breaches)
				check_boarding(skipjack, breach, console, TRUE, "once the [ship.name]'s Recall Jump has started")
			emergency_shuttle.departed = old_departed
			check_boarding(skipjack, first_breach, console, FALSE, "before the [ship.name]'s Recall Jump")
			skipjack.lockdown = old_skipjack_lockdown

			// A flight to a breach that's still counting down when the jump starts is called off
			var/mob/raider = allocate(/mob, out_of_the_way)
			raider.mind = new /datum/mind("unit test raider") // The skipjack's actually_travel_to() reads its user's mind. Not allocate()d: minds must never be deleted
			var/old_last_moved = skipjack.last_moved
			skipjack.last_moved = world.time - skipjack.cooldown - 1 // Don't wait for the engines to cool down
			console.announced.Cut()
			skipjack.travel_to(first_breach, console, raider)
			if(skipjack.destination_port != first_breach)
				TEST_FAIL("The vox skipjack didn't set off for [first_breach.areaname] to set up the test. It said: [jointext(console.announced, " ")]")
			else
				emergency_shuttle.departed = 1
				call(ship, "release_skipjack")()
				emergency_shuttle.departed = old_departed
				if(skipjack.destination_port)
					TEST_FAIL("The vox skipjack was still on its way to [first_breach.areaname] once the [ship.name]'s Recall Jump started")
					skipjack.cancel_flight()
			skipjack.last_moved = old_last_moved
			raider.mind = null

		if(skipjack.current_port == skipjack_start && skipjack.move_to_dock(first_breach))
			// The raid runs out of time on its own tick
			raid.time_left = 1
			var/old_returned_home = skipjack.returned_home
			skipjack.returned_home = 0 // Don't let the tick end the raid
			raid.process()
			skipjack.returned_home = old_returned_home
			check_jam(ship, destination, console, FALSE, "after the raid ran out of time")

			// No raid at all, like a skipjack spawned by an admin
			raid.time_left = initial(raid.time_left)
			skipjack.move_to_dock(skipjack_start)
			ticker.mode.factions -= raid
			if(skipjack.move_to_dock(first_breach))
				check_jam(ship, destination, console, FALSE, "while the vox skipjack is docked at [first_breach.areaname] with no raid")

	// Put everything back where it was
	ticker.mode.factions -= raid
	ticker.mode = old_mode
	ship.lockdown = old_lockdown
	if(skipjack.current_port != skipjack_start)
		skipjack.move_to_dock(skipjack_start)
	if(ship_start && ship.current_port != ship_start && !ship_start.docked_with)
		ship.move_to_dock(ship_start)

// Checks that the crew was last told whether the engines are jammed, and that travel_to() refuses D only when refused
// (by default, when they're jammed).
/datum/unit_test/shuttle_raid_jam/proc/check_jam(datum/shuttle/ship, obj/docking_port/destination/D, obj/machinery/computer/shuttle_control/unit_test/console, jammed, situation, refused = null)
	if(isnull(refused))
		refused = jammed
	// The announcement comes when the jam starts or lifts, not when someone next tries to fly
	var/announced = ("engines_jammed" in ship.vars) && ship.vars["engines_jammed"]
	if(!!announced != !!jammed)
		TEST_FAIL("The crew [jammed ? "wasn't" : "was still"] told the engines are jammed [situation]")

	console.announced.Cut()
	ship.travel_to(D, console)
	if(ship.destination_port)
		TEST_FAIL("The [ship.name] set off for [D.areaname] while locked down [situation]")
		ship.destination_port = null
		ship.moving = 0
	var/said = jointext(console.announced, " ")
	if(refused && !findtext(said, "jammed"))
		TEST_FAIL("travel_to() wasn't refused because of the jam [situation]. It said: [said]")
	else if(!refused && (findtext(said, "jammed") || !findtext(said, "locked down")))
		TEST_FAIL("travel_to() didn't get past the jam check [situation]. It said: [said]")

// Checks that the vox skipjack's travel_to() refuses the breach only when refused, because the ship is making its Recall Jump
/datum/unit_test/shuttle_raid_jam/proc/check_boarding(datum/shuttle/skipjack, obj/docking_port/destination/breach, obj/machinery/computer/shuttle_control/unit_test/console, refused, situation)
	console.announced.Cut()
	skipjack.travel_to(breach, console)
	if(skipjack.destination_port)
		TEST_FAIL("The vox skipjack set off for [breach.areaname] while locked down [situation]")
		skipjack.destination_port = null
		skipjack.moving = 0
	var/said = jointext(console.announced, " ")
	if(refused && !findtext(said, "Recall Jump"))
		TEST_FAIL("The vox skipjack wasn't refused [breach.areaname] [situation]. It said: [said]")
	else if(!refused && (findtext(said, "Recall Jump") || !findtext(said, "locked down")))
		TEST_FAIL("The vox skipjack was refused [breach.areaname] [situation]. It said: [said]")

// A supply call takes the time it always has, unless both ends of the supply shuttle's run are on a chart, as on the
// Odyssey (see its odyssey_supply_depot test)
/datum/unit_test/shuttles/supply_call_time/start()
	var/datum/shuttle/supply/S = cargo_shuttle
	var/datum/overmap/OM = SSovermap?.overmap
	if(OM && OM.object_for_port(S?.dock_centcom) && OM.object_for_port(S?.dock_station))
		return
	if(S.call_time(2 MINUTES) != 2 MINUTES)
		TEST_FAIL("A 2 minute supply call takes [S.call_time(2 MINUTES) / 10] s")
