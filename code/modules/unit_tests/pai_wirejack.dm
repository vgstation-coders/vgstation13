// The pAI wirejack: one stoppable job per pAI, and every target keeps the effect it always had.
// The timer callback is driven directly, so nothing here can yield mid-test.

// Records what the pAI would have told the player, since a unit test mob has no client to chat to.
/mob/living/silicon/pai/wirejack_test
	var/list/wirejack_messages = list()

/mob/living/silicon/pai/wirejack_test/wirejack_message(var/mob/target, var/message)
	wirejack_messages += list(list("target" = target, "message" = message))

/obj/machinery/wirejack_dummy
	name = "wirejack dummy"
	machine_flags = WIREJACK
	var/step_pct = 50
	var/activations = 0

/obj/machinery/wirejack_dummy/can_wirejack(var/mob/living/silicon/pai/P)
	return TRUE

/obj/machinery/wirejack_dummy/wirejack_step(var/mob/living/silicon/pai/P)
	if(step_pct <= 0)
		return ..() // The /atom default, rand(WIREJACK_STEP_MIN, WIREJACK_STEP_MAX).
	return step_pct

/obj/machinery/wirejack_dummy/wirejack_act(var/mob/living/silicon/pai/P)
	activations++
	return TRUE

// The real open() and close() spawn and animate, so the doors count the calls instead.
/obj/machinery/door/airlock/wirejack_test
	var/opens = 0
	var/closes = 0

/obj/machinery/door/airlock/wirejack_test/open(var/forced = 0)
	opens++
	return TRUE

/obj/machinery/door/airlock/wirejack_test/close(var/forced = 0)
	closes++
	return TRUE

/obj/machinery/door/window/wirejack_test
	var/opens = 0
	var/closes = 0

/obj/machinery/door/window/wirejack_test/open()
	opens++
	return TRUE

/obj/machinery/door/window/wirejack_test/close()
	closes++
	return TRUE

/obj/machinery/door/table/wirejack_test
	var/switches = 0

/obj/machinery/door/table/wirejack_test/SwitchState()
	switches++
	return TRUE

// Tests run after round start, so a new APC's initialize() finds the test area's own APC and deletes itself as the second one.
// This one stays out of its area's power instead: it never becomes the area's APC, never sets the area's power channels,
// never draws power and builds no terminal, so the area's real APC and its power are left exactly as they were.
/obj/machinery/power/apc/wirejack_test
	name = "wirejack test APC"

/obj/machinery/power/apc/wirejack_test/initialize()
	return

/obj/machinery/power/apc/wirejack_test/update()
	return

/obj/machinery/power/apc/wirejack_test/process()
	return

/obj/machinery/power/apc/wirejack_test/finalise_terminal()
	return

// The vending window of vending_mind_ui.dm, counting how often it is refreshed.
/datum/mind_ui/window/vending/unit_test/wirejack_test
	var/refreshes = 0

/datum/mind_ui/window/vending/unit_test/wirejack_test/Refresh()
	refreshes++
	..()

// A bare host: the card's turf is the host's turf, as in a drone, a mech or a mulebot.
/obj/machinery/wirejack_host
	name = "wirejack test host"

// The subtypes are the actual cases; this one only carries the helpers.
/datum/unit_test/pai_wirejack
	abstract_type = /datum/unit_test/pai_wirejack
	var/turf/near_loc
	var/turf/next_loc
	var/turf/far_loc
	var/turf/walk_loc
	var/turf/distant_loc

/datum/unit_test/pai_wirejack/New()
	..()
	// All in a row along the bottom of the test area.
	near_loc = run_loc_bottom_left
	next_loc = get_test_turf(1, 0) // Within WIREJACK_RANGE of near_loc
	walk_loc = get_test_turf(3, 0) // Out of WIREJACK_RANGE of near_loc and next_loc
	far_loc = get_test_turf(5, 0) // Out of WIREJACK_RANGE, but within WIREJACK_CAMERA_RANGE of near_loc
	distant_loc = get_test_turf(WIREJACK_CAMERA_RANGE + 1, 0) // Just out of WIREJACK_CAMERA_RANGE of near_loc

/datum/unit_test/pai_wirejack/proc/make_pai(turf/where)
	var/obj/item/device/paicard/card = allocate(/obj/item/device/paicard, where)
	var/mob/living/silicon/pai/wirejack_test/pai = allocate(/mob/living/silicon/pai/wirejack_test, card)
	card.setPersonality(pai)
	pai.software += SOFT_WJ
	pai.screen = SOFT_WJ
	return pai

/datum/unit_test/pai_wirejack/proc/make_card_user(turf/where, var/mob/living/silicon/pai/wirejack_test/pai)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, where)
	user.loc = where // A freshly built human lands somewhere random; put it where this test wants it.
	user.put_in_hands(pai.card)
	if(pai.card.loc != user)
		TEST_FAIL("The card did not go into the holder's hand.")
	return user

