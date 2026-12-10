// The pAI tests create their mobs at (100,100,1) later in the suite, and foam
// spreads a few tiles on its own and lingers after the dispenser is gone. Keep
// this test clear of that area and sweep up any foam it leaves behind.
#define FOAM_DISPENSER_TEST_X 108
#define FOAM_DISPENSER_TEST_Y 108
#define FOAM_DISPENSER_TEST_Z 1
// /obj/effect/foam spreads three tiles from the turf it starts on.
#define FOAM_DISPENSER_TEST_RADIUS 4

/datum/unit_test/foam_dispenser
	var/turf/centre
	var/list/created = list()

/datum/unit_test/foam_dispenser/start()

/datum/unit_test/foam_dispenser/New()
	..()
	centre = locate(FOAM_DISPENSER_TEST_X, FOAM_DISPENSER_TEST_Y, FOAM_DISPENSER_TEST_Z)

/datum/unit_test/foam_dispenser/Destroy()
	cleanup()
	..()

// Remove the foam (which spreads past the turfs the dispensers sit on) and
// everything else the test spawned, so later tests start from a clean map.
/datum/unit_test/foam_dispenser/proc/cleanup()
	var/turf/low = locate(FOAM_DISPENSER_TEST_X - FOAM_DISPENSER_TEST_RADIUS, FOAM_DISPENSER_TEST_Y - FOAM_DISPENSER_TEST_RADIUS, FOAM_DISPENSER_TEST_Z)
	var/turf/high = locate(FOAM_DISPENSER_TEST_X + FOAM_DISPENSER_TEST_RADIUS, FOAM_DISPENSER_TEST_Y + FOAM_DISPENSER_TEST_RADIUS, FOAM_DISPENSER_TEST_Z)
	for(var/turf/T in block(low, high))
		for(var/obj/effect/foam/F in T)
			qdel(F)
	for(var/atom/A in created)
		if(istype(A, /obj/machinery/ai_slipper))
			var/obj/machinery/ai_slipper/dispenser = A
			dispenser.cooldown_time = 0 // lets the spawned slip_process loop end instead of holding the ref for 10s
		qdel(A)
	created.Cut()

/datum/unit_test/foam_dispenser/proc/make_dispenser(turf/where, dispenser_uses, dispenser_disabled)
	var/obj/machinery/ai_slipper/dispenser = new(where)
	dispenser.stat = 0
	dispenser.locked = FALSE
	dispenser.uses = dispenser_uses
	dispenser.disabled = dispenser_disabled
	created += dispenser
	return dispenser

/datum/unit_test/foam_dispenser/proc/make_user(turf/where)
	var/mob/living/carbon/human/user = new(where)
	created += user
	return user

// A disabled dispenser never fires: neither the panel's Activate link nor the AI's
// shift-click gets foam out of it, and both leave the uses alone. dispense_foam()
// starts slip_process() in a separate proc, so both calls return without waiting.
/datum/unit_test/foam_dispenser/disabled_dispenser_does_not_fire/start()
	var/mob/living/carbon/human/user = make_user(centre)

	var/obj/machinery/ai_slipper/panel_dispenser = make_dispenser(get_step(centre, NORTH), 3, TRUE)
	usr = user
	panel_dispenser.Topic("toggleUse=1", list("toggleUse" = "1"))
	assert_eq(panel_dispenser.disabled, TRUE)
	assert_eq(panel_dispenser.uses, 3)
	assert_eq(panel_dispenser.cooldown_on, FALSE)

	var/obj/machinery/ai_slipper/ai_dispenser = make_dispenser(get_step(centre, SOUTH), 3, TRUE)
	ai_dispenser.AIShiftClick(user)
	assert_eq(ai_dispenser.disabled, TRUE)
	assert_eq(ai_dispenser.uses, 3)
	assert_eq(ai_dispenser.cooldown_on, FALSE)

// An enabled dispenser fires from both controls, and a second activation during
// the cooldown does nothing. The cooldown_on flag is set synchronously by
// dispense_foam(), so no elapsed time is needed to see it.
/datum/unit_test/foam_dispenser/enabled_dispenser_fires/start()
	var/mob/living/carbon/human/user = make_user(centre)

	var/obj/machinery/ai_slipper/panel_dispenser = make_dispenser(get_step(centre, NORTH), 3, FALSE)
	usr = user
	panel_dispenser.Topic("toggleUse=1", list("toggleUse" = "1"))
	assert_eq(panel_dispenser.disabled, FALSE)
	assert_eq(panel_dispenser.uses, 2)
	assert_eq(panel_dispenser.cooldown_on, TRUE)

	var/obj/machinery/ai_slipper/ai_dispenser = make_dispenser(get_step(centre, SOUTH), 3, FALSE)
	ai_dispenser.AIShiftClick(user)
	assert_eq(ai_dispenser.disabled, FALSE)
	assert_eq(ai_dispenser.uses, 2)
	assert_eq(ai_dispenser.cooldown_on, TRUE)

	// Still cooling down: a second activation does nothing.
	ai_dispenser.AIShiftClick(user)
	assert_eq(ai_dispenser.uses, 2)

// An empty dispenser must not fire or go below zero uses, from either control.
/datum/unit_test/foam_dispenser/empty_dispenser_does_not_fire/start()
	var/mob/living/carbon/human/user = make_user(centre)

	var/obj/machinery/ai_slipper/panel_dispenser = make_dispenser(get_step(centre, NORTH), 0, FALSE)
	usr = user
	panel_dispenser.Topic("toggleUse=1", list("toggleUse" = "1"))
	assert_eq(panel_dispenser.uses, 0)
	assert_eq(panel_dispenser.cooldown_on, FALSE)

	var/obj/machinery/ai_slipper/ai_dispenser = make_dispenser(get_step(centre, SOUTH), 0, FALSE)
	ai_dispenser.AIShiftClick(user)
	assert_eq(ai_dispenser.uses, 0)
	assert_eq(ai_dispenser.cooldown_on, FALSE)

// Activate fires an enabled dispenser and the panel that offered it is redrawn:
// Topic()'s toggleUse branch no longer returns early, so it falls through to the
// redraw, and dispense_foam() starts slip_process() in a separate proc, so the
// redraw does not wait out the 10 second cooldown. The panel is rendered by
// attack_ai(), which sets the user's machine.
/datum/unit_test/foam_dispenser/activation_redraws_the_panel/start()
	var/mob/living/carbon/human/user = make_user(centre)
	var/obj/machinery/ai_slipper/dispenser = make_dispenser(get_step(centre, NORTH), 3, FALSE)

	assert_eq(user.machine, null)
	assert_eq(dispenser.disabled, FALSE)

	usr = user
	dispenser.Topic("toggleUse=1", list("toggleUse" = "1"))

	assert_eq(dispenser.uses, 2)
	assert_eq(user.machine, dispenser)

#undef FOAM_DISPENSER_TEST_X
#undef FOAM_DISPENSER_TEST_Y
#undef FOAM_DISPENSER_TEST_Z
#undef FOAM_DISPENSER_TEST_RADIUS