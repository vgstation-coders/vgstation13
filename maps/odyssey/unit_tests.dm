// Unit tests for the Odyssey alone. odyssey.dm includes this file, so they only run in Odyssey builds.
#if UNIT_TESTS_ENABLED

// Every job the Odyssey offers must spawn properly at roundstart: each roundstart slot gets a start landmark, by the same
// rule as /mob/new_player/proc/create_human(), on open ground with air, and the crewmember there gets their outfit.
// The whole crew must start in one vLevel, the one the Odyssey is docked in, and so must late joiners.
// Start landmarks named after jobs the Odyssey doesn't offer fail too, since nobody would ever spawn on them.
/datum/unit_test/odyssey_job_spawns
	var/list/mob/living/carbon/human/spawned = list()

/datum/unit_test/odyssey_job_spawns/start()
	var/datum/virtual_z/ship_vz = odyssey_shuttle?.current_port?.get_virtual_z()
	if(!ship_vz)
		fail("[odyssey_shuttle ? odyssey_shuttle.name : "the Odyssey"] isn't docked in a vLevel")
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
			fail("[title] has no start landmark, so they'd spawn at the late join point")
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
				fail("[title] #[i] was moved off their start landmark while being equipped")
			if(!H.get_item_by_slot(slot_wear_id))
				fail("[title] #[i] spawned without an ID")
			if(!H.get_item_by_slot(slot_w_uniform))
				fail("[title] #[i] spawned without a uniform")
		if(shared)
			world.log << "[type]: [title] has [slots] roundstart slots and [landmarks.len] start landmark\s, so [shared] would share one"

	// Late joiners arrive in the Odyssey's stasis bay
	if(!latejoin.len)
		fail("there are no late join points")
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
			fail("the [S.name] start landmark in [get_area(S)] is never used, because the Odyssey calls that job [renamed.title]")
		else
			fail("the [S.name] start landmark in [get_area(S)] is never used, because the Odyssey doesn't offer that job")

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
		fail("a [label] is off the map")
		return
	var/where = "[label] in [get_area(T)] ([T.x],[T.y])"
	var/datum/virtual_z/vz = T.get_virtual_z()
	if(vz != ship_vz)
		fail("the [where] is in [vz ? vz.name : "no vLevel"], not [ship_vz.name] with the Odyssey")
	if(T.density)
		fail("the [where] is inside a wall")
	for(var/obj/O in T)
		if(O.density && !(O.flags & ON_BORDER))
			fail("the [where] is blocked by [O]")
			break
	var/datum/gas_mixture/air = T.return_air()
	var/pressure = air ? air.return_pressure() : 0
	if(pressure < WARNING_LOW_PRESSURE)
		fail("the [where] has [round(pressure)] kPa of air")

#endif
