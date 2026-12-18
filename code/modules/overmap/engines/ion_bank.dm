/**
 * # Ion capacitor bank
 *
 * A ship engine that drives an ion thruster through the propulsion nozzle it faces, off a battery. It goes where a
 * shuttle's pre-heater would, facing the same way, with a cable knot under it like an SMES terminal. The battery
 * drains in flight and never charges by itself: it charges from the ship's grid through the knot, or fast while the
 * ship is parked aboard another ship or at a berth with shore power. EMPs drain it.
 */
/obj/machinery/power/ion_bank
	name = "ion capacitor bank"
	desc = "Stores the charge for an ion thruster that fires through the propulsion nozzle it faces. It charges from the cable knot under it, and never by itself."
	icon = 'icons/obj/shuttle_engines.dmi'
	icon_state = "ion_bank"
	density = 1
	anchored = 1
	req_access = list(access_engine_minor)
	machine_flags = SCREWTOGGLE | CROWDESTROY | WRENCHMOVE | FIXED2WORK | EMAGGABLE
	verb_rotates = TRUE
	alt_click_rotates = TRUE
	power_priority = POWER_PRIORITY_SMES_RECHARGE // Only takes what the grid has spare, like an SMES
	monitoring_enabled = TRUE
	ui_while_inoperable = TRUE // Its screen shows when it's broken

	var/datum/ship_engine/ion/engine
	/// Stored charge in joules
	var/charge = 0
	var/capacity = ION_BANK_CAPACITY
	/// Most power (W) it asks the grid for
	var/charge_rate = ION_BANK_CHARGE_RATE
	/// Power (W) it uses at full output
	var/drain = ION_BANK_DRAIN
	/// Top thrust, from its micro lasers
	var/thrust_mult = 1
	/// Whether it starts full. Null: full if it came with a map, at round start or later, and empty if it was built.
	var/start_charged = null

	/// Power (W) asked of the grid on the last power tick, which arrives on the next one
	var/chargeload = 0
	/// Power (W) that came in on the last power tick, and where from, for the panel
	var/charge_in = 0
	var/charging_from = null
	/// The icon state and charge level last drawn, so it only redraws when they change
	var/shown_state
	var/shown_gauge

/obj/machinery/power/ion_bank/New()
	..()
	engine = new(src)
	component_parts = newlist(
		/obj/item/weapon/circuitboard/ion_bank,
		/obj/item/weapon/stock_parts/capacitor,
		/obj/item/weapon/stock_parts/capacitor,
		/obj/item/weapon/stock_parts/capacitor,
		/obj/item/weapon/stock_parts/micro_laser,
		/obj/item/weapon/stock_parts/micro_laser,
		/obj/item/weapon/stock_parts/console_screen,
	)
	RefreshParts()
	if(isnull(start_charged) ? (!ticker || ticker.current_state < GAME_STATE_PLAYING) : start_charged)
		charge = capacity
	update_icon()

/obj/machinery/power/ion_bank/Destroy()
	QDEL_NULL(engine)
	..()

/obj/machinery/power/ion_bank/initialize()
	..()
	if(anchored)
		connect_to_network()

// A map loaded mid-round, like a vault or an encounter, brings its banks full too
/obj/machinery/power/ion_bank/spawned_by_map_element()
	..()
	if(isnull(start_charged))
		charge = capacity
		update_icon()

/obj/machinery/power/ion_bank/RefreshParts()
	var/capacitors = 0
	var/lasers = 0
	for(var/obj/item/weapon/stock_parts/SP in component_parts)
		if(istype(SP, /obj/item/weapon/stock_parts/capacitor))
			capacitors += SP.rating - 1
		else if(istype(SP, /obj/item/weapon/stock_parts/micro_laser))
			lasers += SP.rating - 1
	thrust_mult = 1 + 0.15 * lasers // Up to +90% with two tier 4 lasers
	capacity = ION_BANK_CAPACITY * (1 + 0.25 * capacitors) // Up to 3.25x with three tier 4 capacitors
	charge_rate = ION_BANK_CHARGE_RATE * (1 + 0.25 * capacitors)
	drain = ION_BANK_DRAIN * thrust_mult / (1 + 0.1 * capacitors) // More thrust costs more, better capacitors waste less
	charge = min(charge, capacity)

/obj/machinery/power/ion_bank/canAffixHere(mob/user)
	. = ..()
	if(. && !anchored)
		. = ship_engine_can_install(src, user)

/obj/machinery/power/ion_bank/wrenchAnchor(mob/user, obj/item/I)
	. = ..()
	if(!.)
		return
	if(anchored)
		connect_to_network()
	else
		disconnect_from_network()
		chargeload = 0
	update_icon()

