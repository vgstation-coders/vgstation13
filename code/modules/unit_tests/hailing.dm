// Hailing (code/game/machinery/hailing.dm). Each test builds two bridges, each a pad with its console north of it,
// on stand-in shuttles. The test area isn't aboard a shuttle, so the consoles and pads are forced onto them.

/obj/item/unit_test_hail_ear
	name = "ear"
	flags = HEAR
	var/list/heard = list()

/obj/item/unit_test_hail_ear/Hear(datum/speech/speech, rendered_speech = "")
	heard += "[speech.name]: [speech.message]"

/obj/item/unit_test_hail_ear/proc/times_heard(line)
	. = 0
	for(var/heard_line in heard)
		if(heard_line == line)
			.++

/datum/unit_test/hailing
	abstract_type = /datum/unit_test/hailing
	var/list/datum/shuttle/ships = list()
	var/obj/machinery/computer/hailing/console_a
	var/obj/machinery/computer/hailing/console_b
	var/obj/machinery/hologram/hailing_pad/pad_a
	var/obj/machinery/hologram/hailing_pad/pad_b
	var/mob/living/carbon/human/caller_a
	var/mob/living/carbon/human/caller_b

/datum/unit_test/hailing/Destroy()
	for(var/datum/shuttle/S in ships)
		shuttles -= S
		all_shuttle_datums -= S
	ships = null
	..()

/datum/unit_test/hailing/proc/new_ship(ship_name)
	var/datum/shuttle/S = new
	S.name = ship_name
	ships += S
	return S

// The test area has no power. Nothing in a test waits for a power tick, so a machine stays powered once set.
/datum/unit_test/hailing/proc/new_console(datum/shuttle/S, dx, dy)
	var/obj/machinery/computer/hailing/C = allocate(/obj/machinery/computer/hailing, get_test_turf(dx, dy))
	C.hail_shuttle = S
	C.stat &= ~NOPOWER
	return C

/datum/unit_test/hailing/proc/new_pad(datum/shuttle/S, dx, dy)
	var/obj/machinery/hologram/hailing_pad/P = allocate(/obj/machinery/hologram/hailing_pad, get_test_turf(dx, dy))
	P.hail_shuttle = S
	P.stat &= ~NOPOWER
	return P

/datum/unit_test/hailing/proc/new_human(real_name, dx, dy)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, get_test_turf(dx, dy))
	H.real_name = real_name
	H.name = real_name
	return H

/// Bridge A ("alpha") on the west of the test area, bridge B ("beta") four tiles east of it
/datum/unit_test/hailing/proc/build_bridges()
	var/datum/shuttle/alpha = new_ship("alpha")
	var/datum/shuttle/beta = new_ship("beta")
	pad_a = new_pad(alpha, 1, 1)
	console_a = new_console(alpha, 1, 2)
	pad_b = new_pad(beta, 5, 1)
	console_b = new_console(beta, 5, 2)
	caller_a = new_human("Alice", 2, 2)
	caller_b = new_human("Bob", 6, 2)

/datum/unit_test/hailing/proc/new_speech(atom/movable/speaker, message)
	var/datum/speech/speech = allocate(/datum/speech)
	speech.speaker = speaker
	speech.name = speaker.name
	speech.message = message
	return speech

/// Returns the first plane (as text) under these appearances that isn't FLOAT_PLANE, or null
/datum/unit_test/hailing/proc/find_stray_plane(list/children)
	for(var/child in children)
		var/mutable_appearance/MA = new(child)
		if(MA.plane != FLOAT_PLANE)
			return "[MA.plane]"
		var/stray = find_stray_plane(MA.overlays) || find_stray_plane(MA.underlays)
		if(stray)
			return stray

