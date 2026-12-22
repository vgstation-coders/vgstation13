/**
 * # Gas injector
 *
 * A ship engine that burns plasma and oxygen through the propulsion nozzle it faces. It goes where a shuttle's
 * pre-heater would, facing the same way: the nozzle is on the next tile ahead, and the pipe feeding it comes in from
 * behind. Thrust is best at one part plasma to two parts oxygen and grows with the inlet pressure up to its rated
 * pressure. Above its maximum pressure it cuts out, unless an emag has disabled the cutoff: then it burns on, takes
 * damage and finally ruptures. A plasma-rich mix wastes fuel and can backfire.
 */
/obj/machinery/atmospherics/unary/engine_injector
	name = "gas injector"
	desc = "Burns plasma and oxygen from the pipe behind it through the propulsion nozzle it faces. It runs best on one part plasma to two parts oxygen."
	icon = 'icons/obj/shuttle_engines.dmi'
	icon_state = "gas_injector"
	density = 1
	anchored = 1
	req_access = list(access_engine_minor)
	machine_flags = SCREWTOGGLE | CROWDESTROY | WRENCHMOVE | FIXED2WORK | EMAGGABLE
	verb_rotates = TRUE
	alt_click_rotates = TRUE
	default_colour = "#b75f00"
	ui_while_inoperable = TRUE // It burns without power, and its screen shows when it's broken

	var/datum/ship_engine/gas/engine
	/// Top thrust, from its micro lasers
	var/thrust_mult = 1
	/// Gas used for each unit of thrust, from its manipulators. Lower is better.
	var/fuel_mult = 1
	/// Goes down while it burns over its maximum pressure with the cutoff disabled. It ruptures at 0.
	var/integrity = 100
	/// What its sprite showed when last drawn, from look(), so process() only redraws when that changes
	var/shown_look
	/// Fills its fuel line with the ideal mix up to GAS_INJECTOR_FILL_PRESSURE once its pipes connect. For mapped injectors.
	var/start_fuelled = FALSE

/obj/machinery/atmospherics/unary/engine_injector/New()
	..()
	engine = new(src)
	component_parts = newlist(
		/obj/item/weapon/circuitboard/engine_injector,
		/obj/item/weapon/stock_parts/manipulator,
		/obj/item/weapon/stock_parts/manipulator,
		/obj/item/weapon/stock_parts/micro_laser,
		/obj/item/weapon/stock_parts/micro_laser,
		/obj/item/weapon/stock_parts/console_screen,
	)
	RefreshParts()
	update_icon()

/obj/machinery/atmospherics/unary/engine_injector/Destroy()
	QDEL_NULL(engine)
	..()

// The nozzle is in front, so the pipe comes in from behind
/obj/machinery/atmospherics/unary/engine_injector/update_dir()
	initialize_directions = turn(dir, 180)

/obj/machinery/atmospherics/unary/engine_injector/build_network()
	. = ..()
	if(start_fuelled)
		start_fuelled = FALSE
		fill_fuel_line(GAS_INJECTOR_FILL_PRESSURE)

/// Tops up its fuel line (its pipe network, or its own gas if nothing's connected) to `pressure` with the ideal mix
/obj/machinery/atmospherics/unary/engine_injector/proc/fill_fuel_line(pressure)
	var/list/datum/gas_mixture/mixes = network ? network.gases : list(air_contents)
	for(var/datum/gas_mixture/G in mixes)
		var/moles = (pressure - G.return_pressure()) * G.volume / (R_IDEAL_GAS_EQUATION * T20C)
		if(moles <= 0)
			continue
		var/datum/gas_mixture/fuel = new
		fuel.temperature = T20C
		fuel.adjust_multi(GAS_PLASMA, moles / (1 + PLASMA_MINIMUM_OXYGEN_NEEDED), GAS_OXYGEN, moles * PLASMA_MINIMUM_OXYGEN_NEEDED / (1 + PLASMA_MINIMUM_OXYGEN_NEEDED))
		G.merge(fuel)
	if(network)
		network.update = 1
	update_icon()

