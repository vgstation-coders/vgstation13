// Unit tests for the Odyssey alone. odyssey.dm includes this file, so they only run in Odyssey builds.
#if UNIT_TESTS_ENABLED

// Every job the Odyssey offers must spawn properly at roundstart: each roundstart slot gets a start landmark, by the same
// rule as /mob/new_player/proc/create_human(), on open ground with air, and the crewmember there gets their outfit.
// The whole crew must start in one vLevel, the one the Odyssey is docked in, and so must late joiners.
// Start landmarks named after jobs the Odyssey doesn't offer fail too, since nobody would ever spawn on them.
/datum/unit_test/odyssey_job_spawns
	uses_test_area = FALSE // It spawns the crew on the map's real landmarks, and the Odyssey has no test area
	var/list/mob/living/carbon/human/spawned = list()

/datum/unit_test/odyssey_job_spawns/start()
	var/datum/virtual_z/ship_vz = odyssey_shuttle?.current_port?.get_virtual_z()
	if(!ship_vz)
		TEST_FAIL("[odyssey_shuttle ? odyssey_shuttle.name : "the Odyssey"] isn't docked in a vLevel")
		return

	var/list/offered = list() // Title = job
	for(var/datum/job/J in job_master.occupations)
		offered[J.title] = J

	for(var/title in offered)
		var/datum/job/J = offered[title]
		if(J.spawns_from_edge)
			continue // Traders fly in from space to the Vox stations. They aren't crew.
		var/list/obj/effect/landmark/start/landmarks = list()
		for(var/obj/effect/landmark/start/S in landmarks_list)
			if(S.name == title)
				landmarks += S
		if(!landmarks.len)
			TEST_FAIL("[title] has no start landmark, so they'd spawn at the late join point")
			continue
		for(var/obj/effect/landmark/start/S in landmarks)
			check_spawn_turf(get_turf(S), "[title] start landmark", ship_vz)

		if(title in list("Cyborg", "AI", "Mobile MMI"))
			continue // Silicons are built on their landmark by create_roundstart_silicon(), with no outfit

		// Fill every roundstart slot the way the game does, then check each crewmember got their outfit
		var/slots = J.spawn_positions > 0 ? J.spawn_positions : landmarks.len
		var/shared = 0
		for(var/i in 1 to slots)
			var/obj/effect/landmark/start/S = pick_start(title)
			if(locate(/mob/living) in S.loc)
				shared++
			var/mob/living/carbon/human/H = new(S.loc)
			spawned += H
			H.mind = new /datum/mind("unit test [title] [i]")
			H.mind.current = H
			H.mind.assigned_role = title
			H.mind.role_alt_title = title
			J.equip(H, J.priority)
			if(H.loc != S.loc)
				TEST_FAIL("[title] #[i] was moved off their start landmark while being equipped")
			if(!H.get_item_by_slot(slot_wear_id))
				TEST_FAIL("[title] #[i] spawned without an ID")
			if(!H.get_item_by_slot(slot_w_uniform))
				TEST_FAIL("[title] #[i] spawned without a uniform")
		if(shared)
			world.log << "[type]: [title] has [slots] roundstart slots and [landmarks.len] start landmark\s, so [shared] would share one"

	// Late joiners arrive in the Odyssey's stasis bay
	if(!latejoin.len)
		TEST_FAIL("there are no late join points")
	for(var/turf/T in latejoin)
		check_spawn_turf(T, "late join point", ship_vz)

	// Landmarks nobody spawns on: jobs the Odyssey disables, or renames in odyssey/jobs.dm
	var/list/job_paths_by_title = list()
	for(var/path in subtypesof(/datum/job))
		if(ispath(path, /datum/job/alternate))
			continue
		var/datum/job/JP = path
		if(initial(JP.title) && initial(JP.faction) == "Station")
			job_paths_by_title[initial(JP.title)] = path
	for(var/obj/effect/landmark/start/S in landmarks_list)
		if(S.name in offered)
			continue
		var/job_path = job_paths_by_title[S.name]
		if(!job_path)
			continue // Not a job's landmark, like the lobby's
		var/datum/job/renamed
		for(var/datum/job/J in job_master.occupations)
			if(J.type == job_path)
				renamed = J
				break
		if(renamed)
			TEST_FAIL("the [S.name] start landmark in [get_area(S)] is never used, because the Odyssey calls that job [renamed.title]")
		else
			TEST_FAIL("the [S.name] start landmark in [get_area(S)] is never used, because the Odyssey doesn't offer that job")

	for(var/mob/living/carbon/human/H in spawned)
		var/list/stuff = get_contents_in_object(H, /obj/item)
		qdel(H)
		for(var/obj/item/I in stuff)
			if(!QDELETED(I))
				qdel(I)
	spawned.Cut()

// The start landmark create_human() would put the next crewmember of this rank on: a free one, or else any
/datum/unit_test/odyssey_job_spawns/proc/pick_start(rank)
	var/obj/effect/landmark/start/fallback
	for(var/obj/effect/landmark/start/S in landmarks_list)
		if(S.name != rank)
			continue
		if(locate(/mob/living) in S.loc)
			fallback = fallback || S
			continue
		return S
	return fallback

/datum/unit_test/odyssey_job_spawns/proc/check_spawn_turf(turf/T, label, datum/virtual_z/ship_vz)
	if(!T)
		TEST_FAIL("a [label] is off the map")
		return
	var/where = "[label] in [get_area(T)] ([T.x],[T.y])"
	var/datum/virtual_z/vz = T.get_virtual_z()
	if(vz != ship_vz)
		TEST_FAIL("the [where] is in [vz ? vz.name : "no vLevel"], not [ship_vz.name] with the Odyssey")
	if(T.density)
		TEST_FAIL("the [where] is inside a wall")
	for(var/obj/O in T)
		if(O.density && !(O.flow_flags & ON_BORDER))
			TEST_FAIL("the [where] is blocked by [O]")
			break
	var/datum/gas_mixture/air = T.return_air()
	var/pressure = air ? air.return_pressure() : 0
	if(pressure < WARNING_LOW_PRESSURE)
		TEST_FAIL("the [where] has [round(pressure)] kPa of air")

