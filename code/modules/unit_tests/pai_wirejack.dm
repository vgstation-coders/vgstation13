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

// A bare host: the card's turf is the host's turf, as in a drone, a mech or a mulebot.
/obj/machinery/wirejack_host
	name = "wirejack test host"

/datum/unit_test/pai_wirejack
	var/turf/near_loc
	var/turf/next_loc
	var/turf/far_loc
	var/turf/walk_loc
	var/turf/distant_loc
	var/list/junk = list()

/datum/unit_test/pai_wirejack/New()
	..()
	// The framework's own test turfs, so this works on every map.
	near_loc = run_loc_bottom_left
	next_loc = locate(near_loc.x + 1, near_loc.y, near_loc.z)
	walk_loc = locate(near_loc.x + 3, near_loc.y, near_loc.z)
	far_loc = locate(near_loc.x + 5, near_loc.y, near_loc.z)
	distant_loc = locate(near_loc.x + WIREJACK_CAMERA_RANGE + 2, near_loc.y, near_loc.z)

/datum/unit_test/pai_wirejack/Destroy()
	for(var/atom/movable/A in junk)
		qdel(A)
	junk.Cut()
	..()

/datum/unit_test/pai_wirejack/proc/make_pai(turf/where)
	var/obj/item/device/paicard/card = new(where)
	var/mob/living/silicon/pai/wirejack_test/pai = new(card)
	card.setPersonality(pai)
	pai.software += SOFT_WJ
	pai.screen = SOFT_WJ
	junk += list(card, pai)
	return pai

/datum/unit_test/pai_wirejack/proc/make_card_user(turf/where, var/mob/living/silicon/pai/wirejack_test/pai)
	var/mob/living/carbon/human/user = new(where)
	junk += user
	user.loc = where // A freshly built human lands somewhere random; put it where this test wants it.
	user.put_in_hands(pai.card)
	if(pai.card.loc != user)
		fail("The card did not go into the holder's hand.")
	return user

// How many messages with this text the pAI sent to this target.
/datum/unit_test/pai_wirejack/proc/message_count(var/mob/living/silicon/pai/wirejack_test/pai, var/mob/target, var/needle)
	var/count = 0
	for(var/entry in pai.wirejack_messages)
		if(entry["target"] == target && findtext(entry["message"], needle))
			count++
	return count

/datum/unit_test/pai_wirejack/proc/make_dummy(turf/where, var/step_pct = 50)
	var/obj/machinery/wirejack_dummy/D = new(where)
	D.step_pct = step_pct
	junk += D
	return D

// The ticks the job still needs after the one start_wirejack() already ran.
/datum/unit_test/pai_wirejack/proc/ticks_to_complete(var/mob/living/silicon/pai/pai, var/limit = 20)
	var/ticks = 0
	while(pai.hacktarget && ticks < limit)
		ticks++
		pai.wirejack_tick()
	return ticks

/datum/unit_test/pai_wirejack/start() // The subtypes are the actual cases; this one only carries the helpers.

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
	var/mob/living/silicon/pai/pai = make_pai(near_loc)
	var/mob/living/carbon/human/user = make_card_user(near_loc, pai)
	var/obj/machinery/wirejack_dummy/D = make_dummy(next_loc, 20)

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
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/obj/machinery/wirejack_dummy/first = make_dummy(near_loc, 10)
	var/obj/machinery/wirejack_dummy/second = make_dummy(near_loc, 50)

	assert_eq(pai.start_wirejack(first, null), TRUE)
	var/progress = pai.hackprogress
	assert_eq(pai.hacktarget, first)

	// A second start is refused instead of sharing hackprogress and doubling the speed.
	assert_eq(pai.start_wirejack(second, null), FALSE)
	assert_eq(pai.hacktarget, first)
	assert_eq(pai.hackprogress, progress)
	assert_eq(message_count(pai, pai, "already wirejacking"), 1)

	pai.wirejack_tick()
	assert_eq(pai.hackprogress, min(WIREJACK_COMPLETE, progress + WIREJACK_STEP_MIN))
	assert_eq(second.activations, 0)
	assert_eq(pai.hacktarget, first)