// A hail rings the other ship's console, and once answered each pad shows the other end's caller
/datum/unit_test/hailing/connects/start()
	build_bridges()
	var/datum/shuttle/beta = ships[2]
	pad_b.dir = EAST

	TEST_ASSERT_EQUAL(console_a.get_pad(), pad_a, "A console didn't find the pad aboard its own ship.")
	var/list/hailable = console_a.hailable_ships()
	TEST_ASSERT(beta in hailable, "A console doesn't list the other ship with a hailing console.")
	TEST_ASSERT(!(ships[1] in hailable), "A console lists its own ship as one to hail.")

	var/datum/hail/H = new(console_a, caller_a, beta)
	TEST_ASSERT(H.start(), "A hail to a ship with a free console didn't ring.")
	TEST_ASSERT_EQUAL(console_b.current_hail, H, "The hailed ship's console isn't ringing.")
	TEST_ASSERT_EQUAL(H.state, HAIL_RINGING, "A new hail isn't ringing.")

	// A third ship can't get through to a ship that's already on a hail
	var/datum/shuttle/gamma = new_ship("gamma")
	new_pad(gamma, 1, 6)
	var/obj/machinery/computer/hailing/console_c = new_console(gamma, 1, 7)
	var/datum/hail/busy = new(console_c, caller_a, beta)
	TEST_ASSERT(!busy.start(), "A hail got through to a ship whose only console was already ringing.")
	TEST_ASSERT(!console_c.current_hail, "A refused hail left its console busy.")
	TEST_ASSERT_EQUAL(console_b.missed_hails.len, 1, "A refused hail wasn't logged as missed.")

	// The mob is nudged off its tile, as a handrail does
	caller_a.pixel_x = 4
	caller_a.pixel_y = -4
	var/caller_dir = caller_a.dir
	TEST_ASSERT(!H.answer(console_b, caller_a), "Someone answered their own hail.")
	TEST_ASSERT(H.answer(console_b, caller_b), "A ringing console couldn't answer.")
	TEST_ASSERT_EQUAL(H.state, HAIL_CONNECTED, "An answered hail isn't connected.")
	TEST_ASSERT_EQUAL(pad_a.projected, caller_b, "The caller's pad doesn't project whoever answered.")
	TEST_ASSERT_EQUAL(pad_b.projected, caller_a, "The answering pad doesn't project the caller.")

	var/obj/effect/overlay/hologram/hail/holo = pad_b.holo
	TEST_ASSERT(istype(holo), "The answering pad made no hologram.")
	TEST_ASSERT_EQUAL(holo.loc, pad_b.loc, "The hologram isn't standing on its pad.")
	TEST_ASSERT_EQUAL(holo.dir, EAST, "The hologram doesn't face the way its pad does.")
	TEST_ASSERT_EQUAL(caller_a.dir, caller_dir, "Projecting the caller turned the caller.")
	TEST_ASSERT(!holo.pixel_x && !holo.pixel_y, "The hologram is ([holo.pixel_x], [holo.pixel_y]) pixels off its pad.")
	// Anything off the hologram's plane escapes its tint and scanlines
	var/stray = find_stray_plane(holo.overlays) || find_stray_plane(holo.underlays)
	TEST_ASSERT(!stray, "A hologram has an overlay on plane [stray], which escapes its tint.")

	H.end()
	TEST_ASSERT_EQUAL(H.state, HAIL_ENDED, "Ending a hail didn't end it.")
	TEST_ASSERT(!pad_a.holo && !pad_b.holo, "A pad kept projecting after the hail ended.")
	TEST_ASSERT(!console_a.current_hail && !console_b.current_hail, "A console is still on a hail that ended.")
	TEST_ASSERT(console_b.can_take_hail(), "A console can't take a new hail after one ended.")