// How many messages with this text the pAI sent to this target.
/datum/unit_test/pai_wirejack/proc/message_count(var/mob/living/silicon/pai/wirejack_test/pai, var/mob/target, var/needle)
	var/count = 0
	for(var/entry in pai.wirejack_messages)
		if(entry["target"] == target && findtext(entry["message"], needle))
			count++
	return count

/datum/unit_test/pai_wirejack/proc/make_dummy(turf/where, var/step_pct = 50)
	var/obj/machinery/wirejack_dummy/D = allocate(/obj/machinery/wirejack_dummy, where)
	D.step_pct = step_pct
	return D

// The ticks the job still needs after the one start_wirejack() already ran.
/datum/unit_test/pai_wirejack/proc/ticks_to_complete(var/mob/living/silicon/pai/pai, var/limit = 20)
	var/ticks = 0
	while(pai.hacktarget && ticks < limit)
		ticks++
		pai.wirejack_tick()
	return ticks

/datum/unit_test/pai_wirejack/effects/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)

	var/obj/machinery/door/airlock/wirejack_test/airlock = allocate(/obj/machinery/door/airlock/wirejack_test, near_loc)
	airlock.wirejack_act(pai)
	TEST_ASSERT_EQUAL(airlock.opens, 1, "A wirejacked airlock did not open.")
	TEST_ASSERT_EQUAL(airlock.closes, 0, "Wirejacking a closed airlock also closed it.")

	var/obj/machinery/door/window/wirejack_test/windoor = allocate(/obj/machinery/door/window/wirejack_test, near_loc)
	windoor.wirejack_act(pai)
	TEST_ASSERT_EQUAL(windoor.opens, 1, "A wirejacked windoor did not open.")
	TEST_ASSERT_EQUAL(windoor.closes, 0, "Wirejacking a closed windoor also closed it.")

	var/obj/machinery/door/table/wirejack_test/table = allocate(/obj/machinery/door/table/wirejack_test, near_loc)
	table.wirejack_act(pai)
	TEST_ASSERT_EQUAL(table.switches, 1, "A wirejacked table door did not switch state.")

	var/obj/machinery/power/apc/wirejack_test/apc = allocate(/obj/machinery/power/apc/wirejack_test, near_loc)
	TEST_ASSERT(!QDELETED(apc), "The test APC deleted itself as soon as it was built, so wirejacking it would test nothing.")
	var/apc_locked = apc.locked
	apc.wirejack_act(pai)
	TEST_ASSERT_EQUAL(apc.locked, !apc_locked, "A wirejacked APC did not toggle its lock.")

	var/obj/machinery/alarm/alarm = allocate(/obj/machinery/alarm, near_loc)
	var/alarm_locked = alarm.locked
	alarm.wirejack_act(pai)
	TEST_ASSERT_EQUAL(alarm.locked, !alarm_locked, "A wirejacked air alarm did not toggle its lock.")

	var/obj/machinery/vending/vendor = allocate(/obj/machinery/vending, near_loc)
	var/extended_before = vendor.extended_inventory
	var/scan_before = vendor.scan_id
	vendor.wirejack_act(pai)
	TEST_ASSERT_EQUAL(vendor.extended_inventory, !extended_before, "A wirejacked vending machine did not toggle its extended inventory.")
	TEST_ASSERT_EQUAL(vendor.scan_id, !scan_before, "A wirejacked vending machine did not toggle its ID scan.")

/datum/unit_test/pai_wirejack/gates/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)

	// The flag is the machinery's gate.
	var/obj/machinery/door/airlock/airlock = allocate(/obj/machinery/door/airlock, near_loc)
	TEST_ASSERT_EQUAL(airlock.can_wirejack(pai), TRUE, "A pAI cannot wirejack an airlock.")

	// Clockwork airlocks opt out of the flag.
	var/obj/machinery/door/airlock/clockwork/clockwork = allocate(/obj/machinery/door/airlock/clockwork, near_loc)
	TEST_ASSERT_EQUAL(clockwork.can_wirejack(pai), FALSE, "A pAI can wirejack a clockwork airlock.")

	// Table doors need electronics and must not be emagged.
	var/obj/machinery/door/table/table = allocate(/obj/machinery/door/table, near_loc)
	TEST_ASSERT_EQUAL(table.can_wirejack(pai), FALSE, "A pAI can wirejack a table door with no electronics.")
	table.electronics = new /obj/item/weapon/circuitboard/airlock(table)
	TEST_ASSERT_EQUAL(table.can_wirejack(pai), TRUE, "A pAI cannot wirejack a table door with electronics.")
	table.emagged = 1
	TEST_ASSERT_EQUAL(table.can_wirejack(pai), FALSE, "A pAI can wirejack an emagged table door.")