// In deep space the Odyssey takes three shuttles at once: the Cargo Freighter at its cargo bay, the Hospital Ship at its port
// airlock and the Research Vessel at its starboard airlock. The crew transfer shuttle shares the starboard airlock, so it
// won't fly there while a shuttle is docked at it, and no shuttle docks there while the transfer shuttle is at or flying to it.
/datum/unit_test/odyssey_docking
	uses_test_area = FALSE // It docks the map's real shuttles, and the Odyssey has no test area
	var/list/obj/docking_port/destination/homes = list() // Shuttle = where it waits in open space

/datum/unit_test/odyssey_docking/start()
	var/datum/shuttle/ship = odyssey_shuttle
	var/datum/shuttle/transfer = odyssey_transfer_shuttle
	if(!ship?.parking_port || !transfer)
		TEST_FAIL("the Odyssey or its transfer shuttle is missing")
		return
	var/obj/docking_port/shuttle/dynamic/starboard = locate(/obj/docking_port/shuttle/dynamic/odyssey_starboard) in ship.dynamic_ports
	var/obj/docking_port/destination/transfer_dock = locate(/obj/docking_port/destination/odyssey_transfer/transfer) in transfer.docking_ports
	if(!starboard || !transfer_dock)
		TEST_FAIL("the Odyssey has no [starboard ? "transfer shuttle dock" : "starboard airlock docking port"]")
		return

	var/list/start_ports = list()
	for(var/datum/shuttle/S in shuttles)
		start_ports[S] = S.current_port

	if(ship.current_port != ship.parking_port && !ship.move_to_dock(ship.parking_port, ignore_innacuracy = TRUE))
		TEST_FAIL("[ship.name] couldn't move to its parking port")
		return

	run_checks(ship, transfer, starboard, transfer_dock)

	// Put everything back
	for(var/datum/shuttle/S in list(cargo_shuttle, hospital_shuttle, research_vessel_shuttle))
		if(S.active_dock && homes[S])
			S.move_to_dock(homes[S], ignore_innacuracy = TRUE)
	if(transfer.destination_port)
		transfer.cancel_flight()
	var/obj/docking_port/destination/transfer_home = start_ports[transfer]
	if(transfer.current_port == transfer_dock && transfer_home && !QDELETED(transfer_home))
		transfer.move_to_dock(transfer_home, ignore_innacuracy = TRUE) // Before the Odyssey leaves and carries it along
	for(var/datum/shuttle/S in start_ports)
		var/obj/docking_port/destination/home = start_ports[S]
		if(!home || QDELETED(home) || S.current_port == home)
			continue
		if(!S.move_to_dock(home, ignore_innacuracy = TRUE))
			TEST_FAIL("Couldn't put [S.name] back at [home.areaname]")

/datum/unit_test/odyssey_docking/proc/run_checks(datum/shuttle/ship, datum/shuttle/transfer, obj/docking_port/shuttle/dynamic/starboard, obj/docking_port/destination/transfer_dock)
	// All three dock together
	if(!dock(cargo_shuttle, ship, "the cargo bay"))
		return
	if(!length(cargo_shuttle.active_dock.pb.shuttle_whitelist))
		TEST_FAIL("[cargo_shuttle.name] docked at [ship.name]'s [cargo_shuttle.active_dock.pb.name], not its cargo bay")
	if(!dock(hospital_shuttle, ship, "the port airlock"))
		return
	if(hospital_shuttle.active_dock.pb == starboard)
		TEST_FAIL("[hospital_shuttle.name] docked at the starboard airlock while the port airlock was free")
	if(!dock(research_vessel_shuttle, ship, "the starboard airlock, alongside [cargo_shuttle.name]"))
		return
	if(research_vessel_shuttle.active_dock.pb != starboard)
		TEST_FAIL("[research_vessel_shuttle.name] docked at [ship.name]'s [research_vessel_shuttle.active_dock.pb.name], not its starboard airlock")
		return

	// The transfer shuttle can't fly in on top of the Research Vessel
	transfer.last_moved = world.time - transfer.cooldown - 1
	transfer.travel_to(transfer_dock)
	if(transfer.destination_port)
		TEST_FAIL("[transfer.name] set off for its dock while [research_vessel_shuttle.name] was docked at the starboard airlock")
		transfer.cancel_flight()
	if(!research_vessel_shuttle.move_to_dock(homes[research_vessel_shuttle], ignore_innacuracy = TRUE) || research_vessel_shuttle.active_dock)
		TEST_FAIL("[research_vessel_shuttle.name] couldn't undock")
		return

	// Nothing docks at the starboard airlock while the transfer shuttle is flying to it, or docked there
	transfer.last_moved = world.time - transfer.cooldown - 1
	transfer.travel_to(transfer_dock)
	if(transfer.destination_port != transfer_dock)
		TEST_FAIL("[transfer.name] couldn't set off for its dock once the starboard airlock was free")
	else if(starboard.allows_shuttle(research_vessel_shuttle))
		TEST_FAIL("the starboard airlock docking port takes shuttles while [transfer.name] is flying to its dock there")
	transfer.cancel_flight()
	if(!transfer.move_to_dock(transfer_dock, ignore_innacuracy = TRUE))
		TEST_FAIL("[transfer.name] couldn't dock with [ship.name]")
		return
	research_vessel_shuttle.last_moved = world.time - research_vessel_shuttle.cooldown - 1
	if(research_vessel_shuttle.request_docking(ship, null, instant = TRUE) == SDR_OK_ACCEPTED)
		TEST_FAIL("[research_vessel_shuttle.name] docked at [research_vessel_shuttle.active_dock.pb.name] while [transfer.name] was at the starboard airlock")

