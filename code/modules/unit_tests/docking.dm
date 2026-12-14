// Shuttle-to-shuttle docking. See code/datums/docking.dm.
// These tests don't use the test area: they need the map's real shuttles, which they fly between their docks and the
// open space of parking vLevels. Every shuttle they move is put back at the port it started at. The parking vLevels and
// parking ports they make for shuttles that need one stay, like those the game makes: vLevels can't be given back.

/datum/unit_test/docking
	abstract_type = /datum/unit_test/docking
	uses_test_area = FALSE // See above: they fly the map's real shuttles, and the ship maps they need have no test area

// Every shuttle that allows docking must be able to dock alongside the map's ship (map.ship_shuttle, like the Odyssey
// or the Theseus) while the ship sits at its parking port, and undock again without either hull losing turfs.
// The first one docks while both are adrift, and stays put while the ship leaves without it. Maps without a ship skip this test.
/datum/unit_test/docking/ship_shuttle/start()
	var/datum/shuttle/ship = map.ship_shuttle
	if(!ship)
		world.log << "[type]: skipped, [map.nameLong] has no ship shuttle"
		return
	TEST_ASSERT(ship.dockability != SHUTTLE_DOCKING_PROHIBITED, "[ship.name] doesn't allow docking")
	TEST_ASSERT(ship.dynamic_ports.len, "[ship.name] has no dynamic docking ports")
	TEST_ASSERT_NOTNULL(ship.parking_port, "[ship.name] has no parking port")

	// Where everything started, to put it all back afterwards
	var/list/start_ports = list()
	for(var/datum/shuttle/S in shuttles)
		start_ports[S] = S.current_port

	// Checked in a proc of its own, so everything is put back however it ends
	check_every_shuttle(ship)

	for(var/datum/shuttle/S in start_ports)
		var/obj/docking_port/destination/home = start_ports[S]
		if(!home || QDELETED(home) || S.current_port == home)
			continue
		if(!S.move_to_dock(home, ignore_innacuracy = TRUE))
			TEST_FAIL("Couldn't put [S.name] back at [home.areaname]")

// Every other shuttle that allows docking docks with the ship at its parking port
/datum/unit_test/docking/ship_shuttle/proc/check_every_shuttle(datum/shuttle/ship)
	if(ship.current_port != ship.parking_port && !ship.move_to_dock(ship.parking_port, ignore_innacuracy = TRUE))
		TEST_FAIL("[ship.name] couldn't move to its parking port")
		return
	var/ship_turfs = count_turfs(ship)

	var/tested = 0
	for(var/datum/shuttle/S in shuttles.Copy())
		if(S == ship || S.dockability == SHUTTLE_DOCKING_PROHIBITED || !S.linked_port)
			continue
		check_docking(S, ship, ship_turfs, check_release = !tested)
		tested++
	if(!tested)
		world.log << "[type]: no other shuttle on [map.nameLong] allows docking"
	else
		check_shuttles_aboard(ship)

/datum/unit_test/docking/ship_shuttle/proc/count_turfs(datum/shuttle/S)
	. = 0
	for(var/turf/T in S.shuttle_contents())
		. += 1

// TRUE if initiator has a pair of dynamic ports to dock at S with, whether or not it can turn
/datum/unit_test/docking/ship_shuttle/proc/has_port_pair(datum/shuttle/initiator, datum/shuttle/S)
	for(var/obj/docking_port/shuttle/dynamic/pa in initiator.dynamic_ports)
		for(var/obj/docking_port/shuttle/dynamic/pb in S.dynamic_ports)
			if(pa.allows_shuttle(S) && pb.allows_shuttle(initiator) && !isnull(initiator.dock_rotation(pa, pb)))
				return TRUE
	return FALSE