/datum/unit_test/pai_wirejack/full_run/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)
	var/obj/machinery/wirejack_dummy/D = make_dummy(near_loc, 50)
	TEST_ASSERT_EQUAL(pai.start_wirejack(D, null), TRUE, "The pAI could not start a wirejack.")
	TEST_ASSERT_EQUAL(pai.hacktarget, D, "The started wirejack is not on its target.")
	TEST_ASSERT_EQUAL(D.activations, 0, "Starting a wirejack applied its effect at once.")
	var/timer = pai.wirejack_timer_id
	TEST_ASSERT_EQUAL(istext(timer), TRUE, "Starting a wirejack did not start its timer.")
	TEST_ASSERT_EQUAL(timeleft(timer) > 0, TRUE, "The wirejack's timer is not counting down.")

	pai.wirejack_tick()
	TEST_ASSERT_EQUAL(D.activations, 1, "A finished wirejack did not apply its effect once.")
	TEST_ASSERT_EQUAL(pai.hacktarget, null, "A finished wirejack kept its target.")
	TEST_ASSERT_EQUAL(pai.hackprogress, 0, "A finished wirejack kept its progress.")
	TEST_ASSERT_EQUAL(pai.wirejack_timer_id, null, "A finished wirejack kept its timer id.")
	TEST_ASSERT_EQUAL(timeleft(timer), null, "A finished wirejack's timer is still running.")

	// Nothing keeps ticking afterwards.
	pai.wirejack_tick()
	TEST_ASSERT_EQUAL(D.activations, 1, "A tick after the wirejack finished applied its effect again.")

/datum/unit_test/pai_wirejack/timing/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)

	// Fixed steps pin the extremes: 20% is 5 ticks (4 s), 10% is 10 ticks (9 s).
	var/obj/machinery/wirejack_dummy/fast = make_dummy(near_loc, WIREJACK_STEP_MAX)
	TEST_ASSERT_EQUAL(pai.start_wirejack(fast, null), TRUE, "The pAI could not start the fastest wirejack.")
	TEST_ASSERT_EQUAL(ticks_to_complete(pai) + 1, 5, "The fastest wirejack did not take 5 ticks.")
	TEST_ASSERT_EQUAL(fast.activations, 1, "The fastest wirejack did not apply its effect once.")

	var/obj/machinery/wirejack_dummy/slow = make_dummy(near_loc, WIREJACK_STEP_MIN)
	TEST_ASSERT_EQUAL(pai.start_wirejack(slow, null), TRUE, "The pAI could not start the slowest wirejack.")
	TEST_ASSERT_EQUAL(ticks_to_complete(pai) + 1, 10, "The slowest wirejack did not take 10 ticks.")
	TEST_ASSERT_EQUAL(slow.activations, 1, "The slowest wirejack did not apply its effect once.")

	// The default step is rand(10, 20), so a hack is 5 to 10 ticks, which is 4-9 seconds.
	for(var/i in 1 to 20)
		var/obj/machinery/wirejack_dummy/D = make_dummy(near_loc, 0)
		TEST_ASSERT_EQUAL(pai.start_wirejack(D, null), TRUE, "The pAI could not start a default-step wirejack.")
		var/ticks = ticks_to_complete(pai) + 1
		if(ticks < 5 || ticks > 10)
			TEST_FAIL("A default-step hack took [ticks] ticks, outside the 5-10 (4-9 s) window.")
		TEST_ASSERT_EQUAL(D.activations, 1, "A default-step wirejack did not apply its effect once.")
		pai.stop_wirejack()

/datum/unit_test/pai_wirejack/distance_abort/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)
	var/obj/machinery/wirejack_dummy/D = make_dummy(near_loc, 10)
	pai.temp = null
	TEST_ASSERT_EQUAL(pai.start_wirejack(D, null), TRUE, "The pAI could not start a wirejack.")
	var/timer = pai.wirejack_timer_id

	pai.card.forceMove(far_loc)
	TEST_ASSERT_EQUAL(pai.wirejack_tick(), FALSE, "A wirejack carried on after the card was moved out of range.")
	TEST_ASSERT_EQUAL(pai.hacktarget, null, "A wirejack aborted by distance kept its target.")
	TEST_ASSERT_EQUAL(pai.hackprogress, 0, "A wirejack aborted by distance kept its progress.")
	TEST_ASSERT_EQUAL(pai.temp, "Process aborted.", "The pAI was not told its wirejack was aborted.")
	TEST_ASSERT_EQUAL(D.activations, 0, "A wirejack aborted by distance applied its effect.")
	TEST_ASSERT_EQUAL(pai.wirejack_timer_id, null, "A wirejack aborted by distance kept its timer id.")
	TEST_ASSERT_EQUAL(timeleft(timer), null, "A wirejack aborted by distance left its timer running.")

