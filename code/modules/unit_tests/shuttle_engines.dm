// Ship engines: the gas injector, the ion capacitor bank, free engines, and the speed they give a ship.
// See code/modules/overmap/engines and code/modules/overmap/_docs.dm, "Engines".
// The ships here are stand-ins: shuttles with no turfs, or with the test area's area as theirs, that never move.

/datum/unit_test/shuttle_engines
	abstract_type = /datum/unit_test/shuttle_engines

/// A stand-in ship on engines, rated at rated_speed. area: the area its shuttle has, if any. Deleted when the test ends.
/datum/unit_test/shuttle_engines/proc/make_ship(rated_speed = 0.25, area/A = null, tiles = null, free = FALSE)
	var/datum/shuttle/S = A ? allocate(/datum/shuttle, A) : allocate(/datum/shuttle)
	S.name = "engine test ship"
	if(!isnull(tiles))
		S.floor_tile_count = tiles
	var/datum/overmap_object/ship/O = new(S) // Deleted with its shuttle
	O.speed = rated_speed
	// A parking port already, so opting in doesn't make it a parking vLevel
	O.parking_port = allocate(/obj/docking_port/destination, get_test_turf(8, 8))
	O.use_engines(free = free)
	return O

/// A shuttle's docking port that doesn't warn admins when the test deletes it
/datum/unit_test/shuttle_engines/proc/make_shuttle_port(datum/shuttle/S, turf/T)
	var/obj/docking_port/shuttle/P = allocate(/obj/docking_port/shuttle, T)
	P.warn_admins_on_loss = FALSE
	P.link_to_shuttle(S)
	return P

/datum/unit_test/shuttle_engines/proc/near(a, b, tolerance = 0.01)
	return abs(a - b) <= tolerance

// Top speed scales from the stock baseline by the square root of thrust per tile, capped at twice the rated speed.
// Ships carried along add their mass. Maps can rate a ship from the distance and time of a run.
/datum/unit_test/shuttle_engines/speed/start()
	var/datum/overmap_object/ship/O = make_ship(0.25, tiles = 100)
	TEST_ASSERT(O.engine_driven, "use_engines() didn't put the ship on engines")
	// No engines aboard when it opted in: rated as if it had one stock gas injector
	TEST_ASSERT(near(O.stock_thrust_per_tile, GAS_INJECTOR_THRUST / 100), "A ship with no engines should be rated for one stock gas injector, got [O.stock_thrust_per_tile] thrust per tile")
	if(O.top_speed(O.thrust_now()) != 0)
		TEST_FAIL("A ship with no engines should have no top speed, got [O.top_speed(O.thrust_now())]")

	// One free engine gives as much as a stock injector
	O.free_engines = TRUE
	O.free_engine_list += new /datum/ship_engine/free
	if(!near(O.top_speed(O.thrust_now()), 0.25))
		TEST_FAIL("Stock thrust should give the rated speed 0.25, got [O.top_speed(O.thrust_now())]")
	if(!near(O.top_speed(2 * GAS_INJECTOR_THRUST), 0.25 * sqrt(2)))
		TEST_FAIL("Twice the stock thrust should give [0.25 * sqrt(2)], got [O.top_speed(2 * GAS_INJECTOR_THRUST)]")
	if(!near(O.top_speed(GAS_INJECTOR_THRUST / 4), 0.125))
		TEST_FAIL("A quarter of the stock thrust should give half the rated speed, got [O.top_speed(GAS_INJECTOR_THRUST / 4)]")
	if(!near(O.top_speed(4 * GAS_INJECTOR_THRUST), 0.5))
		TEST_FAIL("Four times the stock thrust should give twice the rated speed, got [O.top_speed(4 * GAS_INJECTOR_THRUST)]")
	if(!near(O.top_speed(16 * GAS_INJECTOR_THRUST), 0.25 * SHIP_ENGINE_SPEED_CAP))
		TEST_FAIL("Top speed should be capped at [SHIP_ENGINE_SPEED_CAP]x the rated speed, got [O.top_speed(16 * GAS_INJECTOR_THRUST)]")

	// A ship carried along at a port aboard doubles the mass
	var/datum/shuttle/carried = allocate(/datum/shuttle)
	carried.name = "carried test ship"
	carried.floor_tile_count = 100
	var/obj/docking_port/shuttle/carried_port = make_shuttle_port(carried, get_test_turf(0, 0))
	var/obj/docking_port/destination/dock = allocate(/obj/docking_port/destination, get_test_turf(0, 1))
	O.shuttle.docking_ports_aboard += dock
	dock.docked_with = carried_port
	if(O.mass() != 200)
		TEST_FAIL("A ship of 100 tiles carrying one of 100 should weigh 200, got [O.mass()]")
	if(!near(O.top_speed(O.thrust_now()), 0.25 / sqrt(2)))
		TEST_FAIL("Carrying its own mass, stock thrust should give [0.25 / sqrt(2)], got [O.top_speed(O.thrust_now())]")
	dock.docked_with = null
	O.shuttle.docking_ports_aboard -= dock
	if(O.mass() != 100)
		TEST_FAIL("Undocking the carried ship should bring the mass back to 100, got [O.mass()]")

	// Rated from a run: 30 units in 120 seconds, pre-flight countdown included
	var/datum/overmap/OM = allocate(/datum/overmap)
	OM.add_object(O)
	O.x = 10
	O.y = 10
	var/pre_flight = O.shuttle.get_pre_flight_delay()
	var/rated = O.set_rated_speed_for_run(30, 120 SECONDS)
	if(!near(rated, 30 / ((120 SECONDS - pre_flight) / 10), 0.0001))
		TEST_FAIL("30 units in 120 s with a [pre_flight / 10] s countdown should rate the ship at [30 / ((120 SECONDS - pre_flight) / 10)], got [rated]")
	O.update_speed()
	var/run = O.travel_time_to(40, 10) + pre_flight
	if(!near(run, 120 SECONDS, 1))
		TEST_FAIL("At its rated speed the 30 unit run should take 120 s with the countdown, got [run / 10] s")

