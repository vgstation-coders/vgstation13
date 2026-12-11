// Tests for the ship's acting captain, command prompts and the ship's name.
// See code/datums/command_prompt.dm and code/datums/ship_name.dm.

// A crewmember with job_type's job on this map, or the given assigned_role. Null if this map has no such job.
/proc/make_ship_command_test_crew(job_type, key, turf/T)
	var/title = job_type
	if(ispath(job_type, /datum/job))
		title = null
		for(var/datum/job/J in job_master.occupations)
			if(istype(J, job_type))
				title = J.title
				break
		if(!title)
			return
	var/mob/living/carbon/human/H = new(T)
	var/datum/mind/M = new(key)
	M.current = H
	M.assigned_role = title
	H.mind = M
	return H

/datum/command_prompt/unit_test
	var/list/test_candidates = list()
	var/answers = 0

/datum/command_prompt/unit_test/get_candidates()
	return test_candidates

/datum/command_prompt/unit_test/ask(mob/user)
	answers++
	return TRUE

/datum/ship_name_test_follower
	var/label

/datum/ship_name_test_follower/name_after_ship()
	label = "[map.get_ship_name()] test console"

// The acting captain goes down the command order, then to whoever readied up first.
/datum/unit_test/acting_captain/start()
	var/list/old_ready_order = global.ready_order
	var/mob/captain = make_ship_command_test_crew(/datum/job/captain, "ut_captain", run_loc_bottom_left)
	var/mob/first_mate = make_ship_command_test_crew(/datum/job/hop, "ut_first_mate", run_loc_bottom_left)
	var/mob/chief_engineer = make_ship_command_test_crew(/datum/job/chief_engineer, "ut_chief_engineer", run_loc_bottom_left)
	var/mob/research_director = make_ship_command_test_crew(/datum/job/rd, "ut_research_director", run_loc_bottom_left) // None on the Odyssey
	var/mob/early = make_ship_command_test_crew(/datum/job/assistant, "ut_early", run_loc_bottom_left)
	var/mob/late = make_ship_command_test_crew(/datum/job/assistant, "ut_late", run_loc_bottom_left)
	var/mob/outsider = make_ship_command_test_crew("MODE", "ut_outsider", run_loc_bottom_left) // An off-station antag
	var/mob/trader = make_ship_command_test_crew(/datum/job/trader, "ut_trader", run_loc_bottom_left) // Not crew. Only on maps with traders.
	if(!captain || !first_mate || !chief_engineer || !early)
		fail("This map is missing the captain, the first mate, the chief engineer or the assistant")
		return
	var/list/crew = list(late, early, outsider, chief_engineer, first_mate, captain)
	if(research_director)
		crew += research_director
	global.ready_order = list(ckey(outsider.mind.key))
	if(trader)
		crew += trader
		global.ready_order += ckey(trader.mind.key)
	global.ready_order += list(ckey(early.mind.key), ckey(late.mind.key))

	check(crew, captain, "with everyone aboard")
	captain.stat = DEAD
	check(crew, first_mate, "with the captain dead")
	crew -= first_mate
	check(crew, chief_engineer, "with no first mate")
	chief_engineer.stat = DEAD
	if(research_director)
		check(crew, research_director, "with no captain, first mate or chief engineer")
		crew -= research_director
	check(crew, early, "with no command staff")
	global.ready_order -= ckey(early.mind.key)
	check(crew, late, "once the first to ready up unreadied")
	captain.stat = CONSCIOUS
	check(crew, captain, "once the captain is back")
	check(list(outsider), null, "with only an off-station antag")
	if(trader)
		check(list(trader), null, "with only a trader")

	global.ready_order = old_ready_order

/datum/unit_test/acting_captain/proc/check(list/candidates, mob/expected, situation)
	var/mob/got = get_acting_captain(candidates)
	if(got != expected)
		fail("Acting captain [situation]: expected [expected ? expected.mind.key : "nobody"], got [got ? got.mind.key : "nobody"]")