/datum/unit_test/pai_wirejack/holder_range/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)
	var/mob/living/carbon/human/user = make_card_user(near_loc, pai)
	var/obj/machinery/wirejack_dummy/D = make_dummy(next_loc, 20)

	TEST_ASSERT_EQUAL(pai.card.loc, user, "The card is not in the holder's hand.")
	TEST_ASSERT_EQUAL(get_turf(user), near_loc, "The holder is not where the test put them.")

	// The card is in a hand next to the target, so the hack runs.
	TEST_ASSERT_EQUAL(pai.start_wirejack(D, null), TRUE, "A card held next to the target could not start a wirejack.")
	pai.wirejack_tick()
	TEST_ASSERT_EQUAL(pai.hacktarget, D, "A wirejack from a card held next to the target stopped.")
	TEST_ASSERT_EQUAL(D.activations, 0, "A wirejack applied its effect before it finished.")

	// The holder walks two tiles away: the range is measured from the holder's turf.
	user.loc = walk_loc
	TEST_ASSERT_EQUAL(pai.wirejack_tick(), FALSE, "A wirejack carried on after the holder walked out of range.")
	TEST_ASSERT_EQUAL(pai.hacktarget, null, "A wirejack aborted by the holder walking off kept its target.")
	TEST_ASSERT_EQUAL(pai.temp, "Process aborted.", "The pAI was not told its wirejack was aborted.")
	TEST_ASSERT_EQUAL(D.activations, 0, "A wirejack aborted by the holder walking off applied its effect.")

/datum/unit_test/pai_wirejack/screen_gate/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)
	var/obj/machinery/wirejack_dummy/D = make_dummy(near_loc, 10)

	// The Wirejack screen is the pAI's consent, so nothing starts without it.
	pai.screen = "main"
	TEST_ASSERT_EQUAL(pai.start_wirejack(D, null), FALSE, "A wirejack started without the pAI's Wirejack screen open.")
	TEST_ASSERT_EQUAL(pai.hacktarget, null, "A refused wirejack set a target.")

	// Closing the screen mid-hack aborts silently, with no temp message.
	pai.screen = SOFT_WJ
	TEST_ASSERT_EQUAL(pai.start_wirejack(D, null), TRUE, "A wirejack could not start with the Wirejack screen open.")
	var/timer = pai.wirejack_timer_id
	pai.screen = "main"
	pai.temp = null
	TEST_ASSERT_EQUAL(pai.wirejack_tick(), FALSE, "A wirejack carried on after the pAI closed its Wirejack screen.")
	TEST_ASSERT_EQUAL(pai.hacktarget, null, "A wirejack aborted by closing the screen kept its target.")
	TEST_ASSERT_EQUAL(pai.temp, null, "A wirejack aborted by closing the screen showed a message.")
	TEST_ASSERT_EQUAL(D.activations, 0, "A wirejack aborted by closing the screen applied its effect.")
	TEST_ASSERT_EQUAL(timeleft(timer), null, "A wirejack aborted by closing the screen left its timer running.")

	// Uninstalled software refuses even with the screen open.
	pai.screen = SOFT_WJ
	pai.software -= SOFT_WJ
	TEST_ASSERT_EQUAL(pai.start_wirejack(D, null), FALSE, "A wirejack started without the Wirejack software installed.")
	TEST_ASSERT_EQUAL(pai.hacktarget, null, "A wirejack refused for missing software set a target.")

/datum/unit_test/pai_wirejack/cancel/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)
	var/obj/machinery/wirejack_dummy/D = make_dummy(near_loc, 10)
	TEST_ASSERT_EQUAL(pai.start_wirejack(D, null), TRUE, "The pAI could not start a wirejack.")
	var/timer = pai.wirejack_timer_id
	TEST_ASSERT_EQUAL(istext(timer), TRUE, "Starting a wirejack did not start its timer.")

	usr = pai
	pai.Topic("", list("software" = SOFT_WJ, "cancel" = "1", "sub" = "0"))
	usr = null

	TEST_ASSERT_EQUAL(pai.hacktarget, null, "A cancelled wirejack kept its target.")
	TEST_ASSERT_EQUAL(pai.hackprogress, 0, "A cancelled wirejack kept its progress.")
	TEST_ASSERT_EQUAL(pai.wirejack_timer_id, null, "A cancelled wirejack kept its timer id.")
	TEST_ASSERT_EQUAL(timeleft(timer), null, "A cancelled wirejack left its timer running.")
	TEST_ASSERT_EQUAL(D.activations, 0, "A cancelled wirejack applied its effect.")

	// Nothing wakes up after the cancel.
	pai.wirejack_tick()
	TEST_ASSERT_EQUAL(D.activations, 0, "A tick after the cancel applied the wirejack's effect.")