// Free engines count only on ships flagged for them, once, when the ship opts in, and keep counting once destroyed
/datum/unit_test/shuttle_engines/free_engines/start()
	var/area/A = get_area(get_test_centre())
	var/existing = 0
	for(var/obj/structure/shuttle/engine/heater/H in A)
		if(!istype(H, /obj/structure/shuttle/engine/heater/DIY))
			existing++
	var/obj/structure/shuttle/engine/heater/one = allocate(/obj/structure/shuttle/engine/heater, get_test_turf(1, 1))
	var/obj/structure/shuttle/engine/heater/two = allocate(/obj/structure/shuttle/engine/heater, get_test_turf(2, 1))
	allocate(/obj/structure/shuttle/engine/heater/DIY, get_test_turf(3, 1))
	var/obj/structure/shuttle/engine/propulsion/nozzle = allocate(/obj/structure/shuttle/engine/propulsion, get_test_turf(1, 0))

	var/datum/overmap_object/ship/flagged = make_ship(0.25, A, free = TRUE)
	var/count = existing + 2
	TEST_ASSERT_EQUAL(flagged.free_engine_list.len, count, "A flagged ship should count one free engine per pre-heater aboard, DIY ones aside")
	if(!near(flagged.thrust_now(), count * FREE_ENGINE_THRUST))
		TEST_FAIL("[count] free engines should give [count * FREE_ENGINE_THRUST] thrust, got [flagged.thrust_now()]")
	if(!near(flagged.top_speed(flagged.thrust_now()), 0.25))
		TEST_FAIL("A flagged ship's free engines are its stock engines, so they should give its rated speed, got [flagged.top_speed(flagged.thrust_now())]")
	if(!(nozzle in flagged.shuttle.firing_nozzles()))
		TEST_FAIL("On a ship flagged for free engines, every nozzle should fire its exhaust")

	var/datum/overmap_object/ship/unflagged = make_ship(0.25, A)
	if(unflagged.free_engine_list.len || unflagged.thrust_now())
		TEST_FAIL("A ship not flagged for free engines counted [unflagged.free_engine_list.len] of them, giving [unflagged.thrust_now()] thrust")
	if(unflagged.engines_allow_travel())
		TEST_FAIL("A ship not flagged for free engines could fly on pre-heaters alone")
	if(nozzle in unflagged.shuttle.firing_nozzles())
		TEST_FAIL("On a ship on engines, a nozzle with no working engine behind it fired its exhaust")

	qdel(one)
	qdel(two)
	nozzle.die()
	if(!near(flagged.thrust_now(), count * FREE_ENGINE_THRUST))
		TEST_FAIL("Free engines should keep working once their pre-heaters and nozzles are destroyed, got [flagged.thrust_now()] thrust")

// An engine-driven ship can't set out without thrust. Ships not on engines never need it.
/datum/unit_test/shuttle_engines/no_thrust/start()
	var/datum/overmap_object/ship/O = make_ship(0.25)
	make_shuttle_port(O.shuttle, get_test_turf(0, 0))
	var/obj/docking_port/destination/D = allocate(/obj/docking_port/destination, get_test_turf(4, 4))
	O.shuttle.last_moved = world.time - O.shuttle.cooldown - 1 // Not cooling down, however early in the round this runs
	TEST_ASSERT(O.shuttle.can_move(), "The test ship should be able to move but for its engines")
	if(O.engines_allow_travel())
		TEST_FAIL("A ship with no engines was allowed to fly")
	O.shuttle.travel_to(D)
	if(O.shuttle.destination_port || O.shuttle.moving)
		TEST_FAIL("A ship with no engines set out for [D.areaname]")

	// A working engine with its thrust limited to nothing gives none either
	var/datum/ship_engine/free/E = new
	O.free_engines = TRUE
	O.free_engine_list += E
	E.thrust_limit = 0
	if(O.engines_allow_travel())
		TEST_FAIL("A ship whose only engine is limited to 0% was allowed to fly")
	E.thrust_limit = 1
	if(!O.engines_allow_travel())
		TEST_FAIL("A ship with a working engine wasn't allowed to fly")

	var/datum/shuttle/plain = allocate(/datum/shuttle)
	var/datum/overmap_object/ship/P = new(plain)
	if(!P.engines_allow_travel())
		TEST_FAIL("A ship not on engines was stopped for having none")

/// A gas injector that counts its backfires and ruptures instead of setting fires and blasts in the test area
/obj/machinery/atmospherics/unary/engine_injector/unit_test
	var/backfires = 0
	var/vented_moles = null

/obj/machinery/atmospherics/unary/engine_injector/unit_test/backfire(datum/gas_mixture/fuel)
	backfires++

/obj/machinery/atmospherics/unary/engine_injector/unit_test/rupture_effects(turf/T, datum/gas_mixture/vented)
	vented_moles = vented ? vented.total_moles() : 0

/datum/unit_test/shuttle_engines/gas_injector
	var/obj/machinery/atmospherics/unary/engine_injector/unit_test/injector

/// Replaces the injector's gas with plasma and oxygen at pressure (kPa), plasma_share of it plasma
/datum/unit_test/shuttle_engines/gas_injector/proc/fill(pressure, plasma_share)
	var/datum/gas_mixture/air = injector.air_contents
	air.remove_ratio(1)
	var/moles = pressure * air.volume / (R_IDEAL_GAS_EQUATION * air.temperature)
	air.adjust_multi(GAS_PLASMA, moles * plasma_share, GAS_OXYGEN, moles * (1 - plasma_share))

