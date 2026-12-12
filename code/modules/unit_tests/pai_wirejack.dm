// The pAI wirejack: one stoppable job per pAI, and every target keeps the effect it always had.
// The timer callback is driven directly, so nothing here can yield mid-test.

/obj/machinery/wirejack_dummy
	name = "wirejack dummy"
	var/step = 50
	var/activations = 0

/obj/machinery/wirejack_dummy/can_wirejack(var/mob/living/silicon/pai/P)
	return TRUE

/obj/machinery/wirejack_dummy/wirejack_step(var/mob/living/silicon/pai/P)
	if(step <= 0)
		return ..() // The /atom default, rand(WIREJACK_STEP_MIN, WIREJACK_STEP_MAX).
	return step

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

/datum/unit_test/pai_wirejack
	var/turf/near_loc
	var/turf/next_loc
	var/turf/far_loc
	var/turf/walk_loc
	var/list/junk = list()

/datum/unit_test/pai_wirejack/New()
	..()
	// The framework's own test turfs, so this works on every map.
	near_loc = run_loc_bottom_left
	next_loc = locate(near_loc.x + 1, near_loc.y, near_loc.z)
	walk_loc = locate(near_loc.x + 3, near_loc.y, near_loc.z)
	far_loc = locate(near_loc.x + 5, near_loc.y, near_loc.z)

/datum/unit_test/pai_wirejack/Destroy()
	for(var/atom/movable/A in junk)
		qdel(A)
	junk.Cut()
	..()

/datum/unit_test/pai_wirejack/proc/make_pai(turf/where)
	var/obj/item/device/paicard/card = new(where)
	var/mob/living/silicon/pai/pai = new(card)
	card.setPersonality(pai)
	pai.software += SOFT_WJ
	pai.screen = SOFT_WJ
	junk += list(card, pai)
	return pai

/datum/unit_test/pai_wirejack/proc/make_dummy(turf/where, var/step = 50)
	var/obj/machinery/wirejack_dummy/D = new(where)
	D.step = step
	junk += D
	return D

// The ticks the job still needs after the one start_wirejack() already ran.
/datum/unit_test/pai_wirejack/proc/ticks_to_complete(var/mob/living/silicon/pai/pai, var/limit = 20)
	var/ticks = 0
	while(pai.hacktarget && ticks < limit)
		ticks++
		pai.wirejack_tick()
	return ticks

/datum/unit_test/pai_wirejack/start()

/datum/unit_test/pai_wirejack/effects/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)

	var/obj/machinery/door/airlock/wirejack_test/airlock = new(near_loc)
	junk += airlock
	airlock.wirejack_act(pai)
	assert_eq(airlock.opens, 1)
	assert_eq(airlock.closes, 0)

	var/obj/machinery/door/window/wirejack_test/windoor = new(near_loc)
	junk += windoor
	windoor.wirejack_act(pai)
	assert_eq(windoor.opens, 1)
	assert_eq(windoor.closes, 0)

	var/obj/machinery/door/table/wirejack_test/table = new(near_loc)
	junk += table
	table.wirejack_act(pai)
	assert_eq(table.switches, 1)

	var/obj/machinery/power/apc/apc = new(near_loc)
	junk += apc
	var/apc_locked = apc.locked
	apc.wirejack_act(pai)
	assert_eq(apc.locked, !apc_locked)

	var/obj/machinery/alarm/alarm = new(near_loc)
	junk += alarm
	var/alarm_locked = alarm.locked
	alarm.wirejack_act(pai)
	assert_eq(alarm.locked, !alarm_locked)

	var/obj/machinery/vending/vendor = new(near_loc)
	junk += vendor
	var/extended_before = vendor.extended_inventory
	var/scan_before = vendor.scan_id
	vendor.wirejack_act(pai)
	assert_eq(vendor.extended_inventory, !extended_before)
	assert_eq(vendor.scan_id, !scan_before)