/datum/unit_test/pai_wirejack/death_mid_hack/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)
	var/obj/machinery/wirejack_dummy/D = make_dummy(near_loc, 10)
	TEST_ASSERT_EQUAL(pai.start_wirejack(D, null), TRUE, "The pAI could not start a wirejack.")
	var/timer = pai.wirejack_timer_id
	TEST_ASSERT_EQUAL(istext(timer), TRUE, "Starting a wirejack did not start its timer.")

	// The card's Destroy kills the pAI, which has to let go of its timer.
	qdel(pai.card)
	TEST_ASSERT_EQUAL(timeleft(timer), null, "A pAI whose card was destroyed mid-hack left its wirejack timer running.")
	TEST_ASSERT_EQUAL(D.activations, 0, "A pAI whose card was destroyed mid-hack applied the wirejack's effect.")

/datum/unit_test/pai_wirejack/one_at_a_time/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/obj/machinery/wirejack_dummy/first = make_dummy(near_loc, 10)
	var/obj/machinery/wirejack_dummy/second = make_dummy(near_loc, 50)

	TEST_ASSERT_EQUAL(pai.start_wirejack(first, null), TRUE, "The pAI could not start its first wirejack.")
	var/progress = pai.hackprogress
	TEST_ASSERT_EQUAL(pai.hacktarget, first, "The first wirejack is not on its target.")

	// A second start is refused instead of sharing hackprogress and doubling the speed.
	TEST_ASSERT_EQUAL(pai.start_wirejack(second, null), FALSE, "A pAI already wirejacking started a second wirejack.")
	TEST_ASSERT_EQUAL(pai.hacktarget, first, "A refused second wirejack took over the target.")
	TEST_ASSERT_EQUAL(pai.hackprogress, progress, "A refused second wirejack changed the progress.")
	TEST_ASSERT_EQUAL(message_count(pai, pai, "already wirejacking"), 1, "The pAI was not told once that it is already wirejacking.")

	pai.wirejack_tick()
	TEST_ASSERT_EQUAL(pai.hackprogress, min(WIREJACK_COMPLETE, progress + WIREJACK_STEP_MIN), "The first wirejack did not progress by its own step alone.")
	TEST_ASSERT_EQUAL(second.activations, 0, "A refused second wirejack applied its effect.")
	TEST_ASSERT_EQUAL(pai.hacktarget, first, "The first wirejack lost its target.")

/datum/unit_test/pai_wirejack/busy_message/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/mob/living/carbon/human/user = make_card_user(near_loc, pai)
	var/obj/machinery/wirejack_dummy/first = make_dummy(near_loc, 10)
	var/obj/machinery/wirejack_dummy/second = make_dummy(near_loc, 10)

	TEST_ASSERT_EQUAL(pai.start_wirejack(first, user), TRUE, "The holder could not start a wirejack.")
	pai.wirejack_messages.Cut()

	// Both the holder who tried and the pAI itself are told why nothing happened.
	TEST_ASSERT_EQUAL(pai.start_wirejack(second, user), FALSE, "A pAI already wirejacking started a second wirejack.")
	TEST_ASSERT_EQUAL(message_count(pai, user, "already wirejacking"), 1, "The holder was not told once that the pAI is already wirejacking.")
	TEST_ASSERT_EQUAL(message_count(pai, pai, "already wirejacking"), 1, "The pAI was not told once that it is already wirejacking.")
	TEST_ASSERT_EQUAL(pai.hacktarget, first, "A refused second wirejack took over the target.")

/datum/unit_test/pai_wirejack/entry_path/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/mob/living/carbon/human/user = make_card_user(near_loc, pai)
	var/obj/machinery/door/airlock/wirejack_test/airlock = allocate(/obj/machinery/door/airlock/wirejack_test, next_loc)

	// The real holder path: machinery/attackby sees the card and hands it to the pAI.
	airlock.attackby(pai.card, user)
	TEST_ASSERT_EQUAL(pai.hacktarget, airlock, "Using the card on an airlock did not start a wirejack on it.")
	TEST_ASSERT_EQUAL(istext(pai.wirejack_timer_id), TRUE, "Using the card on an airlock did not start the wirejack's timer.")

	var/ticks = ticks_to_complete(pai) + 1
	TEST_ASSERT_EQUAL(ticks >= 5 && ticks <= 10, TRUE, "The airlock hack took [ticks] ticks, outside the 5-10 tick window.")
	TEST_ASSERT_EQUAL(airlock.opens, 1, "The wirejacked airlock did not open.")
	TEST_ASSERT_EQUAL(pai.hacktarget, null, "A finished wirejack kept its target.")
	// The holder, not the pAI, hears that it worked.
	TEST_ASSERT_EQUAL(message_count(pai, user, "Wirejack engaged"), 1, "The holder was not told once that the wirejack worked.")
	TEST_ASSERT_EQUAL(message_count(pai, pai, "Wirejack engaged"), 0, "The pAI was told the wirejack worked, though the holder started it.")

