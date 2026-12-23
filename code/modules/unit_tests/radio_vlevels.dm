// vLevels act as separate z-levels. A broadcast reaches a radio only when it covers
// the radio's vLevel, not just the z-level that vLevel is packed onto.

/datum/unit_test/radio_vlevels
	abstract_type = /datum/unit_test/radio_vlevels
	uses_test_area = FALSE

// Two small vLevels of the tests' own on one z-level, made once and shared, so the tests don't depend
// on the map: "here", where the radios are, and "elsewhere".
/datum/unit_test/radio_vlevels/proc/test_vlevels()
	var/global/list/made
	if(!made)
		var/datum/virtual_z/here = map.addVLevel(30)
		var/datum/virtual_z/elsewhere = map.addVLevel(30)
		if(here.parent_z != elsewhere.parent_z) // Here took the last room on its z-level, so try again on the next one
			here = elsewhere
			elsewhere = map.addVLevel(30)
		made = list(here, elsewhere)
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

// It receives from the same vLevels it covers, so it doesn't carry a neighbouring vLevel's signals into the network.
/datum/unit_test/radio_vlevels/relay_reception/start()
	var/list/vlevels = test_vlevels()
	var/datum/virtual_z/here = vlevels[1]
	var/datum/virtual_z/elsewhere = vlevels[2]
	TEST_ASSERT_EQUAL(here.parent_z, elsewhere.parent_z, "The test vLevels don't share a z-level")
	var/turf/T = test_turf(here)
	var/turf/relay_turf = test_turf(elsewhere)

	var/obj/machinery/telecomms/hub/hub = allocate(/obj/machinery/telecomms/hub, relay_turf)
	var/obj/machinery/telecomms/relay/relay = allocate(/obj/machinery/telecomms/relay, relay_turf)
	var/obj/machinery/telecomms/receiver/receiver = allocate(/obj/machinery/telecomms/receiver, relay_turf)
	receiver.links = list(hub)
	hub.links = list(relay)
	relay.on = TRUE
	relay.listening_level = relay_turf.z

	// The receiver takes signals from its own vLevel by itself, so ask the relay about those
	var/datum/signal/near = new
	near.frequency = COMMON_FREQ
	near.data = list("level" = relay_turf.z, "source_virtual_z" = elsewhere)
	TEST_ASSERT(relay.can_receive(near), "A relay doesn't pick up signals from its own vLevel")

	var/datum/signal/far = new
	far.frequency = COMMON_FREQ
	far.data = list("level" = T.z, "source_virtual_z" = here)
	TEST_ASSERT(!receiver.check_receive_level(far), "A relay brought in a signal from another vLevel on its z-level")

	// Locked to a z-level it isn't on, it serves all of it
	var/datum/virtual_z/locked_vz
	for(var/datum/virtual_z/vz in map.getAllVLevels())
		if(vz.parent_z && vz.parent_z.z != relay_turf.z)
			locked_vz = vz
			break
	TEST_ASSERT(locked_vz, "No vLevel on another z-level to listen to")
	relay.listening_level = locked_vz.parent_z.z
	var/datum/signal/locked = new
	locked.frequency = COMMON_FREQ
	locked.data = list("level" = locked_vz.parent_z.z, "source_virtual_z" = locked_vz)
	TEST_ASSERT(receiver.check_receive_level(locked), "A relay locked to another z-level doesn't bring in signals from it")

/obj/item/device/radio/vlevel_test
	var/heard = FALSE

/obj/item/device/radio/vlevel_test/receive_range(freq, level, list/v_levels = null)
	. = ..()
	if(. > -1)
		heard = TRUE

// Machines that speak on the radio without telecomms are heard on their own vLevel, not on the others packed onto its z-level.
/datum/unit_test/radio_vlevels/direct_broadcasts/start()
	var/list/vlevels = test_vlevels()
	var/datum/virtual_z/here = vlevels[1]
	var/datum/virtual_z/elsewhere = vlevels[2]
	var/obj/item/device/radio/vlevel_test/near = allocate(/obj/item/device/radio/vlevel_test, test_turf(here))
	var/obj/item/device/radio/vlevel_test/far = allocate(/obj/item/device/radio/vlevel_test, test_turf(elsewhere))
	var/obj/item/device/mmi/posibrain/brain = allocate(/obj/item/device/mmi/posibrain, test_turf(here))
	near.set_frequency(SCI_FREQ)
	far.set_frequency(SCI_FREQ)
	brain.radio_for_activation()
	TEST_ASSERT(near.heard, "The broadcast reached no radio on its own vLevel")
	TEST_ASSERT(!far.heard, "The broadcast reached a radio on another vLevel of the same z-level")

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
