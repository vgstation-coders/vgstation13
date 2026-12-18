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
	/// What the bridge panel calls it, before its number
	var/short_name = "Propulsion"
	var/kind = SHIP_ENGINE_FREE
	/// The machine this is the engine of. Null for a free engine.
	var/obj/machinery/holder
	/// Switched off at its machine
	var/on = TRUE
	/// Share of its top output it's allowed to give, 0 to 1. Set at its machine.
	var/thrust_limit = 1
	/// Share of that the helm asked for on its last burn: the master throttle times the throttle for its kind
	var/helm_share = 1
	/// Thrust and fuel per second on the last overmap tick in flight, for the panels
	var/last_thrust = 0
	var/last_burn = 0
	/// Its machine shows lit until this world.time: kept up while it burns in flight, and set when its nozzle fires
	var/lit_until = 0
	/// When its nozzle next fires its exhaust in flight
	var/next_exhaust = 0
	/// The exhaust its nozzle fires, or null for the nozzle's own
	var/exhaust_type = null
	/// Brightness of its machine's panel, 0 (dark) to 255. It eases toward panel_target() as it warms up and cools down.
	var/panel_alpha = 0
	/// Whether panel_alpha is easing toward its target now
	var/easing_panel = FALSE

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

/// What a machine needs for its engine to fire: intact, bolted down, switched on and facing an intact nozzle that points its way
/datum/ship_engine/proc/machine_status()
	if(!holder || QDELETED(holder) || (holder.stat & BROKEN))
		return SHIP_ENGINE_BROKEN
	if(!holder.anchored)
		return SHIP_ENGINE_UNSECURED
	if(!on)
		return SHIP_ENGINE_OFF
	if(!ship_engine_nozzle(holder))
		return ship_engine_misaligned_nozzle(holder) ? SHIP_ENGINE_NOZZLE_MISALIGNED : SHIP_ENGINE_NO_NOZZLE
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
		if(SHIP_ENGINE_NOZZLE_MISALIGNED)
			return "Nozzle faces wrong way"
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

/// Fires for `seconds` of flight at `share` of what it gives now (the helm's throttle): uses the fuel and returns the
/// thrust it gave
/datum/ship_engine/proc/burn(seconds, share = 1)
	helm_share = share
	last_thrust = thrust_now() * share
	last_burn = 0
	return last_thrust

/// Whether it's firing now, so its machine shows lit: only while it burns in flight or its nozzle fires
/datum/ship_engine/proc/firing()
	return world.time < lit_until && status() == SHIP_ENGINE_OK

/// It fired: its machine shows lit for `time`. Its panel warms up if it wasn't lit already.
/datum/ship_engine/proc/fired(time = SHIP_ENGINE_LIT_TIME)
	if(!holder || status() != SHIP_ENGINE_OK)
		return
	lit_until = max(lit_until, world.time + time)
	update_panel()

/// How bright its panel burns, 1 to 4, from the share of its top output it gives now. 0 when it isn't firing.
/datum/ship_engine/proc/burn_level()
	if(!firing())
		return 0
	var/rated = rated_thrust()
	var/share = rated > 0 ? thrust_now() * helm_share / rated : 0
	if(share <= 0)
		return 0
	return clamp(Ceiling(round(4 * share, 0.01)), 1, 4) // Rounded first, so a hair over a quarter doesn't jump a level

/// The panel brightness it eases toward: a quarter of full for each burn level
/datum/ship_engine/proc/panel_target()
	return round(255 * burn_level() / 4)

/// Starts its panel easing toward its target. Its machine calls this as it processes, to catch it going out.
/datum/ship_engine/proc/update_panel()
	if(!holder || easing_panel)
		return
	if((holder.stat & BROKEN) || holder.panel_open) // Its machine draws no panel then: it's dark when it comes back
		panel_alpha = 0
		return
	if(panel_target() == panel_alpha)
		return
	easing_panel = TRUE
	spawn()
		ease_panel()

/// Steps its panel toward its target each tick: up over SHIP_ENGINE_WARMUP_TIME, down over SHIP_ENGINE_COOLDOWN_TIME.
/// While it stays lit, it checks back until it goes out.
/datum/ship_engine/proc/ease_panel()
	while(holder && !QDELETED(holder))
		if((holder.stat & BROKEN) || holder.panel_open)
			panel_alpha = 0
			break
		var/target = panel_target()
		if(target == panel_alpha)
			if(!firing())
				break
			sleep(clamp(lit_until - world.time, 1, 1 SECONDS))
			continue
		if(target > panel_alpha)
			panel_alpha = min(target, panel_alpha + 255 / SHIP_ENGINE_WARMUP_TIME)
		else
			panel_alpha = max(target, panel_alpha - 255 / SHIP_ENGINE_COOLDOWN_TIME)
		holder.update_icon()
		sleep(1)
	easing_panel = FALSE

