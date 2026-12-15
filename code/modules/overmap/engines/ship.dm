// What engines give the ships that fly on them. See code/modules/overmap/_docs.dm, "Engines".

/datum/overmap_object/ship
	/// Flies on its engines: its speed follows their thrust and its mass, trips burn fuel, and it can't set out without
	/// thrust. Only use_engines() sets it, which maps call from configure_ship().
	var/engine_driven = FALSE
	/// Speed (units per second) with its stock engines at full output
	var/rated_speed = 0
	/// Thrust per floor tile its engines were rated for when it opted in. Top speed scales from this.
	var/stock_thrust_per_tile = 0
	/// Whether the propulsion and pre-heater pairs mapped aboard count as engines (the Cargo Freighter)
	var/free_engines = FALSE
	/// One free engine per pre-heater mapped aboard, counted once when it opted in
	var/list/datum/ship_engine/free/free_engine_list = list()
	/// Thrust its engines gave on the last tick in flight
	var/last_thrust = 0

/obj/docking_port/destination
	/// Ships berthed here charge their ion banks fast, as if docked to another ship (the Reef's berths)
	var/shore_power = FALSE

/// Whether this port is on a planet, where ships on engines need the thrust-to-weight ratio to land and lift off
/obj/docking_port/proc/on_planet()
	var/datum/virtual_z/vz = get_virtual_z()
	return vz && (vz.planet || vz.level_type == VZ_PLANET)

/datum/shuttle
	/// Floor tiles in its areas, for its ship's mass. Counted on first use; blueprints that add a room recount it.
	var/floor_tile_count = null

/**
 * Puts this ship on engines.
 * rated: its speed with its stock engines at full output. Today's speed if not given.
 * free: whether the propulsion and pre-heater pairs mapped aboard count as engines, as on the Cargo Freighter.
 * Maps call this from configure_ship(), once the ship's engines are on the map. It gives the ship a parking spot in
 * deep space if it has none, so it always has somewhere to drop out to.
 */
/datum/overmap_object/ship/proc/use_engines(rated = null, free = FALSE)
	if(!shuttle)
		return FALSE
	engine_driven = TRUE
	rated_speed = isnull(rated) ? speed : rated
	free_engines = free
	QDEL_LIST_CUT(free_engine_list)
	if(free)
		for(var/obj/structure/shuttle/engine/heater/H in shuttle.shuttle_contents())
			if(!istype(H, /obj/structure/shuttle/engine/heater/DIY))
				free_engine_list += new /datum/ship_engine/free
	// A ship with no engines aboard yet is rated as if it had one stock gas injector
	var/stock = stock_thrust()
	stock_thrust_per_tile = (stock > 0 ? stock : GAS_INJECTOR_THRUST) / max(1, shuttle.floor_tiles())
	ensure_parking_port()
	update_speed()
	return TRUE

/// Its parking spot in deep space, made if it has none
/datum/overmap_object/ship/proc/ensure_parking_port()
	if(parking_port || !shuttle)
		return parking_port
	var/obj/docking_port/destination/D = shuttle.parking_port
	if(!D)
		for(var/obj/docking_port/destination/P in shuttle.docking_ports)
			var/datum/virtual_z/vz = P.get_virtual_z()
			if(vz?.level_type == VZ_PARKING && vz.linked_shuttle == shuttle)
				D = P
				break
	if(!D)
		D = generate_parking_area(shuttle)
		if(!D)
			return null
		shuttle.parking_port = D
	if(!(D in shuttle.docking_ports))
		shuttle.add_dock(D)
	set_parking_port(D)
	return D

/// Every engine aboard, working or not: the engine machines in its areas, and its free engines if it counts them
/datum/overmap_object/ship/proc/engines()
	. = free_engines ? free_engine_list.Copy() : list()
	if(!shuttle)
		return
	for(var/datum/ship_engine/E in ship_engines)
		if(E.holder && shuttle.has_area(get_area(E.holder)))
			. += E