// Moves S into open space if it isn't, then docks it with the ship. Returns TRUE if it docked.
/datum/unit_test/odyssey_docking/proc/dock(datum/shuttle/S, datum/shuttle/ship, where)
	var/obj/docking_port/destination/home = S.current_port
	if(!S.is_in_dockable_vlevel())
		home = S.parking_port || generate_parking_area(S)
		if(!home)
			TEST_FAIL("[S.name]: couldn't make it a parking vLevel")
			return FALSE
		S.add_dock(home)
		if(!S.move_to_dock(home, ignore_innacuracy = TRUE))
			TEST_FAIL("[S.name]: couldn't move it to open space")
			return FALSE
	homes[S] = home
	var/code = S.request_docking(ship, null, instant = TRUE)
	if(code != SDR_OK_ACCEPTED || !S.active_dock)
		TEST_FAIL("[S.name] couldn't dock with [ship.name] at [where]: [S.dock_request_error_message(code)]")
		return FALSE
	world.log << "[type]: [S.name] docked with [ship.name] at [S.active_dock.pb.name] ([S.active_dock.dock_location()])"
	return TRUE

// The Cargo Freighter's other end is Central Command's supply dock, which the chart shows as the NT Supply Depot: a fixed
// distance from the Reef, and closed to courses. The rest of Central Command stays off the chart. The freighter fits the
// dock's hangar, which comes back as it was when it leaves, and it won't leave with anyone aboard. A call takes the usual
// time to the Reef, and scales with the Odyssey's distance from the depot otherwise, never under the chart's shortest trip.
/datum/unit_test/odyssey_supply_depot
	uses_test_area = FALSE // It flies the map's real freighter, and the Odyssey has no test area

/datum/unit_test/odyssey_supply_depot/start()
	var/datum/shuttle/supply/S = cargo_shuttle
	var/datum/overmap/odyssey/OM = SSovermap?.overmap
	var/obj/docking_port/destination/centcom = locate(/obj/docking_port/destination/supply/centcom) in all_docking_ports
	if(!istype(OM) || !centcom || !S?.dock_station || !odyssey_shuttle?.overmap_ship)
		TEST_FAIL("the Odyssey's chart, Central Command's supply dock or the Cargo Freighter's Reef berth is missing")
		return
	if(S.dock_centcom != centcom)
		TEST_FAIL("[S.name] runs to [S.dock_centcom ? S.dock_centcom.areaname : "nowhere"], not Central Command's supply dock")
		return

	// On the chart, a fixed distance from the Reef and closed to courses. The Recall Jump's dock stays off the chart.
	var/datum/overmap_object/depot = OM.object_for_port(centcom)
	var/datum/overmap_object/reef = OM.object_for_port(S.dock_station)
	if(!istype(depot, /datum/overmap_object/poi/dock) || !reef)
		TEST_FAIL("[depot ? "the Reef" : "the NT Supply Depot"] isn't on the chart")
		return
	if(abs(depot.distance_to(reef) - OM.supply_depot_distance) > 0.01)
		TEST_FAIL("[depot.name] is [depot.distance_to(reef)] units from the Reef, not [OM.supply_depot_distance]")
	if(OM.object_for_port(odyssey_shuttle.dock_centcom))
		TEST_FAIL("the Recall Jump's dock at Central Command is on the chart")
	for(var/datum/shuttle/other in list(odyssey_shuttle, S))
		if(depot.can_host(other) || depot.resolve_port(other))
			TEST_FAIL("[other.name] can plot a course to [depot.name]")

	check_hangar(S, centcom)
	check_no_riders(S)
	check_call_time(S, OM, depot, reef)

/// The freighter lands in the dock's hangar without anything in the way, and the hangar comes back as it was after it leaves
/datum/unit_test/odyssey_supply_depot/proc/check_hangar(datum/shuttle/supply/S, obj/docking_port/destination/centcom)
	var/obj/docking_port/destination/start_port = S.current_port
	var/turf/port_turf = get_turf(S.linked_port)
	var/turf/landing = centcom.get_docking_turf()
	var/rotation = 0 // As move_to_dock() works it out: the Freighter turns to dock bow first
	if(S.can_rotate && S.linked_port.dir != turn(centcom.dir, 180))
		rotation = dir2angle(turn(centcom.dir, 180)) - dir2angle(S.linked_port.dir)
		if(rotation < 0)
			rotation += 360
	var/c = round(cos(rotation), 1)
	var/s = round(sin(rotation), 1)
	var/list/blocked = list()
	var/list/turf/footprint = list()
	for(var/area/A in S.linked_areas)
		for(var/turf/T in A)
			var/dx = T.x - port_turf.x
			var/dy = T.y - port_turf.y
			var/turf/dest = locate(landing.x + c * dx + s * dy, landing.y - s * dx + c * dy, landing.z)
			footprint[dest] = dest.type
			if(dest.density || (locate(/obj/machinery) in dest) || (locate(/obj/structure) in dest))
				blocked += "[dest.x],[dest.y]"
	if(blocked.len)
		TEST_FAIL("[S.name] doesn't fit [centcom.areaname]'s hangar: [blocked.len] turf\s in the way, at [jointext(blocked, " ")]")
		return
	var/hull = footprint.len
	if(!S.go_to_centcom() || S.current_port != centcom)
		TEST_FAIL("[S.name] couldn't land at [centcom.areaname]")
		return
	var/landed = 0
	for(var/area/A in S.linked_areas)
		for(var/turf/T in A)
			landed++
	if(landed != hull)
		TEST_FAIL("[S.name] has [landed] turfs at [centcom.areaname], not [hull]")
	if(!start_port || !S.move_to_dock(start_port, ignore_innacuracy = TRUE) || S.current_port != start_port)
		TEST_FAIL("[S.name] couldn't fly back from [centcom.areaname]")
		return
	for(var/turf/T in footprint)
		if(T.type != footprint[T])
			TEST_FAIL("[centcom.areaname]'s hangar has [T.type] at [T.x],[T.y] after [S.name] left, not [footprint[T]]")
			return

