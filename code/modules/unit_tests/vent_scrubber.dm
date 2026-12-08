/datum/unit_test/vent_scrubber_initialization/start()
	var/obj/machinery/atmospherics/unary/vent_scrubber/vent = new(run_loc_bottom_left)
	ASSERT(vent.scrubbed_gases[GAS_CARBON])
	ASSERT(vent.scrubbed_gases[GAS_PLASMA])
	ASSERT(!vent.scrubbed_gases[GAS_OXYGEN])

	var/obj/machinery/portable_atmospherics/scrubber/portable = new(run_loc_bottom_left)
	ASSERT(portable.scrubbed_gases[GAS_SLEEPING])
	ASSERT(portable.scrubbed_gases[GAS_CARBON])
	ASSERT(portable.scrubbed_gases[GAS_PLASMA])
	ASSERT(!portable.scrubbed_gases[GAS_OXYGEN])

	qdel(portable)
	qdel(vent)