/datum/unit_test/shuttle_engines/gas_injector/start()
	injector = allocate(/obj/machinery/atmospherics/unary/engine_injector/unit_test, get_test_turf(4, 5)) // Faces south
	var/datum/ship_engine/E = injector.engine
	var/ideal = 1 / (1 + PLASMA_MINIMUM_OXYGEN_NEEDED)
	fill(GAS_INJECTOR_RATED_PRESSURE, ideal)

	// It needs an intact nozzle facing its way on the next tile
	TEST_ASSERT_EQUAL(E.status(), SHIP_ENGINE_NO_NOZZLE, "A gas injector with no nozzle should say so")
	var/obj/structure/shuttle/engine/propulsion/nozzle = allocate(/obj/structure/shuttle/engine/propulsion/gas_injector, get_test_turf(4, 4))
	nozzle.dir = SOUTH
	TEST_ASSERT_EQUAL(E.status(), SHIP_ENGINE_OK, "A fuelled gas injector facing its nozzle should be ready")
	if(!nozzle.has_working_engine())
		TEST_FAIL("A nozzle in front of a fuelled gas injector should have a working engine")
	nozzle.dir = NORTH
	if(E.status() != SHIP_ENGINE_NOZZLE_MISALIGNED || E.thrust_now())
		TEST_FAIL("A gas injector whose nozzle faces the other way should say so and give no thrust: [E.status_text()], [E.thrust_now()] thrust")
	if(nozzle.has_working_engine())
		TEST_FAIL("A nozzle facing the other way from its gas injector should have no working engine")
	nozzle.dir = SOUTH

	// Thrust follows the mix and the inlet pressure
	if(!near(E.thrust_now(), GAS_INJECTOR_THRUST, 0.5))
		TEST_FAIL("One part plasma to two of oxygen at the rated pressure should give [GAS_INJECTOR_THRUST] thrust, got [E.thrust_now()]")
	// Ready but not firing, its combustion chamber is dark
	if(E.firing() || E.panel_target())
		TEST_FAIL("A ready gas injector that isn't firing should look cold, its panel heads for [E.panel_target()]")
	// Firing, it burns brightest at full output
	E.fired()
	if(E.burn_level() != 4 || E.panel_target() != 255)
		TEST_FAIL("A gas injector at full output should burn at level 4 (panel 255), burns at [E.burn_level()] ([E.panel_target()])")
	E.thrust_limit = 0.5
	if(!near(E.thrust_now(), GAS_INJECTOR_THRUST / 2, 0.5))
		TEST_FAIL("A 50% thrust limit should halve the thrust, got [E.thrust_now()]")
	if(E.burn_level() != 2)
		TEST_FAIL("A gas injector at half output should burn at level 2, burns at [E.burn_level()]")
	E.thrust_limit = 0
	if(E.burn_level())
		TEST_FAIL("A gas injector limited to 0% should look cold, burns at level [E.burn_level()]")
	E.thrust_limit = 1
	fill(GAS_INJECTOR_RATED_PRESSURE / 2, ideal)
	if(!near(E.thrust_now(), GAS_INJECTOR_THRUST / 2, 0.5))
		TEST_FAIL("Half the rated pressure should give half the thrust, got [E.thrust_now()]")
	fill(GAS_INJECTOR_RATED_PRESSURE, 1)
	if(E.status() != SHIP_ENGINE_NO_FUEL || E.thrust_now())
		TEST_FAIL("Plasma with no oxygen shouldn't burn: [E.status_text()], [E.thrust_now()] thrust")

	// Burning draws the gas it burns
	fill(GAS_INJECTOR_RATED_PRESSURE, ideal)
	var/before = injector.air_contents.total_moles()
	var/thrust = E.burn(1)
	var/drawn = before - injector.air_contents.total_moles()
	if(!near(drawn, GAS_INJECTOR_INTAKE, 0.05))
		TEST_FAIL("A second at full output should draw [GAS_INJECTOR_INTAKE] mol, drew [drawn]")
	if(!near(thrust, GAS_INJECTOR_THRUST, 0.5))
		TEST_FAIL("A second of the ideal mix should give [GAS_INJECTOR_THRUST] thrust, gave [thrust]")

	// A plasma-rich mix wastes fuel: as much gas for half the thrust
	fill(GAS_INJECTOR_RATED_PRESSURE, 2 * ideal)
	before = injector.air_contents.total_moles()
	thrust = E.burn(1)
	drawn = before - injector.air_contents.total_moles()
	if(!near(drawn, GAS_INJECTOR_INTAKE, 0.05) || !near(thrust, GAS_INJECTOR_THRUST / 2, 0.5))
		TEST_FAIL("Two parts plasma to one of oxygen should draw [GAS_INJECTOR_INTAKE] mol for [GAS_INJECTOR_THRUST / 2] thrust, drew [drawn] mol for [thrust]")

	// A destroyed nozzle takes its engine down
	fill(GAS_INJECTOR_RATED_PRESSURE, ideal)
	nozzle.die()
	if(E.status() != SHIP_ENGINE_NO_NOZZLE || E.burn(1))
		TEST_FAIL("A gas injector whose nozzle was destroyed still fired: [E.status_text()]")
	nozzle.destroyed = FALSE

	// Over its maximum pressure the cutoff stops it
	fill(GAS_INJECTOR_MAX_PRESSURE * 1.25, ideal)
	before = injector.air_contents.total_moles()
	if(E.status() != SHIP_ENGINE_CUTOFF || E.burn(1))
		TEST_FAIL("A gas injector over its maximum pressure should cut out: [E.status_text()]")
	if(injector.integrity != 100 || injector.air_contents.total_moles() != before)
		TEST_FAIL("A gas injector that cut out still burnt gas or took damage")

	// With the cutoff shorted out it burns on, takes damage and finally ruptures
	injector.emag_act(null)
	if(E.status() != SHIP_ENGINE_OK || !E.burn(1))
		TEST_FAIL("An emagged gas injector over its maximum pressure should still fire: [E.status_text()]")
	if(injector.integrity >= 100)
		TEST_FAIL("A gas injector burning over its maximum pressure took no damage")
	E.burn(30)
	if(!(injector.stat & BROKEN))
		TEST_FAIL("A gas injector burning over its maximum pressure for 30 s didn't rupture (integrity [injector.integrity])")
	else
		if(!injector.vented_moles)
			TEST_FAIL("A ruptured gas injector didn't vent its gas")
		if(injector.air_contents.total_moles())
			TEST_FAIL("A ruptured gas injector still holds [injector.air_contents.total_moles()] mol")
		if(E.status() != SHIP_ENGINE_BROKEN || E.thrust_now())
			TEST_FAIL("A ruptured gas injector should be broken: [E.status_text()]")

// A mapped injector with start_fuelled fills its fuel line once, with the ideal mix, as full as it goes without cutting out
/datum/unit_test/shuttle_engines/start_fuelled/start()
	var/obj/machinery/atmospherics/unary/engine_injector/unit_test/injector = allocate(/obj/machinery/atmospherics/unary/engine_injector/unit_test, get_test_turf(4, 5))
	var/datum/gas_mixture/air = injector.air_contents
	air.remove_ratio(1)
	injector.build_network()
	if(air.total_moles())
		TEST_FAIL("A gas injector without start_fuelled filled itself with [air.total_moles()] mol")
	injector.start_fuelled = TRUE
	injector.build_network() // Nothing's connected: it fills its own gas
	if(!near(air.return_pressure(), GAS_INJECTOR_FILL_PRESSURE, 1))
		TEST_FAIL("A start_fuelled gas injector should start at [GAS_INJECTOR_FILL_PRESSURE] kPa, got [air.return_pressure()]")
	if(injector.over_pressure())
		TEST_FAIL("A start_fuelled gas injector starts over its maximum pressure, at [air.return_pressure()] kPa")
	if(!near(gas_injector_mix_quality(air), 1))
		TEST_FAIL("A start_fuelled gas injector should start with the ideal mix, its quality is [gas_injector_mix_quality(air)]")
	if(injector.start_fuelled)
		TEST_FAIL("A gas injector kept start_fuelled after filling")
	air.remove_ratio(0.5)
	var/left = air.total_moles()
	injector.build_network()
	if(air.total_moles() != left)
		TEST_FAIL("A start_fuelled gas injector filled again when its pipes reconnected")