/datum/unit_test/pai_wirejack/vending_full_run
	var/datum/mind/window_mind

/datum/unit_test/pai_wirejack/vending_full_run/Destroy()
	// The mind isn't allocate()d, since minds must never be deleted: close its window and let go of the holder.
	if(window_mind)
		window_mind.CloseAllWindows()
		if(window_mind.current)
			window_mind.current.mind = null
		window_mind.current = null
	return ..()

/datum/unit_test/pai_wirejack/vending_full_run/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/mob/living/carbon/human/user = make_card_user(near_loc, pai)
	var/obj/machinery/vending/vendor = allocate(/obj/machinery/vending, next_loc)
	vendor.stat = 0 // Its power_change() is spawn()ed, so make sure it counts as powered now, or its window would close.
	var/extended_before = vendor.extended_inventory
	var/scan_before = vendor.scan_id

	// The holder has the machine's on-screen window open, which has to show the hacked inventory.
	window_mind = new("pai_wirejack_vending_unit_test")
	window_mind.current = user
	user.mind = window_mind
	var/datum/mind_ui/window/vending/unit_test/wirejack_test/W = user.OpenWindow(/datum/mind_ui/window/vending/unit_test/wirejack_test, vendor, vendor.mind_ui_schema)
	TEST_ASSERT_NOTNULL(W, "The vending machine's window did not open.")

	// The real holder path: vending/attackby() passes the card on to machinery/attackby(), which hands it to the pAI.
	vendor.attackby(pai.card, user)
	TEST_ASSERT_EQUAL(pai.hacktarget, vendor, "Using the card on a vending machine did not start a wirejack on it.")
	TEST_ASSERT_EQUAL(istext(pai.wirejack_timer_id), TRUE, "Using the card on a vending machine did not start the wirejack's timer.")
	TEST_ASSERT_EQUAL(vendor.extended_inventory, extended_before, "Starting a wirejack on a vending machine toggled its extended inventory at once.")
	var/refreshes = W.refreshes

	ticks_to_complete(pai)
	TEST_ASSERT_EQUAL(pai.hacktarget, null, "The vending machine wirejack did not finish.")
	TEST_ASSERT_EQUAL(vendor.extended_inventory, !extended_before, "A finished wirejack did not toggle the vending machine's extended inventory.")
	TEST_ASSERT_EQUAL(vendor.scan_id, !scan_before, "A finished wirejack did not toggle the vending machine's ID scan.")
	TEST_ASSERT(!QDELETED(W), "The vending machine's window closed during the wirejack.")
	TEST_ASSERT(W.refreshes > refreshes, "A finished wirejack did not refresh the vending machine's open window, so it would not show the hacked inventory.")

/datum/unit_test/pai_wirejack/target_deleted/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/obj/machinery/wirejack_dummy/D = make_dummy(near_loc, 10)
	TEST_ASSERT_EQUAL(pai.start_wirejack(D, null), TRUE, "The pAI could not start a wirejack.")
	var/timer = pai.wirejack_timer_id
	pai.temp = null

	qdel(D)
	TEST_ASSERT_EQUAL(pai.wirejack_tick(), FALSE, "A wirejack carried on after its target was deleted.")
	TEST_ASSERT_EQUAL(pai.hacktarget, null, "A wirejack kept its deleted target.")
	TEST_ASSERT_EQUAL(pai.hackprogress, 0, "A wirejack on a deleted target kept its progress.")
	TEST_ASSERT_EQUAL(pai.temp, "Process aborted.", "The pAI was not told its wirejack was aborted.")
	TEST_ASSERT_EQUAL(pai.wirejack_timer_id, null, "A wirejack on a deleted target kept its timer id.")
	TEST_ASSERT_EQUAL(timeleft(timer), null, "A wirejack on a deleted target left its timer running.")

/datum/unit_test/pai_wirejack/table_no_message/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/mob/living/carbon/human/user = make_card_user(near_loc, pai)
	var/obj/machinery/door/table/wirejack_test/table = allocate(/obj/machinery/door/table/wirejack_test, next_loc)
	table.electronics = new /obj/item/weapon/circuitboard/airlock(table)
	TEST_ASSERT_EQUAL(table.can_wirejack(pai), TRUE, "A pAI cannot wirejack a table door with electronics.")

	// The table door's effect returns FALSE, so the holder is never told it was engaged (PR 2).
	TEST_ASSERT_EQUAL(table.wirejack_act(pai), FALSE, "A wirejacked table door reported that it was engaged.")
	TEST_ASSERT_EQUAL(table.switches, 1, "A wirejacked table door did not switch state.")

	pai.wirejack_messages.Cut()
	TEST_ASSERT_EQUAL(pai.start_wirejack(table, user), TRUE, "The holder could not start a wirejack on a table door.")
	ticks_to_complete(pai)
	TEST_ASSERT_EQUAL(table.switches, 2, "A finished wirejack on a table door did not switch it.")
	TEST_ASSERT_EQUAL(message_count(pai, user, "Wirejack engaged"), 0, "The holder was told a table door wirejack was engaged.")

