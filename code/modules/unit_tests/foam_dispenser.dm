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

// The panel's Activate link and the AI's shift-click both enable a disabled dispenser and fire it.
/datum/unit_test/foam_dispenser/activation_enables_and_fires/start()
	var/mob/living/carbon/human/user = make_user(centre)

	var/obj/machinery/ai_slipper/panel_dispenser = make_dispenser(get_step(centre, NORTH), 3, TRUE)
	spawn()
		usr = user
		panel_dispenser.Topic("toggleUse=1", list("toggleUse" = "1"))
	sleep(1)
	assert_eq(panel_dispenser.disabled, FALSE)
	assert_eq(panel_dispenser.uses, 2)
	assert_eq(panel_dispenser.cooldown_on, TRUE)

	var/obj/machinery/ai_slipper/ai_dispenser = make_dispenser(get_step(centre, SOUTH), 3, TRUE)
	spawn()
		ai_dispenser.AIShiftClick(user)
	sleep(1)
	assert_eq(ai_dispenser.disabled, FALSE)
	assert_eq(ai_dispenser.uses, 2)
	assert_eq(ai_dispenser.cooldown_on, TRUE)

	// Still cooling down: a second activation does nothing.
	spawn()
		ai_dispenser.AIShiftClick(user)
	sleep(1)
	assert_eq(ai_dispenser.uses, 2)

// An empty dispenser must not fire or go below zero uses, from either control.
/datum/unit_test/foam_dispenser/empty_dispenser_does_not_fire/start()
	var/mob/living/carbon/human/user = make_user(centre)

	var/obj/machinery/ai_slipper/panel_dispenser = make_dispenser(get_step(centre, NORTH), 0, FALSE)
	spawn()
		usr = user
		panel_dispenser.Topic("toggleUse=1", list("toggleUse" = "1"))
	sleep(1)
	assert_eq(panel_dispenser.uses, 0)
	assert_eq(panel_dispenser.cooldown_on, FALSE)

	var/obj/machinery/ai_slipper/ai_dispenser = make_dispenser(get_step(centre, SOUTH), 0, FALSE)
	spawn()
		ai_dispenser.AIShiftClick(user)
	sleep(1)
	assert_eq(ai_dispenser.uses, 0)
	assert_eq(ai_dispenser.cooldown_on, FALSE)

// Activate re-enables the dispenser (code/game/machinery/ai_slipper.dm:117-120),
// but the panel that offered it is not redrawn afterwards: Topic()'s toggleUse
// branch returns straight after dispense_foam() (ai_slipper.dm:99-101), so the
// window still reads "unactive - Enable?" and clicking that link turns the
// dispenser back off. The panel is rendered by attack_ai(), which sets the
// user's machine, so a redraw after Activate leaves machine set to the dispenser.
/datum/unit_test/foam_dispenser/activation_redraws_the_panel/start()
	var/mob/living/carbon/human/user = make_user(centre)
	var/obj/machinery/ai_slipper/dispenser = make_dispenser(get_step(centre, NORTH), 3, TRUE)

	assert_eq(user.machine, null)
	assert_eq(dispenser.disabled, TRUE)

	spawn()
		usr = user
		dispenser.Topic("toggleUse=1", list("toggleUse" = "1"))
	sleep(1)

	// The dispenser was switched on, so the panel it was switched on from is stale.
	assert_eq(dispenser.disabled, FALSE)
	assert_eq(user.machine, dispenser)