// A pad carries one hail at a time, even with two consoles to a pad
/datum/unit_test/hailing/shared_pad/start()
	build_bridges()
	var/datum/shuttle/alpha = ships[1]
	var/datum/shuttle/beta = ships[2]
	var/obj/machinery/computer/hailing/extra_a = new_console(alpha, 0, 2)
	var/obj/machinery/computer/hailing/extra_b = new_console(beta, 4, 2)
	var/mob/living/carbon/human/caller_c = new_human("Carol", 0, 3)
	TEST_ASSERT_EQUAL(extra_a.get_pad(), pad_a, "The extra console doesn't share its ship's pad.")

	var/datum/hail/H = new(console_a, caller_a, beta)
	TEST_ASSERT(H.start(), "A hail didn't ring.")
	TEST_ASSERT_EQUAL(extra_b.current_hail, H, "A hail didn't ring every console that shares the pad.")
	TEST_ASSERT(!extra_a.place_hail(caller_c, beta), "A console placed a hail while another was ringing out on its pad.")
	TEST_ASSERT(H.answer(console_b, caller_b), "A hail didn't connect.")
	TEST_ASSERT(!extra_b.current_hail, "Answering at one console left the other ringing.")

	TEST_ASSERT(!extra_a.can_take_hail() && !extra_b.can_take_hail(), "A console can take a hail on a pad that's projecting another.")
	TEST_ASSERT(!extra_a.place_hail(caller_c, beta), "A console placed a hail on a pad that's projecting another.")
	var/datum/hail/second = new(extra_a, caller_c, beta)
	TEST_ASSERT(!second.start(), "A second hail rang between two pads that are projecting another.")

	// A console with a pad of its own can ring during the first hail, but not answer on the busy pad if it loses its own
	var/obj/machinery/hologram/hailing_pad/spare_pad = new_pad(alpha, 0, 6)
	var/obj/machinery/computer/hailing/spare_console = new_console(alpha, 0, 7)
	var/datum/shuttle/gamma = new_ship("gamma")
	new_pad(gamma, 5, 6)
	var/datum/hail/third = new(new_console(gamma, 5, 7), caller_b, alpha)
	TEST_ASSERT(third.start(), "A hail didn't ring a console with a free pad of its own.")
	TEST_ASSERT_EQUAL(spare_console.current_hail, third, "A console with a free pad of its own isn't ringing.")
	qdel(spare_pad)
	TEST_ASSERT_EQUAL(spare_console.get_pad(), pad_a, "A console that lost its pad didn't fall back to the ship's other one.")
	TEST_ASSERT(!third.answer(spare_console, caller_c), "A hail was answered on a pad that's projecting another.")
	third.end()

	TEST_ASSERT(pad_a.current_hail == H && pad_b.current_hail == H, "Another hail took over a projecting pad.")
	TEST_ASSERT(pad_a.projected == caller_b && pad_b.projected == caller_a, "Another hail changed who a pad projects.")
	H.end()
	TEST_ASSERT(extra_a.can_take_hail() && extra_b.can_take_hail(), "A pad stayed in use after its hail ended.")

// A connected hail ends once both callers have been away from their pads for a while
/datum/unit_test/hailing/abandoned/start()
	build_bridges()
	var/datum/hail/H = new(console_a, caller_a, ships[2])
	TEST_ASSERT(H.start() && H.answer(console_b, caller_b), "A hail didn't connect.")

	// One of them is still there
	caller_a.forceMove(null)
	H.last_attended = world.time - HAIL_ABANDON_TIME - 1
	H.tick()
	TEST_ASSERT_EQUAL(H.state, HAIL_CONNECTED, "A hail ended with one caller still at their pad.")
	TEST_ASSERT_EQUAL(H.last_attended, world.time, "A caller in view of their pad didn't count as there.")

	caller_b.forceMove(null)
	H.tick()
	TEST_ASSERT_EQUAL(H.state, HAIL_CONNECTED, "A hail ended as soon as both callers left.")
	H.last_attended = world.time - HAIL_ABANDON_TIME - 1
	H.tick()
	TEST_ASSERT_EQUAL(H.state, HAIL_ENDED, "A hail kept going with both callers gone.")
	TEST_ASSERT(!pad_a.holo && !pad_b.holo, "A pad kept projecting an abandoned hail.")
	TEST_ASSERT(console_a.can_take_hail() && console_b.can_take_hail(), "An abandoned hail left a console busy.")

// A console can't hail again straight after it hailed
/datum/unit_test/hailing/cooldown/start()
	build_bridges()
	var/datum/shuttle/beta = ships[2]
	TEST_ASSERT(console_a.place_hail(caller_a, beta), "A console couldn't place a hail.")
	console_a.current_hail.end()
	TEST_ASSERT(!console_a.place_hail(caller_a, beta), "A console hailed again straight after its last hail.")
	TEST_ASSERT(!console_b.current_hail, "A hail that came too soon rang anyway.")
	TEST_ASSERT(!console_b.missed_hails.len, "A hail that came too soon was logged as missed.")
	console_a.next_hail = world.time
	TEST_ASSERT(console_a.place_hail(caller_a, beta), "A console couldn't hail again after its cooldown.")
	console_a.current_hail.end()