/obj/machinery/atmospherics/unary/engine_injector/RefreshParts()
	var/manipulators = 0
	var/lasers = 0
	for(var/obj/item/weapon/stock_parts/SP in component_parts)
		if(istype(SP, /obj/item/weapon/stock_parts/manipulator))
			manipulators += SP.rating - 1
		else if(istype(SP, /obj/item/weapon/stock_parts/micro_laser))
			lasers += SP.rating - 1
	thrust_mult = 1 + 0.15 * lasers // Up to +90% with two tier 4 lasers
	fuel_mult = 1 / (1 + 0.2 * manipulators) // Down to 45% of the gas for the same thrust with two tier 4 manipulators

/obj/machinery/atmospherics/unary/engine_injector/process()
	. = ..()
	engine?.update_panel()
	if(look() != shown_look)
		update_icon()

/obj/machinery/atmospherics/unary/engine_injector/proc/sprite_state()
	if(stat & BROKEN)
		return "gas_injector_broken"
	if(panel_open)
		return "gas_injector_open"
	return "gas_injector"

/// What its sprite shows, but for its panel (which redraws itself as it eases): its state and how full its fuel lines are
/obj/machinery/atmospherics/unary/engine_injector/proc/look()
	return "[sprite_state()];[fuel_gauge(GAS_PLASMA)];[fuel_gauge(GAS_OXYGEN)]"

/// How many pixels of the fuel line for `gas` are lit: all of them at its share of the ideal mix at the rated pressure
/obj/machinery/atmospherics/unary/engine_injector/proc/fuel_gauge(gas)
	if((stat & BROKEN) || panel_open || !air_contents)
		return 0
	var/pressure = air_contents.partial_pressure(gas)
	if(pressure <= 0)
		return 0
	var/ideal_share = gas == GAS_PLASMA ? 1 / (1 + PLASMA_MINIMUM_OXYGEN_NEEDED) : PLASMA_MINIMUM_OXYGEN_NEEDED / (1 + PLASMA_MINIMUM_OXYGEN_NEEDED)
	return clamp(round(SHIP_ENGINE_GAUGE_LENGTH * pressure / (GAS_INJECTOR_RATED_PRESSURE * ideal_share), 1), 1, SHIP_ENGINE_GAUGE_LENGTH)

/obj/machinery/atmospherics/unary/engine_injector/update_icon()
	icon_state = sprite_state()
	shown_look = look()
	overlays.Cut()
	if(icon_state == "gas_injector")
		for(var/gas in list(GAS_PLASMA, GAS_OXYGEN))
			var/filled = fuel_gauge(gas)
			if(!filled)
				continue
			var/datum/gas/G = XGM.gases[gas]
			overlays += ship_engine_gauge(src, "gas_injector_[gas]", filled, G.color)
			overlays += ship_engine_gauge(src, "gas_injector_[gas]_light", colour = G.color) // Its light on the display
		var/image/panel = engine?.panel_overlay("gas_injector_panel")
		if(panel)
			overlays += panel
	..()

// The overlays face the way it does
/obj/machinery/atmospherics/unary/engine_injector/change_dir(new_dir, changer)
	..()
	update_icon()

/obj/machinery/atmospherics/unary/engine_injector/canAffixHere(mob/user)
	. = ..()
	if(. && !anchored)
		. = ship_engine_can_install(src, user)

/obj/machinery/atmospherics/unary/engine_injector/wrenchAnchor(mob/user, obj/item/I)
	. = ..()
	if(!.)
		return
	if(anchored)
		update_dir()
		initialize()
		build_network()
		if(node1)
			node1.initialize()
			node1.build_network()
	else
		if(node1)
			node1.disconnect(src)
			node1 = null
		if(network)
			QDEL_NULL(network)
	update_icon()

/obj/machinery/atmospherics/unary/engine_injector/emag_act(mob/user)
	..()
	emagged = TRUE
	if(user)
		to_chat(user, "<span class='warning'>You short out \the [src]'s over-pressure cutoff and its access lock.</span>")
	update_icon()