/// Like every supply shuttle, it won't leave with anyone in its hold or its ore processing
/datum/unit_test/odyssey_supply_depot/proc/check_no_riders(datum/shuttle/supply/S)
	var/list/turf/spots = list()
	for(var/area/A in S.linked_areas)
		for(var/turf/T in A)
			if(!T.density && !(locate(/obj/structure) in T) && !(locate(/obj/machinery) in T))
				spots[istype(A, /area/shuttle/supply/no_trade) ? "ore processing" : "hold"] = T
	if(spots.len < 2)
		TEST_FAIL("[S.name] has no free turf in its [spots["hold"] ? "ore processing" : "hold"]")
		return
	var/old_moving = SSsupply_shuttle.moving
	SSsupply_shuttle.moving = 0
	if(!SSsupply_shuttle.can_move())
		TEST_FAIL("[S.name] won't move with nobody aboard[SSsupply_shuttle.cant_move_reason ? ": [SSsupply_shuttle.cant_move_reason]" : ""]")
	for(var/where in spots)
		var/mob/living/carbon/human/rider = new(spots[where])
		rider.mind = new /datum/mind("unit test rider")
		if(SSsupply_shuttle.can_move())
			TEST_FAIL("[S.name] moves with someone in its [where]")
		qdel(rider)
	SSsupply_shuttle.moving = old_moving

/// A call to the Reef takes the base time; one out to the Odyssey scales with its distance from the depot
/datum/unit_test/odyssey_supply_depot/proc/check_call_time(datum/shuttle/supply/S, datum/overmap/OM, datum/overmap_object/depot, datum/overmap_object/reef)
	var/base = 2 MINUTES
	if(S.docks_with_ship())
		TEST_FAIL("[odyssey_shuttle.name] isn't at the Reef")
		return
	if(abs(S.call_time(base) - base) > 0.1)
		TEST_FAIL("A call to the Reef takes [S.call_time(base) / 10] s, not [base / 10] s")

	// Pretend the Odyssey left the Reef, and move its marker. An idle ship's marker follows its anchor, so let go of it.
	var/datum/overmap_object/ship/O = odyssey_shuttle.overmap_ship
	var/old_x = O.x
	var/old_y = O.y
	var/datum/overmap_object/old_anchor = O.anchor
	O.anchor = null
	var/old_home = S.ship_home_port
	S.ship_home_port = null
	var/list/cases = list(
		list("at the Reef's spot", reef.x, reef.y, base),
		list("twice as far from the depot as the Reef", 2 * reef.x - depot.x, 2 * reef.y - depot.y, base * 2),
		list("halfway from the Reef to the depot", (reef.x + depot.x) / 2, (reef.y + depot.y) / 2, base / 2),
		list("on top of the depot", depot.x, depot.y, OM.min_travel_time),
	)
	for(var/list/C in cases)
		O.x = C[2]
		O.y = C[3]
		var/took = S.call_time(base)
		if(abs(took - C[4]) > 0.1)
			TEST_FAIL("A call to [odyssey_shuttle.name] [C[1]] takes [took / 10] s, not [C[4] / 10] s")
	O.x = depot.x
	O.y = depot.y
	if(abs(S.call_time(10 SECONDS) - 10 SECONDS) > 0.1)
		TEST_FAIL("A 10 s call to [odyssey_shuttle.name] on top of the depot takes [S.call_time(10 SECONDS) / 10] s: the shortest-trip floor shouldn't lengthen it")
	O.x = old_x
	O.y = old_y
	O.anchor = old_anchor
	S.ship_home_port = old_home

// The Hospital Ship and the Research Vessel each run on their own grid, keep their own air, light every room, can hail and
// be hailed, and fit every Reef berth they can use alongside the other shuttles. The Cargo Freighter is powered and flies
// for free.
/datum/unit_test/odyssey_ship
	abstract_type = /datum/unit_test/odyssey_ship
	uses_test_area = FALSE // They check the map's real shuttles, and the Odyssey has no test area

/// The ships that run on their own grids
/datum/unit_test/odyssey_ship/proc/grid_ships()
	return list(hospital_shuttle, research_vessel_shuttle)

/// Every atom of `type` in S's areas
/datum/unit_test/odyssey_ship/proc/aboard(datum/shuttle/S, type)
	. = list()
	for(var/atom/A in S.shuttle_contents())
		if(istype(A, type))
			. += A

/// S's floor that someone can stand on: no window, machine or anything else dense on it
/datum/unit_test/odyssey_ship/proc/open_floor(datum/shuttle/S)
	. = list()
	for(var/turf/simulated/floor/F in S.shuttle_contents())
		if(F.density)
			continue
		var/blocked = FALSE
		for(var/obj/O in F)
			if(O.density && !(O.flow_flags & ON_BORDER))
				blocked = TRUE
				break
		if(!blocked)
			. += F

/datum/unit_test/odyssey_ship/proc/at(atom/A)
	return "[A.name] at [A.x],[A.y]"

/// Whether S, wherever it is now, would land on clear space at dock D, as a move there would place it, without
/// touching another shuttle. Clear is as add_dock_footprint() has it. S must not already be at D.
/datum/unit_test/odyssey_ship/proc/fits_at(datum/shuttle/S, obj/docking_port/destination/D)
	var/turf/old_pivot = get_turf(S.linked_port)
	var/turf/new_pivot = D.get_docking_turf()
	var/datum/virtual_z/vz = D.get_virtual_z()
	if(!old_pivot || !new_pivot || !vz)
		return FALSE
	var/rotation = 0 // As move_to_dock() works it out
	if(S.can_rotate && S.linked_port.dir != turn(D.dir, 180))
		rotation = dir2angle(turn(D.dir, 180)) - dir2angle(S.linked_port.dir)
		if(rotation < 0)
			rotation += 360
	var/list/shuttle_areas = list()
	var/list/blocked = list()
	S.get_docking_obstacles(shuttle_areas, blocked)
	var/list/visited = list()
	return S.add_dock_footprint(list(), old_pivot, new_pivot, rotation, vz, shuttle_areas, blocked, list(), visited)

