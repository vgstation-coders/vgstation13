var/global/datum/shuttle/supply/cargo_shuttle = new(starting_area = /area/shuttle/supply)

/datum/shuttle/supply
	name = "supply shuttle"

	var/obj/docking_port/destination/dock_centcom
	var/obj/docking_port/destination/dock_station

	// On maps where the station is a ship that flies around (the Odyssey), the supply shuttle flies out and docks
	// alongside that ship (see code/datums/docking.dm) wherever it's parked in open space. While the ship sits at
	// ship_home_port, the supply shuttle uses dock_station instead.
	var/datum/shuttle/serves_ship = null
	var/obj/docking_port/destination/ship_home_port = null

	// Where bought crates appear, if not in the shuttle's hold. The Odyssey's Cargo Freighter has its orders delivered
	// to a warehouse floor at dock_centcom as soon as they're approved, for the crew to fly out and load.
	var/area/order_area = null

	// If set, crew can ride along while the shuttle is called or sent. Otherwise it won't move with anyone aboard.
	var/carries_passengers = FALSE

	pre_flight_delay = 0
	destroy_everything = 1 //The cargo shuttle should never be cancelled because of something in the way
	cooldown = 0

	stable = 1 //Don't stun everyone and don't throw anything when moving

/datum/shuttle/supply/is_special()
	return 1

/datum/shuttle/supply/initialize()
	.=..()
	dock_centcom = add_dock(/obj/docking_port/destination/supply/centcom)
	dock_station = add_dock(/obj/docking_port/destination/supply/station)

// True if going to the station means docking alongside serves_ship rather than going to dock_station
/datum/shuttle/supply/proc/docks_with_ship()
	return serves_ship && (!ship_home_port || serves_ship.current_port != ship_home_port)

// Why the shuttle can't go to the station right now, or null if it can
/datum/shuttle/supply/proc/station_unreachable_reason()
	if(!docks_with_ship())
		return null
	if(serves_ship.moving || !serves_ship.is_in_dockable_vlevel())
		return "[serves_ship.name] must be docked at its home port or holding position in open space for [name] to reach it."
	if(pending_request || serves_ship.pending_request)
		return "[serves_ship.name] is answering another docking request."
	var/code = check_docking_with(serves_ship, TRUE)
	if(code)
		return "[name] can't dock with [serves_ship.name]: [dock_request_error_message(code)]"
	var/list/errors = list(SDR_ERR_NO_COMPATIBLE_PORT)
	if(!find_dock_pair(serves_ship, errors))
		return "[name] can't dock with [serves_ship.name]: [dock_request_error_message(errors[1])]"
	return null

// Moves the shuttle to the station. Returns TRUE if it got there.
/datum/shuttle/supply/proc/go_to_station()
	if(docks_with_ship())
		return request_docking(serves_ship, null, force = TRUE, instant = TRUE) == SDR_OK_ACCEPTED
	if(!dock_station)
		return FALSE
	return move_to_dock(dock_station)

// Moves the shuttle back to Central Command. Returns TRUE if it got there.
/datum/shuttle/supply/proc/go_to_centcom()
	if(!dock_centcom)
		return FALSE
	return move_to_dock(dock_centcom)

// shuttle_contents() without the no_trade areas: what gets sold, and where bought crates appear
/datum/shuttle/supply/proc/trade_contents()
	. = list()
	for(var/area/A in linked_areas)
		if(!istype(A, /area/shuttle/supply/no_trade))
			. += A.contents

/datum/shuttle/supply/proc/has_trade_area(area/A)
	return has_area(A) && !istype(A, /area/shuttle/supply/no_trade)

// The turfs bought crates can appear on: order_area if set, otherwise the hold
/datum/shuttle/supply/proc/order_turfs()
	. = list()
	if(order_area)
		for(var/turf/T in order_area)
			. += T
		return
	for(var/turf/T in trade_contents())
		. += T

// True if AM is, holds or has buckled a mob that is or was player-controlled. Passengers and anything they're in are never sold.
/proc/is_supply_passenger(atom/movable/AM)
	if(ismob(AM))
		var/mob/M = AM
		if(M.key || M.ckey || M.mind)
			return TRUE
	for(var/mob/M in get_contents_in_object(AM, /mob))
		if(M.key || M.ckey || M.mind)
			return TRUE
	for(var/mob/M in AM.locked_atoms)
		if(M.key || M.ckey || M.mind)
			return TRUE
	return FALSE

/obj/docking_port/destination/supply/centcom
	areaname = "centcom loading bay"

/obj/docking_port/destination/supply/station
	areaname = "cargo bay"

// Parts of the supply shuttle whose contents are never sold, and where bought crates never appear, like a crew cabin.
/area/shuttle/supply/no_trade
	name = "supply shuttle cabin"
