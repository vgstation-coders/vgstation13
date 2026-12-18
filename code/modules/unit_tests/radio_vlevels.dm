// vLevels act as separate z-levels. A broadcast reaches a radio only when it covers
// the radio's vLevel, not just the z-level that vLevel is packed onto.

/datum/unit_test/radio_vlevels
	abstract_type = /datum/unit_test/radio_vlevels

// Two small vLevels of the tests' own, made once and shared, so the tests don't depend
// on the map: "here", where the radios are, and "elsewhere".
/datum/unit_test/radio_vlevels/proc/test_vlevels()
	var/global/list/made
	if(!made)
		made = list(map.addVLevel(30), map.addVLevel(30))
	return made

// The middle of here, well clear of its edges, where space would carry a mob off.
// These tests need a turf on a vLevel they know and made themselves, which the test area
// can't give them, so they work there instead. That is outside the test area, so the
// runner won't clean it up: everything put there must be allocate()d.
/datum/unit_test/radio_vlevels/proc/test_turf(datum/virtual_z/here)
	return locate(here.x_min + 15, here.y_min + 15, here.parent_z.z)

// Headsets, intercoms and station-bounced radios hear a broadcast that covers their
// z-level only if it also covers their vLevel. A broadcast that lists no vLevels
// reaches every vLevel on its z-levels.
/datum/unit_test/radio_vlevels/radios_hear_only_covered_vlevels/start()
	var/list/vlevels = test_vlevels()
	var/datum/virtual_z/here = vlevels[1]
	var/datum/virtual_z/elsewhere = vlevels[2]
	var/turf/T = test_turf(here)
	var/list/level = list(T.z)

	var/mob/living/carbon/human/wearer = allocate(/mob/living/carbon/human, T)
	var/obj/item/device/radio/headset/headset = allocate(/obj/item/device/radio/headset, wearer)
	wearer.equip_to_slot(headset, slot_ears)
	var/obj/item/device/radio/intercom/intercom = allocate(/obj/item/device/radio/intercom, T)
	var/obj/item/device/radio/radio = allocate(/obj/item/device/radio, T)

	for(var/obj/item/device/radio/R in list(headset, intercom, radio))
		var/turf/RT = get_turf(R)
		var/state = "[R.type] at [RT?.x],[RT?.y],[RT?.z], on=[R.on], listening=[R.listening]"
		if(R.receive_range(COMMON_FREQ, level, list(here)) == -1)
			TEST_FAIL("Missed a broadcast to its own vLevel: [state]")
		if(R.receive_range(COMMON_FREQ, level, list(elsewhere, here)) == -1)
			TEST_FAIL("Missed a broadcast to its own and another vLevel: [state]")
		if(R.receive_range(COMMON_FREQ, level, list(elsewhere)) != -1)
			TEST_FAIL("Heard a broadcast to another vLevel on its z-level: [state]")
		if(R.receive_range(COMMON_FREQ, level) == -1)
			TEST_FAIL("Missed a broadcast that lists no vLevels: [state]")

// The check the telecomms-down fallback and PDAs use to tell whether a broadcast
// reached somewhere.
/datum/unit_test/radio_vlevels/broadcast_reaches/start()
	var/list/vlevels = test_vlevels()
	var/datum/virtual_z/here = vlevels[1]
	var/datum/virtual_z/elsewhere = vlevels[2]
	var/turf/T = test_turf(here)

	TEST_ASSERT_EQUAL(T.get_virtual_z(), here, "The test turf is not on the vLevel it was picked from.")
	TEST_ASSERT_EQUAL(broadcast_reaches(T, list(T.z), list(here)), TRUE, "A broadcast to the turf's own vLevel did not reach it.")
	TEST_ASSERT_EQUAL(broadcast_reaches(T, list(T.z), list(elsewhere)), FALSE, "A broadcast to another vLevel on the turf's z-level reached it.")
	TEST_ASSERT_EQUAL(broadcast_reaches(T, list(T.z), null), TRUE, "A broadcast that lists no vLevels did not reach the turf.")
	TEST_ASSERT_EQUAL(broadcast_reaches(T, list(T.z + 1), list(here)), FALSE, "A broadcast to another z-level reached the turf.")
	TEST_ASSERT_EQUAL(broadcast_reaches(T, list(0), list(elsewhere)), TRUE, "A broadcast to z-level 0, which reaches everywhere, did not reach the turf.")