/// Moves S to its parking spot in open space. Returns that port, or null if it couldn't.
/datum/unit_test/odyssey_ship/proc/park(datum/shuttle/S)
	var/obj/docking_port/destination/P = S.parking_port || generate_parking_area(S)
	if(!P)
		return null
	if(!(P in S.docking_ports))
		S.add_dock(P)
	if(S.current_port != P && !S.move_to_dock(P, ignore_innacuracy = TRUE))
		return null
	return P

/// Turfs of every shuttle but S, so a test can tell if S landed on one
/datum/unit_test/odyssey_ship/proc/other_hulls(datum/shuttle/S)
	. = list()
	for(var/datum/shuttle/other in shuttles)
		if(other != S && other.linked_area)
			.[other] = length(other.hull_turfs())

//////////////////////////////
// Power and engines
//////////////////////////////

// Nothing aboard is powered for free: the ship's APC runs off an SMES the ROSAs charge, and the ion banks charge off the
// same grid. Whatever generates power is wired into it. In open space with every panel out, the ROSAs make more than the
// machines use, so the SMES and the ion banks fill up. The ion banks lift the ship off a planet, and nothing flies drained.
/datum/unit_test/odyssey_ship/power/start()
	for(var/datum/shuttle/S in grid_ships())
		if(!S.linked_area)
			TEST_FAIL("[S.name] isn't on the map")
			continue
		check_not_free(S)
		var/obj/machinery/power/battery/smes/smes = check_wiring(S)
		check_budget(S, smes)
		check_engines(S)

/datum/unit_test/odyssey_ship/power/proc/check_not_free(datum/shuttle/S)
	for(var/area/A in S.linked_areas)
		if(!A.requires_power || A.always_unpowered)
			TEST_FAIL("[A.name] on [S.name] is powered for free")
		else if(!A.areaapc)
			TEST_FAIL("[A.name] on [S.name] has no APC")

/// The SMES, if it's wired up: ROSAs and generators into its input, its output to the APCs and the ion banks
/datum/unit_test/odyssey_ship/power/proc/check_wiring(datum/shuttle/S)
	var/list/smeses = aboard(S, /obj/machinery/power/battery/smes)
	if(smeses.len != 1)
		TEST_FAIL("[S.name] has [smeses.len] SMES units, not one")
		return null
	var/obj/machinery/power/battery/smes/smes = smeses[1]
	var/datum/powernet/grid = smes.get_powernet()
	var/datum/powernet/input = smes.terminal?.get_powernet()
	if(!grid)
		TEST_FAIL("[S.name]'s [at(smes)] has no cable knot under it for its output")
	if(!input)
		TEST_FAIL("[S.name]'s [at(smes)] has no input terminal on a cable")
	if(grid && grid == input)
		TEST_FAIL("[S.name]'s [at(smes)] has its input and output on one cable network")
	if(smes.chargemode == BATTERY_NO_CHARGE)
		TEST_FAIL("[S.name]'s [at(smes)] starts with its input off, so it never charges")
	if(!smes.online || smes.outputlevel <= 0)
		TEST_FAIL("[S.name]'s [at(smes)] starts with its output off")
	for(var/obj/machinery/power/apc/APC in aboard(S, /obj/machinery/power/apc))
		if(!APC.terminal || APC.terminal.get_powernet() != grid)
			TEST_FAIL("[S.name]'s [at(APC)] isn't on [smes.name]'s output")
	for(var/obj/machinery/power/ion_bank/B in aboard(S, /obj/machinery/power/ion_bank))
		if(B.get_powernet() != grid)
			TEST_FAIL("[S.name]'s [at(B)] isn't on [smes.name]'s output, so it can't charge")
	for(var/obj/machinery/power/rosa/R in aboard(S, /obj/machinery/power/rosa))
		if(!R.terminal || (R.stat & BROKEN))
			TEST_FAIL("[S.name]'s [at(R)] has no terminal")
		else if(R.terminal.get_powernet() != input)
			TEST_FAIL("[S.name]'s [at(R)] doesn't feed [smes.name]'s input")
	for(var/obj/machinery/power/port_gen/G in aboard(S, /obj/machinery/power/port_gen))
		if(!G.anchored)
			continue // A spare left loose, for the crew to bolt down over a knot if they need it
		var/datum/powernet/net = G.get_powernet()
		if(net != input && net != grid)
			TEST_FAIL("[S.name]'s [at(G)] is bolted down off the ship's grid")
	return smes

/// Panels R can roll out in open space: up to four, stopped by the first wall or dense thing aboard in front of it
/datum/unit_test/odyssey_ship/power/proc/panel_room(datum/shuttle/S, obj/machinery/power/rosa/R)
	. = 0
	var/turf/T = get_turf(R)
	for(var/i in 1 to 4)
		T = get_step(T, R.dir)
		if(!T)
			return
		if(S.has_area(get_area(T)))
			if(T.density)
				return
			for(var/obj/O in T)
				if(O.density)
					return
		.++

/// Power the machines the APC feeds use, on average: idle draw, or their active draw if they start active
/datum/unit_test/odyssey_ship/power/proc/apc_load(datum/shuttle/S)
	. = 0
	for(var/obj/machinery/M in aboard(S, /obj/machinery))
		if(istype(M, /obj/machinery/power))
			continue // On the grid itself, not behind the APC
		switch(M.use_power)
			if(MACHINE_POWER_USE_IDLE)
				. += M.idle_power_usage
			if(MACHINE_POWER_USE_ACTIVE)
				. += M.active_power_usage

/datum/unit_test/odyssey_ship/power/proc/check_budget(datum/shuttle/S, obj/machinery/power/battery/smes/smes)
	var/made = 0
	var/panels = 0
	for(var/obj/machinery/power/rosa/R in aboard(S, /obj/machinery/power/rosa))
		if(R.terminal)
			var/room = panel_room(S, R)
			panels += room
			made += room * 1000 // ROSA_PANEL_GENRATE_SPACE
	var/load = apc_load(S)
	var/bank_capacity = 0
	for(var/obj/machinery/power/ion_bank/B in aboard(S, /obj/machinery/power/ion_bank))
		bank_capacity += B.capacity
	var/spare = made - load
	world.log << "[type]: [S.name]: ROSAs make [made] W in open space ([panels] panels), machines use [load] W, [spare] W spare; [round(bank_capacity / 1e6, 0.1)] MJ of ion banks refill in [spare > 0 ? "[round(bank_capacity / spare / 60, 0.1)] min" : "never"]"
	if(spare <= 0)
		TEST_FAIL("[S.name]'s ROSAs make [made] W in open space, but its machines use [load] W")
	if(smes && smes.outputlevel < load)
		TEST_FAIL("[S.name]'s [smes.name] puts out [smes.outputlevel] W, under the [load] W its machines use")