/datum/unit_test/pai_wirejack/windoor_operating/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/mob/living/carbon/human/user = make_card_user(near_loc, pai)
	var/obj/machinery/door/window/wirejack_test/windoor = allocate(/obj/machinery/door/window/wirejack_test, next_loc)

	// A windoor that is already opening or closing ignores the click, so no hack starts.
	windoor.operating = 1
	windoor.attackby(pai.card, user)
	TEST_ASSERT_EQUAL(pai.hacktarget, null, "Using the card on an operating windoor started a wirejack.")

	windoor.operating = 0
	windoor.attackby(pai.card, user)
	TEST_ASSERT_EQUAL(pai.hacktarget, windoor, "Using the card on an idle windoor did not start a wirejack on it.")
	ticks_to_complete(pai)
	TEST_ASSERT_EQUAL(windoor.opens, 1, "The wirejacked windoor did not open.")

/datum/unit_test/pai_wirejack/hosted_range/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/obj/machinery/wirejack_host/host = allocate(/obj/machinery/wirejack_host, near_loc)
	host.install_pai(pai.card)
	TEST_ASSERT_EQUAL(pai.card.loc, host, "The card did not go into the host.")
	TEST_ASSERT_EQUAL(get_turf(pai), get_turf(host), "A hosted pAI is not on its host's turf.")

	var/obj/machinery/wirejack_dummy/D = make_dummy(next_loc, 20)

	// The card sits in a host next to the target, so the hack runs.
	TEST_ASSERT_EQUAL(pai.start_wirejack(D, null), TRUE, "A pAI in a host next to the target could not start a wirejack.")
	pai.wirejack_tick()
	TEST_ASSERT_EQUAL(pai.hacktarget, D, "A wirejack from a host next to the target stopped.")

	// The host walks three tiles away: the range is measured from the host's turf.
	host.forceMove(walk_loc)
	TEST_ASSERT_EQUAL(pai.wirejack_tick(), FALSE, "A wirejack carried on after the host moved out of range.")
	TEST_ASSERT_EQUAL(pai.hacktarget, null, "A wirejack aborted by the host moving off kept its target.")
	TEST_ASSERT_EQUAL(pai.temp, "Process aborted.", "The pAI was not told its wirejack was aborted.")
	TEST_ASSERT_EQUAL(D.activations, 0, "A wirejack aborted by the host moving off applied its effect.")

/datum/unit_test/pai_wirejack/camera/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/obj/machinery/camera/camera = allocate(/obj/machinery/camera, near_loc)

	// The camera's WIREJACK flag is back on, so a pAI can wirejack it.
	TEST_ASSERT_EQUAL(camera.can_wirejack(pai), TRUE, "A pAI cannot wirejack a camera.")
	camera.attack_pai(pai)
	TEST_ASSERT_EQUAL(pai.hacktarget, camera, "A pAI using a camera did not start a wirejack on it.")

	var/ticks = ticks_to_complete(pai)
	if(ticks < 4 || ticks > 9)
		TEST_FAIL("The camera hack took [ticks] further ticks, outside the 4-9 tick window.")
	TEST_ASSERT_EQUAL(pai.current, camera, "A wirejacked camera did not feed the pAI.")
	// The pAI itself started this one, so it is the one told.
	TEST_ASSERT_EQUAL(message_count(pai, pai, "Wirejack engaged"), 1, "The pAI was not told once that its camera wirejack worked.")

/datum/unit_test/pai_wirejack/camera_card_hit/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/mob/living/carbon/human/user = make_card_user(near_loc, pai)
	var/obj/machinery/camera/camera = allocate(/obj/machinery/camera, next_loc)
	var/health_before = camera.health
	pai.card.force = 25 // Well over CAMERA_MIN_WEAPON_DAMAGE, so the hit branch would hurt.
	user.a_intent = I_HURT

	camera.attackby(pai.card, user)

	// A card wirejacks a camera; it never hits it.
	TEST_ASSERT_EQUAL(camera.health, health_before, "Using a pAI card on a camera damaged it.")
	TEST_ASSERT_EQUAL(pai.hacktarget, camera, "Using a pAI card on a camera did not start a wirejack on it.")