/// Power (W) it uses firing at fraction of its top output
/obj/machinery/power/ion_bank/proc/drain_rate(fraction)
	return drain * fraction

/obj/machinery/power/ion_bank/process()
	var/seconds = SSpower.wait / 10
	charge_in = 0
	charging_from = null
	if((stat & BROKEN) || !anchored)
		chargeload = 0
		redraw_if_changed()
		return
	// What we asked the grid for last tick comes in now, as much of it as there was to spare (see /obj/machinery/power/battery/process())
	if(chargeload > 0)
		var/received = chargeload * get_satisfaction()
		if(received > 0)
			charge = min(capacity, charge + received * seconds)
			charge_in = received
			charging_from = "the grid"
	chargeload = 0
	var/shore = shore_power_source()
	if(shore)
		var/supplied = min(ION_BANK_SHORE_RATE, (capacity - charge) / seconds)
		if(supplied > 0)
			charge += supplied * seconds
			charge_in += supplied
			charging_from = shore
	else if(charge < capacity && get_powernet())
		chargeload = min(charge_rate, (capacity - charge) / seconds)
		add_load(chargeload)
	redraw_if_changed()

/// Where its ship has shore power from, or null: the ship it's aboard, or a berth that has it
/obj/machinery/power/ion_bank/proc/shore_power_source()
	var/area/A = get_area(src)
	var/datum/shuttle/S = A?.get_shuttle()
	return S?.shore_power_source()

/obj/machinery/power/ion_bank/emp_act(severity)
	..()
	if(stat & BROKEN)
		return
	charge -= charge * (severity == 1 ? 0.5 : 0.25)
	visible_message("<span class='warning'>\The [src] crackles as its charge bleeds away!</span>")
	redraw_if_changed()

/obj/machinery/power/ion_bank/emag_act(mob/user)
	..()
	emagged = TRUE
	if(user)
		to_chat(user, "<span class='warning'>You short out \the [src]'s access lock.</span>")

/obj/machinery/power/ion_bank/get_monitor_status()
	if(!monitoring_enabled)
		return null
	var/list/template = get_monitor_status_template()
	template["demand"] = chargeload
	template["isbattery"] = TRUE
	template["charge"] = capacity ? round(100 * charge / capacity) : 0
	template["charging"] = charge_in > 0 ? MONITOR_STATUS_BATTERY_CHARGING : MONITOR_STATUS_BATTERY_STEADY
	return list("\ref[src]" = template)

/obj/machinery/power/ion_bank/proc/icon_state_for()
	if(stat & BROKEN)
		return "ion_bank_broken"
	if(panel_open)
		return "ion_bank_open"
	return "ion_bank"

/// Charge gauge lit segments, 0 to 4
/obj/machinery/power/ion_bank/proc/gauge_level()
	if((stat & BROKEN) || panel_open || !capacity || charge <= 0)
		return 0
	return clamp(Ceiling(4 * charge / capacity), 1, 4)

/// Redraws if its state or charge level changed. Its panel redraws itself as it eases; see /datum/ship_engine/proc/ease_panel().
/obj/machinery/power/ion_bank/proc/redraw_if_changed()
	engine?.update_panel()
	if(icon_state_for() != shown_state || gauge_level() != shown_gauge)
		update_icon()

/obj/machinery/power/ion_bank/update_icon()
	shown_state = icon_state_for()
	shown_gauge = gauge_level()
	icon_state = shown_state
	overlays.Cut()
	if(shown_gauge)
		// A capacitor cell on each side lights for each quarter of charge, and the gauge below shows it too
		overlays += ship_engine_gauge(src, "ion_bank_cells", 4 * shown_gauge)
		overlays += image(icon, icon_state = "ion_bank_gauge[shown_gauge]", dir = dir)
	if(shown_state == "ion_bank")
		var/image/panel = engine?.panel_overlay("ion_bank_panel")
		if(panel)
			overlays += panel

// The overlays face the way the bank does
/obj/machinery/power/ion_bank/change_dir(new_dir, changer)
	..()
	update_icon()

/obj/machinery/power/ion_bank/examine(mob/user)
	..()
	to_chat(user, "<span class='info'>Its gauge reads [capacity ? round(100 * charge / capacity) : 0]%.</span>")
	ship_engine_examine(src, user)

/obj/machinery/power/ion_bank/attack_hand(mob/user)
	if(user.lying || user.incapacitated())
		return
	add_fingerprint(user)
	tgui_interact(user)

