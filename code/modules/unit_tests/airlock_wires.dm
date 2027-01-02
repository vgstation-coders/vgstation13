// An incoming signal pulses the wire its signaler is attached to, with no user to blame for it.
/datum/unit_test/airlock_electrify_signaler_pulse/start()
	var/obj/machinery/door/airlock/door = allocate(/obj/machinery/door/airlock, get_test_turf(4, 4))
	var/obj/item/device/assembly/signaler/S = allocate(/obj/item/device/assembly/signaler, get_test_turf(3, 4))
	S.fingerprintslast = "unit_test_ckey"
	door.wires.Attach(door.wires.GetColour(AIRLOCK_WIRE_ELECTRIFY), S)
	var/list/shockedby = door.shockedby

	S.pulse(TRUE)

	TEST_ASSERT(door.secondsElectrified, "A signaler pulsing the electrify wire didn't electrify the door.")
	TEST_ASSERT_EQUAL(shockedby.len, 1, "A signaler pulsing the electrify wire didn't log the shock.")
	TEST_ASSERT(findtext(shockedby[1], "unit_test_ckey"), "The shock log doesn't name who last touched the signaler: [shockedby[1]]")
	// Otherwise the countdown started by the pulse reads the deleted door
	door.secondsElectrified = 0
