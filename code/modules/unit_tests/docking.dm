// Shuttle-to-shuttle docking. See code/datums/docking.dm.

/datum/unit_test/docking/start()

// Every shuttle that allows docking must be able to dock alongside the map's ship (map.ship_shuttle, like the Odyssey
// or the Theseus) while the ship sits at its parking port, and undock again without either hull losing turfs.
// The first one docks while both are adrift, and stays put while the ship leaves without it. Maps without a ship skip this test.
/datum/unit_test/docking/ship_shuttle/start()
	var/datum/shuttle/ship = map.ship_shuttle
	if(!ship)
		world.log << "[type]: skipped, [map.nameLong] has no ship shuttle"
		return
	if(ship.dockability == SHUTTLE_DOCKING_PROHIBITED)
		fail("[ship.name] doesn't allow docking")
		return
	if(!ship.dynamic_ports.len)
		fail("[ship.name] has no dynamic docking ports")
		return
	if(!ship.parking_port)
		fail("[ship.name] has no parking port")
		return

	// Where everything started, to put it all back afterwards
	var/list/start_ports = list()
	for(var/datum/shuttle/S in shuttles)
		start_ports[S] = S.current_port

	if(ship.current_port != ship.parking_port && !ship.move_to_dock(ship.parking_port, ignore_innacuracy = TRUE))
		fail("[ship.name] couldn't move to its parking port")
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

	for(var/datum/shuttle/S in start_ports)
		var/obj/docking_port/destination/home = start_ports[S]
		if(!home || QDELETED(home) || S.current_port == home)
			continue
		if(!S.move_to_dock(home, ignore_innacuracy = TRUE))
			fail("Couldn't put [S.name] back at [home.areaname]")

/datum/unit_test/docking/ship_shuttle/proc/count_turfs(datum/shuttle/S)
	. = 0
	for(var/turf/T in S.shuttle_contents())
		. += 1

