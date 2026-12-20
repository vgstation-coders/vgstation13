// The left of the bridge panel for ships on engines: what the ship has to fly on (HelmGauges in tgui/.../common/Helm.tsx).
// The ship sends its engines, ion banks and SMES (engines_payload()). The console adds the fuel tanks it reads: the gas
// sensors it's linked to with a multitool, or the shuttle's mapped ones until then.

/datum/shuttle
	/// id_tags of the gas sensors in its fuel tanks, which its consoles read until a multitool links others
	var/list/fuel_sensor_tags = null

/obj/machinery/computer/shuttle_control
	/// Weakrefs to the gas sensors whose tanks the Fuel list shows. Null until first read, when the shuttle's
	/// fuel_sensor_tags fill it.
	var/list/datum/weakref/fuel_sensors = null
	/// Highest pressure each sensor (by weakref) has read, which its gauge counts as full
	var/list/fuel_sensor_peaks = list()

/// The gas sensors the Fuel list reads, in order, still on the map
/obj/machinery/computer/shuttle_control/proc/get_fuel_sensors()
	RETURN_TYPE(/list)
	if(isnull(fuel_sensors))
		fuel_sensors = list()
		for(var/tag in shuttle?.fuel_sensor_tags)
			for(var/obj/machinery/air_sensor/S in machines)
				if(S.id_tag == tag && shuttle.has_area(get_area(S)))
					fuel_sensors += makeweakref(S)
					break
	. = list()
	for(var/datum/weakref/W in fuel_sensors.Copy())
		var/obj/machinery/air_sensor/S = W.get()
		if(!S)
			fuel_sensors -= W
			fuel_sensor_peaks -= W
			continue
		. += S

/**
 * The Fuel list: each tank's main fuel gas (its name, and its id to colour its gauge by), its pressure, how full it is
 * against the most it has held, and the minutes its fuel gas lasts at the throttle set (or at full, stopped). Null
 * minutes: the engines aren't drawing that gas.
 */
/obj/machinery/computer/shuttle_control/proc/fuel_tanks_payload(datum/overmap_object/ship/self)
	. = list()
	var/share = self.state == OVERMAP_SHIP_TRAVELING ? self.throttle : self.throttle_goal
	var/list/rates = self.fuel_gas_rates(share > 0 ? share : 1)
	var/n = 0
	for(var/obj/machinery/air_sensor/S in get_fuel_sensors())
		n++
		var/datum/weakref/W = makeweakref(S)
		var/datum/gas_mixture/air = S.return_air()
		var/pressure = air ? air.return_pressure() : 0
		// The bar runs from empty to the most it's been seen to hold, and a trace of gas doesn't fill it
		var/peak = max(fuel_sensor_peaks[W], pressure, ONE_ATMOSPHERE)
		fuel_sensor_peaks[W] = peak
		// Named for its main gas, once it holds any
		var/gas = null
		if(air && air.total_moles() >= 1)
			for(var/id in air.gas)
				if(!gas || air[id] > air[gas])
					gas = id
		var/datum/gas/G = gas ? XGM.gases[gas] : null
		var/rate = gas ? rates[gas] : 0
		. += list(list(
			"name" = G ? "[G.name] tank" : "Tank [n]",
			"gas" = gas,
			"pressure" = round(pressure),
			"fill" = round(min(pressure / peak, 1), 0.01),
			"minutes" = rate > 0 ? round(air[gas] / rate / 60) : null,
		))

/// Moles a second of plasma and of oxygen the working gas injectors take in at `share` of the master throttle
/datum/overmap_object/ship/proc/fuel_gas_rates(share)
	. = list()
	.[GAS_PLASMA] = 0
	.[GAS_OXYGEN] = 0
	for(var/datum/ship_engine/gas/E in engines())
		if(E.status() != SHIP_ENGINE_OK)
			continue
		var/obj/machinery/atmospherics/unary/engine_injector/I = E.holder
		var/total = I.air_contents.total_moles()
		if(!total)
			continue
		var/intake = I.intake_rate(E.thrust_limit * share * kind_throttle(E.kind))
		.[GAS_PLASMA] += intake * I.air_contents[GAS_PLASMA] / total
		.[GAS_OXYGEN] += intake * I.air_contents[GAS_OXYGEN] / total

/// The left of the bridge panel, or null for ships not on engines
/obj/machinery/computer/shuttle_control/proc/helm_gauges_payload()
	var/datum/overmap_object/ship/self = shuttle?.overmap_ship
	. = self?.engines_payload()
	if(.)
		.["fuel"] = fuel_tanks_payload(self)

//////////////////////////////
// Linking sensors with a multitool
//////////////////////////////

/obj/machinery/computer/shuttle_control/multitool_menu(mob/user, obj/item/device/multitool/P)
	var/list/sensors = get_fuel_sensors()
	var/dat = "<b>Fuel tank sensors</b> ([sensors.len]/[SHIP_HELM_MAX_FUEL_SENSORS])<ul>"
	if(!sensors.len)
		dat += "<li>None. Put a gas sensor in the multitool's buffer to link it.</li>"
	for(var/i in 1 to sensors.len)
		var/obj/machinery/air_sensor/S = sensors[i]
		dat += "<li>[S.id_tag || S.name] ([get_area(S)]) <a href='?src=\ref[src];unlink=[i]'>\[Unlink\]</a></li>"
	return dat + "</ul>"

/obj/machinery/computer/shuttle_control/getLink(idx)
	var/list/sensors = get_fuel_sensors()
	return (idx >= 1 && idx <= sensors.len) ? sensors[idx] : null

/obj/machinery/computer/shuttle_control/canLink(obj/O, list/context)
	return istype(O, /obj/machinery/air_sensor) && get_fuel_sensors().len < SHIP_HELM_MAX_FUEL_SENSORS

/obj/machinery/computer/shuttle_control/isLinkedWith(obj/O)
	return (O in get_fuel_sensors())

/obj/machinery/computer/shuttle_control/linkMenu(obj/O)
	if(canLink(O) && !isLinkedWith(O))
		return " <a href='?src=\ref[src];link=1'>\[Link fuel tank\]</a> "
	return ""

/obj/machinery/computer/shuttle_control/linkWith(mob/user, obj/O, list/context)
	if(!canLink(O) || isLinkedWith(O))
		return FALSE
	fuel_sensors += makeweakref(O)
	return TRUE

/obj/machinery/computer/shuttle_control/unlinkFrom(mob/user, obj/O)
	if(!isLinkedWith(O))
		return FALSE
	var/datum/weakref/W = makeweakref(O)
	fuel_sensors -= W
	fuel_sensor_peaks -= W
	return TRUE