/datum/unit_test/pai_wirejack/gates/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)

	// The flag is the machinery's gate.
	var/obj/machinery/door/airlock/airlock = new(near_loc)
	junk += airlock
	assert_eq(airlock.can_wirejack(pai), TRUE)

	// Clockwork airlocks opt out of the flag.
	var/obj/machinery/door/airlock/clockwork/clockwork = new(near_loc)
	junk += clockwork
	assert_eq(clockwork.can_wirejack(pai), FALSE)

	// Table doors need electronics and must not be emagged.
	var/obj/machinery/door/table/table = new(near_loc)
	junk += table
	assert_eq(table.can_wirejack(pai), FALSE)
	table.electronics = new /obj/item/weapon/circuitboard/airlock(table)
	assert_eq(table.can_wirejack(pai), TRUE)
	table.emagged = 1
	assert_eq(table.can_wirejack(pai), FALSE)

/datum/unit_test/pai_wirejack/full_run/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)
	var/obj/machinery/wirejack_dummy/D = make_dummy(near_loc, 50)
	assert_eq(pai.start_wirejack(D, null), TRUE)
	assert_eq(pai.hacktarget, D)
	assert_eq(D.activations, 0)
	var/timer = pai.wirejack_timer_id
	assert_eq(istext(timer), TRUE)
	assert_eq(timeleft(timer) > 0, TRUE)

	pai.wirejack_tick()
	assert_eq(D.activations, 1)
	assert_eq(pai.hacktarget, null)
	assert_eq(pai.hackprogress, 0)
	assert_eq(pai.wirejack_timer_id, null)
	assert_eq(timeleft(timer), null)

	// Nothing keeps ticking afterwards.
	pai.wirejack_tick()
	assert_eq(D.activations, 1)

/datum/unit_test/pai_wirejack/timing/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)

	// Fixed steps pin the extremes: 20% is 5 ticks (4 s), 10% is 10 ticks (9 s).
	var/obj/machinery/wirejack_dummy/fast = make_dummy(near_loc, WIREJACK_STEP_MAX)
	assert_eq(pai.start_wirejack(fast, null), TRUE)
	assert_eq(ticks_to_complete(pai) + 1, 5)
	assert_eq(fast.activations, 1)

	var/obj/machinery/wirejack_dummy/slow = make_dummy(near_loc, WIREJACK_STEP_MIN)
	assert_eq(pai.start_wirejack(slow, null), TRUE)
	assert_eq(ticks_to_complete(pai) + 1, 10)
	assert_eq(slow.activations, 1)

	// The default step is rand(10, 20), so a hack is 5 to 10 ticks, which is 4-9 seconds.
	for(var/i in 1 to 20)
		var/obj/machinery/wirejack_dummy/D = make_dummy(near_loc, 0)
		assert_eq(pai.start_wirejack(D, null), TRUE)
		var/ticks = ticks_to_complete(pai) + 1
		if(ticks < 5 || ticks > 10)
			fail("A default-step hack took [ticks] ticks, outside the 5-10 (4-9 s) window.")
		assert_eq(D.activations, 1)
		pai.stop_wirejack()

/datum/unit_test/pai_wirejack/distance_abort/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)
	var/obj/machinery/wirejack_dummy/D = make_dummy(near_loc, 10)
	pai.temp = null
	assert_eq(pai.start_wirejack(D, null), TRUE)
	var/timer = pai.wirejack_timer_id

	pai.card.forceMove(far_loc)
	assert_eq(pai.wirejack_tick(), FALSE)
	assert_eq(pai.hacktarget, null)
	assert_eq(pai.hackprogress, 0)
	assert_eq(pai.temp, "Process aborted.")
	assert_eq(D.activations, 0)
	assert_eq(pai.wirejack_timer_id, null)
	assert_eq(timeleft(timer), null)

/datum/unit_test/pai_wirejack/holder_range/start()
	var/mob/living/carbon/human/user = new(near_loc)
	junk += user
	// A freshly built human lands somewhere random on the map, and forceMove() does not relocate a
	// mob here, so put it where this test wants it directly.
	user.loc = near_loc
	var/mob/living/silicon/pai/pai = make_pai(near_loc)
	var/obj/machinery/wirejack_dummy/D = make_dummy(next_loc, 20)

	user.put_in_hands(pai.card)
	assert_eq(pai.card.loc, user)
	assert_eq(get_turf(user), near_loc)

	// The card is in a hand next to the target, so the hack runs.
	assert_eq(pai.start_wirejack(D, null), TRUE)
	pai.wirejack_tick()
	assert_eq(pai.hacktarget, D)
	assert_eq(D.activations, 0)

	// The holder walks two tiles away: the range is measured from the holder's turf.
	user.loc = walk_loc
	assert_eq(pai.wirejack_tick(), FALSE)
	assert_eq(pai.hacktarget, null)
	assert_eq(pai.temp, "Process aborted.")
	assert_eq(D.activations, 0)

