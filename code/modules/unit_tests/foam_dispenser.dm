// The dispensers sit next to the centre of the test area. Their foam spreads three
// tiles on its own and lingers after they are gone: the test area's cleanup deletes
// it, and in a 9x9 area there is none outside. Foam that does get out dissolves by
// itself after a few seconds.
/datum/unit_test/foam_dispenser
	abstract_type = /datum/unit_test/foam_dispenser
	var/turf/centre

/datum/unit_test/foam_dispenser/New()
	..()
	centre = get_test_centre()

/datum/unit_test/foam_dispenser/Destroy()
	for(var/obj/machinery/ai_slipper/dispenser in allocated)
		dispenser.cooldown_time = 0 // lets the spawned slip_process loop end instead of holding the ref for 10s
	return ..()

/datum/unit_test/foam_dispenser/proc/make_dispenser(turf/where, dispenser_uses, dispenser_disabled)
	var/obj/machinery/ai_slipper/dispenser = allocate(/obj/machinery/ai_slipper, where)
	dispenser.stat = 0
	dispenser.locked = FALSE
	dispenser.uses = dispenser_uses
	dispenser.disabled = dispenser_disabled
	return dispenser

/datum/unit_test/foam_dispenser/proc/make_user(turf/where)
	return allocate(/mob/living/carbon/human, where)

// A disabled dispenser never fires: neither the panel's Activate link nor the AI's
// shift-click gets foam out of it, and both leave the uses alone.
/datum/unit_test/foam_dispenser/disabled_dispenser_does_not_fire/start()
	var/mob/living/carbon/human/user = make_user(centre)

	var/obj/machinery/ai_slipper/panel_dispenser = make_dispenser(get_step(centre, NORTH), 3, TRUE)
	spawn()
		usr = user
		panel_dispenser.Topic("toggleUse=1", list("toggleUse" = "1"))
	sleep(1)
	TEST_ASSERT_EQUAL(panel_dispenser.disabled, TRUE, "Activating a disabled dispenser from its panel enabled it.")
	TEST_ASSERT_EQUAL(panel_dispenser.uses, 3, "A disabled dispenser used up foam.")
	TEST_ASSERT_EQUAL(panel_dispenser.cooldown_on, FALSE, "The dispenser went on cooldown without firing.")

	var/obj/machinery/ai_slipper/ai_dispenser = make_dispenser(get_step(centre, SOUTH), 3, TRUE)
	spawn()
		ai_dispenser.AIShiftClick(user)
	sleep(1)
	TEST_ASSERT_EQUAL(ai_dispenser.disabled, TRUE, "Shift-clicking a disabled dispenser as the AI enabled it.")
	TEST_ASSERT_EQUAL(ai_dispenser.uses, 3, "A disabled dispenser used up foam.")
	TEST_ASSERT_EQUAL(ai_dispenser.cooldown_on, FALSE, "The dispenser went on cooldown without firing.")

// An enabled dispenser fires from both controls, and a second activation during
// the cooldown does nothing.
/datum/unit_test/foam_dispenser/enabled_dispenser_fires/start()
	var/mob/living/carbon/human/user = make_user(centre)

	var/obj/machinery/ai_slipper/panel_dispenser = make_dispenser(get_step(centre, NORTH), 3, FALSE)
	spawn()
		usr = user
		panel_dispenser.Topic("toggleUse=1", list("toggleUse" = "1"))
	sleep(1)
	TEST_ASSERT_EQUAL(panel_dispenser.disabled, FALSE, "Firing an enabled dispenser disabled it.")
	TEST_ASSERT_EQUAL(panel_dispenser.uses, 2, "The dispenser did not use exactly one charge of foam.")
	TEST_ASSERT_EQUAL(panel_dispenser.cooldown_on, TRUE, "A fired dispenser did not go on cooldown.")

	var/obj/machinery/ai_slipper/ai_dispenser = make_dispenser(get_step(centre, SOUTH), 3, FALSE)
	spawn()
		ai_dispenser.AIShiftClick(user)
	sleep(1)
	TEST_ASSERT_EQUAL(ai_dispenser.disabled, FALSE, "Firing an enabled dispenser disabled it.")
	TEST_ASSERT_EQUAL(ai_dispenser.uses, 2, "The dispenser did not use exactly one charge of foam.")
	TEST_ASSERT_EQUAL(ai_dispenser.cooldown_on, TRUE, "A fired dispenser did not go on cooldown.")

	// Still cooling down: a second activation does nothing.
	spawn()
		ai_dispenser.AIShiftClick(user)
	sleep(1)
	TEST_ASSERT_EQUAL(ai_dispenser.uses, 2, "A dispenser fired again while cooling down.")

// An empty dispenser must not fire or go below zero uses, from either control.
/datum/unit_test/foam_dispenser/empty_dispenser_does_not_fire/start()
	var/mob/living/carbon/human/user = make_user(centre)

	var/obj/machinery/ai_slipper/panel_dispenser = make_dispenser(get_step(centre, NORTH), 0, FALSE)
	spawn()
		usr = user
		panel_dispenser.Topic("toggleUse=1", list("toggleUse" = "1"))
	sleep(1)
	TEST_ASSERT_EQUAL(panel_dispenser.uses, 0, "An empty dispenser went below zero uses.")
	TEST_ASSERT_EQUAL(panel_dispenser.cooldown_on, FALSE, "The dispenser went on cooldown without firing.")

	var/obj/machinery/ai_slipper/ai_dispenser = make_dispenser(get_step(centre, SOUTH), 0, FALSE)
	spawn()
		ai_dispenser.AIShiftClick(user)
	sleep(1)
	TEST_ASSERT_EQUAL(ai_dispenser.uses, 0, "An empty dispenser went below zero uses.")
	TEST_ASSERT_EQUAL(ai_dispenser.cooldown_on, FALSE, "The dispenser went on cooldown without firing.")

// Activate fires an enabled dispenser and the panel that offered it is redrawn:
// Topic()'s toggleUse branch no longer returns early, so it falls through to the
// redraw, and dispense_foam() hands slip_process() to spawn(0), so the redraw does
// not wait out the 10 second cooldown. The panel is rendered by attack_ai(), which
// sets the user's machine.
/datum/unit_test/foam_dispenser/activation_redraws_the_panel/start()
	var/mob/living/carbon/human/user = make_user(centre)
	var/obj/machinery/ai_slipper/dispenser = make_dispenser(get_step(centre, NORTH), 3, FALSE)

	TEST_ASSERT_NULL(user.machine, "the user already has a machine, so this test proves nothing")
	TEST_ASSERT_EQUAL(dispenser.disabled, FALSE, "The dispenser is disabled, so this test proves nothing.")

	spawn()
		usr = user
		dispenser.Topic("toggleUse=1", list("toggleUse" = "1"))
	sleep(1)

	TEST_ASSERT_EQUAL(dispenser.uses, 2, "The dispenser did not use exactly one charge of foam.")
	TEST_ASSERT_EQUAL(user.machine, dispenser, "Activating the dispenser did not redraw its panel.")