/datum/unit_test/shuttle_engines/ion_bank/start()
	var/turf/T = get_test_turf(2, 5)
	var/obj/machinery/power/ion_bank/bank = allocate(/obj/machinery/power/ion_bank, T) // Faces south
	var/obj/structure/shuttle/engine/propulsion/nozzle = allocate(/obj/structure/shuttle/engine/propulsion/ion, get_test_turf(2, 4))
	nozzle.dir = SOUTH
	var/datum/ship_engine/E = bank.engine
	var/seconds = SSpower.wait / 10

	// It drains in flight
	bank.charge = bank.capacity
	TEST_ASSERT_EQUAL(E.status(), SHIP_ENGINE_OK, "A charged ion bank facing its nozzle should be ready")
	var/thrust = E.burn(10)
	if(!near(thrust, ION_BANK_THRUST, 0.01))
		TEST_FAIL("A charged ion bank should give [ION_BANK_THRUST] thrust, gave [thrust]")
	if(!near(bank.capacity - bank.charge, ION_BANK_DRAIN * 10, 1))
		TEST_FAIL("10 s at full output should drain [ION_BANK_DRAIN * 10] J, drained [bank.capacity - bank.charge]")
	bank.charge = ION_BANK_DRAIN / 2
	thrust = E.burn(1)
	if(!near(thrust, ION_BANK_THRUST / 2, 0.01) || bank.charge > 0)
		TEST_FAIL("Half a second of charge left should give half the thrust for that second and run dry: [thrust] thrust, [bank.charge] J left")
	if(E.status() != SHIP_ENGINE_NO_FUEL)
		TEST_FAIL("A drained ion bank should say so: [E.status_text()]")

	// It never charges by itself
	bank.process()
	bank.process()
	if(bank.charge)
		TEST_FAIL("An ion bank with no cable or shore power charged itself to [bank.charge] J")

	// EMPs drain it, a heavy one half and a light one a quarter, and it keeps working
	bank.charge = bank.capacity
	bank.emp_act(1)
	if(!near(bank.charge, bank.capacity / 2, 1))
		TEST_FAIL("A heavy EMP should drain half the charge, left [bank.charge] of [bank.capacity] J")
	bank.emp_act(2)
	if(!near(bank.charge, bank.capacity * 0.375, 1))
		TEST_FAIL("A light EMP should drain a quarter of what's left, left [bank.charge] of [bank.capacity] J")
	if(E.status() != SHIP_ENGINE_OK)
		TEST_FAIL("An ion bank hit by EMPs should keep working: [E.status_text()]")

	// It charges from the grid through the cable knot under it, as much as the grid has to spare
	var/obj/structure/cable/knot = allocate(/obj/structure/cable, T)
	var/datum/powernet/grid = new
	grid.add_cable(knot)
	bank.connect_to_network()
	if(bank.get_powernet() != grid)
		TEST_FAIL("The ion bank didn't connect to the cable knot under it")
	else
		// What it asks the grid for on one power tick comes in on the next
		grid.unsatisfied_priority = 0
		grid.satisfaction = 0 // Nothing to spare
		bank.charge = 0
		bank.process()
		bank.process()
		if(bank.charge)
			TEST_FAIL("An ion bank charged to [bank.charge] J from a grid with no power to spare")
		grid.satisfaction = 1
		bank.process()
		if(!near(bank.charge, bank.charge_rate * seconds, 1))
			TEST_FAIL("A power tick from a grid with power to spare should charge [bank.charge_rate * seconds] J, charged [bank.charge]")
		if(bank.charging_from != "the grid")
			TEST_FAIL("A bank charging from the grid says it charges from [bank.charging_from]")
	if(bank.powernet)
		bank.powernet.remove_machine(bank)
	grid.remove_cable(knot) // The grid is deleted once it's empty
	bank.chargeload = 0

	// Fast, from shore power: aboard another ship, or at a berth that has it
	var/datum/shuttle/ship = allocate(/datum/shuttle, get_area(T))
	ship.name = "engine test ship"
	var/datum/shuttle/other = allocate(/datum/shuttle)
	other.name = "other test ship"
	var/obj/docking_port/shuttle/other_port = make_shuttle_port(other, get_test_turf(6, 0))
	var/obj/docking_port/destination/aboard = allocate(/obj/docking_port/destination, get_test_turf(6, 1))
	// A shuttle it carries has no power to give
	ship.docking_ports_aboard += aboard
	aboard.docked_with = other_port
	other.current_port = aboard
	bank.charge = 0
	bank.process()
	if(bank.charge)
		TEST_FAIL("A shuttle docked aboard its ship charged an ion bank to [bank.charge] J")
	if(other.shore_power_source() != ship.name)
		TEST_FAIL("A shuttle docked aboard a ship should have shore power from it, has it from [other.shore_power_source()]")
	ship.docking_ports_aboard -= aboard
	aboard.docked_with = null
	// The ship it sits aboard does
	shuttles |= other // Only shuttles with an area join it by themselves
	other.docking_ports_aboard += aboard
	other.current_port = null
	ship.current_port = aboard
	bank.process()
	if(!near(bank.charge, ION_BANK_SHORE_RATE * seconds, 1))
		TEST_FAIL("A power tick aboard another ship should charge [ION_BANK_SHORE_RATE * seconds] J, charged [bank.charge]")
	if(bank.charging_from != other.name)
		TEST_FAIL("A bank charging aboard another ship says it charges from [bank.charging_from]")
	// But not while that ship travels
	other.transit_port = allocate(/obj/docking_port/destination, get_test_turf(7, 3))
	other.current_port = other.transit_port
	bank.charge = 0
	bank.process()
	if(bank.charge)
		TEST_FAIL("An ion bank aboard a ship in hyperspace charged to [bank.charge] J")
	other.transit_port = null
	other.current_port = null
	other.docking_ports_aboard -= aboard

	var/obj/docking_port/destination/berth = allocate(/obj/docking_port/destination, get_test_turf(7, 1))
	berth.areaname = "test berth"
	ship.current_port = berth
	bank.charge = 0
	bank.process()
	if(bank.charge)
		TEST_FAIL("A berth without shore power charged an ion bank to [bank.charge] J")
	berth.shore_power = TRUE
	bank.process()
	if(!near(bank.charge, ION_BANK_SHORE_RATE * seconds, 1))
		TEST_FAIL("A power tick at a berth with shore power should charge [ION_BANK_SHORE_RATE * seconds] J, charged [bank.charge]")
	ship.transit_port = berth
	bank.charge = 0
	bank.process()
	if(bank.charge)
		TEST_FAIL("An ion bank in hyperspace charged to [bank.charge] J from shore power")
	ship.transit_port = null
	ship.current_port = null

	// A nozzle blown off takes it down
	bank.charge = bank.capacity
	qdel(nozzle)
	if(E.status() != SHIP_ENGINE_NO_NOZZLE)
		TEST_FAIL("An ion bank whose nozzle is gone should say so: [E.status_text()]")

/// An ion bank whose mapper wants it empty
/obj/machinery/power/ion_bank/unit_test_drained
	start_charged = FALSE

// A bank built in the round starts empty. One that came with a map loaded in the round starts full, unless its mapper
// said otherwise.
/datum/unit_test/shuttle_engines/ion_bank_start_charge/start()
	var/obj/machinery/power/ion_bank/bank = allocate(/obj/machinery/power/ion_bank, get_test_turf(2, 5))
	if(bank.charge)
		TEST_FAIL("An ion bank built in the round should start empty, has [bank.charge] J")
	bank.spawned_by_map_element(null, list(bank))
	if(bank.charge != bank.capacity)
		TEST_FAIL("An ion bank loaded with a map should start full, has [bank.charge] of [bank.capacity] J")
	var/obj/machinery/power/ion_bank/unit_test_drained/drained = allocate(/obj/machinery/power/ion_bank/unit_test_drained, get_test_turf(4, 5))
	drained.spawned_by_map_element(null, list(drained))
	if(drained.charge)
		TEST_FAIL("An ion bank mapped to start empty has [drained.charge] J")

// A newly built engine starts loose, so it can be turned. It only bolts down facing a nozzle that points its way, with
// open space or open ground behind the nozzle. Window panes between the engine and its nozzle don't stop it; one sealing
// the nozzle off does.
/datum/unit_test/shuttle_engines/install/start()
	check_install(/obj/machinery/atmospherics/unary/engine_injector, /obj/item/weapon/circuitboard/engine_injector, 2)
	check_install(/obj/machinery/power/ion_bank, /obj/item/weapon/circuitboard/ion_bank, 6)

