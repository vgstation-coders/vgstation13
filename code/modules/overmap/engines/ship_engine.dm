// Engines that move engine-driven ships across the overmap. See code/modules/overmap/_docs.dm, "Engines".

/// Every engine machine's engine. A ship counts the ones in its areas; see /datum/overmap_object/ship/proc/engines().
var/list/datum/ship_engine/ship_engines = list()

/**
 * # Ship engine
 *
 * One engine as its ship sees it: the thrust it gives and the fuel that costs. Each engine machine (the gas injector,
 * the ion capacitor bank) holds one. A ship flagged for free engines holds one for each pre-heater mapped aboard.
 */
/datum/ship_engine
	var/name = "engine"
	var/kind = SHIP_ENGINE_FREE
	/// The machine this is the engine of. Null for a free engine.
	var/obj/machinery/holder
	/// Switched off at its machine
	var/on = TRUE
	/// Share of its top output it's allowed to give, 0 to 1. Set at its machine.
	var/thrust_limit = 1
	/// Thrust and fuel per second on the last overmap tick in flight, for the panels
	var/last_thrust = 0
	var/last_burn = 0

/datum/ship_engine/New(obj/machinery/M)
	..()
	holder = M
	if(M)
		name = M.name
		ship_engines += src

/datum/ship_engine/Destroy()
	ship_engines -= src
	holder = null
	..()

/// Thrust at full output with plenty of fuel, from its parts. A ship's stock baseline adds these up when it opts in,
/// whatever state the engine is in, so one that starts damaged doesn't lower it.
/datum/ship_engine/proc/rated_thrust()
	return 0

/// SHIP_ENGINE_OK, or why it can't fire
/datum/ship_engine/proc/status()
	return SHIP_ENGINE_OK

/// What a machine needs for its engine to fire: intact, bolted down, switched on and facing an intact nozzle
/datum/ship_engine/proc/machine_status()
	if(!holder || QDELETED(holder) || (holder.stat & BROKEN))
		return SHIP_ENGINE_BROKEN
	if(!holder.anchored)
		return SHIP_ENGINE_UNSECURED
	if(!on)
		return SHIP_ENGINE_OFF
	if(!ship_engine_nozzle(holder))
		return SHIP_ENGINE_NO_NOZZLE
	return SHIP_ENGINE_OK

/datum/ship_engine/proc/status_text()
	switch(status())
		if(SHIP_ENGINE_OK)
			return "Ready"
		if(SHIP_ENGINE_OFF)
			return "Off"
		if(SHIP_ENGINE_UNSECURED)
			return "Unsecured"
		if(SHIP_ENGINE_NO_NOZZLE)
			return "No nozzle"
		if(SHIP_ENGINE_NO_FUEL)
			return kind == SHIP_ENGINE_ION ? "Drained" : "No fuel"
		if(SHIP_ENGINE_BROKEN)
			return "Broken"
		if(SHIP_ENGINE_CUTOFF)
			return "Over-pressure cutoff"
	return "Unknown"

/// Thrust it would give right now, at its limit, without using any fuel
/datum/ship_engine/proc/thrust_now()
	return status() == SHIP_ENGINE_OK ? rated_thrust() * thrust_limit : 0

/// Fires for `seconds` of flight: uses the fuel and returns the thrust it gave
/datum/ship_engine/proc/burn(seconds)
	last_thrust = thrust_now()
	last_burn = 0
	return last_thrust

/// What it draws fuel from. Engines with the same source share their fuel. Null if it needs none.
/datum/ship_engine/proc/fuel_source()
	return null

/// Fuel its source holds, in fuel_unit()
/datum/ship_engine/proc/fuel_left()
	return 0

/// Most fuel its source holds, in fuel_unit(). Zero if there's no fixed maximum.
/datum/ship_engine/proc/fuel_capacity()
	return 0

/// Fuel it would use per second firing now at its limit, in fuel_unit()
/datum/ship_engine/proc/burn_rate()
	return 0

/datum/ship_engine/proc/fuel_unit()
	return ""

/// amount of fuel, rounded for a panel
/datum/ship_engine/proc/fuel_text(amount)
	return "[round(amount, 0.1)] [fuel_unit()]"

/// This engine's line in the bridge panel's Engines list
/datum/ship_engine/proc/ui_payload()
	var/status = status()
	var/capacity = fuel_capacity()
	return list(
		"name" = capitalize(name),
		"kind" = kind,
		"ok" = status == SHIP_ENGINE_OK,
		"status" = status_text(),
		"thrust" = round(thrust_now()),
		"rated" = round(rated_thrust()),
		"fuel" = fuel_source() ? fuel_text(fuel_left()) : null,
		"fuel_ratio" = capacity > 0 ? clamp(fuel_left() / capacity, 0, 1) : null,
	)