/datum/unit_test/pai_wirejack/busy_message/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/mob/living/carbon/human/user = make_card_user(near_loc, pai)
	var/obj/machinery/wirejack_dummy/first = make_dummy(near_loc, 10)
	var/obj/machinery/wirejack_dummy/second = make_dummy(near_loc, 10)

	assert_eq(pai.start_wirejack(first, user), TRUE)
	pai.wirejack_messages.Cut()

	// Both the holder who tried and the pAI itself are told why nothing happened.
	assert_eq(pai.start_wirejack(second, user), FALSE)
	assert_eq(message_count(pai, user, "already wirejacking"), 1)
	assert_eq(message_count(pai, pai, "already wirejacking"), 1)
	assert_eq(pai.hacktarget, first)

/datum/unit_test/pai_wirejack/entry_path/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/mob/living/carbon/human/user = make_card_user(near_loc, pai)
	var/obj/machinery/door/airlock/wirejack_test/airlock = new(next_loc)
	junk += airlock

	// The real holder path: machinery/attackby sees the card and hands it to the pAI.
	airlock.attackby(pai.card, user)
	assert_eq(pai.hacktarget, airlock)
	assert_eq(istext(pai.wirejack_timer_id), TRUE)

	var/ticks = ticks_to_complete(pai) + 1
	assert_eq(ticks >= 5 && ticks <= 10, TRUE)
	assert_eq(airlock.opens, 1)
	assert_eq(pai.hacktarget, null)
	// The holder, not the pAI, hears that it worked.
	assert_eq(message_count(pai, user, "Wirejack engaged"), 1)
	assert_eq(message_count(pai, pai, "Wirejack engaged"), 0)

/datum/unit_test/pai_wirejack/target_deleted/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/obj/machinery/wirejack_dummy/D = make_dummy(near_loc, 10)
	assert_eq(pai.start_wirejack(D, null), TRUE)
	var/timer = pai.wirejack_timer_id
	pai.temp = null

	qdel(D)
	assert_eq(pai.wirejack_tick(), FALSE)
	assert_eq(pai.hacktarget, null)
	assert_eq(pai.hackprogress, 0)
	assert_eq(pai.temp, "Process aborted.")
	assert_eq(pai.wirejack_timer_id, null)
	assert_eq(timeleft(timer), null)

/datum/unit_test/pai_wirejack/table_no_message/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/mob/living/carbon/human/user = make_card_user(near_loc, pai)
	var/obj/machinery/door/table/wirejack_test/table = new(next_loc)
	junk += table
	table.electronics = new /obj/item/weapon/circuitboard/airlock(table)
	assert_eq(table.can_wirejack(pai), TRUE)

	// The table door's effect returns FALSE, so the holder is never told it was engaged (PR 2).
	assert_eq(table.wirejack_act(pai), FALSE)
	assert_eq(table.switches, 1)

	pai.wirejack_messages.Cut()
	assert_eq(pai.start_wirejack(table, user), TRUE)
	ticks_to_complete(pai)
	assert_eq(table.switches, 2)
	assert_eq(message_count(pai, user, "Wirejack engaged"), 0)

/datum/unit_test/pai_wirejack/windoor_operating/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/mob/living/carbon/human/user = make_card_user(near_loc, pai)
	var/obj/machinery/door/window/wirejack_test/windoor = new(next_loc)
	junk += windoor

	// A windoor that is already opening or closing ignores the click, so no hack starts.
	windoor.operating = 1
	windoor.attackby(pai.card, user)
	assert_eq(pai.hacktarget, null)

	windoor.operating = 0
	windoor.attackby(pai.card, user)
	assert_eq(pai.hacktarget, windoor)
	ticks_to_complete(pai)
	assert_eq(windoor.opens, 1)

/datum/unit_test/pai_wirejack/hosted_range/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/obj/machinery/wirejack_host/host = new(near_loc)
	junk += host
	host.install_pai(pai.card)
	assert_eq(pai.card.loc, host)
	assert_eq(get_turf(pai), get_turf(host))

	var/obj/machinery/wirejack_dummy/D = make_dummy(next_loc, 20)

	// The card sits in a host next to the target, so the hack runs.
	assert_eq(pai.start_wirejack(D, null), TRUE)
	pai.wirejack_tick()
	assert_eq(pai.hacktarget, D)

	// The host walks three tiles away: the range is measured from the host's turf.
	host.forceMove(walk_loc)
	assert_eq(pai.wirejack_tick(), FALSE)
	assert_eq(pai.hacktarget, null)
	assert_eq(pai.temp, "Process aborted.")
	assert_eq(D.activations, 0)