// The biggest shuttle that docks at a free destination port aboard the ship, among those the ship carries along when it
// moves (see will_carry_along()) or among those it sends away first: list(shuttle, ports), with every free port aboard
// the ship it docks at, or null if there's none.
/datum/unit_test/docking/ship_shuttle/proc/find_shuttle_aboard(datum/shuttle/ship, carried_along)
	var/datum/shuttle/found
	for(var/obj/docking_port/destination/D in ship.docking_ports_aboard)
		if(D.docked_with)
			continue
		for(var/datum/shuttle/S in shuttles)
			if(S == ship || !S.linked_port || S.moving || !(D in S.docking_ports) || !ship.will_carry_along(S) != !carried_along)
				continue
			if(!found || count_turfs(S) > count_turfs(found))
				found = S
	if(!found)
		return
	var/list/ports = list()
	for(var/obj/docking_port/destination/D in ship.docking_ports_aboard)
		if(!D.docked_with && (D in found.docking_ports))
			ports += D
	return list(found, ports)

// The ship docks with another shuttle while a third is docked to a destination port aboard the ship. One it carries along
// and one it sends away first are both tried, if the map has them.
/datum/unit_test/docking/ship_shuttle/proc/check_shuttles_aboard(datum/shuttle/ship)
	var/list/carried = find_shuttle_aboard(ship, TRUE)
	if(!carried && !vox_shuttle.linked_port)
		// The skipjack only exists once a vox raid loads it. It docks at the ship's breaches, if the map has them.
		load_dungeon(/datum/map_element/dungeon/vox_shuttle, 0, TRUE)
		vox_shuttle.initialize()
		carried = find_shuttle_aboard(ship, TRUE)
	if(carried)
		check_shuttle_aboard(ship, carried[1], carried[2], TRUE)
	else
		world.log << "[type]: skipped the carried shuttle check, no shuttle that [ship.name] carries along docks aboard it"
	var/list/sent_away = find_shuttle_aboard(ship, FALSE)
	if(sent_away)
		check_shuttle_aboard(ship, sent_away[1], sent_away[2], FALSE)

