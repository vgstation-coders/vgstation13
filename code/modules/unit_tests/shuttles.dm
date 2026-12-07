// Shuttles loaded from their own DMM by /datum/map_element/shuttle. See code/modules/randomMaps/shuttle_loader.dm.

// Fixture: the vox skipjack, so the loader gets a real shuttle to load even on maps that list no shuttle elements.
// Maps that already have the skipjack mapped in skip it.
/datum/map_element/shuttle/unit_test_vox
	name = "unit test vox skipjack"
	file_path = "maps/misc/voxshuttle.dmm"
	shuttle_datum_path = /datum/shuttle/vox

/datum/unit_test/shuttles/start()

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
			fail("[entry] is in map.load_shuttles but didn't load")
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
			fail("[element_type] has a file_path but no shuttle_datum_path")
			continue
		var/datum/shuttle/S = find_shuttle_datum(shuttle_path)
		if(!S)
			fail("[element_type]: no /datum/shuttle of type [shuttle_path] exists")
			continue
		if(shuttle_on_map(S))
			// A shuttle type can only exist once. This map already has it, or another element loaded it.
			world.log << "[type]: skipped [element_type], [S.name] is already on this map"
			continue

		var/datum/map_element/shuttle/ME = new element_type
		var/datum/shuttle/loaded_shuttle = load_shuttle(ME)
		if(loaded_shuttle != S)
			fail("[element_type]: load_shuttle() returned [loaded_shuttle ? loaded_shuttle.type : "null"] instead of [shuttle_path]")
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
		fail("[label]: has no shuttle datum")
		return
	if(S != find_shuttle_datum(ME.shuttle_datum_path))
		fail("[label]: loaded [S.type], not [ME.shuttle_datum_path]")
	if(!(S in shuttles))
		fail("[label]: [S.name] isn't in the shuttles list")

	// A parking vLevel of its own
	var/datum/virtual_z/vz = ME.parking_vz
	if(!vz)
		fail("[label]: has no parking vLevel")
		return
	if(map.getVLevel(vz.id) != vz)
		fail("[label]: parking vLevel id [vz.id] resolves to a different vLevel")
	if(vz.linked_shuttle != S)
		fail("[label]: parking vLevel isn't linked to [S.name]")
	for(var/datum/virtual_z/other in map.getAllVLevels())
		if(other == vz)
			continue
		if(other.id == vz.id)
			fail("[label]: parking vLevel shares id [vz.id] with [other.name]")
		if(other.parent_z == vz.parent_z && vz.x_min <= other.x_max && other.x_min <= vz.x_max && vz.y_min <= other.y_max && other.y_min <= vz.y_max)
			fail("[label]: parking vLevel overlaps [other.name]")

	// The whole hull inside it, far enough from the edges that crew stepping outside don't drift away
	var/turf_count = 0
	var/min_edge = world.maxx
	for(var/turf/T in S.shuttle_contents())
		turf_count++
		if(T.z != vz.z())
			min_edge = -1
			continue
		min_edge = min(min_edge, T.x - vz.x_min, vz.x_max - T.x, T.y - vz.y_min, vz.y_max - T.y)
	if(!turf_count)
		fail("[label]: [S.name] has no turfs")
		return
	if(min_edge < 0)
		fail("[label]: [S.name] has turfs outside its parking vLevel")
	else if(min_edge <= TRANSITIONEDGE)
		fail("[label]: [S.name] is [min_edge] tiles from its parking vLevel's edge, within TRANSITIONEDGE ([TRANSITIONEDGE])")

	// Docked at a parking port it can fly back to
	if(!S.linked_port)
		fail("[label]: [S.name] has no docking port")
		return
	if(!ME.parking_port || S.current_port != ME.parking_port)
		fail("[label]: [S.name] isn't docked at its parking port")
		return
	if(!(ME.parking_port in S.docking_ports))
		fail("[label]: the parking port isn't one of [S.name]'s destinations")
	if(ME.parking_port.get_virtual_z() != vz)
		fail("[label]: the parking port isn't in the parking vLevel")

	// A round trip through transit keeps the whole ship
	if(S.use_transit != NO_TRANSIT)
		if(!S.transit_port)
			fail("[label]: [S.name] has no transit port")
		else if(S.transit_port.get_virtual_z() == vz)
			fail("[label]: [S.name]'s transit port is in its parking vLevel")
		else if(!S.move_to_dock(S.transit_port, ignore_innacuracy = TRUE) || S.current_port != S.transit_port)
			fail("[label]: [S.name] couldn't move into transit")
		else if(!S.move_to_dock(ME.parking_port, ignore_innacuracy = TRUE) || S.current_port != ME.parking_port)
			fail("[label]: [S.name] couldn't move from transit back to its parking port")
		else
			var/turf_count_after = count_turfs(S)
			if(turf_count_after != turf_count)
				fail("[label]: [S.name] had [turf_count] turfs before the round trip and [turf_count_after] after")

	// A second copy is refused without allocating a vLevel
	var/vlevel_count = map.vLevels.len
	if(load_shuttle(ME.type))
		fail("[label]: loaded a second [S.name]")
	if(map.vLevels.len != vlevel_count)
		fail("[label]: a refused load left a vLevel behind")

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
				fail("A passenger of [S.name] [QDELETED(H) ? "was deleted" : (H.isDead() ? "died" : "was left behind")] when the [ship.name] flew to [D.areaname]")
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
		fail("Couldn't move the [ship.name] to [parking.areaname] to set up the test")
		return FALSE
	for(var/datum/shuttle/S in shuttles)
		if(S == ship || !S.linked_port || !S.linked_area)
			continue
		for(var/obj/docking_port/destination/D in S.docking_ports)
			if(D.docked_with || !ship.has_area(get_area(D)))
				continue
			if(S.current_port == D)
				break
			if(get_turf(S.linked_port) == D.get_docking_turf())
				// Let go here before the last departure and never moved: moving onto its own spot would be refused
				S.linked_port.dock(D)
				S.current_port = D
			else if(!S.move_to_dock(D))
				fail("Couldn't dock [S.name] to the [ship.name] at [D.areaname] to set up the test")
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
				fail("[S.name] was stranded in [vz.name] when [reason]")
			continue
		if(P.docked_with != S.linked_port || get_turf(S.linked_port) != P.get_docking_turf())
			fail("[S.name] was left behind instead of staying docked at [dock.areaname] when [reason]")

// Puts a human in every shuttle docked to the ship. Returns them, associated with their shuttle.
/datum/unit_test/shuttle_departure/proc/board_passengers(datum/shuttle/ship)
	var/list/passengers = list()
	for(var/datum/shuttle/S in shuttles)
		if(S == ship || !S.current_port || !ship.has_area(get_area(S.current_port)))
			continue
		for(var/turf/simulated/floor/F in S.shuttle_contents())
			if(F.density || F.has_dense_content())
				continue
			var/mob/living/carbon/human/H = new(F, "Human")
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
			fail("[S.name] lost [before[S] - after[S]] of its [before[S]] machines and structures when [reason]")
