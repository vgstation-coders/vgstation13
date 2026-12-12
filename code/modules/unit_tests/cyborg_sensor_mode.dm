// A cyborg that dies with a sensor augmentation on must not keep it.
// /mob/proc/death() resets the client colour (code/modules/mob/death.dm:66) but
// leaves /mob/living/silicon/sensor_mode set, so the tint is gone while the mode
// is still active: after a revive the vision mode is on with no green until it
// is toggled off and on. Death has to clear the mode with the tint.
/datum/unit_test/cyborg_sensor_mode_cleared_on_death/start()
	var/mob/living/silicon/robot/borg = allocate(/mob/living/silicon/robot)
	borg.sensor_mode = NIGHT

	borg.death()

	TEST_ASSERT_EQUAL(borg.sensor_mode, 0, "A cyborg kept its sensor mode through death.")