// A relay covers its own vLevel when it listens to its own z-level, and every vLevel of
// the z-level it listens to otherwise ("Signal Locked to Station").
/datum/unit_test/radio_vlevels/relay_coverage/start()
	var/list/vlevels = test_vlevels()
	var/datum/virtual_z/here = vlevels[1]
	var/turf/T = test_turf(here)

	var/other_z
	for(var/datum/virtual_z/vz in map.getAllVLevels())
		if(vz.parent_z && vz.parent_z.z != T.z)
			other_z = vz.parent_z.z
			break
	TEST_ASSERT(other_z, "No vLevel on a z-level other than [T.z] to listen to")

	var/obj/machinery/telecomms/relay/R = allocate(/obj/machinery/telecomms/relay, T)

	var/datum/signal/own = new
	own.data = list("level" = list(), "virtual_z" = list())
	R.add_coverage(own)
	TEST_ASSERT_EQUAL(json_encode(own.data["level"]), json_encode(list(T.z)), "A relay listening to its own z-level does not cover just that z-level.")
	TEST_ASSERT_EQUAL(length(own.data["virtual_z"]), 1, "A relay listening to its own z-level does not cover exactly one vLevel.")
	if(!(here in own.data["virtual_z"]))
		TEST_FAIL("Relay on its own z-level doesn't cover its own vLevel [here.name]")

	R.listening_level = other_z
	var/datum/signal/locked = new
	locked.data = list("level" = list(), "virtual_z" = list())
	R.add_coverage(locked)
	TEST_ASSERT_EQUAL(json_encode(locked.data["level"]), json_encode(list(other_z)), "A relay locked to another z-level does not cover just that z-level.")
	var/list/covered = locked.data["virtual_z"]
	for(var/datum/virtual_z/vz in map.getAllVLevels())
		if(vz.parent_z?.z == other_z && !(vz in covered))
			TEST_FAIL("Relay locked to z-level [other_z] doesn't cover its vLevel [vz.name]")
	if(here in covered)
		TEST_FAIL("Relay locked to z-level [other_z] still covers its own vLevel [here.name]")

// A signal that matches one broadcast moments ago isn't broadcast again, but its sender
// still learns which vLevels it reached.
/datum/unit_test/radio_vlevels/duplicate_signal_keeps_coverage/start()
	var/list/vlevels = test_vlevels()
	var/datum/virtual_z/here = vlevels[1]
	var/turf/T = test_turf(here)
	var/obj/machinery/telecomms/broadcaster/B = allocate(/obj/machinery/telecomms/broadcaster, T)
	var/message = "vlevel coverage check [world.time]"

	for(var/i in 1 to 2)
		var/datum/signal/original = new
		original.data = list("done" = 0, "level" = T.z)
		var/datum/signal/copy = new
		copy.frequency = COMMON_FREQ
		copy.data = list("message" = message, "type" = 4, "slow" = 0, "traffic" = 0, "compression" = 0, "level" = list(), "original" = original)
		B.receive_information(copy, null)
		TEST_ASSERT_EQUAL(original.data["done"], 1, "Signal [i] was not marked as done.")
		TEST_ASSERT_EQUAL(broadcast_reaches(T, original.data["level"], original.data["virtual_z"]), TRUE, "Signal [i] came back with a coverage that doesn't reach the broadcaster.")
		if(!(here in original.data["virtual_z"]))
			TEST_FAIL("Signal [i] came back without the broadcaster's vLevel")
