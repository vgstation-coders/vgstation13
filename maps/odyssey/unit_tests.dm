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
		if(O.density && !(O.flags & ON_BORDER))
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

#endif