/obj/machinery/atmospherics/unary/engine_injector/examine(mob/user)
	..()
	if(stat & BROKEN)
		to_chat(user, "<span class='warning'>It has ruptured.</span>")
	else if(integrity < initial(integrity))
		to_chat(user, "<span class='warning'>Its casing is bulging.</span>")
	ship_engine_examine(src, user)

/obj/machinery/atmospherics/unary/engine_injector/exposed()
	return TRUE

/// Share of full thrust the inlet pressure allows: it grows up to the rated pressure
/obj/machinery/atmospherics/unary/engine_injector/proc/pressure_factor()
	return clamp(air_contents.return_pressure() / GAS_INJECTOR_RATED_PRESSURE, 0, 1)

/obj/machinery/atmospherics/unary/engine_injector/proc/over_pressure()
	return air_contents.return_pressure() > GAS_INJECTOR_MAX_PRESSURE

/// Moles of gas per second it takes in firing at fraction of its top output
/obj/machinery/atmospherics/unary/engine_injector/proc/intake_rate(fraction)
	return GAS_INJECTOR_INTAKE * thrust_mult * fuel_mult * fraction * pressure_factor()

/// Fires for `seconds` at fraction of its top output: takes in its gas, burns it and returns the thrust it gave
/obj/machinery/atmospherics/unary/engine_injector/proc/burn(seconds, fraction)
	var/pressure = air_contents.return_pressure()
	var/demand = intake_rate(fraction) * seconds
	if(demand <= 0 || seconds <= 0)
		return 0
	var/datum/gas_mixture/taken = air_contents.remove(demand)
	if(network)
		network.update = 1
	if(!taken?.total_moles())
		return 0
	var/plasma = taken[GAS_PLASMA]
	var/oxygen = taken[GAS_OXYGEN]
	engine.last_burn = (plasma + oxygen) / seconds
	// Each mole of plasma burns with two of oxygen. Whatever's left over goes out the nozzle unburnt.
	var/reacted = min(plasma, oxygen / PLASMA_MINIMUM_OXYGEN_NEEDED) * (1 + PLASMA_MINIMUM_OXYGEN_NEEDED)
	var/thrust = reacted / seconds * GAS_INJECTOR_THRUST / (GAS_INJECTOR_INTAKE * fuel_mult)

	if(plasma + oxygen > 0)
		var/share = plasma / (plasma + oxygen)
		if(share > GAS_INJECTOR_BACKFIRE_SHARE && prob(min(100, (share - GAS_INJECTOR_BACKFIRE_SHARE) * 40 * seconds)))
			backfire(taken)
	if(pressure > GAS_INJECTOR_MAX_PRESSURE) // Only when the cutoff is disabled; see /datum/ship_engine/gas/status()
		integrity -= 5 * pressure / GAS_INJECTOR_MAX_PRESSURE * seconds
		if(integrity <= 0)
			rupture()
		else if(prob(20 * seconds))
			visible_message("<span class='warning'>\The [src] groans under the pressure!</span>")
	return thrust

/// Spits some of its unburnt fuel onto its tile, alight
/obj/machinery/atmospherics/unary/engine_injector/proc/backfire(datum/gas_mixture/fuel)
	var/turf/simulated/T = get_turf(src)
	if(!istype(T) || !fuel)
		return
	visible_message("<span class='warning'>\The [src] backfires!</span>")
	var/datum/gas_mixture/flame = fuel.remove_ratio(0.5)
	flame.temperature = max(flame.temperature, T0C + 400)
	T.assume_air(flame)
	T.hotspot_expose(1000, MEDIUM_FLAME, 1)

/// Its casing gives out: a small explosion that vents its burning gas
/obj/machinery/atmospherics/unary/engine_injector/proc/rupture()
	if(stat & BROKEN)
		return
	stat |= BROKEN
	integrity = 0
	var/turf/T = get_turf(src)
	visible_message("<span class='danger'>\The [src] ruptures!</span>")
	message_admins("[src] ruptured from over-pressure at [formatJumpTo(T)].")
	log_game("[src] ruptured from over-pressure at [T ? "[T.x],[T.y],[T.z]" : "nullspace"].")
	var/datum/gas_mixture/vented = air_contents.remove_ratio(1)
	if(network)
		network.update = 1
	update_icon()
	rupture_effects(T, vented)

