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
		ship.move_to_dock(ship.transit_port)
		ship.move_to_dock(D)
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
			if(S.current_port != D && !S.move_to_dock(D))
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

// Each shuttle that was docked to the ship must have come along to its dock, or be properly docked elsewhere
// (e.g. sent home before the ship left). Keeping its contents isn't enough: a shuttle that failed to follow
// keeps them too, stranded where the ship left it.
/datum/unit_test/shuttle_departure/proc/check_docked(list/docked, reason)
	for(var/datum/shuttle/S in docked)
		var/obj/docking_port/destination/dock = docked[S]
		var/obj/docking_port/destination/P = S.current_port
		if(!P || P.docked_with != S.linked_port || get_turf(S.linked_port) != P.get_docking_turf())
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