/// Its machine's panel overlay at its present brightness, or null while it's dark
/datum/ship_engine/proc/panel_overlay(state)
	if(round(panel_alpha) <= 0)
		return null
	var/image/I = image(holder.icon, icon_state = state, dir = holder.dir)
	I.alpha = round(panel_alpha)
	return I

/// In flight, its nozzle fires its exhaust every SHIP_ENGINE_FLIGHT_EXHAUST_DELAY
/datum/ship_engine/proc/flight_exhaust()
	if(world.time < next_exhaust || !holder)
		return
	var/obj/structure/shuttle/engine/propulsion/P = ship_engine_nozzle(holder)
	if(!P || P.fires_in_hyperspace())
		return
	next_exhaust = world.time + SHIP_ENGINE_FLIGHT_EXHAUST_DELAY
	spawn()
		P.shoot_exhaust(backward = 3)

/// What it draws fuel from. Engines with the same source share their fuel. Null if it needs none.
/datum/ship_engine/proc/fuel_source()
	return null

/// Fuel its source holds, in fuel_unit()
/datum/ship_engine/proc/fuel_left()
	return 0

/// Most fuel its source holds, in fuel_unit(). Zero if there's no fixed maximum.
/datum/ship_engine/proc/fuel_capacity()
	return 0

/// Fuel it would use per second firing now at its limit, in fuel_unit(), at `share` of that (the helm's throttle)
/datum/ship_engine/proc/burn_rate(share = 1)
	return 0

/datum/ship_engine/proc/fuel_unit()
	return ""

/// amount of fuel, rounded for a panel
/datum/ship_engine/proc/fuel_text(amount)
	return "[round(amount, 0.1)] [fuel_unit()]"

/// This engine's line in the bridge panel's Engines list: what it's doing, or why it can't fire, and its health
/datum/ship_engine/proc/ui_payload()
	return list(
		"name" = capitalize(name),
		"kind" = kind,
		"ok" = status() == SHIP_ENGINE_OK,
		"status" = firing() ? "Firing" : status_text(),
		"health" = health(),
	)

/// Its machine's health, 0 to 100: whole unless it's broken. Null for a free engine, which can't be damaged.
/datum/ship_engine/proc/health()
	if(!holder)
		return null
	return (QDELETED(holder) || (holder.stat & BROKEN)) ? 0 : 100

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
		"nozzle_misaligned" = !!ship_engine_misaligned_nozzle(M),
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

/// An intact propulsion nozzle on the next tile in M's direction that points another way, so M can't fire through it.
/// Null if there's none. M's window and examine text say so.
/proc/ship_engine_misaligned_nozzle(obj/machinery/M)
	var/turf/T = get_step(M, M.dir)
	if(!T)
		return null
	for(var/obj/structure/shuttle/engine/propulsion/P in T)
		if(P.dir != M.dir && !P.destroyed)
			return P
	return null

/**
 * Whether engine machine M can be bolted down where it stands, telling user why not. It has to face a propulsion nozzle
 * on the next tile that points the same way, with SHIP_ENGINE_EXHAUST_CLEARANCE tiles of open space or open ground
 * behind the nozzle and nothing on its tile sealing it off from them. A window pane between the engine and its nozzle is
 * fine: it keeps the engine room's air in. Only checked when the engine is bolted down, never when it fires.
 */
/proc/ship_engine_can_install(obj/machinery/M, mob/user)
	var/turf/T = get_step(M, M.dir)
	var/obj/structure/shuttle/engine/propulsion/nozzle
	if(T)
		for(var/obj/structure/shuttle/engine/propulsion/P in T)
			nozzle = P
			if(P.dir == M.dir)
				break
	if(!nozzle)
		to_chat(user, "<span class='warning'>\The [M] has to face a propulsion nozzle on the next tile.</span>")
		return FALSE
	if(nozzle.dir != M.dir)
		to_chat(user, "<span class='warning'>\The [nozzle] faces the wrong way. It has to point the same way as \the [M].</span>")
		return FALSE
	for(var/obj/O in T)
		if((O.flow_flags & ON_BORDER) && O.density && O.dir == M.dir)
			to_chat(user, "<span class='warning'>\The [O] seals \the [nozzle] off from the outside.</span>")
			return FALSE
	for(var/i in 1 to SHIP_ENGINE_EXHAUST_CLEARANCE)
		T = get_step(T, M.dir)
		if(!ship_engine_exhaust_clear(T))
			to_chat(user, "<span class='warning'>\The [nozzle] needs [SHIP_ENGINE_EXHAUST_CLEARANCE] tiles of open space or open ground behind it.</span>")
			return FALSE
	return TRUE