/// Builds an engine_type from board_type facing east on row y of the test area, its nozzle on the next tile
/datum/unit_test/shuttle_engines/install/proc/check_install(engine_type, board_type, y)
	var/turf/T = get_test_turf(1, y)
	var/obj/machinery/M = allocate(engine_type, T)
	var/obj/item/weapon/circuitboard/board = allocate(board_type)
	board.finish_building(M, null)
	TEST_ASSERT(!M.anchored, "A newly built [M] should start loose")
	if(!(/obj/proc/rotate_cw in M.verbs) || !(/obj/proc/rotate_ccw in M.verbs))
		TEST_FAIL("A newly built [M] should have its rotate verbs")
	M.change_dir(EAST)
	if(M.canAffixHere(null))
		TEST_FAIL("A [M] facing no nozzle could be bolted down")

	var/obj/structure/shuttle/engine/propulsion/nozzle = allocate(/obj/structure/shuttle/engine/propulsion, get_test_turf(2, y))
	nozzle.dir = NORTH
	if(M.canAffixHere(null))
		TEST_FAIL("A [M] whose nozzle faces another way could be bolted down")
	nozzle.dir = EAST
	if(M.canAffixHere(null))
		TEST_FAIL("A [M] with floor behind its nozzle could be bolted down")
	for(var/x in 3 to 1 + SHIP_ENGINE_EXHAUST_CLEARANCE)
		var/turf/S = get_test_turf(x, y)
		S.ChangeTurf(/turf/space) // The runner puts the floor back
	if(M.canAffixHere(null))
		TEST_FAIL("A [M] with [SHIP_ENGINE_EXHAUST_CLEARANCE - 1] tiles of space behind its nozzle could be bolted down")
	var/turf/last = get_test_turf(2 + SHIP_ENGINE_EXHAUST_CLEARANCE, y)
	last.ChangeTurf(/turf/space)
	TEST_ASSERT(M.canAffixHere(null), "A [M] facing its nozzle with [SHIP_ENGINE_EXHAUST_CLEARANCE] tiles of space behind it couldn't be bolted down")

	var/obj/structure/window/reinforced/inner = allocate(/obj/structure/window/reinforced, T)
	inner.change_dir(EAST)
	var/obj/structure/window/reinforced/outer = allocate(/obj/structure/window/reinforced, nozzle.loc)
	outer.change_dir(WEST)
	if(!M.canAffixHere(null))
		TEST_FAIL("Window panes between a [M] and its nozzle stopped it being bolted down")
	outer.change_dir(EAST)
	if(M.canAffixHere(null))
		TEST_FAIL("A [M] whose nozzle a window seals off from space could be bolted down")
	outer.change_dir(WEST)

	// A planet's open ground does as well as space. Rock and walls on it don't, nor does a building's floor.
	last.ChangeTurf(/turf/unsimulated/floor/planetary)
	if(M.canAffixHere(null))
		TEST_FAIL("A [M] with a floor in no open area behind its nozzle could be bolted down")
	var/area/indoors = last.loc
	last.set_area(/area/surface)
	if(!M.canAffixHere(null))
		TEST_FAIL("Open ground behind its nozzle stopped a [M] being bolted down")
	last.set_area(/area/planet/cave)
	if(!M.canAffixHere(null))
		TEST_FAIL("A cave's open ground behind its nozzle stopped a [M] being bolted down")
	last.ChangeTurf(/turf/unsimulated/wall)
	if(M.canAffixHere(null))
		TEST_FAIL("A [M] with a wall on open ground behind its nozzle could be bolted down")
	last.ChangeTurf(/turf/unsimulated/floor/planetary)

	// Bolting it down takes its rotate verbs, which wouldn't turn it any more, and loosening it gives them back
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, get_test_turf(0, y))
	if(!M.wrenchAnchor(H, null, 0) || !M.anchored)
		TEST_FAIL("A [M] facing its nozzle couldn't be wrenched down")
	if((/obj/proc/rotate_cw in M.verbs) || (/obj/proc/rotate_ccw in M.verbs))
		TEST_FAIL("A bolted-down [M] should have no rotate verbs")
	if(!M.wrenchAnchor(H, null, 0) || M.anchored)
		TEST_FAIL("A bolted-down [M] couldn't be wrenched loose")
	if(!(/obj/proc/rotate_cw in M.verbs) || !(/obj/proc/rotate_ccw in M.verbs))
		TEST_FAIL("A [M] wrenched loose should have its rotate verbs")
	last.set_area(indoors)

	// Bolted down, it fires through its nozzle past the panes, and it can always come loose
	M.anchored = TRUE
	var/datum/ship_engine/E
	for(var/datum/ship_engine/candidate in ship_engines)
		if(candidate.holder == M)
			E = candidate
	TEST_ASSERT_NOTNULL(E, "A [M] has no engine")
	if(E.machine_status() != SHIP_ENGINE_OK)
		TEST_FAIL("A [M] with window panes between it and its nozzle can't fire (status [E.machine_status()])")
	nozzle.dir = NORTH
	if(!M.canAffixHere(null))
		TEST_FAIL("A bolted-down [M] whose nozzle faces another way couldn't come loose")

// A gas injector's pipe comes in from behind, so only a pipe on its tile that already connects behind it keeps it from
// being bolted down. A heater's comes in from the front.
/datum/unit_test/shuttle_engines/pipe_port/start()
	var/turf/T = get_test_turf(1, 2)
	var/obj/structure/shuttle/engine/propulsion/nozzle = allocate(/obj/structure/shuttle/engine/propulsion, get_test_turf(2, 2))
	nozzle.dir = EAST
	for(var/x in 3 to 2 + SHIP_ENGINE_EXHAUST_CLEARANCE)
		var/turf/S = get_test_turf(x, 2)
		S.ChangeTurf(/turf/space) // The runner puts the floor back
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, get_test_turf(0, 2))
	var/obj/machinery/atmospherics/pipe/simple/pipe = allocate(/obj/machinery/atmospherics/pipe/simple, T)
	check_port(/obj/machinery/atmospherics/unary/engine_injector, pipe, H, WEST)
	check_port(/obj/machinery/atmospherics/unary/heat_reservoir/heater, pipe, H, EAST)

/// Wrenches a loose, east-facing machine_type down over a pipe going north and west, then one going north and east.
/// Only the one that goes `port`, where the machine connects, should stop it.
/datum/unit_test/shuttle_engines/pipe_port/proc/check_port(machine_type, obj/machinery/atmospherics/pipe/simple/pipe, mob/user, port)
	for(var/side in list(WEST, EAST))
		var/obj/machinery/atmospherics/unary/M = allocate(machine_type, pipe.loc)
		M.anchored = FALSE
		M.change_dir(EAST)
		pipe.dir = NORTH | side
		pipe.update_dir()
		var/bolted = M.wrenchAnchor(user, null, 0)
		if(side == port && bolted)
			TEST_FAIL("A [M] facing east was bolted down where a pipe already connects [dir2text(side)], the way its own port faces")
		else if(side != port && !bolted)
			TEST_FAIL("A pipe connecting [dir2text(side)] kept a [M] facing east from being bolted down, though its port faces [dir2text(port)]")
		qdel(M)

/// A shuttle that only records that its countdown ended in a departure
/datum/shuttle/unit_test_departure
	pre_flight_delay = 5
	cooldown = 0
	var/departed = FALSE

/datum/shuttle/unit_test_departure/pre_flight()
	departed = TRUE