// A command prompt's alert follows the acting captain, and only its holder can answer it.
/datum/unit_test/command_prompt/start()
	var/list/old_ready_order = global.ready_order
	var/mob/deckhand = make_ship_command_test_crew(/datum/job/assistant, "ut_deckhand", run_loc_bottom_left)
	var/mob/captain = make_ship_command_test_crew(/datum/job/captain, "ut_captain", run_loc_bottom_left)
	global.ready_order = list(ckey(deckhand.mind.key))
	var/datum/command_prompt/unit_test/prompt = new
	prompt.test_candidates = list(deckhand)

	prompt.refresh()
	check_holder(prompt, deckhand, list(captain), "with only a deckhand who readied up")
	prompt.test_candidates += captain // Joins late
	prompt.refresh()
	check_holder(prompt, captain, list(deckhand), "once the captain joined late")
	prompt.clicked(deckhand)
	if(prompt.answers)
		fail("Someone who doesn't hold the prompt answered it")
	captain.stat = DEAD
	prompt.refresh()
	check_holder(prompt, deckhand, list(captain), "once the captain died")
	deckhand.clear_alert(prompt.category)
	prompt.refresh()
	check_holder(prompt, deckhand, list(captain), "after its alert was cleared")
	prompt.clicked(deckhand)
	if(prompt.answers != 1 || !prompt.closed)
		fail("Answering the prompt didn't close it")
	if(deckhand.alerts[prompt.category])
		fail("The prompt's alert stayed after it was answered")
	prompt.refresh()
	if(prompt.holder)
		fail("A closed prompt was handed out again")

	qdel(prompt)
	global.ready_order = old_ready_order

/datum/unit_test/command_prompt/proc/check_holder(datum/command_prompt/prompt, mob/expected, list/others, situation)
	if(prompt.holder != expected)
		fail("Prompt holder [situation]: expected [expected.mind.key], got [prompt.holder ? prompt.holder.mind.key : "nobody"]")
	if(!istype(expected.alerts[prompt.category], /obj/abstract/screen/alert/command_prompt))
		fail("[expected.mind.key] holds the prompt [situation] but has no alert")
	for(var/mob/M in others)
		if(M.alerts[prompt.category])
			fail("[M.mind.key] still has the prompt's alert [situation]")

// The ship's name: picked from the map's list, sanitized, renamed everywhere, and locked.
/datum/unit_test/ship_name/start()
	var/list/old_names = map.ship_names
	var/old_name = map.ship_name
	var/old_locked = map.ship_name_locked
	var/datum/command_prompt/ship_name/old_prompt = map.ship_name_prompt
	map.ship_names = list("Unittest")
	map.ship_name = null
	map.ship_name_locked = FALSE
	map.ship_name_prompt = null

	if(map.get_ship_name() != "NTEV Unittest")
		fail("The ship wasn't named from the map's list: [map.get_ship_name()]")
	check_sanitized("wanderer", "NTEV Wanderer")
	check_sanitized("ntev wanderer", "NTEV Wanderer")
	check_sanitized("  the long   voyage ", "NTEV The Long Voyage")
	check_sanitized("Apollo 11", "NTEV Apollo 11")
	check_sanitized("R2-D2", "NTEV R2-D2")
	check_sanitized("Enterprise #1", null)
	check_sanitized("2nd Chance", null) // Not "Nd Chance"
	check_sanitized("<b>Bold</b>", null)
	check_sanitized("", null)
	check_sanitized("Abcdefghijklmnopqrstuvwxyzabcde", null) // 31 letters

	var/datum/ship_name_test_follower/follower = new
	follower.follow_ship_name()
	if(follower.label != "NTEV Unittest test console")
		fail("Something named after the ship got [follower.label]")
	var/mob/captain = make_ship_command_test_crew(/datum/job/captain, "ut_captain", run_loc_bottom_left)
	map.rename_ship("NTEV Wanderer", captain)
	if(map.get_ship_name() != "NTEV Wanderer")
		fail("Renaming the ship left it the [map.get_ship_name()]")
	if(follower.label != "NTEV Wanderer test console")
		fail("Renaming the ship didn't rename what's named after it: [follower.label]")

	map.lock_ship_name()
	if(!map.can_rename_ship())
		fail("Leaving port before round start locked the ship's name")
	map.start_ship_naming()
	var/datum/command_prompt/ship_name/prompt = map.ship_name_prompt
	if(!prompt || prompt.closed)
		fail("No naming prompt at round start")
		return
	map.lock_ship_name()
	if(map.can_rename_ship())
		fail("The ship could still be renamed once its name was locked")
	if(!prompt.closed)
		fail("Locking the ship's name didn't close the naming prompt")
	map.start_ship_naming()
	if(map.ship_name_prompt != prompt)
		fail("A naming prompt started after the ship's name was locked")

	map.ship_names = null
	map.ship_name = null
	if(map.get_ship_name() != map.nameLong)
		fail("A map without ship names doesn't call its ship [map.nameLong]")
	if(map.can_rename_ship())
		fail("A map without ship names can rename its ship")

	ship_name_followers -= follower.weakref
	qdel(follower)
	QDEL_NULL(map.ship_name_prompt)
	map.ship_names = old_names
	map.ship_name = old_name
	map.ship_name_locked = old_locked
	map.ship_name_prompt = old_prompt
	map.update_ship_name_followers()

