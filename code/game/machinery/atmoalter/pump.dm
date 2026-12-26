/obj/machinery/portable_atmospherics/pump
	name = "Portable Air Pump"

	icon = 'icons/obj/atmos.dmi'
	icon_state = "psiphon:0"
	density = 1

	var/on = 0
	var/direction_out = 0 //0 = siphoning, 1 = releasing
	var/target_pressure = 100

	var/pressuremax = 10 * ONE_ATMOSPHERE
	var/pressuremin = 0

	volume = 2000
	var/throughput = 300 //litres / process() tick

/obj/machinery/portable_atmospherics/pump/update_icon()
	src.overlays = 0

	if(on)
		icon_state = "psiphon:1"
	else
		icon_state = "psiphon:0"

	if(holding)
		overlays += image(icon = icon, icon_state = "siphon-open")

	if(connected_port)
		overlays += image(icon = icon, icon_state = "siphon-connector")

	return

/obj/machinery/portable_atmospherics/pump/emp_act(severity)
	if(stat & (BROKEN|NOPOWER|FORCEDISABLE))
		..(severity)
		return

	if(prob(50/severity))
		on = !on

	if(prob(100/severity))
		direction_out = !direction_out

	target_pressure = rand(0,1300)
	update_icon()
	SStgui.update_uis(src)

	..(severity)

/obj/machinery/portable_atmospherics/pump/process()
	..()
	if(on)
		var/datum/gas_mixture/environment
		if(holding)
			environment = holding.air_contents
		else
			environment = loc.return_air()

		if(direction_out)
			var/pressure_delta = target_pressure - environment.return_pressure()
			//Can not have a pressure delta that would cause environment pressure > tank pressure

			if(air_contents.temperature > 0)
				var/required_moles = pressure_delta * environment.volume / (air_contents.temperature * R_IDEAL_GAS_EQUATION)
				//cap flow rate at our throughput litres (at our internal air pressure) per tick
				var/max_transferred_moles = air_contents.pressure * throughput / (air_contents.temperature * R_IDEAL_GAS_EQUATION)
				var/transfer_moles = min(required_moles, max_transferred_moles)

				//Actually transfer the gas
				var/datum/gas_mixture/removed = air_contents.remove(transfer_moles)

				if(holding)
					environment.merge(removed)
				else
					loc.assume_air(removed)
		else
			var/pressure_delta = target_pressure - air_contents.return_pressure()
			//Can not have a pressure delta that would cause environment pressure > tank pressure

			if(environment.temperature > 0)
				var/transfer_moles = pressure_delta * air_contents.volume / (environment.temperature * R_IDEAL_GAS_EQUATION)

				//Actually transfer the gas
				var/datum/gas_mixture/removed
				if(holding)
					removed = environment.remove(transfer_moles)
				else
					removed = loc.remove_air(transfer_moles)

				air_contents.merge(removed)
		//src.update_icon()
		//Updating the pipenet if we're on a connector
		if (connected_port)
			var/datum/pipe_network/P = connected_port.return_network(src)
			if (P)
				P.update = 1
	//src.updateDialog()
	return

/obj/machinery/portable_atmospherics/pump/return_air()
	return air_contents

/obj/machinery/portable_atmospherics/pump/attack_paw(var/mob/user as mob)
	return src.attack_hand(user)

/obj/machinery/portable_atmospherics/pump/attack_hand(var/mob/user as mob)
	tgui_interact(user)

/obj/machinery/portable_atmospherics/pump/tgui_interact(mob/user, datum/tgui/ui)
	if(!user)
		return

	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "PortablePump", "Portable Pump")
		ui.open()

/obj/machinery/portable_atmospherics/pump/ui_data(mob/user)
	var/list/data = list()
	data["portConnected"] = connected_port ? 1 : 0
	data["tankPressure"] = round(air_contents.return_pressure() > 0 ? air_contents.return_pressure() : 0)
	data["targetpressure"] = round(target_pressure)
	data["pump_dir"] = direction_out
	data["minpressure"] = round(pressuremin)
	data["maxpressure"] = round(pressuremax)
	data["on"] = on ? 1 : 0

	data["hasHoldingTank"] = holding ? 1 : 0
	if (holding)
		data["holdingTank"] = list("name" = holding.name, "tankPressure" = round(holding.air_contents.return_pressure() > 0 ? holding.air_contents.return_pressure() : 0))
	return data

/obj/machinery/portable_atmospherics/pump/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return

	if(stat & (BROKEN|NOPOWER|FORCEDISABLE))
		return TRUE

	switch(action)
		if("power")
			on = !on
			update_icon()
		if("direction")
			direction_out = !direction_out
		if("remove_tank")
			if(holding)
				eject_holding()
				update_icon()
		if("pressure_adj")
			var/diff = text2num(params["value"])
			target_pressure = clamp(target_pressure+diff, pressuremin, pressuremax)
			update_icon()
		else
			return FALSE

	src.add_fingerprint(usr)
	return TRUE

/obj/machinery/portable_atmospherics/pump/AltClick()
	if(!usr.incapacitated() && Adjacent(usr) && usr.dexterity_check())
		eject_holding()
		return
	return ..()