/// Thrust its engines are rated for at full output, whatever state they're in
/datum/overmap_object/ship/proc/stock_thrust()
	. = 0
	for(var/datum/ship_engine/E in engines())
		. += E.rated_thrust()

/// Thrust its engines would give right now
/datum/overmap_object/ship/proc/thrust_now()
	. = 0
	for(var/datum/ship_engine/E in engines())
		. += E.thrust_now()

/// Floor tiles it moves: its own, and those of every ship it carries along
/datum/overmap_object/ship/proc/mass()
	if(!shuttle)
		return 0
	. = shuttle.floor_tiles()
	for(var/datum/shuttle/S in shuttle.carried_shuttles())
		. += S.floor_tiles()

/// Top speed with thrust: rated speed * sqrt(thrust per tile / stock thrust per tile), at most SHIP_ENGINE_SPEED_CAP times rated
/datum/overmap_object/ship/proc/top_speed(thrust)
	if(thrust <= 0 || rated_speed <= 0)
		return 0
	var/tiles = mass()
	if(tiles <= 0 || stock_thrust_per_tile <= 0)
		return rated_speed
	return min(rated_speed * sqrt(thrust / tiles / stock_thrust_per_tile), rated_speed * SHIP_ENGINE_SPEED_CAP)

/// Follows the engines when not in flight, so course times match what they give now. In flight, travel_tick() sets speed.
/datum/overmap_object/ship/proc/update_speed()
	if(engine_driven && state != OVERMAP_SHIP_TRAVELING)
		speed = top_speed(thrust_now())

/**
 * Sets the rated speed so a run of distance chart units takes run_time deciseconds from the console, pre-flight
 * countdown included, at full output. For maps that want a trip to take a set time, like the Freighter's supply run.
 */
/datum/overmap_object/ship/proc/set_rated_speed_for_run(distance, run_time)
	var/flight = run_time - (shuttle ? shuttle.get_pre_flight_delay() : 0)
	if(distance <= 0 || flight <= 0)
		return rated_speed
	flight = max(flight, overmap ? overmap.min_travel_time : 0)
	rated_speed = distance / (flight / 10)
	if(engine_driven)
		update_speed()
	else
		speed = rated_speed
	return rated_speed

/// Fires every engine for `seconds` of flight and returns the thrust they gave. The ones that gave any show lit and
/// fire their exhaust every so often.
/datum/overmap_object/ship/proc/burn_engines(seconds)
	. = 0
	for(var/datum/ship_engine/E in engines())
		var/thrust = E.burn(seconds)
		. += thrust
		if(thrust > 0)
			E.fired()
			E.flight_exhaust()
	last_thrust = .

/// Thrust over weight at standard gravity, with today's thrust unless given. Under SHIP_PLANET_MIN_TWR it can't
/// land on a planet or lift off from one.
/datum/overmap_object/ship/proc/thrust_to_weight(thrust = null)
	if(isnull(thrust))
		thrust = thrust_now()
	return thrust / (max(1, mass()) * SHIP_TILE_WEIGHT)

/// Whether a ship on engines has the thrust-to-weight ratio to land on a planet or lift off from one
/datum/overmap_object/ship/proc/can_land_or_lift_off()
	return !engine_driven || thrust_to_weight() >= SHIP_PLANET_MIN_TWR

/// Every engine stopped in flight: drop out of hyperspace where we are, as abort() does
/datum/overmap_object/ship/proc/engines_failed()
	last_thrust = 0
	log_game("[shuttle.name] ([shuttle.type]) lost thrust in flight at [round(x, 0.1)],[round(y, 0.1)] and dropped out of hyperspace.")
	if(!parking_port || parking_port.docked_with)
		fail_travel("All engines have stopped.")
		return
	shuttle.overmap_announce("All engines have stopped. Dropping out of hyperspace.")
	var/obj/docking_port/destination/old_port = shuttle.destination_port
	retarget(parking_port, list(x, y))
	var/datum/shuttle_dock_request/R = shuttle.active_dock
	if(R?.state == SDR_STATE_INBOUND && R.dest == old_port)
		R.end("Docking approach called off: engines failed.", "[shuttle.name]'s approach has been called off.")
	arrive()