// The ship docks with another shuttle while carried is docked to one of carry_ports, destination ports aboard the ship.
// The first port that leaves the ship room to dock is used: a shuttle carried along at another may be in the way, and
// the order of the ports depends on how the map was loaded.
// If comes_along, like a vox raid at a breach, move_to_dock() carries it along: its hull must count toward the room the
// ship needs, and land clear of the vLevel's edges along with the ship's.
// If not, like the Odyssey's transfer shuttle, the ship sends it away before moving: it must not count toward that room.
/datum/unit_test/docking/ship_shuttle/proc/check_shuttle_aboard(datum/shuttle/ship, datum/shuttle/carried, list/carry_ports, comes_along)

	var/datum/shuttle/target
	for(var/datum/shuttle/S in shuttles)
		if(S != ship && S != carried && S.dockability != SHUTTLE_DOCKING_PROHIBITED && S.linked_port && has_port_pair(ship, S))
			target = S
			break
	if(!target)
		world.log << "[type]: skipped [carried.name] aboard [ship.name], which has no dynamic ports to dock with another shuttle"
		return

	var/obj/docking_port/destination/carried_home = carried.current_port
	var/obj/docking_port/destination/target_home = target.current_port
	var/label = "[ship.name] [comes_along ? "carrying" : "sending away"] [carried.name] ([carried.type])"

	// Park the target in a vLevel with room for the ship and what it carries on any side. The test needs open space
	// around the target, so it parks it in the middle of a parking vLevel made for it, not in the test area.
	var/list/ship_size = ship.get_size()
	var/list/carried_size = carried.get_size()
	var/list/target_size = target.get_size()
	var/side = min(ALLOCATION_FULL, 2 * (max(ship_size[1], ship_size[2]) + max(carried_size[1], carried_size[2]) + TRANSITIONEDGE + 2) + max(target_size[1], target_size[2]))
	var/datum/virtual_z/vz = create_parking_vlevel(target, side, side, "docking test parking")
	var/obj/docking_port/destination/park = create_destination_port_facing(locate(vz.x_min + round(side / 2), vz.y_min + round(side / 2), vz.z()), target.linked_port.dir, "docking test parking")
	// Whatever goes wrong, everything is put back below
	var/list/attempt
	if(!target.move_to_dock(park, ignore_innacuracy = TRUE))
		TEST_FAIL("[label]: couldn't park [target.name] in a [side]x[side] vLevel")
	else
		attempt = dock_carried_aboard(ship, carried, target, carry_ports, label)
	if(attempt)
		var/obj/docking_port/destination/carry_port = attempt[1]
		var/list/pair = attempt[2]
		var/list/errors = attempt[3]
		label += " at [carry_port.areaname]"
		var/ship_turfs = count_turfs(ship)
		var/carried_turfs = comes_along ? count_turfs(carried) : 0
		if(!pair)
			TEST_FAIL("[label]: no room alongside [target.name] in a [side]x[side] vLevel at any of its [length(carry_ports)] ports aboard: [ship.dock_request_error_message(errors[1])]")
		else
			var/list/footprint = pair[3]
			if(footprint.len != ship_turfs + carried_turfs)
				TEST_FAIL("[label]: the docking footprint has [footprint.len] turfs, but [ship.name] has [ship_turfs] and [carried.name] counts for [carried_turfs]")
			var/code = ship.request_docking(target, null, instant = TRUE)
			var/datum/shuttle_dock_request/R = ship.active_dock
			if(code != SDR_OK_ACCEPTED || R?.state != SDR_STATE_DOCKED)
				TEST_FAIL("[label]: couldn't dock with [target.name]: [ship.dock_request_error_message(code)]")
			else
				world.log << "[type]: [label] docked with [target.name] ([target.type])"
				if(comes_along && (carried.current_port != carry_port || ship.carried_shuttle_at(carry_port) != carried))
					TEST_FAIL("[label]: [carried.name] didn't come along")
				if(!comes_along && ship.carried_shuttle_at(carry_port))
					TEST_FAIL("[label]: [carried.name] came along")
				var/same_pair = R.pa == pair[1] && R.pb == pair[2]
				for(var/datum/shuttle/S in (comes_along ? list(ship, carried) : list(ship)))
					for(var/turf/T in S.shuttle_contents())
						if(same_pair && !footprint[T])
							TEST_FAIL("[label]: [S.name] landed outside the footprint find_dock_pair() worked out")
							break
						if(T.z != vz.z() || min(T.x - vz.x_min, vz.x_max - T.x, T.y - vz.y_min, vz.y_max - T.y) <= TRANSITIONEDGE)
							TEST_FAIL("[label]: [S.name] landed outside the vLevel or within TRANSITIONEDGE of its edge")
							break

	// Put everything back. The carried shuttle goes first, so the ship doesn't take it along.
	if(carried_home && !QDELETED(carried_home) && carried.current_port != carried_home && !carried.move_to_dock(carried_home, ignore_innacuracy = TRUE))
		TEST_FAIL("Couldn't put [carried.name] back at [carried_home.areaname]")
	if(ship.current_port != ship.parking_port && !ship.move_to_dock(ship.parking_port, ignore_innacuracy = TRUE))
		TEST_FAIL("[ship.name] couldn't move back to its parking port")
	if(target_home && !QDELETED(target_home) && target.current_port != target_home && !target.move_to_dock(target_home, ignore_innacuracy = TRUE))
		TEST_FAIL("Couldn't put [target.name] back at [target_home.areaname]")
	if(!park.docked_with)
		qdel(park)

// Docks carried at each of carry_ports in turn, until one leaves the ship room to dock alongside target.
// Returns list(port, pair, errors): pair is find_dock_pair()'s, null if no port left room. Null if carried couldn't dock.
/datum/unit_test/docking/ship_shuttle/proc/dock_carried_aboard(datum/shuttle/ship, datum/shuttle/carried, datum/shuttle/target, list/carry_ports, label)
	var/list/attempt
	for(var/obj/docking_port/destination/D in carry_ports)
		if(!carried.move_to_dock(D, ignore_innacuracy = TRUE) || ship.carried_shuttle_at(D) != carried)
			TEST_FAIL("[label]: [carried.name] couldn't dock aboard [ship.name] at [D.areaname]")
			return
		var/list/errors = list(SDR_ERR_NO_COMPATIBLE_PORT)
		attempt = list(D, ship.find_dock_pair(target, errors), errors)
		if(attempt[2])
			break
	return attempt

