// vLevels act as separate z-levels. A broadcast reaches a radio only when it covers
// the radio's vLevel, not just the z-level that vLevel is packed onto.

/datum/unit_test/radio_vlevels/start()

// Two small vLevels of the tests' own, made once and shared, so the tests don't depend
// on the map: "here", where the radios are, and "elsewhere".
/datum/unit_test/radio_vlevels/proc/test_vlevels()
	var/global/list/made
	if(!made)
		made = list(map.addVLevel(30), map.addVLevel(30))
	return made

// The middle of here, well clear of its edges, where space would carry a mob off.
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

	var/mob/living/carbon/human/wearer = new(T)
	var/obj/item/device/radio/headset/headset = new(wearer)
	wearer.equip_to_slot(headset, slot_ears)
	var/obj/item/device/radio/intercom/intercom = new(T)
	var/obj/item/device/radio/radio = new(T)

	for(var/obj/item/device/radio/R in list(headset, intercom, radio))
		var/turf/RT = get_turf(R)
		var/state = "[R.type] at [RT?.x],[RT?.y],[RT?.z], on=[R.on], listening=[R.listening]"
		if(R.receive_range(COMMON_FREQ, level, list(here)) == -1)
			fail("Missed a broadcast to its own vLevel: [state]")
		if(R.receive_range(COMMON_FREQ, level, list(elsewhere, here)) == -1)
			fail("Missed a broadcast to its own and another vLevel: [state]")
		if(R.receive_range(COMMON_FREQ, level, list(elsewhere)) != -1)
			fail("Heard a broadcast to another vLevel on its z-level: [state]")
		if(R.receive_range(COMMON_FREQ, level) == -1)
			fail("Missed a broadcast that lists no vLevels: [state]")

	qdel(radio)
	qdel(intercom)
	qdel(wearer)

// The check the telecomms-down fallback and PDAs use to tell whether a broadcast
// reached somewhere.
/datum/unit_test/radio_vlevels/broadcast_reaches/start()
	var/list/vlevels = test_vlevels()
	var/datum/virtual_z/here = vlevels[1]
	var/datum/virtual_z/elsewhere = vlevels[2]
	var/turf/T = test_turf(here)

	assert_eq(T.get_virtual_z(), here)
	assert_eq(broadcast_reaches(T, list(T.z), list(here)), TRUE)
	assert_eq(broadcast_reaches(T, list(T.z), list(elsewhere)), FALSE)
	assert_eq(broadcast_reaches(T, list(T.z), null), TRUE)
	assert_eq(broadcast_reaches(T, list(T.z + 1), list(here)), FALSE)
	assert_eq(broadcast_reaches(T, list(0), list(elsewhere)), TRUE)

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
	if(!other_z)
		fail("No vLevel on a z-level other than [T.z] to listen to")
		return

	var/obj/machinery/telecomms/relay/R = new(T)

	var/datum/signal/own = new
	own.data = list("level" = list(), "virtual_z" = list())
	R.add_coverage(own)
	assert_eq(json_encode(own.data["level"]), json_encode(list(T.z)))
	assert_eq(length(own.data["virtual_z"]), 1)
	if(!(here in own.data["virtual_z"]))
		fail("Relay on its own z-level doesn't cover its own vLevel [here.name]")

	R.listening_level = other_z
	var/datum/signal/locked = new
	locked.data = list("level" = list(), "virtual_z" = list())
	R.add_coverage(locked)
	assert_eq(json_encode(locked.data["level"]), json_encode(list(other_z)))
	var/list/covered = locked.data["virtual_z"]
	for(var/datum/virtual_z/vz in map.getAllVLevels())
		if(vz.parent_z?.z == other_z && !(vz in covered))
			fail("Relay locked to z-level [other_z] doesn't cover its vLevel [vz.name]")
	if(here in covered)
		fail("Relay locked to z-level [other_z] still covers its own vLevel [here.name]")

	qdel(R)

// A signal that matches one broadcast moments ago isn't broadcast again, but its sender
// still learns which vLevels it reached.
/datum/unit_test/radio_vlevels/duplicate_signal_keeps_coverage/start()
	var/list/vlevels = test_vlevels()
	var/datum/virtual_z/here = vlevels[1]
	var/turf/T = test_turf(here)
	var/obj/machinery/telecomms/broadcaster/B = new(T)
	var/message = "vlevel coverage check [world.time]"

	for(var/i in 1 to 2)
		var/datum/signal/original = new
		original.data = list("done" = 0, "level" = T.z)
		var/datum/signal/copy = new
		copy.frequency = COMMON_FREQ
		copy.data = list("message" = message, "type" = 4, "slow" = 0, "traffic" = 0, "compression" = 0, "level" = list(), "original" = original)
		B.receive_information(copy, null)
		assert_eq(original.data["done"], 1)
		assert_eq(broadcast_reaches(T, original.data["level"], original.data["virtual_z"]), TRUE)
		if(!(here in original.data["virtual_z"]))
			fail("Signal [i] came back without the broadcaster's vLevel")

	qdel(B)