/datum/unit_test/pai_wirejack/screen_gate/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)
	var/obj/machinery/wirejack_dummy/D = make_dummy(near_loc, 10)

	// The Wirejack screen is the pAI's consent, so nothing starts without it.
	pai.screen = "main"
	assert_eq(pai.start_wirejack(D, null), FALSE)
	assert_eq(pai.hacktarget, null)

	// Closing the screen mid-hack aborts silently, with no temp message.
	pai.screen = SOFT_WJ
	assert_eq(pai.start_wirejack(D, null), TRUE)
	var/timer = pai.wirejack_timer_id
	pai.screen = "main"
	pai.temp = null
	assert_eq(pai.wirejack_tick(), FALSE)
	assert_eq(pai.hacktarget, null)
	assert_eq(pai.temp, null)
	assert_eq(D.activations, 0)
	assert_eq(timeleft(timer), null)

	// Uninstalled software refuses even with the screen open.
	pai.screen = SOFT_WJ
	pai.software -= SOFT_WJ
	assert_eq(pai.start_wirejack(D, null), FALSE)
	assert_eq(pai.hacktarget, null)

/datum/unit_test/pai_wirejack/cancel/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)
	var/obj/machinery/wirejack_dummy/D = make_dummy(near_loc, 10)
	assert_eq(pai.start_wirejack(D, null), TRUE)
	var/timer = pai.wirejack_timer_id
	assert_eq(istext(timer), TRUE)

	usr = pai
	pai.Topic("", list("software" = SOFT_WJ, "cancel" = "1", "sub" = "0"))
	usr = null

	assert_eq(pai.hacktarget, null)
	assert_eq(pai.hackprogress, 0)
	assert_eq(pai.wirejack_timer_id, null)
	assert_eq(timeleft(timer), null)
	assert_eq(D.activations, 0)

	// Nothing wakes up after the cancel.
	pai.wirejack_tick()
	assert_eq(D.activations, 0)

/datum/unit_test/pai_wirejack/death_mid_hack/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)
	var/obj/machinery/wirejack_dummy/D = make_dummy(near_loc, 10)
	assert_eq(pai.start_wirejack(D, null), TRUE)
	var/timer = pai.wirejack_timer_id
	assert_eq(istext(timer), TRUE)

	// The card's Destroy kills the pAI, which has to let go of its timer.
	qdel(pai.card)
	assert_eq(timeleft(timer), null)
	assert_eq(D.activations, 0)

/datum/unit_test/pai_wirejack/one_at_a_time/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)
	var/obj/machinery/wirejack_dummy/first = make_dummy(near_loc, 10)
	var/obj/machinery/wirejack_dummy/second = make_dummy(near_loc, 50)

	assert_eq(pai.start_wirejack(first, null), TRUE)
	var/progress = pai.hackprogress
	assert_eq(pai.hacktarget, first)

	// A second start is refused instead of sharing hackprogress and doubling the speed.
	assert_eq(pai.start_wirejack(second, null), FALSE)
	assert_eq(pai.hacktarget, first)
	assert_eq(pai.hackprogress, progress)

	pai.wirejack_tick()
	assert_eq(pai.hackprogress, min(WIREJACK_COMPLETE, progress + WIREJACK_STEP_MIN))
	assert_eq(second.activations, 0)
	assert_eq(pai.hacktarget, first)

/datum/unit_test/pai_wirejack/camera/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)
	var/obj/machinery/camera/camera = new(near_loc)
	junk += camera

	// The camera's WIREJACK flag is back on, so a pAI can wirejack it.
	assert_eq(camera.can_wirejack(pai), TRUE)
	camera.attack_pai(pai)
	assert_eq(pai.hacktarget, camera)

	var/ticks = ticks_to_complete(pai)
	if(ticks < 4 || ticks > 9)
		fail("The camera hack took [ticks] further ticks, outside the 4-9 tick window.")
	assert_eq(pai.current, camera)
