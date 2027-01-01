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
	/// Ships berthed here charge their ion banks fast, as if aboard another ship (the Reef's berths)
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
	shuttle.ensure_parking_port()
	update_speed()
	return TRUE

/// This shuttle's parking spot in deep space, made if it has none, and charted if the shuttle is on an overmap
/datum/shuttle/proc/ensure_parking_port()
	RETURN_TYPE(/obj/docking_port/destination)
	if(overmap_ship?.parking_port)
		return overmap_ship.parking_port
	var/obj/docking_port/destination/D = parking_port
	if(!D)
		for(var/obj/docking_port/destination/P in docking_ports)
			var/datum/virtual_z/vz = P.get_virtual_z()
			if(vz?.level_type == VZ_PARKING && vz.linked_shuttle == src)
				D = P
				break
	if(!D)
		D = generate_parking_area(src)
		if(!D)
			return null
		parking_port = D
	if(!(D in docking_ports))
		add_dock(D)
	overmap_ship?.set_parking_port(D)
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

/// Follows the engines and the throttle set at the helm when not in flight, so course times match what the ship would
/// fly at now. In flight, fly_by_hand() sets speed.
/datum/overmap_object/ship/proc/update_speed()
	if(engine_driven && state != OVERMAP_SHIP_TRAVELING)
		speed = throttle_goal * helm_top_speed()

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

/// Fires every engine for `seconds` of flight at `share` (the master throttle) times the helm's throttle for its kind,
/// and returns the thrust they gave. The ones that gave any show lit and fire their exhaust every so often.
/datum/overmap_object/ship/proc/burn_engines(seconds, share = 1)
	. = 0
	for(var/datum/ship_engine/E in engines())
		var/thrust = E.burn(seconds, share * kind_throttle(E.kind))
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

/// Every engine stopped in flight: the ship stops like a brake, so it drops out of hyperspace where it is, or arrives if
/// it's in range of its target. Everyone aboard is jolted as by a brake.
/datum/overmap_object/ship/proc/engines_failed()
	last_thrust = 0
	log_game("[shuttle.name] ([shuttle.type]) lost thrust in flight at [round(x, 0.1)],[round(y, 0.1)].")
	stop_flight(-last_speed, "All engines have stopped.")

/**
 * Why its engines can't fly it to D, or null if they can: ships not on engines always can, the others need thrust, and
 * enough of it for their weight to land on a planet or lift off from one. The throttle needn't be set yet: a departure
 * with none holds once its engines are warm (see hold_departure()).
 */
/datum/overmap_object/ship/proc/engines_refusal(obj/docking_port/D = null)
	if(!engine_driven)
		return null
	if(thrust_now() <= 0)
		return "No engine is giving thrust. The [name] can't fly until one is working."
	if(can_land_or_lift_off())
		return null
	var/twr = round(thrust_to_weight(), 0.01)
	if(shuttle?.current_port?.on_planet() && shuttle.current_port != shuttle.transit_port)
		return "Thrust-to-weight ratio is [twr]. The [name] needs [SHIP_PLANET_MIN_TWR] to lift off."
	if(D?.on_planet())
		return "Thrust-to-weight ratio is [twr]. The [name] needs [SHIP_PLANET_MIN_TWR] to land."
	return null

/// Whether its engines can fly it to D (see engines_refusal()). Tells the user or console if not.
/datum/overmap_object/ship/proc/engines_allow_travel(obj/machinery/computer/shuttle_control/broadcast, mob/user, obj/docking_port/D = null)
	var/msg = engines_refusal(D)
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
 * What a trip of `seconds` at today's output and the throttle set at the helm burns, against what's aboard, for the
 * course plot. One entry per kind of fuel: list("kind", "need", "have", "short"), amounts as text. Short if any engine
 * would run dry. Null for ships not on engines.
 */
/datum/overmap_object/ship/proc/fuel_estimate(seconds)
	if(!engine_driven)
		return null
	var/master = state == OVERMAP_SHIP_TRAVELING ? throttle : throttle_goal
	var/list/need = list() // fuel source = amount the trip burns from it
	var/list/drawn_by = list() // fuel source = an engine drawing on it
	for(var/datum/ship_engine/E in engines())
		var/source = E.fuel_source()
		if(!source)
			continue
		need[source] += E.burn_rate(master * kind_throttle(E.kind)) * max(seconds, 0)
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

/**
 * The left of the bridge panel for ships on engines: thrust and thrust-to-weight, each engine's state and health, and
 * the charge of the ion banks and SMES aboard. Engines are numbered by kind. Null for ships not on engines. The console
 * adds its fuel tanks; see code/modules/overmap/engines/helm_gauges.dm.
 */