/// The blast of a rupture, and its gas venting onto T, alight
/obj/machinery/atmospherics/unary/engine_injector/proc/rupture_effects(turf/T, datum/gas_mixture/vented)
	if(istype(T, /turf/simulated) && vented)
		var/turf/simulated/S = T
		vented.temperature = max(vented.temperature, T0C + 600)
		S.assume_air(vented)
		S.hotspot_expose(1500, FULL_FLAME, 1)
	explosion(T, -1, 0, 2, 3, whodunnit = fingerprintslast ? get_mob_by_key(fingerprintslast) : null)

/obj/machinery/atmospherics/unary/engine_injector/attack_hand(mob/user)
	if(user.lying || user.incapacitated())
		return
	add_fingerprint(user)
	tgui_interact(user)

/obj/machinery/atmospherics/unary/engine_injector/attack_ai(mob/user)
	add_hiddenprint(user)
	tgui_interact(user)

/obj/machinery/atmospherics/unary/engine_injector/tgui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "ShuttleEngine", name)
		ui.set_autoupdate(TRUE)
		ui.open()

/obj/machinery/atmospherics/unary/engine_injector/ui_data(mob/user)
	. = ship_engine_ui_data(src, engine, user)
	var/plasma = air_contents[GAS_PLASMA]
	var/oxygen = air_contents[GAS_OXYGEN]
	.["pressure"] = round(air_contents.return_pressure(), 0.1)
	.["rated_pressure"] = GAS_INJECTOR_RATED_PRESSURE
	.["max_pressure"] = GAS_INJECTOR_MAX_PRESSURE
	.["plasma_share"] = plasma + oxygen > 0 ? round(plasma / (plasma + oxygen), 0.01) : null
	.["ideal_share"] = round(1 / (1 + PLASMA_MINIMUM_OXYGEN_NEEDED), 0.01)
	.["oxygen_share"] = plasma + oxygen > 0 ? round(oxygen / (plasma + oxygen), 0.01) : null
	.["ideal_oxygen_share"] = round(PLASMA_MINIMUM_OXYGEN_NEEDED / (1 + PLASMA_MINIMUM_OXYGEN_NEEDED), 0.01)
	.["burn_rate"] = round(engine.burn_rate(), 0.01)
	.["integrity"] = round(integrity)
	.["cutoff"] = !emagged
	.["connected"] = !!node1
	.["fuel"] = round(engine.fuel_left(), 0.1)

/obj/machinery/atmospherics/unary/engine_injector/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	return ship_engine_ui_act(src, engine, action, params, usr)

/obj/item/weapon/circuitboard/engine_injector
	name = "Circuit Board (Gas Injector)"
	desc = "A circuit board used to run a ship's gas injector."
	build_path = /obj/machinery/atmospherics/unary/engine_injector
	board_type = MACHINE
	builds_on_shuttles = TRUE
	origin_tech = Tc_ENGINEERING + "=3;" + Tc_PLASMATECH + "=3"
	req_components = list(
		/obj/item/weapon/stock_parts/manipulator = 2,
		/obj/item/weapon/stock_parts/micro_laser = 2,
		/obj/item/weapon/stock_parts/console_screen = 1,
	)

/obj/item/weapon/circuitboard/engine_injector/finish_building(obj/machinery/new_machine, mob/user)
	ship_engine_built(new_machine, user)

/// The nozzle drawn to go with a gas injector. Any propulsion nozzle works with either engine.
/obj/structure/shuttle/engine/propulsion/gas_injector
	name = "gas injector nozzle"
	desc = "A bell nozzle for burning plasma and oxygen. The rainbow sheen is heat tint, not paint."
	icon = 'icons/obj/shuttle_engines.dmi'
	icon_state = "propulsion_gas"
	opacity = 0 // Solid, but you can see past it

/obj/structure/shuttle/engine/propulsion/gas_injector/die()
	..()
	icon_state = "propulsion_gas_dead"