/**
 * Whether it can fly to D: ships not on engines always can, the others need thrust, and enough of it for their weight
 * to land on a planet or lift off from one. Tells the user or console if not.
 */
/datum/overmap_object/ship/proc/engines_allow_travel(obj/machinery/computer/shuttle_control/broadcast, mob/user, obj/docking_port/D = null)
	if(!engine_driven)
		return TRUE
	var/msg
	if(thrust_now() <= 0)
		msg = "No engine is giving thrust. The [name] can't fly until one is working."
	else if(!can_land_or_lift_off())
		var/twr = round(thrust_to_weight(), 0.01)
		if(shuttle?.current_port?.on_planet() && shuttle.current_port != shuttle.transit_port)
			msg = "Thrust-to-weight ratio is [twr]. The [name] needs [SHIP_PLANET_MIN_TWR] to lift off."
		else if(D?.on_planet())
			msg = "Thrust-to-weight ratio is [twr]. The [name] needs [SHIP_PLANET_MIN_TWR] to land."
	if(!msg)
		return TRUE
	if(broadcast)
		broadcast.announce(msg)
	else if(user)
		to_chat(user, "<span class='warning'>[msg]</span>")
	else
		shuttle?.overmap_announce(msg)
	return FALSE

/**
 * What a trip of `seconds` at today's output burns, against what's aboard, for the course plot.
 * One entry per kind of fuel: list("kind", "need", "have", "short"), amounts as text. Short if any engine would run dry.
 * Null for ships not on engines.
 */
/datum/overmap_object/ship/proc/fuel_estimate(seconds)
	if(!engine_driven)
		return null
	var/list/need = list() // fuel source = amount the trip burns from it
	var/list/drawn_by = list() // fuel source = an engine drawing on it
	for(var/datum/ship_engine/E in engines())
		var/source = E.fuel_source()
		if(!source)
			continue
		need[source] += E.burn_rate() * max(seconds, 0)
		drawn_by[source] = E
	var/list/kinds = list() // kind = list(need, have, short, an engine of that kind)
	for(var/source in need)
		var/datum/ship_engine/E = drawn_by[source]
		var/list/K = kinds[E.kind]
		if(!K)
			K = list(0, 0, FALSE, E)
			kinds[E.kind] = K
		var/left = E.fuel_left()
		K[1] += need[source]
		K[2] += left
		if(need[source] > left)
			K[3] = TRUE
	. = list()
	for(var/kind in kinds)
		var/list/K = kinds[kind]
		var/datum/ship_engine/E = K[4]
		. += list(list(
			"kind" = kind,
			"need" = E.fuel_text(K[1]),
			"have" = E.fuel_text(K[2]),
			"short" = K[3],
		))

/// Whether a fuel_estimate() runs short anywhere
/proc/ship_fuel_short(list/estimate)
	for(var/list/K in estimate)
		if(K["short"])
			return TRUE
	return FALSE

