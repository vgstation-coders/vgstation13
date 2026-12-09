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