/obj/machinery/power/ion_bank/attack_ai(mob/user)
	add_hiddenprint(user)
	tgui_interact(user)

/obj/machinery/power/ion_bank/tgui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "ShuttleEngine", name)
		ui.set_autoupdate(TRUE)
		ui.open()

/obj/machinery/power/ion_bank/ui_data(mob/user)
	. = ship_engine_ui_data(src, engine, user)
	.["charge"] = round(charge / 1e6, 0.01)
	.["capacity"] = round(capacity / 1e6, 0.01)
	.["charge_in"] = round(charge_in / 1000, 0.1)
	.["charging_from"] = charging_from
	.["drain"] = round(engine.burn_rate() / 1000, 0.1)
	.["connected"] = !!get_powernet()

/obj/machinery/power/ion_bank/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	return ship_engine_ui_act(src, engine, action, params, usr)

/obj/item/weapon/circuitboard/ion_bank
	name = "Circuit Board (Ion Capacitor Bank)"
	desc = "A circuit board used to run a ship's ion capacitor bank."
	build_path = /obj/machinery/power/ion_bank
	board_type = MACHINE
	builds_on_shuttles = TRUE
	origin_tech = Tc_ENGINEERING + "=3;" + Tc_POWERSTORAGE + "=3"
	req_components = list(
		/obj/item/weapon/stock_parts/capacitor = 3,
		/obj/item/weapon/stock_parts/micro_laser = 2,
		/obj/item/weapon/stock_parts/console_screen = 1,
	)

/obj/item/weapon/circuitboard/ion_bank/finish_building(obj/machinery/new_machine, mob/user)
	ship_engine_built(new_machine, user)

/// The nozzle drawn to go with an ion capacitor bank. Any propulsion nozzle works with either engine.
/obj/structure/shuttle/engine/propulsion/ion
	name = "ion thruster nozzle"
	desc = "A gridded ion thruster wound with copper magnet rings. The little pod on its side keeps the ship from building up a charge."
	icon = 'icons/obj/shuttle_engines.dmi'
	icon_state = "propulsion_ion"
	opacity = 0 // Solid, but you can see past it

/obj/structure/shuttle/engine/propulsion/ion/die()
	..()
	icon_state = "propulsion_ion_dead"

/datum/ship_engine/ion
	name = "ion capacitor bank"
	short_name = "Ion bank"
	kind = SHIP_ENGINE_ION

/datum/ship_engine/ion/rated_thrust()
	var/obj/machinery/power/ion_bank/B = holder
	return istype(B) ? ION_BANK_THRUST * B.thrust_mult : 0

/datum/ship_engine/ion/status()
	. = machine_status()
	if(. != SHIP_ENGINE_OK)
		return
	var/obj/machinery/power/ion_bank/B = holder
	if(B.charge <= 0)
		return SHIP_ENGINE_NO_FUEL

/datum/ship_engine/ion/burn(seconds, share = 1)
	helm_share = share
	last_thrust = 0
	last_burn = 0
	if(status() != SHIP_ENGINE_OK || seconds <= 0)
		return 0
	var/obj/machinery/power/ion_bank/B = holder
	var/needed = B.drain_rate(thrust_limit * share) * seconds
	if(needed <= 0)
		return 0
	var/used = min(needed, B.charge)
	B.charge -= used
	last_burn = used / seconds
	last_thrust = rated_thrust() * thrust_limit * share * used / needed
	B.redraw_if_changed()
	return last_thrust

/datum/ship_engine/ion/burn_rate(share = 1)
	if(status() != SHIP_ENGINE_OK)
		return 0
	var/obj/machinery/power/ion_bank/B = holder
	return B.drain_rate(thrust_limit * share)

/// Which way its charge is going, for the bridge panel: 1 up, -1 down, 0 neither
/datum/ship_engine/ion/proc/charge_trend()
	var/obj/machinery/power/ion_bank/B = holder
	if(!istype(B))
		return 0
	var/net = B.charge_in - (firing() ? last_burn : 0)
	if(net > 1 && B.charge < B.capacity)
		return 1
	if(net < -1)
		return -1
	return 0

/datum/ship_engine/ion/fuel_source()
	return holder

/datum/ship_engine/ion/fuel_left()
	var/obj/machinery/power/ion_bank/B = holder
	return istype(B) ? B.charge : 0

/datum/ship_engine/ion/fuel_capacity()
	var/obj/machinery/power/ion_bank/B = holder
	return istype(B) ? B.capacity : 0

/datum/ship_engine/ion/fuel_unit()
	return "MJ"

/datum/ship_engine/ion/fuel_text(amount)
	return "[round(amount / 1e6, 0.01)] MJ"