/datum/unit_test/docking/ship_shuttle/proc/check_docking(datum/shuttle/S, datum/shuttle/ship, ship_turfs, check_release)
	var/label = "[S.name] ([S.type])"

	// It has to be parked in open space to dock, so give it a parking vLevel of its own if it isn't
	var/obj/docking_port/destination/home = S.current_port
	if(!S.is_in_dockable_vlevel())
		home = S.parking_port || generate_parking_area(S)
		if(!home)
			fail("[label]: couldn't make it a parking vLevel")
			return
		S.add_dock(home)
		if(!S.move_to_dock(home, ignore_innacuracy = TRUE))
			fail("[label]: couldn't move it to open space")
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
				fail("[adrift.name]: adrift in open space, but not counted as parked there")

	var/code = S.request_docking(ship, null, instant = TRUE)
	if(code != SDR_OK_ACCEPTED)
		fail("[label], [size[1]]x[size[2]] tiles: couldn't dock with [ship.name]: [S.dock_request_error_message(code)]")
		return
	var/datum/shuttle_dock_request/R = S.active_dock
	if(!R || R.state != SDR_STATE_DOCKED || S.current_port != R.dest || !(R in ship.visiting_requests))
		fail("[label]: docking succeeded, but it isn't docked with [ship.name]")
		return
	world.log << "[type]: [label], [size[1]]x[size[2]] tiles, docked with [ship.name] at [R.dock_location()]"

	if(get_turf(R.pa) != get_step(R.pb, R.pb.dir) || R.pa.dir != turn(R.pb.dir, 180))
		fail("[label]: its dynamic port isn't against [ship.name]'s")
	if(R.pa.reserved_by != R || R.pb.reserved_by != R)
		fail("[label]: the dynamic ports aren't reserved while docked")
	var/turfs_docked = count_turfs(S)
	if(turfs_docked != turfs)
		fail("[label]: had [turfs] turfs before docking and [turfs_docked] after")
	if(count_turfs(ship) != ship_turfs)
		fail("[label]: [ship.name] had [ship_turfs] turfs before it docked and [count_turfs(ship)] after")
	var/datum/virtual_z/vz = ship.parking_port.get_virtual_z()
	for(var/turf/T in S.shuttle_contents())
		if(T.z != vz.z() || min(T.x - vz.x_min, vz.x_max - T.x, T.y - vz.y_min, vz.y_max - T.y) <= TRANSITIONEDGE)
			fail("[label]: docked with part of its hull outside [ship.name]'s parking vLevel or within TRANSITIONEDGE of its edge")
			break

	// The ports are taken, so nothing else docks there
	var/turf/port_turf = get_turf(S.linked_port)
	if(ship.request_docking(S, null, instant = TRUE) == SDR_OK_ACCEPTED)
		fail("[label]: [ship.name] could dock with it through dynamic ports already in use")
		return

	// The ship leaving releases the dock, and leaves the other shuttle where it is
	if(check_release && ship.transit_port)
		// Its countdown only warns and closes the airlocks
		ship.docking_departure_scheduled(ship.transit_port)
		if(R.state != SDR_STATE_DOCKED || S.active_dock != R)
			fail("[label]: [ship.name] starting its departure countdown undocked it before [ship.name] moved")
		if(!ship.move_to_dock(ship.transit_port, ignore_innacuracy = TRUE))
			fail("[ship.name] couldn't move into transit")
			return
		if(R.state != SDR_STATE_ENDED || S.active_dock || ship.visiting_requests.len || R.pa.reserved_by || R.pb.reserved_by)
			fail("[label]: [ship.name] leaving didn't release the dock")
		if(get_turf(S.linked_port) != port_turf || S.current_port != R.dest)
			fail("[label]: moved when [ship.name] left")
		if(count_turfs(S) != turfs)
			fail("[label]: had [turfs] turfs while docked and [count_turfs(S)] after [ship.name] left")
		if(!ship.move_to_dock(ship.parking_port, ignore_innacuracy = TRUE))
			fail("[ship.name] couldn't move back to its parking port")
			return
		if(count_turfs(ship) != ship_turfs)
			fail("[label]: [ship.name] had [ship_turfs] turfs before it left and [count_turfs(ship)] after it came back")

	// Undocking ends the dock and deletes the temporary port
	var/obj/docking_port/destination/dock_port = R.dest
	if(!S.move_to_dock(home, ignore_innacuracy = TRUE))
		fail("[label]: couldn't undock and move back to [home.areaname]")
		return
	if(R.state != SDR_STATE_ENDED || S.active_dock || (R in ship.visiting_requests) || R.pa.reserved_by || R.pb.reserved_by)
		fail("[label]: undocking didn't release the dock")
	if(!QDELETED(dock_port) || S.temporary_destinations.len)
		fail("[label]: undocking left its temporary destination port behind")
	if(count_turfs(S) != turfs)
		fail("[label]: had [turfs] turfs before docking and [count_turfs(S)] after undocking")
	if(count_turfs(ship) != ship_turfs)
		fail("[label]: [ship.name] had [ship_turfs] turfs before it docked and [count_turfs(ship)] after it undocked")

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
		fail("[label]: couldn't start flying to [ship.name]: [S.dock_request_error_message(code)]")
		return
	var/datum/shuttle_dock_request/R = S.active_dock
	var/obj/docking_port/destination/dock_port = R?.dest
	if(!R || R.state != SDR_STATE_INBOUND || !dock_port || S.destination_port != dock_port || !S.moving)
		fail("[label]: the approach to [ship.name] didn't start its flight")
		S.cancel_flight()
		R?.end()
		return

	ship.travel_to(ship.transit_port)
	if(ship.destination_port != ship.transit_port)
		fail("[ship.name] couldn't start its departure countdown")
		S.cancel_flight()
		R.end()
		return
	if(R.state != SDR_STATE_INBOUND || S.destination_port != dock_port)
		fail("[label]: [ship.name] starting its departure countdown called off the approach before it was committed")
	// What actually_travel_to() does once the ship's countdown runs out
	ship.docking_departure_committed(ship.transit_port)
	if(R.state != SDR_STATE_ENDED || S.active_dock || ship.visiting_requests.len || R.pa.reserved_by || R.pb.reserved_by)
		fail("[label]: [ship.name] departing didn't call off its approach")
	if(S.destination_port || S.moving)
		fail("[label]: still flying to [ship.name] after the approach was called off")
	if(!QDELETED(dock_port) || S.temporary_destinations.len)
		fail("[label]: calling off the approach left its temporary destination port behind")
	ship.cancel_flight()
	if(S.current_port != home || ship.current_port != ship.parking_port)
		fail("[label]: calling off the approach moved a shuttle")