// Only the caller's own lines go to the other ship, and the far hologram's lines don't come back
/datum/unit_test/hailing/relays_the_callers_speech/start()
	build_bridges()
	var/datum/hail/H = new(console_a, caller_a, ships[2])
	TEST_ASSERT(H.start() && H.answer(console_b, caller_b), "A hail didn't connect.")
	var/obj/item/unit_test_hail_ear/ear_b = allocate(/obj/item/unit_test_hail_ear, get_test_turf(5, 0))

	pad_a.Hear(new_speech(caller_a, "ahoy"))
	TEST_ASSERT_EQUAL(ear_b.times_heard("Alice (hologram): ahoy"), 1, "The far hologram didn't repeat the caller's line once. Heard: [jointext(ear_b.heard, "; ")]")

	var/mob/living/carbon/human/bystander = new_human("Carol", 0, 1)
	pad_a.Hear(new_speech(bystander, "psst"))
	TEST_ASSERT(!ear_b.times_heard("Carol (hologram): psst"), "A pad sent on a line from someone other than its caller.")

	// Talking into a radio is also heard out loud next to the speaker, with no frequency
	var/datum/speech/into_radio = new_speech(caller_a, "over")
	into_radio.wrapper_classes += "spoken_into_radio"
	pad_a.Hear(into_radio)
	TEST_ASSERT(!ear_b.times_heard("Alice (hologram): over"), "A pad sent on its caller talking into a radio.")
	var/datum/speech/from_radio = new_speech(caller_a, "copy")
	from_radio.frequency = COMMON_FREQ
	pad_a.Hear(from_radio)
	TEST_ASSERT(!ear_b.times_heard("Alice (hologram): copy"), "A pad sent on a line played by a radio.")

	H.end()
	pad_a.Hear(new_speech(caller_a, "hello?"))
	TEST_ASSERT(!ear_b.times_heard("Alice (hologram): hello?"), "A pad sent on a line after the hail ended.")

// Nobody answers: the hail ends, goes in the console's log and alerts the ship's PDAs again
/datum/unit_test/hailing/missed/start()
	build_bridges()
	var/datum/shuttle/beta = ships[2]
	var/obj/item/device/pda/pda = allocate(/obj/item/device/pda, get_test_turf(7, 2))
	var/obj/item/weapon/cartridge/hailing/cart = allocate(/obj/item/weapon/cartridge/hailing, pda)
	pda.cartridge = cart
	cart.hail_shuttle = beta

	var/datum/hail/H = new(console_a, caller_a, beta)
	TEST_ASSERT(H.start(), "A hail didn't ring.")
	TEST_ASSERT_EQUAL(H.pdas_alerted, 1, "A hail didn't alert the PDA whose cartridge follows the hailed ship.")

	H.started = world.time - HAIL_RING_TIME - 1 // world.time is a float: started + HAIL_RING_TIME can round to just past it
	H.tick()
	TEST_ASSERT_EQUAL(H.state, HAIL_ENDED, "A hail kept ringing past its time.")
	TEST_ASSERT(!console_b.current_hail, "A missed hail left its console ringing.")
	TEST_ASSERT_EQUAL(console_b.missed_hails.len, 1, "A missed hail wasn't logged.")
	var/list/entry = console_b.missed_hails[1]
	TEST_ASSERT_EQUAL(entry["ship"], "Alpha", "A missed hail was logged under the wrong ship.")

	// Declined: no log
	var/datum/hail/declined = new(console_a, caller_a, beta)
	TEST_ASSERT(declined.start(), "A hail didn't ring.")
	TEST_ASSERT(declined.decline(console_b), "A ringing console couldn't decline.")
	TEST_ASSERT_EQUAL(console_b.missed_hails.len, 1, "A declined hail was logged as missed.")
	TEST_ASSERT(!console_a.current_hail, "A declined hail left the caller's console busy.")