/datum/overmap_object/ship/proc/engines_payload()
	if(!engine_driven)
		return null
	var/list/rows = list()
	var/list/ion_banks = list()
	var/list/counts = list()
	var/free_count = 0
	for(var/datum/ship_engine/E in engines())
		if(!E.holder)
			free_count++
			continue
		counts[E.kind] += 1
		var/list/row = E.ui_payload()
		row["name"] = "[E.short_name] [counts[E.kind]]"
		rows += list(row)
		if(istype(E, /datum/ship_engine/ion))
			var/datum/ship_engine/ion/I = E
			var/capacity = I.fuel_capacity()
			ion_banks += list(list(
				"name" = row["name"],
				"charge" = capacity > 0 ? round(clamp(I.fuel_left() / capacity, 0, 1) * 100) : 0,
				"trend" = I.charge_trend(),
			))
	if(free_count)
		rows += list(list(
			"name" = "Propulsion ([free_count])",
			"kind" = SHIP_ENGINE_FREE,
			"ok" = TRUE,
			"status" = "Ready",
			"health" = null,
		))
	return list(
		"thrust" = round(state == OVERMAP_SHIP_TRAVELING ? last_thrust : thrust_now()),
		"mass" = mass(),
		// The landing check uses the engines at their own limits, whatever the helm's throttle
		"twr" = round(thrust_to_weight(), 0.01),
		"min_twr" = SHIP_PLANET_MIN_TWR,
		"engines" = rows,
		"ion_banks" = ion_banks,
		"smes" = smes_payload(),
	)

/// The SMES units in its areas, for the bridge panel: each one's charge and which way it's going (1 up, -1 down, 0 neither)
/datum/overmap_object/ship/proc/smes_payload()
	. = list()
	if(!shuttle)
		return
	for(var/obj/machinery/power/battery/smes/S in smes_list)
		if(S.infinite_power || S.capacity <= 0 || !shuttle.has_area(get_area(S)))
			continue
		var/net = (S.stat & BROKEN) ? 0 : S.chargereceived - S.loaddemand
		var/trend = 0
		if(net > 1 && S.charge < S.capacity)
			trend = 1
		else if(net < -1)
			trend = -1
		. += list(list(
			"name" = "SMES [length(.) + 1]",
			"charge" = round(clamp(S.charge / S.capacity, 0, 1) * 100),
			"trend" = trend,
		))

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

/// The shuttles that come along on this one's flight: those docked to it, and the ones docked to them
/datum/shuttle/proc/carried_shuttles(list/seen = null)
	. = list()
	if(!seen)
		seen = list(src)
	for(var/datum/shuttle/S in docked_shuttles())
		if((S in seen) || !will_carry_along(S))
			continue
		seen += S
		. += S
		. += S.carried_shuttles(seen)

/// The ship this one sits aboard, docked at one of its ports, or null
/datum/shuttle/proc/carrier()
	RETURN_TYPE(/datum/shuttle)
	if(!current_port)
		return null
	for(var/datum/shuttle/S in shuttles)
		if(S != src && (current_port in S.docking_ports_aboard))
			return S
	return null

/// The shuttle this one is docked to, at a port aboard it or alongside it, or null
/datum/shuttle/proc/docked_to()
	RETURN_TYPE(/datum/shuttle)
	if(active_dock?.state == SDR_STATE_DOCKED)
		return active_dock.target
	return carrier()

/// Whether this shuttle is in hyperspace, by itself or docked to a ship that is
/datum/shuttle/proc/in_hyperspace()
	var/list/seen = list()
	var/datum/shuttle/S = src
	while(S && !(S in seen))
		if(S.transit_port && S.current_port == S.transit_port)
			return TRUE
		seen += S
		S = S.docked_to()
	return FALSE

/**
 * What gives this shuttle's ion banks shore power, as the panel names it, or null: a berth that has it, or the ship it
 * sits aboard. Never in hyperspace, and never from the shuttles it carries: they have no power of their own to give,
 * and two ships that fed each other would never run dry.
 */
/datum/shuttle/proc/shore_power_source()
	if(in_hyperspace())
		return null
	if(current_port?.shore_power)
		return capitalize(current_port.areaname)
	return carrier()?.name

/// Seconds of overmap flight a course to (px, py) takes from here, which is what burns fuel. Local hops burn none.
/// Null if the ship can't move.
/datum/overmap_object/ship/proc/flight_seconds(px, py, list/waypoints = null)
	var/time = state == OVERMAP_SHIP_TRAVELING ? course_time(px, py, waypoints) : travel_time_to(px, py, waypoints)
	return isnull(time) ? null : time / 10
