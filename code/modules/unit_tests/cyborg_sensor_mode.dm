/// A cyborg that dies with a sensor augmentation on must not keep it: death() reset the tint but left sensor_mode set.
/datum/unit_test/cyborg_sensor_mode_cleared_on_death/start()
	var/mob/living/silicon/robot/borg = allocate(/mob/living/silicon/robot)
	borg.sensor_mode = NIGHT

	borg.death()

	TEST_ASSERT_EQUAL(borg.sensor_mode, 0, "A cyborg kept its sensor mode through death.")