/// A gas injector's exhaust: burning plasma, so it's red where an ion thruster's is the usual blue
/obj/item/projectile/fire_breath/shuttle_exhaust/gas
	fire_blast_type = /obj/effect/fire_blast/gas_exhaust

/obj/effect/fire_blast/gas_exhaust
	spread_start = 0
	spread_chance = 30

/datum/ship_engine/gas
	name = "gas injector"
	short_name = "Injector"
	kind = SHIP_ENGINE_GAS
	exhaust_type = /obj/item/projectile/fire_breath/shuttle_exhaust/gas

/datum/ship_engine/gas/rated_thrust()
	var/obj/machinery/atmospherics/unary/engine_injector/I = holder
	return istype(I) ? GAS_INJECTOR_THRUST * I.thrust_mult : 0

/datum/ship_engine/gas/status()
	. = machine_status()
	if(. != SHIP_ENGINE_OK)
		return
	var/obj/machinery/atmospherics/unary/engine_injector/I = holder
	if(I.over_pressure() && !I.emagged)
		return SHIP_ENGINE_CUTOFF
	if(gas_injector_mix_quality(I.air_contents) <= 0)
		return SHIP_ENGINE_NO_FUEL

/// Its casing's integrity, which over-pressure wears down until it ruptures
/datum/ship_engine/gas/health()
	var/obj/machinery/atmospherics/unary/engine_injector/I = holder
	if(!istype(I) || QDELETED(I) || (I.stat & BROKEN))
		return holder ? 0 : null
	return round(clamp(I.integrity, 0, 100))

/datum/ship_engine/gas/thrust_now()
	if(status() != SHIP_ENGINE_OK)
		return 0
	var/obj/machinery/atmospherics/unary/engine_injector/I = holder
	return rated_thrust() * thrust_limit * I.pressure_factor() * gas_injector_mix_quality(I.air_contents)

/datum/ship_engine/gas/burn(seconds, share = 1)
	helm_share = share
	last_thrust = 0
	last_burn = 0
	if(status() != SHIP_ENGINE_OK)
		return 0
	var/obj/machinery/atmospherics/unary/engine_injector/I = holder
	last_thrust = I.burn(seconds, thrust_limit * share)
	return last_thrust

/// Plasma and oxygen it takes in per second: the rest of what it takes in isn't fuel
/datum/ship_engine/gas/burn_rate(share = 1)
	if(status() != SHIP_ENGINE_OK)
		return 0
	var/obj/machinery/atmospherics/unary/engine_injector/I = holder
	var/total = I.air_contents.total_moles()
	if(!total)
		return 0
	return I.intake_rate(thrust_limit * share) * (I.air_contents[GAS_PLASMA] + I.air_contents[GAS_OXYGEN]) / total

/// Its pipe network, or its own gas when nothing's connected
/datum/ship_engine/gas/fuel_source()
	var/obj/machinery/atmospherics/unary/engine_injector/I = holder
	if(!istype(I))
		return null
	return I.network || I

/// Plasma and oxygen in everything connected to it
/datum/ship_engine/gas/fuel_left()
	var/obj/machinery/atmospherics/unary/engine_injector/I = holder
	if(!istype(I))
		return 0
	var/list/datum/gas_mixture/mixes = I.network ? I.network.gases : list(I.air_contents)
	. = 0
	for(var/datum/gas_mixture/G in mixes)
		. += G[GAS_PLASMA] + G[GAS_OXYGEN]

/datum/ship_engine/gas/fuel_unit()
	return "mol"

/// Share of air that would burn in an injector: plasma with twice its oxygen, to all the gas there
/proc/gas_injector_mix_quality(datum/gas_mixture/air)
	var/total = air?.total_moles()
	if(!total)
		return 0
	var/reacted = min(air[GAS_PLASMA], air[GAS_OXYGEN] / PLASMA_MINIMUM_OXYGEN_NEEDED) * (1 + PLASMA_MINIMUM_OXYGEN_NEEDED)
	return clamp(reacted / total, 0, 1)