/datum/unit_test/ship_name/proc/check_sanitized(raw_name, expected)
	var/got = map.sanitize_ship_name(raw_name)
	if(got != expected)
		fail("\"[raw_name]\" sanitized to [got ? "\"[got]\"" : "nothing"], expected [expected ? "\"[expected]\"" : "nothing"]")

// On a ship map with ship names (the Odyssey), a rename reaches the ship's own strings, and the name locks the first
// time the ship leaves its home port. Only the Odyssey compiles its shuttles.
#ifdef MAP_OVERRIDE
#if MAP_OVERRIDE == 19
/datum/unit_test/ship_name_departure/start()
	var/datum/shuttle/odyssey/ship = map.ship_shuttle
	if(!istype(ship) || !length(map.ship_names))
		return
	var/obj/docking_port/destination/home = ship.get_home_port()
	var/obj/docking_port/destination/parking
	var/obj/docking_port/destination/elsewhere // Neither home nor parking
	for(var/obj/docking_port/destination/D in ship.docking_ports)
		var/datum/virtual_z/vz = D.get_virtual_z()
		if(vz && vz.level_type == VZ_PARKING && vz.linked_shuttle == ship)
			parking = D
		else if(D != home && D != ship.transit_port && !D.docked_with && !elsewhere)
			elsewhere = D
	if(!home || !parking)
		fail("The [ship.name] has no home port or no deep space parking")
		return
	var/obj/docking_port/destination/start_port = ship.current_port
	var/old_name = map.get_ship_name()
	var/old_locked = map.ship_name_locked
	var/datum/command_prompt/ship_name/old_prompt = map.ship_name_prompt
	map.ship_name_locked = FALSE
	map.ship_name_prompt = null
	if(ship.current_port != home && !ship.move_to_dock(home))
		fail("Couldn't move the [ship.name] home to set up the test")
		map.ship_name_locked = old_locked
		map.ship_name_prompt = old_prompt
		return
	map.start_ship_naming() // The voyage begins

	var/mob/captain = make_ship_command_test_crew(/datum/job/captain, "ut_captain", run_loc_bottom_left)
	ship.transit_destination_name = capitalize(parking.areaname) // As if counting down to leave for it
	map.rename_ship("NTEV Unittest", captain)
	var/datum/virtual_z/parking_level = parking.get_virtual_z()
	var/landing_zone = odyssey_transfer_shuttle?.outpost_dock?.areaname
	var/list/named = list(
		"the ship" = ship.name,
		"the transfer shuttle" = odyssey_transfer_shuttle?.name,
		"the transfer shuttle's landing zone" = landing_zone,
		"the deep space parking" = parking.areaname,
		"the deep space parking level" = parking_level.name,
		"the destination of the departure countdown" = ship.transit_destination_name,
		)
	for(var/obj/machinery/computer/shuttle_control/C in ship.control_consoles)
		named["[C.type]"] = C.name
	var/engines = 0
	for(var/obj/structure/shuttle/engine/propulsion/odyssey/E in ship.shuttle_contents())
		named["engine [++engines]"] = E.name
	if(!engines)
		fail("The [ship.name] has no engines")
	for(var/thing in named)
		if(!findtextEx(named[thing], "NTEV Unittest") || findtextEx(named[thing], old_name))
			fail("Renaming the ship left [thing] as \"[named[thing]]\"")
	var/lights = 0
	for(var/obj/machinery/docklight/odyssey_transfer/L in dockinglights)
		lights++
		if(L.id_tag != landing_zone)
			fail("A transfer shuttle docking light looks for \"[L.id_tag]\", but its landing zone is \"[landing_zone]\"")
	if(!lights)
		fail("The transfer shuttle's landing zone has no docking lights")
	ship.transit_destination_name = ""

	ship.move_to_dock(parking)
	if(!map.ship_name_locked)
		fail("Leaving home port didn't lock the ship's name")
	map.ship_name_locked = FALSE
	if(elsewhere)
		ship.move_to_dock(elsewhere)
		if(map.ship_name_locked)
			fail("Flying away from somewhere other than home port locked the ship's name")
	ship.move_to_dock(home)
	if(map.ship_name_locked)
		fail("Coming home locked the ship's name")

	map.ship_name = old_name
	map.update_ship_name_followers()
	map.ship_name_locked = old_locked
	QDEL_NULL(map.ship_name_prompt)
	map.ship_name_prompt = old_prompt
	if(start_port && ship.current_port != start_port && !start_port.docked_with)
		ship.move_to_dock(start_port)
#endif
#endif