/datum/unit_test/pai_wirejack/camera_exit/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/obj/machinery/camera/camera = allocate(/obj/machinery/camera, near_loc)
	camera.attack_pai(pai)
	ticks_to_complete(pai)
	TEST_ASSERT_EQUAL(pai.current, camera, "A wirejacked camera did not feed the pAI.")

	// The Wirejack screen offers the way out.
	usr = pai
	pai.Topic("", list("software" = SOFT_WJ, "camera" = "1", "sub" = "0"))
	usr = null
	TEST_ASSERT_EQUAL(pai.current, null, "The Wirejack screen did not take the pAI off the camera.")

	// And so does the verb, for a pAI that is already looking.
	camera.attack_pai(pai)
	ticks_to_complete(pai)
	TEST_ASSERT_EQUAL(pai.current, camera, "A camera wirejacked again did not feed the pAI.")
	pai.cancel_camera()
	TEST_ASSERT_EQUAL(pai.current, null, "The cancel camera verb did not take the pAI off the camera.")

/datum/unit_test/pai_wirejack/camera_view_z
	var/original_maxz

/datum/unit_test/pai_wirejack/camera_view_z/Destroy()
	// The camera is allocate()d: delete it before the z-level it may be on goes away.
	delete_allocated()
	if(original_maxz)
		world.maxz = original_maxz
	return ..()

/datum/unit_test/pai_wirejack/camera_view_z/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/obj/machinery/camera/camera = allocate(/obj/machinery/camera, near_loc)
	camera.attack_pai(pai)
	ticks_to_complete(pai)
	TEST_ASSERT_EQUAL(pai.current, camera, "A wirejacked camera did not feed the pAI.")

	// This case needs a turf on a z-level other than the test area's, which the test area can't give it.
	// The CI test map only has one z-level, so borrow a second one for this case. Destroy() gives it back,
	// and the camera, the only thing put there, is allocate()d, so it is deleted even if the test stops early.
	original_maxz = world.maxz
	if(world.maxz < 2)
		world.maxz = 2
	var/turf/other_z = locate(1, 1, 2) // Any turf on z-level 2 will do
	TEST_ASSERT_EQUAL(!!other_z, TRUE, "There is no turf on the second z-level.")

	camera.forceMove(other_z)
	TEST_ASSERT_EQUAL((get_turf(camera)).z, 2, "The camera did not move to the second z-level.")
	pai.check_camera_view()
	TEST_ASSERT_EQUAL(pai.current, null, "A camera on another z-level still feeds the pAI.")
	TEST_ASSERT_EQUAL(message_count(pai, pai, "out of range"), 1, "The pAI was not told once that it is out of range of the camera.")

	// Put the camera back before dropping the borrowed z-level.
	camera.forceMove(near_loc)
	world.maxz = original_maxz

/datum/unit_test/pai_wirejack/camera_view_range/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/mob/living/carbon/human/user = make_card_user(near_loc, pai)
	var/obj/machinery/camera/camera = allocate(/obj/machinery/camera, near_loc)
	camera.attack_pai(pai)
	ticks_to_complete(pai)
	TEST_ASSERT_EQUAL(pai.current, camera, "A wirejacked camera did not feed the pAI.")

	// The holder is still inside the camera's field of view.
	user.loc = far_loc
	pai.check_camera_view()
	TEST_ASSERT_EQUAL(pai.current, camera, "The camera feed ended while the holder was still in the camera's field of view.")

	// Walking past it ends the feed.
	user.loc = distant_loc
	pai.check_camera_view()
	TEST_ASSERT_EQUAL(pai.current, null, "The camera still feeds the pAI after the holder walked out of its field of view.")
	TEST_ASSERT_EQUAL(message_count(pai, pai, "out of range"), 1, "The pAI was not told once that it is out of range of the camera.")

/datum/unit_test/pai_wirejack/camera_view_ends/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/obj/machinery/camera/camera = allocate(/obj/machinery/camera, near_loc)
	camera.attack_pai(pai)
	ticks_to_complete(pai)
	TEST_ASSERT_EQUAL(pai.current, camera, "A wirejacked camera did not feed the pAI.")

	// A deactivated camera stops feeding.
	camera.status = 0
	pai.check_camera_view()
	TEST_ASSERT_EQUAL(pai.current, null, "A deactivated camera still feeds the pAI.")
	TEST_ASSERT_EQUAL(message_count(pai, pai, "feed goes dark"), 1, "The pAI was not told once that the deactivated camera's feed went dark.")

	// And a destroyed one does too.
	camera.status = 1
	camera.attack_pai(pai)
	ticks_to_complete(pai)
	TEST_ASSERT_EQUAL(pai.current, camera, "A reactivated camera wirejacked again did not feed the pAI.")
	pai.wirejack_messages.Cut()
	qdel(camera)
	pai.check_camera_view()
	TEST_ASSERT_EQUAL(pai.current, null, "A destroyed camera still feeds the pAI.")
	TEST_ASSERT_EQUAL(message_count(pai, pai, "feed goes dark"), 1, "The pAI was not told once that the destroyed camera's feed went dark.")