/datum/unit_test/pai_wirejack/camera/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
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
	// The pAI itself started this one, so it is the one told.
	assert_eq(message_count(pai, pai, "Wirejack engaged"), 1)

/datum/unit_test/pai_wirejack/camera_card_hit/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/mob/living/carbon/human/user = make_card_user(near_loc, pai)
	var/obj/machinery/camera/camera = new(next_loc)
	junk += camera
	var/health_before = camera.health
	pai.card.force = 25 // Well over CAMERA_MIN_WEAPON_DAMAGE, so the hit branch would hurt.
	user.a_intent = I_HURT

	camera.attackby(pai.card, user)

	// A card wirejacks a camera; it never hits it.
	assert_eq(camera.health, health_before)
	assert_eq(pai.hacktarget, camera)

/datum/unit_test/pai_wirejack/camera_exit/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/obj/machinery/camera/camera = new(near_loc)
	junk += camera
	camera.attack_pai(pai)
	ticks_to_complete(pai)
	assert_eq(pai.current, camera)

	// The Wirejack screen offers the way out.
	usr = pai
	pai.Topic("", list("software" = SOFT_WJ, "camera" = "1", "sub" = "0"))
	usr = null
	assert_eq(pai.current, null)

	// And so does the verb, for a pAI that is already looking.
	camera.attack_pai(pai)
	ticks_to_complete(pai)
	assert_eq(pai.current, camera)
	pai.cancel_camera()
	assert_eq(pai.current, null)

/datum/unit_test/pai_wirejack/camera_view_z/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/obj/machinery/camera/camera = new(near_loc)
	junk += camera
	camera.attack_pai(pai)
	ticks_to_complete(pai)
	assert_eq(pai.current, camera)

	// The CI test map only has one z-level, so borrow a second one for this case.
	var/original_maxz = world.maxz
	if(world.maxz < 2)
		world.maxz = 2
	var/turf/other_z = locate(1, 1, 2)
	assert_eq(!!other_z, TRUE)

	camera.forceMove(other_z)
	assert_eq((get_turf(camera)).z, 2)
	pai.check_camera_view()
	assert_eq(pai.current, null)
	assert_eq(message_count(pai, pai, "out of range"), 1)

	// Put the camera back before dropping the borrowed z-level.
	camera.forceMove(near_loc)
	world.maxz = original_maxz

/datum/unit_test/pai_wirejack/camera_view_range/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/mob/living/carbon/human/user = make_card_user(near_loc, pai)
	var/obj/machinery/camera/camera = new(near_loc)
	junk += camera
	camera.attack_pai(pai)
	ticks_to_complete(pai)
	assert_eq(pai.current, camera)

	// The holder is still inside the camera's field of view.
	user.loc = far_loc
	pai.check_camera_view()
	assert_eq(pai.current, camera)

	// Walking well past it ends the feed.
	user.loc = distant_loc
	pai.check_camera_view()
	assert_eq(pai.current, null)
	assert_eq(message_count(pai, pai, "out of range"), 1)

/datum/unit_test/pai_wirejack/camera_view_ends/start()
	var/mob/living/silicon/pai/wirejack_test/pai = make_pai(near_loc)
	var/obj/machinery/camera/camera = new(near_loc)
	junk += camera
	camera.attack_pai(pai)
	ticks_to_complete(pai)
	assert_eq(pai.current, camera)

	// A deactivated camera stops feeding.
	camera.status = 0
	pai.check_camera_view()
	assert_eq(pai.current, null)
	assert_eq(message_count(pai, pai, "feed goes dark"), 1)

	// And a destroyed one does too.
	camera.status = 1
	camera.attack_pai(pai)
	ticks_to_complete(pai)
	assert_eq(pai.current, camera)
	pai.wirejack_messages.Cut()
	qdel(camera)
	pai.check_camera_view()
	assert_eq(pai.current, null)
	assert_eq(message_count(pai, pai, "feed goes dark"), 1)
