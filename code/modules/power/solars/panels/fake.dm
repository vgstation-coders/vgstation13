/obj/machinery/power/solar/panel/fake/initialize(mapload) //This most likely shouldn't exist, but sure
	. = ..()
	disconnect_from_network()

/obj/machinery/power/solar/panel/fake/process()
	return PROCESS_KILL