/datum/unit_test/docking/ship_shuttle/proc/check_docking(datum/shuttle/S, datum/shuttle/ship, ship_turfs, check_release)
	var/label = "[S.name] ([S.type])"

	// It has to be parked in open space to dock, so give it a parking vLevel of its own if it isn't
	var/obj/docking_port/destination/home = S.current_port
	if(!S.is_in_dockable_vlevel())
		home = S.parking_port || generate_parking_area(S)
		if(!home)
			TEST_FAIL("[label]: couldn't make it a parking vLevel")
			return
		S.add_dock(home)
		if(!S.move_to_dock(home, ignore_innacuracy = TRUE))
			TEST_FAIL("[label]: couldn't move it to open space")
			return
	var/turfs = count_turfs(S)
	var/list/size = S.get_size()

	// The first one docks with both shuttles adrift, as cast_off_docked_shuttle() leaves a shuttle that couldn't follow
	// the one it was docked to: undocked where it is, with no current_port. They're still parked in open space.
	if(check_release)
		for(var/datum/shuttle/adrift in list(S, ship))
			adrift.linked_port.undock()
			adrift.current_port = null
			if(!adrift.is_in_dockable_vlevel())
				TEST_FAIL("[adrift.name]: adrift in open space, but not counted as parked there")

	var/code = S.request_docking(ship, null, instant = TRUE)
	if(code != SDR_OK_ACCEPTED)
		TEST_FAIL("[label], [size[1]]x[size[2]] tiles: couldn't dock with [ship.name]: [S.dock_request_error_message(code)]")
		return
	var/datum/shuttle_dock_request/R = S.active_dock
	if(!R || R.state != SDR_STATE_DOCKED || S.current_port != R.dest || !(R in ship.visiting_requests))
		TEST_FAIL("[label]: docking succeeded, but it isn't docked with [ship.name]")
		return
	world.log << "[type]: [label], [size[1]]x[size[2]] tiles, docked with [ship.name] at [R.dock_location()]"

	if(get_turf(R.pa) != get_step(R.pb, R.pb.dir) || R.pa.dir != turn(R.pb.dir, 180))
		TEST_FAIL("[label]: its dynamic port isn't against [ship.name]'s")
	if(R.pa.reserved_by != R || R.pb.reserved_by != R)
		TEST_FAIL("[label]: the dynamic ports aren't reserved while docked")
	var/turfs_docked = count_turfs(S)
	if(turfs_docked != turfs)
		TEST_FAIL("[label]: had [turfs] turfs before docking and [turfs_docked] after")
	if(count_turfs(ship) != ship_turfs)
		TEST_FAIL("[label]: [ship.name] had [ship_turfs] turfs before it docked and [count_turfs(ship)] after")
	var/datum/virtual_z/vz = ship.parking_port.get_virtual_z()
	for(var/turf/T in S.shuttle_contents())
		if(T.z != vz.z() || min(T.x - vz.x_min, vz.x_max - T.x, T.y - vz.y_min, vz.y_max - T.y) <= TRANSITIONEDGE)
			TEST_FAIL("[label]: docked with part of its hull outside [ship.name]'s parking vLevel or within TRANSITIONEDGE of its edge")
			break

	// The ports are taken, so nothing else docks there
	var/turf/port_turf = get_turf(S.linked_port)
	if(ship.request_docking(S, null, instant = TRUE) == SDR_OK_ACCEPTED)
		TEST_FAIL("[label]: [ship.name] could dock with it through dynamic ports already in use")
		return

	// The ship leaving releases the dock, and leaves the other shuttle where it is
	if(check_release && ship.transit_port)
		// Its countdown only warns and closes the airlocks
		ship.docking_departure_scheduled(ship.transit_port)
		if(R.state != SDR_STATE_DOCKED || S.active_dock != R)
			TEST_FAIL("[label]: [ship.name] starting its departure countdown undocked it before [ship.name] moved")
		if(!ship.move_to_dock(ship.transit_port, ignore_innacuracy = TRUE))
			TEST_FAIL("[ship.name] couldn't move into transit")
			return
		if(R.state != SDR_STATE_ENDED || S.active_dock || ship.visiting_requests.len || R.pa.reserved_by || R.pb.reserved_by)
			TEST_FAIL("[label]: [ship.name] leaving didn't release the dock")
		if(get_turf(S.linked_port) != port_turf || S.current_port != R.dest)
			TEST_FAIL("[label]: moved when [ship.name] left")
		if(count_turfs(S) != turfs)
			TEST_FAIL("[label]: had [turfs] turfs while docked and [count_turfs(S)] after [ship.name] left")
		if(!ship.move_to_dock(ship.parking_port, ignore_innacuracy = TRUE))
			TEST_FAIL("[ship.name] couldn't move back to its parking port")
			return
		if(count_turfs(ship) != ship_turfs)
			TEST_FAIL("[label]: [ship.name] had [ship_turfs] turfs before it left and [count_turfs(ship)] after it came back")

	// Undocking ends the dock and deletes the temporary port
	var/obj/docking_port/destination/dock_port = R.dest
	if(!S.move_to_dock(home, ignore_innacuracy = TRUE))
		TEST_FAIL("[label]: couldn't undock and move back to [home.areaname]")
		return
	if(R.state != SDR_STATE_ENDED || S.active_dock || (R in ship.visiting_requests) || R.pa.reserved_by || R.pb.reserved_by)
		TEST_FAIL("[label]: undocking didn't release the dock")
	if(!QDELETED(dock_port) || S.temporary_destinations.len)
		TEST_FAIL("[label]: undocking left its temporary destination port behind")
	if(count_turfs(S) != turfs)
		TEST_FAIL("[label]: had [turfs] turfs before docking and [count_turfs(S)] after undocking")
	if(count_turfs(ship) != ship_turfs)
		TEST_FAIL("[label]: [ship.name] had [ship_turfs] turfs before it docked and [count_turfs(ship)] after it undocked")

	if(check_release && ship.transit_port)
		check_approach_called_off(S, ship, label)

