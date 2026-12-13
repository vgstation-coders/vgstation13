// A MoMMI must not be able to park itself inside the pipes, where it would be stuck with no way to tell why.

/datum/unit_test/mommi_parking_brake/start()
	var/mob/living/silicon/robot/mommi/chassis = EASY_ALLOCATE()

	// Outside the pipes the brake toggles as usual.
	chassis.park()
	TEST_ASSERT_EQUAL(chassis.anchored, TRUE, "Engaging the parking brake did not anchor the MoMMI.")
	TEST_ASSERT_EQUAL(chassis.canmove, FALSE, "A parked MoMMI can still move.")
	chassis.park()
	TEST_ASSERT_EQUAL(chassis.anchored, FALSE, "Releasing the parking brake did not unanchor the MoMMI.")
	TEST_ASSERT_EQUAL(chassis.canmove, TRUE, "A MoMMI with its parking brake released cannot move.")

	// While vent crawling it can't be engaged.
	chassis.is_ventcrawling = TRUE
	chassis.park()
	TEST_ASSERT_EQUAL(chassis.anchored, FALSE, "A vent crawling MoMMI engaged its parking brake.")
	TEST_ASSERT_EQUAL(chassis.canmove, TRUE, "A vent crawling MoMMI that tried to park cannot move.")

	// A MoMMI that is somehow parked in there can still release it.
	chassis.anchored = TRUE
	chassis.update_canmove()
	chassis.park()
	TEST_ASSERT_EQUAL(chassis.anchored, FALSE, "A MoMMI parked in the pipes could not release its parking brake.")
	TEST_ASSERT_EQUAL(chassis.canmove, TRUE, "A MoMMI that released its parking brake in the pipes cannot move.")