// The hail drops when a pad is EMPed, ringing or connected, or loses power
/datum/unit_test/hailing/drops/start()
	build_bridges()
	var/datum/hail/H = new(console_a, caller_a, ships[2])
	TEST_ASSERT(H.start(), "A hail didn't ring.")
	pad_b.emp_act(1)
	TEST_ASSERT_EQUAL(H.state, HAIL_ENDED, "An EMP on the hailed ship's pad didn't drop a ringing hail.")
	TEST_ASSERT(!console_a.current_hail && !console_b.current_hail, "A console is still on a hail an EMP dropped.")
	TEST_ASSERT_EQUAL(console_b.missed_hails.len, 1, "A ringing hail an EMP dropped wasn't logged as missed.")

	// The hailed ship's pad breaks while it rings: nobody can answer, and the hail is missed
	H = new(console_a, caller_a, ships[2])
	TEST_ASSERT(H.start(), "A hail didn't ring.")
	pad_b.stat |= BROKEN
	TEST_ASSERT(!H.answer(console_b, caller_b), "A hail was answered on a broken pad.")
	TEST_ASSERT(!pad_a.holo && !pad_b.holo, "A hail that couldn't be answered projected someone.")
	H.tick()
	TEST_ASSERT_EQUAL(H.state, HAIL_ENDED, "A hail kept ringing a ship with a broken pad.")
	TEST_ASSERT_EQUAL(console_b.missed_hails.len, 2, "A ringing hail that dropped wasn't logged as missed.")
	pad_b.stat &= ~BROKEN

	H = new(console_a, caller_a, ships[2])
	TEST_ASSERT(H.start() && H.answer(console_b, caller_b), "A hail didn't connect.")
	pad_b.emp_act(1)
	TEST_ASSERT_EQUAL(H.state, HAIL_ENDED, "An EMP on a pad didn't drop the hail.")

	H = new(console_a, caller_a, ships[2])
	TEST_ASSERT(H.start() && H.answer(console_b, caller_b), "A hail didn't connect again.")
	pad_a.stat |= NOPOWER
	H.tick()
	TEST_ASSERT_EQUAL(H.state, HAIL_ENDED, "A hail kept going with an unpowered pad.")
	TEST_ASSERT(!pad_b.holo, "The far pad kept projecting after the hail dropped.")

// A cartridge follows the ship it was made aboard, or else its default, until it's swiped at a console
/datum/unit_test/hailing/cartridge_link/start()
	var/datum/shuttle/alpha = new_ship("alpha")
	var/datum/shuttle/beta = new_ship("beta")
	alpha.linked_areas += get_area(get_test_turf(0, 0))
	shuttles += alpha

	var/obj/item/weapon/cartridge/hailing/spare = allocate(/obj/item/weapon/cartridge/hailing, get_test_turf(0, 0))
	TEST_ASSERT_EQUAL(spare.get_hail_shuttle(), alpha, "A cartridge made aboard a ship doesn't follow it.")
	var/obj/item/weapon/cartridge/trader/trader_cart = new(null)
	var/trader_link = trader_cart.get_hail_shuttle()
	qdel(trader_cart)
	TEST_ASSERT_EQUAL(trader_link, trade_shuttle, "A trader cartridge made off any ship doesn't follow the trade shuttle.")
	var/obj/item/weapon/cartridge/generic = allocate(/obj/item/weapon/cartridge, get_test_turf(0, 0))
	TEST_ASSERT(!(generic in hail_cartridges), "A cartridge without Hail Alerts is listed for hail alerts.")

	var/obj/machinery/computer/hailing/console = new_console(beta, 4, 4)
	var/obj/item/device/pda/pda = allocate(/obj/item/device/pda, get_test_turf(4, 3))
	spare.forceMove(pda)
	pda.cartridge = spare
	var/mob/living/carbon/human/user = new_human("Alice", 3, 4)
	console.attackby(pda, user)
	TEST_ASSERT_EQUAL(spare.get_hail_shuttle(), beta, "Swiping a PDA at a hailing console didn't link its cartridge to the console's ship.")
