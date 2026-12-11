// A MoMMI must not be able to park itself inside the pipes, where it would be stuck with no way to tell why.

/datum/unit_test/mommi_parking_brake/start()
	var/mob/living/silicon/robot/mommi/chassis = new(run_loc_bottom_left)

	// Outside the pipes the brake toggles as usual.
	chassis.park()
	assert_eq(chassis.anchored, TRUE)
	assert_eq(chassis.canmove, FALSE)
	chassis.park()
	assert_eq(chassis.anchored, FALSE)
	assert_eq(chassis.canmove, TRUE)

	// While vent crawling it can't be engaged.
	chassis.is_ventcrawling = TRUE
	chassis.park()
	assert_eq(chassis.anchored, FALSE)
	assert_eq(chassis.canmove, TRUE)

	// A MoMMI that is somehow parked in there can still release it.
	chassis.anchored = TRUE
	chassis.update_canmove()
	chassis.park()
	assert_eq(chassis.anchored, FALSE)
	assert_eq(chassis.canmove, TRUE)