/// The bridge panel's Engines list: thrust, mass, speed against top speed and each engine. Null for ships not on engines.
/datum/overmap_object/ship/proc/engines_payload()
	if(!engine_driven)
		return null
	var/list/rows = list()
	var/free_count = 0
	var/free_thrust = 0
	for(var/datum/ship_engine/E in engines())
		if(!E.holder)
			free_count++
			free_thrust += E.thrust_now()
			continue
		rows += list(E.ui_payload())
	if(free_count)
		rows += list(list(
			"name" = "Propulsion ([free_count])",
			"kind" = SHIP_ENGINE_FREE,
			"ok" = TRUE,
			"status" = "Ready",
			"thrust" = round(free_thrust),
			"rated" = round(free_count * FREE_ENGINE_THRUST),
			"fuel" = null,
			"fuel_ratio" = null,
		))
	var/traveling = state == OVERMAP_SHIP_TRAVELING
	var/thrust = traveling ? last_thrust : thrust_now()
	return list(
		"thrust" = round(thrust),
		"mass" = mass(),
		"twr" = round(thrust_to_weight(thrust), 0.01),
		"min_twr" = SHIP_PLANET_MIN_TWR,
		"speed" = traveling ? round(speed, 0.01) : 0,
		"top_speed" = round(top_speed(traveling ? thrust : thrust_now()), 0.01),
		"rated_speed" = round(rated_speed, 0.01),
		"engines" = rows,
	)

/datum/shuttle/proc/floor_tiles()
	if(isnull(floor_tile_count))
		recount_floor_tiles()
	return floor_tile_count

/datum/shuttle/proc/recount_floor_tiles()
	floor_tile_count = 0
	for(var/area/A in linked_areas)
		for(var/turf/simulated/floor/F in A)
			floor_tile_count++
	overmap_ship?.update_speed()

/// The shuttles this one carries along wherever it goes: those docked at ports aboard it, and the ones they carry
/datum/shuttle/proc/carried_shuttles(list/seen = null)
	. = list()
	if(!seen)
		seen = list(src)
	for(var/obj/docking_port/destination/D in docking_ports_aboard)
		var/datum/shuttle/S = carried_shuttle_at(D)
		if(!S || (S in seen) || !will_carry_along(S))
			continue
		seen += S
		. += S
		. += S.carried_shuttles(seen)

/// The ships this one is docked with: alongside (dynamic docking), at a port aboard it, or the one it sits aboard
/datum/shuttle/proc/docked_ships()
	. = list()
	var/datum/shuttle_dock_request/R = active_dock
	if(R?.state == SDR_STATE_DOCKED && R.target)
		. |= R.target
	for(var/datum/shuttle_dock_request/V in visiting_requests)
		if(V.state == SDR_STATE_DOCKED && V.initiator)
			. |= V.initiator
	for(var/obj/docking_port/destination/D in docking_ports_aboard)
		var/datum/shuttle/S = carried_shuttle_at(D)
		if(S)
			. |= S
	if(current_port)
		for(var/datum/shuttle/S in shuttles)
			if(S != src && (current_port in S.docking_ports_aboard))
				. |= S
				break

/// What gives this shuttle's ion banks shore power, as the panel names it, or null: a berth that has it, or another ship it's docked with
/datum/shuttle/proc/shore_power_source()
	if(current_port?.shore_power)
		return capitalize(current_port.areaname)
	var/list/docked = docked_ships()
	if(docked.len)
		var/datum/shuttle/S = docked[1]
		return S.name
	return null

/// Seconds of overmap flight a course to (px, py) takes from here, which is what burns fuel. Local hops burn none.
/// Null if the ship can't move.
/datum/overmap_object/ship/proc/flight_seconds(px, py, list/waypoints = null)
	var/time = state == OVERMAP_SHIP_TRAVELING ? course_time(px, py, waypoints) : travel_time_to(px, py, waypoints)
	return isnull(time) ? null : time / 10

/**
 * The admin button in a shuttle console's Admin Controls. Puts its ship on engines, with a gas injector and an ion
 * capacitor bank set down aboard near the console, each with its nozzle, fuelled and charged, so the engines can be
 * tried on a map that has none.
 */