/datum/unit_test/odyssey_ship/power/proc/check_engines(datum/shuttle/S)
	var/datum/overmap_object/ship/O = S.overmap_ship
	if(!O?.engine_driven || O.free_engines)
		TEST_FAIL("[S.name] isn't flying on its own engines")
		return
	var/list/banks = aboard(S, /obj/machinery/power/ion_bank)
	if(!banks.len)
		TEST_FAIL("[S.name] has no ion banks")
		return
	var/list/datum/ship_engine/engines = O.engines()
	if(engines.len != banks.len)
		TEST_FAIL("[S.name] counts [engines.len] engines, not its [banks.len] ion banks")
	for(var/datum/ship_engine/E in engines)
		if(E.status() != SHIP_ENGINE_OK)
			TEST_FAIL("[S.name]'s [at(E.holder)] isn't ready: [E.status_text()]")
	var/twr = O.thrust_to_weight()
	world.log << "[type]: [S.name]: [banks.len] ion banks, [O.thrust_now()] thrust, [O.mass()] floor tiles, thrust-to-weight [round(twr, 0.01)]"
	if(twr < SHIP_PLANET_MIN_TWR)
		TEST_FAIL("[S.name]'s thrust-to-weight ratio is [round(twr, 0.01)], under the [SHIP_PLANET_MIN_TWR] it needs to land on planets")

	// Drained, nothing flies
	var/list/charges = list()
	for(var/obj/machinery/power/ion_bank/B in banks)
		charges[B] = B.charge
		B.charge = 0
	if(O.thrust_now() > 0)
		TEST_FAIL("[S.name] has thrust with its ion banks drained")
	if(O.engines_allow_travel())
		TEST_FAIL("[S.name] can set out with its ion banks drained")
	for(var/obj/machinery/power/ion_bank/B in charges)
		B.charge = charges[B]

//////////////////////////////
// Air and pipes
//////////////////////////////

// Every room starts with breathable air. Every vent is fed from the air tank and every scrubber dumps into space, with no
// pipe left open anywhere aboard. The tank holds enough to refill some of the ship after a breach.
/datum/unit_test/odyssey_ship/air/start()
	for(var/datum/shuttle/S in grid_ships())
		if(!S.linked_area)
			TEST_FAIL("[S.name] isn't on the map")
			continue
		check_breathable(S)
		check_pipe_ends(S)
		check_supply(S)

/datum/unit_test/odyssey_ship/air/proc/check_breathable(datum/shuttle/S)
	var/list/bad = list()
	for(var/turf/F in open_floor(S))
		var/datum/gas_mixture/air = F.return_air()
		var/pressure = air ? air.return_pressure() : 0
		if(pressure < WARNING_LOW_PRESSURE || pressure > WARNING_HIGH_PRESSURE || air.partial_pressure(GAS_OXYGEN) < 16)
			bad += "[F.x],[F.y] ([round(pressure)] kPa)"
	if(bad.len)
		TEST_FAIL("[S.name] has [bad.len] floor tile\s without breathable air: [jointext(bad, ", ")]")

/datum/unit_test/odyssey_ship/air/proc/check_pipe_ends(datum/shuttle/S)
	var/list/open = list()
	for(var/obj/machinery/atmospherics/A in aboard(S, /obj/machinery/atmospherics))
		if(!A.anchored)
			continue
		for(var/d in cardinal)
			if((A.initialize_directions & d) && !A.findConnecting(d, A.get_layer_of_dir(d)))
				open += "[at(A)] ([dir2text(d)])"
			if((A.initialize_directions_he & d) && !A.findConnectingHE(d, A.get_layer_of_dir(d)))
				open += "[at(A)] ([dir2text(d)])"
	if(open.len)
		TEST_FAIL("[S.name] has [open.len] open pipe end\s: [jointext(open, ", ")]")

/// The atmospherics devices gas can reach from A: across pipes and open valves, up to the first other device each way
/datum/unit_test/odyssey_ship/air/proc/reach(obj/machinery/atmospherics/A)
	. = list()
	var/list/seen = list()
	seen[A] = TRUE
	var/list/queue = list(A)
	while(queue.len)
		var/obj/machinery/atmospherics/X = queue[queue.len]
		queue.len--
		for(var/d in cardinal)
			if(!(X.initialize_directions & d))
				continue
			var/obj/machinery/atmospherics/Y = X.findConnecting(d, X.get_layer_of_dir(d))
			if(!Y || seen[Y])
				continue
			seen[Y] = TRUE
			var/obj/machinery/atmospherics/binary/valve/V = Y
			if(istype(Y, /obj/machinery/atmospherics/pipe) || (istype(V) && V.open))
				queue += Y
			else
				. += Y