// A ship that loses its last engine during the countdown stays where it is, with no course left over
/datum/unit_test/shuttle_engines/countdown/start()
	var/datum/shuttle/unit_test_departure/S = allocate(/datum/shuttle/unit_test_departure)
	S.name = "engine test ship"
	S.floor_tile_count = 100
	var/datum/overmap_object/ship/O = new(S) // Deleted with its shuttle
	O.parking_port = allocate(/obj/docking_port/destination, get_test_turf(8, 8))
	O.use_engines()
	var/datum/ship_engine/free/E = new
	O.free_engines = TRUE
	O.free_engine_list += E
	make_shuttle_port(S, get_test_turf(0, 0))
	var/obj/docking_port/destination/D = allocate(/obj/docking_port/destination, get_test_turf(4, 4))
	S.last_moved = world.time - 1 MINUTES
	var/last_moved = S.last_moved

	O.planned_point = list(1, 1)
	O.planned_waypoints = list(list(2, 2))
	S.travel_to(D)
	TEST_ASSERT(S.destination_port == D && S.moving, "A ship with a working engine should start its countdown")
	E.thrust_limit = 0
	sleep(S.pre_flight_delay + 2)
	if(S.departed)
		TEST_FAIL("A ship that lost its engine during the countdown left anyway")
	if(S.destination_port || S.moving || S.last_moved != last_moved)
		TEST_FAIL("A ship that lost its engine during the countdown should be ready to fly again: bound for [S.destination_port || "nowhere"], moving [S.moving], last moved [S.last_moved] (was [last_moved])")
	if(O.planned_point || O.planned_waypoints)
		TEST_FAIL("A flight called off during the countdown left its course plotted")

	E.thrust_limit = 1
	S.travel_to(D)
	sleep(S.pre_flight_delay + 2)
	if(!S.departed)
		TEST_FAIL("A ship whose engine works at the end of the countdown should leave")

// Changing an engine's settings needs engineering access, which an emag bypasses
/datum/unit_test/shuttle_engines/access/start()
	var/turf/T = get_test_turf(4, 5)
	var/obj/machinery/atmospherics/unary/engine_injector/unit_test/injector = allocate(/obj/machinery/atmospherics/unary/engine_injector/unit_test, T)
	var/datum/ship_engine/E = injector.engine
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, get_test_turf(4, 6))

	ship_engine_ui_act(injector, E, "toggle", list(), H)
	if(!E.on)
		TEST_FAIL("Someone without engineering access switched a gas injector off")
	var/list/data = ship_engine_ui_data(injector, E, H)
	if(!data["locked"])
		TEST_FAIL("A gas injector's window should be locked to someone without engineering access")

	var/obj/item/weapon/card/id/card = allocate(/obj/item/weapon/card/id, get_test_turf(4, 6))
	card.access = list(access_engine_minor)
	H.put_in_hands(card)
	ship_engine_ui_act(injector, E, "toggle", list(), H)
	if(E.on)
		TEST_FAIL("Someone with engineering access couldn't switch a gas injector off")
	ship_engine_ui_act(injector, E, "set_limit", list("limit" = "40"), H)
	if(!near(E.thrust_limit, 0.4))
		TEST_FAIL("Someone with engineering access couldn't set the thrust limit to 40%, it's [E.thrust_limit * 100]%")
	card.access = list()

	ship_engine_ui_act(injector, E, "set_limit", list("limit" = "100"), H)
	if(!near(E.thrust_limit, 0.4))
		TEST_FAIL("Someone without engineering access changed the thrust limit to [E.thrust_limit * 100]%")
	injector.emag_act(null)
	ship_engine_ui_act(injector, E, "set_limit", list("limit" = "100"), H)
	if(!near(E.thrust_limit, 1))
		TEST_FAIL("An emagged gas injector should take anyone's settings, its limit is [E.thrust_limit * 100]%")

// Both engines and their nozzles have every sprite they show, the nozzles' destroyed ones included
/datum/unit_test/shuttle_engines/sprites/start()
	var/list/states = list(
		"gas_injector", "gas_injector_broken", "gas_injector_open", "gas_injector_panel",
		"gas_injector_[GAS_PLASMA]", "gas_injector_[GAS_PLASMA]_light", "gas_injector_[GAS_OXYGEN]", "gas_injector_[GAS_OXYGEN]_light",
		"ion_bank", "ion_bank_broken", "ion_bank_open", "ion_bank_panel", "ion_bank_cells",
		"ion_bank_gauge1", "ion_bank_gauge2", "ion_bank_gauge3", "ion_bank_gauge4", "engine_gauge_mask",
	)
	for(var/state in states)
		if(!has_icon('icons/obj/shuttle_engines.dmi', state))
			TEST_FAIL("icons/obj/shuttle_engines.dmi has no \"[state]\" state")
	for(var/nozzle_type in list(/obj/structure/shuttle/engine/propulsion/gas_injector, /obj/structure/shuttle/engine/propulsion/ion))
		var/obj/structure/shuttle/engine/propulsion/P = allocate(nozzle_type, get_test_turf(4, 4))
		if(!has_icon(P.icon, P.icon_state))
			TEST_FAIL("[nozzle_type] has no \"[P.icon_state]\" sprite")
		P.die()
		if(!has_icon(P.icon, P.icon_state))
			TEST_FAIL("[nozzle_type] has no \"[P.icon_state]\" sprite once destroyed")