/obj/machinery/computer/shuttle_control/proc/admin_use_engines(mob/user)
	var/datum/overmap_object/ship/O = get_overmap_ship()
	if(!O)
		to_chat(user, "<span class='warning'>\The [shuttle.name] isn't on the star map.</span>")
		return
	var/turf/near = get_turf(src)
	var/list/gas_row = ship_engine_free_row(shuttle, 3, near)
	var/list/ion_row = gas_row && ship_engine_free_row(shuttle, 2, near, gas_row["turfs"])
	if(!ion_row)
		to_chat(user, "<span class='warning'>There's no clear floor aboard \the [shuttle.name] to put the engines on.</span>")
		return

	// Gas: a canister of fuel on a connector, feeding the injector behind its nozzle
	var/dir = gas_row["dir"]
	var/list/T = gas_row["turfs"]
	var/obj/machinery/atmospherics/unary/portables_connector/port = new(T[1])
	port.dir = dir
	port.update_dir()
	var/obj/machinery/atmospherics/unary/engine_injector/injector = new(T[2])
	injector.dir = dir
	injector.update_dir()
	var/obj/structure/shuttle/engine/propulsion/nozzle = new /obj/structure/shuttle/engine/propulsion/gas_injector(T[3])
	nozzle.dir = dir
	port.initialize()
	injector.initialize()
	port.build_network()
	injector.build_network()
	var/obj/machinery/portable_atmospherics/canister/fuel = new(T[1])
	var/moles = 4500 * fuel.air_contents.volume / (R_IDEAL_GAS_EQUATION * T20C)
	fuel.air_contents.adjust_multi(GAS_PLASMA, moles / (1 + PLASMA_MINIMUM_OXYGEN_NEEDED), GAS_OXYGEN, moles * PLASMA_MINIMUM_OXYGEN_NEEDED / (1 + PLASMA_MINIMUM_OXYGEN_NEEDED))
	fuel.connect(port)
	injector.network?.reconcile_air() // The fuel reaches the injector now rather than on the next atmos tick
	fuel.update_icon()
	injector.update_icon()

	// Ion: a bank, charged, behind its nozzle
	dir = ion_row["dir"]
	T = ion_row["turfs"]
	var/obj/machinery/power/ion_bank/bank = new(T[1])
	bank.dir = dir
	bank.charge = bank.capacity
	bank.update_icon()
	nozzle = new /obj/structure/shuttle/engine/propulsion/ion(T[2])
	nozzle.dir = dir

	O.use_engines()
	log_admin("[key_name(user)] put [shuttle.name] ([shuttle.type]) on engines and spawned a gas injector and an ion capacitor bank aboard.")
	message_admins("[key_name_admin(user)] put [shuttle.name] on engines and spawned a gas injector and an ion capacitor bank aboard ([formatJumpTo(near)]).")
	to_chat(user, "<span class='notice'>\The [shuttle.name] now flies on its engines. A gas injector and an ion capacitor bank are aboard, fuelled and charged.</span>")

/// A row of `length` clear floor tiles aboard S, as close to near as there is, and none of them in avoid:
/// list("dir" = the way the row runs, "turfs" = its tiles in order). Null if there's none.
/proc/ship_engine_free_row(datum/shuttle/S, length, turf/near, list/avoid = null)
	var/list/best = null
	var/best_dist = INFINITY
	for(var/area/A in S.linked_areas)
		for(var/turf/start in A)
			var/dist = get_dist(start, near)
			if(dist >= best_dist || !ship_engine_tile_clear(start, S, avoid))
				continue
			for(var/dir in cardinal)
				var/list/row = list(start)
				var/turf/T = start
				for(var/i = 2 to length)
					T = get_step(T, dir)
					if(!ship_engine_tile_clear(T, S, avoid))
						row = null
						break
					row += T
				if(row)
					best = list("dir" = dir, "turfs" = row)
					best_dist = dist
					break
	return best

/proc/ship_engine_tile_clear(turf/T, datum/shuttle/S, list/avoid)
	if(!istype(T, /turf/simulated/floor) || (avoid && (T in avoid)) || !S.has_area(get_area(T)))
		return FALSE
	for(var/atom/movable/AM in T)
		if(AM.density || istype(AM, /obj/machinery))
			return FALSE
	return TRUE