/// What both engine machines' windows show (ShuttleEngine.tsx). Each machine adds its own numbers.
/proc/ship_engine_ui_data(obj/machinery/M, datum/ship_engine/E, mob/user)
	var/area/A = get_area(M)
	var/datum/shuttle/S = A?.get_shuttle()
	return list(
		"kind" = E.kind,
		"on" = E.on,
		"ok" = E.status() == SHIP_ENGINE_OK,
		"status" = E.status_text(),
		"limit" = round(E.thrust_limit * 100),
		"thrust" = round(E.thrust_now(), 0.1),
		"rated" = round(E.rated_thrust(), 0.1),
		"nozzle" = !!ship_engine_nozzle(M),
		"locked" = !M.emagged && !M.allowed(user),
		"emagged" = !!M.emagged,
		"ship" = S?.name,
		"engine_driven" = !!S?.overmap_ship?.engine_driven,
	)

/// The settings both engine machines share. Changing them needs engineering access, which an emag bypasses.
/proc/ship_engine_ui_act(obj/machinery/M, datum/ship_engine/E, action, list/params, mob/user)
	if(action != "toggle" && action != "set_limit")
		return FALSE
	if(!M.emagged && !M.allowed(user))
		to_chat(user, "<span class='warning'>Access denied.</span>")
		return TRUE
	switch(action)
		if("toggle")
			E.on = !E.on
			if(E.on && !(M.stat & BROKEN) && !M.panel_open)
				flick("[initial(M.icon_state)]_warmup", M)
			M.update_icon()
			log_game("[key_name(user)] turned [E.on ? "on" : "off"] [M] at [M.x],[M.y],[M.z]")
		if("set_limit")
			var/limit = text2num(params["limit"])
			if(isnull(limit))
				return TRUE
			E.thrust_limit = clamp(round(limit), 0, 100) / 100
			M.update_icon()
	return TRUE

/// A free engine: one of the propulsion and pre-heater pairs every mapped shuttle has. They only count on ships flagged
/// for them (the Cargo Freighter), never run dry and keep working whatever happens to them.
/datum/ship_engine/free
	name = "propulsion"
	kind = SHIP_ENGINE_FREE

/datum/ship_engine/free/rated_thrust()
	return FREE_ENGINE_THRUST

/// The intact propulsion nozzle M fires through: on the next tile in M's direction, facing the same way, as the DIY
/// pre-igniter pairs with its engine. Null if there's none, so an engine whose nozzle is blown off goes down with it.
/proc/ship_engine_nozzle(obj/machinery/M)
	var/turf/T = get_step(M, M.dir)
	if(!T)
		return null
	for(var/obj/structure/shuttle/engine/propulsion/P in T)
		if(P.dir == M.dir && P.anchored && !P.destroyed)
			return P
	return null

/// Whether this nozzle has a working engine behind it, for ships that run on engines. Exhaust only comes out of those.
/obj/structure/shuttle/engine/propulsion/proc/has_working_engine()
	var/turf/T = get_step(src, turn(dir, 180))
	if(!T)
		return FALSE
	for(var/datum/ship_engine/E in ship_engines)
		if(E.holder?.loc == T && E.holder.dir == dir && E.status() == SHIP_ENGINE_OK)
			return TRUE
	return FALSE

/// Whether this nozzle fires its exhaust when its shuttle flies; see /datum/shuttle/proc/firing_nozzles()
/obj/structure/shuttle/engine/propulsion/proc/fires_exhaust()
	var/area/A = get_area(src)
	var/datum/shuttle/S = A?.get_shuttle()
	var/datum/overmap_object/ship/O = S?.overmap_ship
	if(!O?.engine_driven || O.free_engines)
		return TRUE
	return has_working_engine()

/// The nozzles that fire their exhaust when this shuttle flies. On ships that run on engines, only the ones with a
/// working engine behind them, unless the ship counts free engines, which never stop.
/datum/shuttle/proc/firing_nozzles()
	. = list()
	var/datum/overmap_object/ship/O = overmap_ship
	var/all = !O?.engine_driven || O.free_engines
	for(var/obj/structure/shuttle/engine/propulsion/P in shuttle_contents())
		if(all || P.has_working_engine())
			. += P