/// Whether an engine's exhaust can blow over T: space, or a planet's open ground, caves included. A ship's hull and
/// buildings have areas of their own, so their floors don't count. Rock has to be mined out first.
/proc/ship_engine_exhaust_clear(turf/T)
	if(istype(T, /turf/space))
		return TRUE
	if(!T || T.density)
		return FALSE
	return isopensurface(T.loc) || istype(T.loc, /area/planet/cave)

/// A newly built engine machine starts loose, whether its frame was bolted down or not, so it can be turned to face its
/// nozzle before it's bolted down. Its board's finish_building() calls this.
/proc/ship_engine_built(obj/machinery/M, mob/user)
	M.anchored = FALSE
	M.state = 0
	M.power_change()
	M.update_icon()
	to_chat(user, "<span class='notice'>Turn \the [M] to face its nozzle, then wrench it down.</span>")

/// What both engine machines' examine text adds
/proc/ship_engine_examine(obj/machinery/M, mob/user)
	if(ship_engine_misaligned_nozzle(M))
		to_chat(user, "<span class='warning'>Its nozzle faces the wrong way.</span>")

/// The engine behind this nozzle, facing its way, working or not. Null if there's none.
/obj/structure/shuttle/engine/propulsion/proc/engine_behind()
	RETURN_TYPE(/datum/ship_engine)
	var/turf/T = get_step(src, turn(dir, 180))
	if(!T)
		return null
	for(var/datum/ship_engine/E in ship_engines)
		if(E.holder?.loc == T && E.holder.dir == dir)
			return E
	return null

/// Whether this nozzle has a working engine behind it, for ships that run on engines. Exhaust only comes out of those.
/obj/structure/shuttle/engine/propulsion/proc/has_working_engine()
	var/datum/ship_engine/E = engine_behind()
	return E?.status() == SHIP_ENGINE_OK

/// The exhaust it fires: its engine's if that has its own (a gas injector's burns red), otherwise its own
/obj/structure/shuttle/engine/propulsion/proc/current_exhaust_type()
	var/datum/ship_engine/E = engine_behind()
	return E?.exhaust_type || exhaust_type

/// Whether it already fires exhaust by itself in hyperspace (the Odyssey's), so its engine doesn't add more
/obj/structure/shuttle/engine/propulsion/proc/fires_in_hyperspace()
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

/// Gauge masks by direction: the strips an engine machine's gauges light, cut from its icon once
var/list/ship_engine_gauge_masks = list()

/// An engine machine's gauge overlay (a fuel line, its capacitor cells) lit for `filled` of its SHIP_ENGINE_GAUGE_LENGTH
/// pixels, from the back of the machine forward. `colour` tints a grey gauge sprite; see ship_engine_tint().
/proc/ship_engine_gauge(obj/machinery/M, state, filled = SHIP_ENGINE_GAUGE_LENGTH, colour = null)
	if(filled <= 0)
		return null
	var/image/I = image(M.icon, icon_state = state, dir = M.dir)
	if(colour)
		I.color = ship_engine_tint(colour)
	var/unlit = SHIP_ENGINE_GAUGE_LENGTH - min(filled, SHIP_ENGINE_GAUGE_LENGTH)
	if(unlit)
		var/icon/mask = ship_engine_gauge_masks["[M.dir]"]
		if(!mask)
			mask = icon(M.icon, "engine_gauge_mask", M.dir)
			ship_engine_gauge_masks["[M.dir]"] = mask
		// Slid toward the back by the unlit length, the mask leaves the strips' front ends dark: they fill from the back
		var/dx = (M.dir & EAST) ? 1 : ((M.dir & WEST) ? -1 : 0)
		var/dy = (M.dir & NORTH) ? 1 : ((M.dir & SOUTH) ? -1 : 0)
		I.filters += filter(type = "alpha", icon = mask, x = -dx * unlit, y = -dy * unlit)
	return I

/// A colour matrix that turns an engine's grey gauge sprites into `colour`: mid grey becomes it, white a lighter shade of it
/proc/ship_engine_tint(colour)
	var/list/rgb = rgb2num(colour)
	// Rows for red, green, blue and alpha in, then the constant. The sprites are grey, so red in alone can carry them.
	var/list/matrix = list(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0)
	for(var/i in 1 to 3)
		var/c = rgb[i] / 255
		matrix[i] = 1 - c
		matrix[16 + i] = c - (1 - c) / 2
	return matrix