// Flies S toward the ship for real, then has the ship start its own departure countdown before S leaves.
// The countdown alone must leave S's approach alone, since it can still be aborted. Once the ship's departure is
// committed, S's flight must be called off, and its countdown must then do nothing when it runs out.
/datum/unit_test/docking/ship_shuttle/proc/check_approach_called_off(datum/shuttle/S, datum/shuttle/ship, label)
	var/obj/docking_port/destination/home = S.current_port
	S.last_moved = world.time - S.cooldown - 1
	ship.last_moved = world.time - ship.cooldown - 1
	var/code = S.request_docking(ship, null, force = TRUE)
	if(code != SDR_OK_ACCEPTED)
		TEST_FAIL("[label]: couldn't start flying to [ship.name]: [S.dock_request_error_message(code)]")
		return
	var/datum/shuttle_dock_request/R = S.active_dock
	var/obj/docking_port/destination/dock_port = R?.dest
	if(!R || R.state != SDR_STATE_INBOUND || !dock_port || S.destination_port != dock_port || !S.moving)
		TEST_FAIL("[label]: the approach to [ship.name] didn't start its flight")
		S.cancel_flight()
		R?.end()
		return

	ship.travel_to(ship.transit_port)
	if(ship.destination_port != ship.transit_port)
		TEST_FAIL("[ship.name] couldn't start its departure countdown")
		S.cancel_flight()
		R.end()
		return
	if(R.state != SDR_STATE_INBOUND || S.destination_port != dock_port)
		TEST_FAIL("[label]: [ship.name] starting its departure countdown called off the approach before it was committed")
	// What actually_travel_to() does once the ship's countdown runs out
	ship.docking_departure_committed(ship.transit_port)
	if(R.state != SDR_STATE_ENDED || S.active_dock || ship.visiting_requests.len || R.pa.reserved_by || R.pb.reserved_by)
		TEST_FAIL("[label]: [ship.name] departing didn't call off its approach")
	if(S.destination_port || S.moving)
		TEST_FAIL("[label]: still flying to [ship.name] after the approach was called off")
	if(!S.can_move())
		TEST_FAIL("[label]: has to cool down after its approach was called off before it left")
	if(!QDELETED(dock_port) || S.temporary_destinations.len)
		TEST_FAIL("[label]: calling off the approach left its temporary destination port behind")
	ship.cancel_flight()
	if(S.current_port != home || ship.current_port != ship.parking_port)
		TEST_FAIL("[label]: calling off the approach moved a shuttle")