/datum/unit_test/odyssey_ship/air/proc/check_supply(datum/shuttle/S)
	var/list/tanks = list()
	var/reserve = 0
	for(var/obj/machinery/atmospherics/unary/tank/T in aboard(S, /obj/machinery/atmospherics/unary/tank))
		if(T.air_contents?.partial_pressure(GAS_OXYGEN) > 0)
			tanks += T
			reserve += T.air_contents.total_moles()
	if(!tanks.len)
		TEST_FAIL("[S.name] has no air tank")
		return
	var/inside = 0
	for(var/obj/machinery/atmospherics/unary/vent_pump/V in aboard(S, /obj/machinery/atmospherics/unary/vent_pump))
		if(!V.pump_direction)
			continue // A siphon
		var/list/fed_by = reach(V)
		if(istype(get_turf(V), /turf/space))
			// Outside, a vent that blows anything but scrubbed waste throws air away: an intake has to siphon
			if(!(locate(/obj/machinery/atmospherics/unary/vent_scrubber) in fed_by))
				TEST_FAIL("[S.name]'s [at(V)] blows out into space, so it never draws air in")
			continue
		inside++
		var/fed = FALSE
		for(var/obj/machinery/atmospherics/unary/tank/T in tanks)
			if(T in fed_by)
				fed = TRUE
		if(!fed)
			TEST_FAIL("[S.name]'s [at(V)] isn't fed from an air tank")
	if(!inside)
		TEST_FAIL("[S.name] has no air vents")
	for(var/obj/machinery/atmospherics/unary/vent_scrubber/V in aboard(S, /obj/machinery/atmospherics/unary/vent_scrubber))
		var/list/goes_to = reach(V)
		var/outlet = FALSE
		for(var/obj/machinery/atmospherics/unary/U in goes_to)
			if(U in tanks)
				TEST_FAIL("[S.name]'s [at(V)] scrubs into the air tank")
			if(istype(get_turf(U), /turf/space) && (istype(U, /obj/machinery/atmospherics/unary/vent) || istype(U, /obj/machinery/atmospherics/unary/vent_pump)))
				outlet = TRUE
		if(!outlet)
			TEST_FAIL("[S.name]'s [at(V)] doesn't dump into space")
	var/per_tile = ONE_ATMOSPHERE * CELL_VOLUME / (R_IDEAL_GAS_EQUATION * T20C)
	var/list/floor = open_floor(S)
	world.log << "[type]: [S.name]: [tanks.len] air tank\s with [round(reserve)] mol, enough to refill [round(reserve / per_tile)] of its [floor.len] open floor tiles"

//////////////////////////////
// Lights
//////////////////////////////

#define ODYSSEY_SHIP_MIN_LIGHT 0.2 // Darker than this, the tile reads as dark; maintenance spawns count 0.1 and under as dark

// Every tile someone can stand on is lit, with the ship's APC running the lights
/datum/unit_test/odyssey_ship/lights/start()
	for(var/datum/shuttle/S in grid_ships())
		if(!S.linked_area)
			TEST_FAIL("[S.name] isn't on the map")
			continue
		for(var/obj/machinery/light/L in aboard(S, /obj/machinery/light))
			if(L.current_bulb?.status == LIGHT_OK && !L.on)
				TEST_FAIL("[S.name]'s [at(L)] is off")
	flush_lighting()
	for(var/datum/shuttle/S in grid_ships())
		if(!S.linked_area)
			continue
		var/list/dark = list()
		var/list/floor = open_floor(S)
		var/total = 0
		for(var/turf/F in floor)
			var/lum = F.get_lumcount()
			total += lum
			if(lum < ODYSSEY_SHIP_MIN_LIGHT)
				dark += "[F.x],[F.y] ([round(lum, 0.01)])"
		world.log << "[type]: [S.name]: [floor.len] open floor tiles, average light [floor.len ? round(total / floor.len, 0.01) : 0], [dark.len] under [ODYSSEY_SHIP_MIN_LIGHT]"
		if(dark.len)
			TEST_FAIL("[S.name] has [dark.len] dark floor tile\s: [jointext(dark, ", ")]")

/// Runs the lighting subsystem until every queued light, corner and overlay is up to date
/datum/unit_test/odyssey_ship/lights/proc/flush_lighting()
	for(var/i in 1 to 20)
		if(!lighting_update_lights.len && !lighting_update_corners.len && !lighting_update_overlays.len)
			return
		SSlighting.fire(FALSE, FALSE)

#undef ODYSSEY_SHIP_MIN_LIGHT

//////////////////////////////
// Hailing
//////////////////////////////

// Each ship has a hailing console and pad that call from it, and spare Hail Pager Cartridges aboard that follow it. The
// chief medical officer's and research director's cartridges follow their department's ship wherever they're made.
/datum/unit_test/odyssey_ship/hailing/start()
	var/list/head_pdas = list()
	head_pdas[hospital_shuttle] = /obj/item/device/pda/heads/cmo
	head_pdas[research_vessel_shuttle] = /obj/item/device/pda/heads/rd
	for(var/datum/shuttle/S in grid_ships())
		if(!S.linked_area)
			TEST_FAIL("[S.name] isn't on the map")
			continue
		var/list/consoles = aboard(S, /obj/machinery/computer/hailing)
		if(!consoles.len)
			TEST_FAIL("[S.name] has no hailing console")
		for(var/obj/machinery/computer/hailing/C in consoles)
			if(C.get_ship() != S)
				TEST_FAIL("[S.name]'s [at(C)] calls from the [hail_ship_name(C.get_ship())]")
		if(!length(aboard(S, /obj/machinery/hologram/hailing_pad)))
			TEST_FAIL("[S.name] has no hailing pad")
		var/spares = 0
		for(var/obj/item/weapon/cartridge/cart in hail_cartridges)
			var/turf/T = get_turf(cart)
			if(!T || !S.has_area(T.loc))
				continue
			spares++
			if(cart.get_hail_shuttle() != S)
				TEST_FAIL("The [cart.name] at [T.x],[T.y] aboard [S.name] follows the [hail_ship_name(cart.get_hail_shuttle())]")
		if(!spares)
			TEST_FAIL("[S.name] has no spare Hail Pager Cartridge aboard")

		var/pda_type = head_pdas[S]
		var/obj/item/device/pda/P = new pda_type(null) // Made off any ship
		var/obj/item/weapon/cartridge/head_cart = P.cartridge
		if(!head_cart?.has_hail_alerts())
			TEST_FAIL("The [P.name]'s cartridge has no Hail Alerts")
		else if(head_cart.get_hail_shuttle() != S)
			TEST_FAIL("The [P.name]'s Hail Alerts follow the [hail_ship_name(head_cart.get_hail_shuttle())], not [S.name]")
		qdel(P)

//////////////////////////////
// Reef berths
//////////////////////////////