// Engines only show lit while they fire: burning in flight, or when their nozzle fires its exhaust. The exhaust follows
// the engine behind the nozzle, whatever the nozzle: red from a gas injector, the usual blue from an ion bank.
/datum/unit_test/shuttle_engines/lit_and_exhaust/start()
	var/area/A = get_area(get_test_centre())
	var/obj/machinery/atmospherics/unary/engine_injector/unit_test/injector = allocate(/obj/machinery/atmospherics/unary/engine_injector/unit_test, get_test_turf(4, 5)) // Faces south
	var/obj/structure/shuttle/engine/propulsion/plain_nozzle = allocate(/obj/structure/shuttle/engine/propulsion, get_test_turf(4, 4))
	plain_nozzle.dir = SOUTH
	var/datum/gas_mixture/air = injector.air_contents
	var/moles = GAS_INJECTOR_RATED_PRESSURE * air.volume / (R_IDEAL_GAS_EQUATION * air.temperature)
	air.adjust_multi(GAS_PLASMA, moles / (1 + PLASMA_MINIMUM_OXYGEN_NEEDED), GAS_OXYGEN, moles * PLASMA_MINIMUM_OXYGEN_NEEDED / (1 + PLASMA_MINIMUM_OXYGEN_NEEDED))
	var/obj/machinery/power/ion_bank/bank = allocate(/obj/machinery/power/ion_bank, get_test_turf(2, 5))
	bank.charge = bank.capacity
	var/obj/structure/shuttle/engine/propulsion/ion_nozzle = allocate(/obj/structure/shuttle/engine/propulsion/ion, get_test_turf(2, 4))
	ion_nozzle.dir = SOUTH
	var/datum/ship_engine/gas = injector.engine
	var/datum/ship_engine/ion = bank.engine
	TEST_ASSERT(gas.status() == SHIP_ENGINE_OK && ion.status() == SHIP_ENGINE_OK, "Both test engines should be ready: [gas.status_text()], [ion.status_text()]")

	// Ready isn't lit
	if(ion.firing() || ion.panel_target())
		TEST_FAIL("A ready ion bank that isn't firing should look dark, its panel heads for [ion.panel_target()]")
	ion.fired()
	if(!ion.firing() || ion.panel_target() != 255)
		TEST_FAIL("A firing ion bank at full output should light its panel fully, it heads for [ion.panel_target()]")
	ion.lit_until = world.time
	if(ion.firing() || ion.panel_target())
		TEST_FAIL("An ion bank should go dark once it stops firing, its panel heads for [ion.panel_target()]")
	// Switched off, it can't be lit
	gas.on = FALSE
	gas.fired()
	if(gas.firing() || gas.panel_target())
		TEST_FAIL("A gas injector that's switched off lit up, its panel heads for [gas.panel_target()]")
	gas.on = TRUE

	// Burning in flight lights the engines that gave thrust
	var/datum/overmap_object/ship/O = make_ship(0.25, A)
	gas.next_exhaust = world.time + 1 MINUTES // No exhaust in the test area
	ion.next_exhaust = world.time + 1 MINUTES
	if(!O.burn_engines(1))
		TEST_FAIL("The test ship's engines gave no thrust")
	if(!gas.firing() || !ion.firing())
		TEST_FAIL("Engines that gave thrust in flight should be lit: gas [gas.firing()], ion [ion.firing()]")
	if(gas.burn_level() != 4)
		TEST_FAIL("A gas injector burning at full output should burn at level 4, burns at [gas.burn_level()]")

	// The exhaust follows the engine behind the nozzle
	if(plain_nozzle.current_exhaust_type() != /obj/item/projectile/fire_breath/shuttle_exhaust/gas)
		TEST_FAIL("A nozzle with a gas injector behind it should fire the gas exhaust, fires [plain_nozzle.current_exhaust_type()]")
	if(ion_nozzle.current_exhaust_type() != ion_nozzle.exhaust_type)
		TEST_FAIL("A nozzle with an ion bank behind it should fire its own exhaust, fires [ion_nozzle.current_exhaust_type()]")
	var/obj/item/projectile/fire_breath/red = /obj/item/projectile/fire_breath/shuttle_exhaust/gas
	var/obj/effect/fire_blast/red_fire = initial(red.fire_blast_type)
	var/obj/item/projectile/fire_breath/blue = ion_nozzle.exhaust_type
	var/obj/effect/fire_blast/blue_fire = initial(blue.fire_blast_type)
	if(initial(red_fire.icon) != 'icons/effects/fire.dmi')
		TEST_FAIL("A gas injector's exhaust should burn red (icons/effects/fire.dmi), burns [initial(red_fire.icon)]")
	if(initial(blue_fire.icon) != 'icons/effects/fireblue.dmi')
		TEST_FAIL("An ion bank's exhaust should burn the usual blue (icons/effects/fireblue.dmi), burns [initial(blue_fire.icon)]")
	qdel(injector)
	if(plain_nozzle.current_exhaust_type() != plain_nozzle.exhaust_type)
		TEST_FAIL("A nozzle with no engine behind it should fire its own exhaust, fires [plain_nozzle.current_exhaust_type()]")

/// The icon states of A's overlays, with the overlays by state in `by_state` if given
/datum/unit_test/shuttle_engines/proc/overlay_states(atom/A, list/by_state = null)
	. = list()
	for(var/O in A.overlays)
		var/image/I = O
		. += I.icon_state
		if(by_state)
			by_state[I.icon_state] = I

// The engines' gauges show while they're off: a gas injector's fuel lines fill with each fuel's share of the ideal mix
// at the rated pressure, tinted the gas's colour; an ion bank lights a capacitor cell on each side per quarter of charge.
// Their panels warm up as they fire and cool down after.
/datum/unit_test/shuttle_engines/gauges/start()
	var/obj/machinery/atmospherics/unary/engine_injector/unit_test/injector = allocate(/obj/machinery/atmospherics/unary/engine_injector/unit_test, get_test_turf(4, 5)) // Faces south
	var/datum/gas_mixture/air = injector.air_contents
	var/moles = GAS_INJECTOR_RATED_PRESSURE * air.volume / (R_IDEAL_GAS_EQUATION * air.temperature)
	air.adjust_multi(GAS_PLASMA, moles / (1 + PLASMA_MINIMUM_OXYGEN_NEEDED) / 2, GAS_OXYGEN, moles * PLASMA_MINIMUM_OXYGEN_NEEDED / (1 + PLASMA_MINIMUM_OXYGEN_NEEDED))
	if(injector.fuel_gauge(GAS_PLASMA) != SHIP_ENGINE_GAUGE_LENGTH / 2 || injector.fuel_gauge(GAS_OXYGEN) != SHIP_ENGINE_GAUGE_LENGTH)
		TEST_FAIL("Half the plasma and all the oxygen of the ideal mix at the rated pressure should fill half the plasma line and all the oxygen one, they show [injector.fuel_gauge(GAS_PLASMA)] and [injector.fuel_gauge(GAS_OXYGEN)] of [SHIP_ENGINE_GAUGE_LENGTH] pixels")
	injector.update_icon()
	var/list/by_state = list()
	var/list/states = overlay_states(injector, by_state)
	for(var/gas in list(GAS_PLASMA, GAS_OXYGEN))
		var/image/line = by_state["gas_injector_[gas]"]
		var/image/light = by_state["gas_injector_[gas]_light"]
		if(!line || !light)
			TEST_FAIL("A gas injector holding [gas] should show its fuel line and light, shows [json_encode(states)]")
			continue
		var/datum/gas/G = XGM.gases[gas]
		if(json_encode(line.color) != json_encode(ship_engine_tint(G.color)))
			TEST_FAIL("The [gas] fuel line should be tinted [G.color], its colour is [json_encode(line.color)]")
	if(length(by_state["gas_injector_[GAS_PLASMA]"]?:filters) != 1 || length(by_state["gas_injector_[GAS_OXYGEN]"]?:filters))
		TEST_FAIL("Only the half-full plasma line should be masked")
	if("gas_injector_panel" in states)
		TEST_FAIL("A gas injector that isn't firing should show no panel")
	air.remove_ratio(1)
	injector.update_icon()
	if(length(injector.overlays))
		TEST_FAIL("An empty gas injector should show no fuel, shows [json_encode(overlay_states(injector))]")

	var/obj/machinery/power/ion_bank/bank = allocate(/obj/machinery/power/ion_bank, get_test_turf(2, 5))
	var/obj/structure/shuttle/engine/propulsion/ion_nozzle = allocate(/obj/structure/shuttle/engine/propulsion/ion, get_test_turf(2, 4))
	ion_nozzle.dir = SOUTH
	var/datum/ship_engine/ion = bank.engine
	bank.charge = bank.capacity / 2
	bank.update_icon()
	by_state = list()
	states = overlay_states(bank, by_state)
	if(!by_state["ion_bank_cells"] || !by_state["ion_bank_gauge2"] || length(by_state["ion_bank_cells"]:filters) != 1)
		TEST_FAIL("A half-charged ion bank should light half its cells and its gauge to 2, shows [json_encode(states)]")
	bank.charge = bank.capacity
	bank.update_icon()
	by_state = list()
	states = overlay_states(bank, by_state)
	if(!by_state["ion_bank_cells"] || length(by_state["ion_bank_cells"]:filters))
		TEST_FAIL("A fully charged ion bank should light every cell, unmasked")

	// The panel warms up as it fires, and cools down after
	TEST_ASSERT_EQUAL(ion.status(), SHIP_ENGINE_OK, "The test ion bank should be ready: [ion.status_text()]")
	ion.fired(10 SECONDS)
	sleep(SHIP_ENGINE_WARMUP_TIME / 3)
	if(ion.panel_alpha <= 0 || ion.panel_alpha >= 255)
		TEST_FAIL("An ion bank's panel should be warming up a moment after it fires, it's at [ion.panel_alpha]")
	sleep(SHIP_ENGINE_WARMUP_TIME)
	by_state = list()
	states = overlay_states(bank, by_state)
	var/image/panel = by_state["ion_bank_panel"]
	if(ion.panel_alpha != 255 || panel?.alpha != 255)
		TEST_FAIL("An ion bank's panel should be fully lit once it has warmed up, it's at [ion.panel_alpha] and shows [panel?.alpha]")
	ion.lit_until = world.time
	sleep(SHIP_ENGINE_COOLDOWN_TIME / 3 + 1 SECONDS) // A lit panel checks back up to a second later
	if(ion.panel_alpha <= 0 || ion.panel_alpha >= 255)
		TEST_FAIL("An ion bank's panel should be cooling down a moment after it stops firing, it's at [ion.panel_alpha]")
	sleep(SHIP_ENGINE_COOLDOWN_TIME)
	if(ion.panel_alpha || ("ion_bank_panel" in overlay_states(bank)))
		TEST_FAIL("An ion bank's panel should be dark once it has cooled down, it's at [ion.panel_alpha]")

