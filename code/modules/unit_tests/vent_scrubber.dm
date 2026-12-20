// Scrubbers offer a filter toggle for every known gas (the air alarm and the portable scrubber's
// panel list scrubbed_gases), and start out with only their default gases switched on.
/datum/unit_test/vent_scrubber_initialization/start()
	var/obj/machinery/atmospherics/unary/vent_scrubber/vent = allocate(/obj/machinery/atmospherics/unary/vent_scrubber)
	check_filters(vent.scrubbed_gases, list(GAS_CARBON, GAS_PLASMA), "vent scrubber")

	var/obj/machinery/portable_atmospherics/scrubber/portable = allocate(/obj/machinery/portable_atmospherics/scrubber)
	check_filters(portable.scrubbed_gases, list(GAS_SLEEPING, GAS_CARBON, GAS_PLASMA), "portable scrubber")

/datum/unit_test/vent_scrubber_initialization/proc/check_filters(list/scrubbed_gases, list/expected_on, label)
	for(var/gas_id in XGM.gases)
		if(!(gas_id in scrubbed_gases))
			TEST_FAIL("A new [label] has no filter toggle for [gas_id].")
		else if(!scrubbed_gases[gas_id] != !(gas_id in expected_on))
			TEST_FAIL("A new [label] starts with [gas_id] filtering [scrubbed_gases[gas_id] ? "on" : "off"].")