// Each ship fits every Reef berth it can use with every other shuttle at its own Reef berth, and with the other ship at
// any of its berths too. Then it flies to each and back without landing on anything.
/datum/unit_test/odyssey_ship/reef_berths/start()
	var/list/start_ports = list()
	for(var/datum/shuttle/S in shuttles)
		start_ports[S] = S.current_port
	for(var/datum/shuttle/S in grid_ships())
		if(!S.linked_area)
			TEST_FAIL("[S.name] isn't on the map")
			continue
		var/list/docks = reef_docks(S)
		if(docks.len < 2)
			TEST_FAIL("[S.name] can only dock at [docks.len] Reef berth\s")
		if(!park(S))
			TEST_FAIL("[S.name] couldn't fly out to open space")
			continue
		for(var/obj/docking_port/destination/D in docks)
			if(!fits_at(S, D))
				TEST_FAIL("[S.name] doesn't fit [D.areaname] with the other shuttles at their Reef berths")
		for(var/datum/shuttle/T in grid_ships() - S)
			for(var/obj/docking_port/destination/DT in reef_docks(T))
				if(DT == start_ports[T])
					continue
				if(!T.move_to_dock(DT, ignore_innacuracy = TRUE))
					TEST_FAIL("[T.name] couldn't fly to [DT.areaname]")
					continue
				for(var/obj/docking_port/destination/D in docks)
					if(!D.docked_with && !fits_at(S, D))
						TEST_FAIL("[S.name] doesn't fit [D.areaname] while [T.name] is at [DT.areaname]")
				T.move_to_dock(start_ports[T], ignore_innacuracy = TRUE)
		// Flies to each berth, landing on nothing else
		for(var/obj/docking_port/destination/D in docks)
			var/list/before = other_hulls(S)
			if(!S.move_to_dock(D, ignore_innacuracy = TRUE) || S.current_port != D)
				TEST_FAIL("[S.name] couldn't fly to [D.areaname]")
				continue
			var/list/after = other_hulls(S)
			for(var/datum/shuttle/other in before)
				if(after[other] != before[other])
					TEST_FAIL("[S.name] landed on [other.name] at [D.areaname]")
		var/obj/docking_port/destination/home = start_ports[S]
		if(S.current_port != home && !S.move_to_dock(home, ignore_innacuracy = TRUE))
			TEST_FAIL("Couldn't put [S.name] back at [home.areaname]")

/// The berths at the Reef S can use
/datum/unit_test/odyssey_ship/reef_berths/proc/reef_docks(datum/shuttle/S)
	. = list()
	for(var/obj/docking_port/destination/reef/D in S.docking_ports)
		. += D

//////////////////////////////
// Cargo Freighter
//////////////////////////////

// The freighter needs no power: its areas are powered for free, and its propulsion and pre-heaters count as free engines,
// which never run dry. It fits its Reef berth with the Odyssey docked. odyssey_docking and odyssey_supply_depot fly it to
// the Odyssey's cargo bay and Central Command's supply dock.
/datum/unit_test/odyssey_ship/freighter/start()
	var/datum/shuttle/supply/S = cargo_shuttle
	if(!S?.linked_area)
		TEST_FAIL("[S ? S.name : "The Cargo Freighter"] isn't on the map")
		return
	for(var/area/A in S.linked_areas)
		if(A.requires_power)
			TEST_FAIL("[A.name] on [S.name] needs power")
	for(var/obj/machinery/M in aboard(S, /obj/machinery))
		if(M.stat & NOPOWER)
			TEST_FAIL("[S.name]'s [at(M)] has no power")
	if(length(aboard(S, /obj/machinery/power/ion_bank)) || length(aboard(S, /obj/machinery/power/apc)))
		TEST_FAIL("[S.name] has machines that run on a grid")

	var/datum/overmap_object/ship/O = S.overmap_ship
	if(!O?.engine_driven || !O.free_engines)
		TEST_FAIL("[S.name] isn't flying on free engines")
		return
	var/heaters = 0
	for(var/obj/structure/shuttle/engine/heater/H in aboard(S, /obj/structure/shuttle/engine/heater))
		if(!istype(H, /obj/structure/shuttle/engine/heater/DIY))
			heaters++
	var/list/datum/ship_engine/engines = O.engines()
	if(!heaters || engines.len != heaters)
		TEST_FAIL("[S.name] counts [engines.len] engines for its [heaters] pre-heaters")
		return
	var/full = O.thrust_now()
	for(var/datum/ship_engine/E in engines)
		E.burn(10 HOURS / 10)
	if(O.thrust_now() != full || full != heaters * FREE_ENGINE_THRUST)
		TEST_FAIL("[S.name]'s free engines give [O.thrust_now()] thrust after ten hours of flight, not [heaters * FREE_ENGINE_THRUST]")
	world.log << "[type]: [S.name]: [heaters] free engines, [full] thrust, [O.mass()] floor tiles, thrust-to-weight [round(O.thrust_to_weight(), 0.01)]"
	if(O.thrust_to_weight() < SHIP_PLANET_MIN_TWR)
		TEST_FAIL("[S.name]'s thrust-to-weight ratio is [round(O.thrust_to_weight(), 0.01)]")

	// It fits its Reef berth with the Odyssey docked
	var/obj/docking_port/destination/berth = S.dock_station
	if(S.current_port != berth)
		TEST_FAIL("[S.name] isn't at its Reef berth")
		return
	if(!park(S))
		TEST_FAIL("[S.name] couldn't fly out to open space")
		return
	if(!fits_at(S, berth))
		TEST_FAIL("[S.name] doesn't fit [berth.areaname] with the other shuttles at their Reef berths")
	var/list/before = other_hulls(S)
	if(!S.move_to_dock(berth, ignore_innacuracy = TRUE) || S.current_port != berth)
		TEST_FAIL("[S.name] couldn't fly back to [berth.areaname]")
		return
	var/list/after = other_hulls(S)
	for(var/datum/shuttle/other in before)
		if(after[other] != before[other])
			TEST_FAIL("[S.name] landed on [other.name] at [berth.areaname]")

#endif
