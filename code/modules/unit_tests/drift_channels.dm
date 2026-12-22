// accessable_v_levels lists the vLevels that can be drifted to, by channel. Each is in it once at most, however often its
// settings are applied, and only while it isn't jammed.
/datum/unit_test/drift_channels
	uses_test_area = FALSE

/datum/unit_test/drift_channels/start()
	var/datum/virtual_z/vz = map.addVLevel(20)
	vz.movementChance = 7
	var/listed_id = "[vz.id]"

	vz.movementJammed = FALSE
	for(var/i in 1 to 3)
		vz.update_settings()
		check_listing(vz, listed_id, "Default", "after applying its settings [i] time\s")

	vz.transition_channel = "unit test"
	vz.update_settings()
	check_listing(vz, listed_id, "unit test", "after changing its channel")

	// Maps change the id of a vLevel they have just made
	var/old_id = vz.id
	vz.id = 12345
	vz.update_settings()
	check_listing(vz, listed_id, null, "under its old id, after changing it")
	check_listing(vz, "12345", "unit test", "after changing its id")
	vz.id = old_id

	vz.movementJammed = TRUE
	vz.update_settings()
	check_listing(vz, listed_id, null, "after jamming it")
	check_listing(vz, "12345", null, "under its old id, after jamming it")
	accessable_v_levels -= "unit test"

// Fails unless the vLevel is listed as id once in this channel, or not at all if there is none, and in no other
/datum/unit_test/drift_channels/proc/check_listing(datum/virtual_z/vz, id, channel, situation)
	for(var/listed_channel in accessable_v_levels)
		var/list/listed = accessable_v_levels[listed_channel]
		var/times = 0
		for(var/key in listed)
			if(key == id)
				times++
		TEST_ASSERT_EQUAL(times, listed_channel == channel ? 1 : 0, "The vLevel is in the [listed_channel] channel the wrong number of times [situation].")
	if(channel)
		TEST_ASSERT_EQUAL(accessable_v_levels[channel]?[id], vz.movementChance, "The vLevel has the wrong chance to be drifted to [situation].")
