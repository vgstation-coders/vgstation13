// At round start SSobj calls initialize() on every atom in world order, then SSpipenet calls build_network() on every
// machine in atmos_machines. A tank piped to an injector through an open valve has to end up in the injector's
// network, so its gas reaches the injector, even when the valve or something else built a network early.
/datum/unit_test/pipenet_init
	abstract_type = /datum/unit_test/pipenet_init
	// West to east: injector, pipe, open valve, pipe, tank. Each faces along the row.
	var/obj/machinery/atmospherics/unary/outlet_injector/injector
	var/obj/machinery/atmospherics/unary/tank/oxygen/tank
	var/obj/machinery/atmospherics/binary/valve/open/valve
	var/list/obj/machinery/atmospherics/row

/datum/unit_test/pipenet_init/Destroy()
	injector = null
	tank = null
	valve = null
	row = null
	..()

/datum/unit_test/pipenet_init/proc/build_row()
	injector = place(/obj/machinery/atmospherics/unary/outlet_injector, 0, EAST)
	place(/obj/machinery/atmospherics/pipe/simple, 1, EAST)
	valve = place(/obj/machinery/atmospherics/binary/valve/open, 2, EAST)
	place(/obj/machinery/atmospherics/pipe/simple, 3, EAST)
	tank = place(/obj/machinery/atmospherics/unary/tank/oxygen, 4, WEST)

/datum/unit_test/pipenet_init/proc/place(var/type, var/dx, var/direction)
	var/obj/machinery/atmospherics/thing = allocate(type, get_test_turf(dx, 0))
	thing.dir = direction
	thing.update_dir()
	LAZYADD(row, thing)
	return thing

// What SSobj's pass does, in world order: the valve comes before the pipe next to the tank, and before the tank.
/datum/unit_test/pipenet_init/proc/initialize_row()
	for(var/obj/machinery/atmospherics/thing in row)
		thing.initialize()

// What SSpipenet.Initialize() does.
/datum/unit_test/pipenet_init/proc/build_networks()
	for(var/obj/machinery/atmospherics/thing in row)
		if(thing in atmos_machines)
			thing.build_network()

/datum/unit_test/pipenet_init/proc/check_tank_network()
	var/datum/pipe_network/network = tank.network
	TEST_ASSERT_NOTNULL(network, "The tank has no pipe network.")
	TEST_ASSERT(network == injector.network, "The tank is not in the injector's pipe network.")
	TEST_ASSERT(network.gases.Find(tank.air_contents), "The tank's air is not in its pipe network's gases.")
	network.reconcile_air()
	TEST_ASSERT(injector.air_contents[GAS_OXYGEN] > 0, "No oxygen from the tank reached the injector.")

/datum/unit_test/pipenet_init/valve_first/start()
	build_row()
	initialize_row()
	build_networks()
	check_tank_network()

// Something builds a network through the valve while the pipe next to the tank has no nodes yet, the way a canister
// connecting to its port during SSobj's pass would. The tank still has to join it in SSpipenet's pass.
/datum/unit_test/pipenet_init/early_network/start()
	build_row()
	for(var/obj/machinery/atmospherics/thing in row)
		thing.initialize()
		if(thing == valve)
			valve.build_network()
	build_networks()
	check_tank_network()
