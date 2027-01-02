// Assemblies pulse wires from timers and radio callbacks, where there is no user to blame for the pulse.
/datum/unit_test/airlock_electrify_pulse_without_user/start()
	var/obj/machinery/door/airlock/door = allocate(/obj/machinery/door/airlock, get_test_turf(4, 4))
	var/list/shockedby = door.shockedby
	shockedby.Cut()

	door.wires.PulseIndex(AIRLOCK_WIRE_ELECTRIFY, null)

	TEST_ASSERT(door.secondsElectrified, "Pulsing the electrify wire without a user didn't electrify the door.")
	TEST_ASSERT_EQUAL(shockedby.len, 1, "Pulsing the electrify wire without a user didn't log the shock.")
	// The countdown that runs after the pulse would read a deleted door
	door.secondsElectrified = 0