// An engine on a space tile shows the hyperspace its tile covers beneath it, and stops once it leaves hyperspace
/datum/unit_test/shuttle_engines/hyperspace_underlay/start()
	var/turf/space/T
	for(var/turf/space/S in world)
		if(!istype(S, /turf/space/transit))
			T = S
			break
	TEST_ASSERT(T, "Found no space tile to test on")
	var/obj/structure/shuttle/engine/propulsion/P = allocate(/obj/structure/shuttle/engine/propulsion, T)
	var/list/transit = list("type" = /turf/space/transit, "icon" = 'icons/turf/space.dmi', "icon_state" = "speedspace_ns_3", "dir" = SOUTH)
	P.update_hyperspace_underlay(transit)
	var/image/U = P.hyperspace_underlay
	if(length(P.underlays) != 1 || U?.icon_state != "speedspace_ns_3")
		TEST_FAIL("A nozzle in space over hyperspace should show it beneath, shows [length(P.underlays)] underlays")
	P.update_hyperspace_underlay(list("type" = /turf/space, "icon" = 'icons/turf/space.dmi', "icon_state" = "0", "dir" = SOUTH))
	if(length(P.underlays) || P.hyperspace_underlay)
		TEST_FAIL("A nozzle that left hyperspace should stop showing it beneath, shows [length(P.underlays)] underlays")
	// Its shuttle's move tells it what its tile covers
	var/datum/shuttle/S = allocate(/datum/shuttle)
	S.saved_ground_turfs["[T.x],[T.y],[T.z]"] = transit
	P.after_shuttle_move(new /datum/shuttle_move(S, T, T, 0), T)
	if(length(P.underlays) != 1)
		TEST_FAIL("A nozzle whose shuttle moved into hyperspace should show it beneath, shows [length(P.underlays)] underlays")
	var/obj/structure/shuttle/engine/propulsion/indoors = allocate(/obj/structure/shuttle/engine/propulsion, get_test_turf(4, 4))
	indoors.update_hyperspace_underlay(transit)
	if(length(indoors.underlays))
		TEST_FAIL("A nozzle on a floor should show the floor, not hyperspace")

/// A docking port that counts as on a planet, without a planet
/obj/docking_port/destination/unit_test_planet/on_planet()
	return TRUE

// A ship on engines needs a thrust-to-weight ratio of SHIP_PLANET_MIN_TWR to land on a planet or lift off from one.
// Anywhere else, any thrust will do.
/datum/unit_test/shuttle_engines/thrust_to_weight/start()
	var/datum/overmap_object/ship/O = make_ship(0.25, tiles = 100)
	var/datum/ship_engine/free/E = new
	O.free_engines = TRUE
	O.free_engine_list += E
	var/expected = FREE_ENGINE_THRUST / (100 * SHIP_TILE_WEIGHT)
	if(!near(O.thrust_to_weight(), expected))
		TEST_FAIL("[FREE_ENGINE_THRUST] thrust on 100 tiles should give a thrust-to-weight ratio of [expected], got [O.thrust_to_weight()]")
	var/list/payload = O.engines_payload()
	if(!near(payload["twr"], expected))
		TEST_FAIL("The Engines panel should show a thrust-to-weight ratio of [expected], shows [payload["twr"]]")

	var/obj/docking_port/destination/planet = allocate(/obj/docking_port/destination/unit_test_planet, get_test_turf(4, 4))
	var/obj/docking_port/destination/station = allocate(/obj/docking_port/destination, get_test_turf(5, 4))
	// Just under the ratio it needs
	E.thrust_limit = SHIP_PLANET_MIN_TWR / expected - 0.05
	if(O.engines_allow_travel(null, null, planet))
		TEST_FAIL("A ship with a thrust-to-weight ratio of [O.thrust_to_weight()] was allowed to land on a planet")
	if(!O.engines_allow_travel(null, null, station))
		TEST_FAIL("A ship with a thrust-to-weight ratio of [O.thrust_to_weight()] wasn't allowed to fly somewhere that isn't a planet")
	O.shuttle.current_port = planet
	if(O.engines_allow_travel(null, null, station))
		TEST_FAIL("A ship with a thrust-to-weight ratio of [O.thrust_to_weight()] was allowed to lift off a planet")
	// Enough
	E.thrust_limit = SHIP_PLANET_MIN_TWR / expected
	if(!O.engines_allow_travel(null, null, station))
		TEST_FAIL("A ship with a thrust-to-weight ratio of [O.thrust_to_weight()] wasn't allowed to lift off a planet")
	O.shuttle.current_port = null
	if(!O.engines_allow_travel(null, null, planet))
		TEST_FAIL("A ship with a thrust-to-weight ratio of [O.thrust_to_weight()] wasn't allowed to land on a planet")
	// Carrying another ship of its size halves it
	O.shuttle.floor_tile_count = 200
	if(!near(O.thrust_to_weight(), SHIP_PLANET_MIN_TWR / 2))
		TEST_FAIL("Twice the mass should halve the thrust-to-weight ratio to [SHIP_PLANET_MIN_TWR / 2], got [O.thrust_to_weight()]")
	if(O.engines_allow_travel(null, null, planet))
		TEST_FAIL("A ship with a thrust-to-weight ratio of [O.thrust_to_weight()] was allowed to land on a planet")

	var/datum/shuttle/plain = allocate(/datum/shuttle)
	var/datum/overmap_object/ship/P = new(plain)
	if(!P.engines_allow_travel(null, null, planet))
		TEST_FAIL("A ship not on engines was kept from landing on a planet")
