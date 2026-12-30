//This file was auto-corrected by findeclaration.exe on 25.5.2012 20:42:33
var/global/list/rad_collectors = list()

/obj/machinery/power/rad_collector
	name = "Radiation Collector Array"
	desc = "A device which uses Hawking Radiation and plasma to produce power."
	icon = 'icons/obj/singularity.dmi'
	icon_state = "ca"
	anchored = 0
	density = 1
	req_access = list(access_engine_minor)
	var/obj/item/weapon/tank/plasma/P = null
	var/last_power = 0
	var/total_power_last_cycle = 0
	var/active = 0
	var/locked = 0
	var/drain_ratio = 3.5 //3.5 times faster than original.
	ghost_read = 0
	ghost_write = 0

	machine_flags = WRENCHMOVE | FIXED2WORK

/obj/machinery/power/rad_collector/New()
	..()
	rad_collectors += src

/obj/machinery/power/rad_collector/Destroy()
	rad_collectors -= src
	eject()
	..()

/obj/machinery/power/rad_collector/process()
	if (P)
		total_power_last_cycle = last_power
		last_power = 0
		if (P.air_contents[GAS_PLASMA] <= 0)
			investigation_log(I_SINGULO,"<font color='red'>out of fuel</font>.")
			eject()
		else if(!active)
			return
		else
			P.air_contents.adjust_gas(GAS_PLASMA, -0.001 * drain_ratio)

/obj/machinery/power/rad_collector/attack_hand(mob/user as mob)
	if(anchored)
		if(!src.locked)
			toggle_power()
			user.visible_message("<span class='notice'>[user] turns the [src] [active? "on":"off"].</span>", \
			"<span class='notice'>You turn the [src] [active? "on":"off"].</span>")
			investigation_log(I_SINGULO,"turned [active?"<font color='green'>on</font>":"<font color='red'>off</font>"] by [user.key]. [P?"Fuel: [round(P.air_contents[GAS_PLASMA]/0.29)]%":"<font color='red'>It is empty</font>"].")
			return
		else
			to_chat(user, "<span class='warning'>The controls are locked!</span>")
			return

/obj/machinery/power/rad_collector/attackby(obj/item/W, mob/user)
	if(..())
		return 1
	else if(istype(W, /obj/item/device/analyzer) || istype(W, /obj/item/device/multitool))
		if(active)
			to_chat(user, "<span class='notice'>\The [W] registers that [format_watts(total_power_last_cycle)] is being produced every cycle.</span>")
		else
			to_chat(user, "<span class='notice'>\The [W] registers that the unit is currently not producing power.</span>")
		return 1
	else if(istype(W, /obj/item/weapon/tank/plasma))
		if(!src.anchored)
			to_chat(user, "<span class='warning'>\The [src] needs to be secured to the floor first.</span>")
			return 1
		if(src.P)
			to_chat(user, "<span class='warning'>A plasma tank is already loaded.</span>")
			return 1
		if(user.drop_item(W, src))
			src.P = W
			update_icons()
	else if(iscrowbar(W))
		if(P && !src.locked)
			eject()
			return 1
	else if(istype(W, /obj/item/weapon/card/id)||istype(W, /obj/item/device/pda))
		if (src.allowed(user))
			if(active)
				src.locked = !src.locked
				to_chat(user, "<span class='notice'>The controls are now [src.locked ? "locked." : "unlocked."]</span>")
			else
				src.locked = 0 //just in case it somehow gets locked
				to_chat(user, "<span class='warning'>The controls can only be locked when \the [src] is active</span>")
		else
			to_chat(user, "<span class='warning'>Access denied!</span>")
			return 1
	else
		return

/obj/machinery/power/rad_collector/wrenchAnchor(var/mob/user, var/obj/item/I)
	if(P)
		to_chat(user, "<span class='warning'>Remove the plasma tank first.</span>")
		return FALSE
	. = ..()
	if(!.)
		return
	if(anchored)
		connect_to_network()
	else
		disconnect_from_network()
		last_power = 0

/obj/machinery/power/rad_collector/conveyor_act(var/atom/movable/AM, var/obj/machinery/conveyor/CB)
	if(istype(AM,/obj/item/weapon/tank/plasma))
		if(!src.anchored || src.P)
			return FALSE
		var/obj/item/weapon/tank/plasma/PL = AM
		src.P = PL
		PL.forceMove(src)
		update_icons()
		return TRUE
	return FALSE

/obj/machinery/power/rad_collector/ex_act(severity)
	switch(severity)
		if(2, 3)
			eject()

	return ..()

/obj/machinery/power/rad_collector/proc/eject()
	locked = 0
	total_power_last_cycle = 0

	if(isnull(P))
		return

	P.forceMove(get_turf(src))
	P.reset_plane_and_layer()
	P = null

	if(active)
		toggle_power()
	else
		update_icons()

//This completely ignores Z Levels, so you can collect radiations from the station's singulo from the asteroid.
//I don't have it in me to patch this one out guys.
/proc/emitted_harvestable_radiation(turf/center, power, range = 7)
	for(var/obj/machinery/power/rad_collector/R in rad_collectors)
		if(get_dist(R, center) <= range) //Better than using orange() every process.
			R.receive_pulse(power)
	for(var/obj/item/weapon/am_containment/D in decelerators)
		if(get_dist(D, center) <= range)
			D.receive_pulse(power)
	for(var/obj/machinery/portable_atmospherics/hydroponics/tray in hydro_trays)
		if(get_dist(tray, center) <= range)
			tray.receive_pulse(power)

//Pulse_strength is multiplied by around 70 (less or more depending on the air tank setup) to get the amount of watts generated
/obj/machinery/power/rad_collector/proc/receive_pulse(const/pulse_strength)
	if (P && active)
		var/power_produced = P.air_contents[GAS_PLASMA] * pulse_strength * 3.5 // original was 20, nerfed to 2 now 3.5 should get you about 500kw
		add_avail(power_produced)
		last_power += power_produced

/obj/machinery/power/rad_collector/proc/update_icons()
	overlays.len = 0
	if(P)
		overlays += image('icons/obj/singularity.dmi', "ptank")
	if(stat & (FORCEDISABLE|NOPOWER|BROKEN))
		return
	if(active)
		overlays += image('icons/obj/singularity.dmi', "on")

/obj/machinery/power/rad_collector/proc/toggle_power()
	active = !active

	if(active)
		icon_state = "ca_on"
		flick("ca_active", src)
	else
		icon_state = "ca"
		flick("ca_deactive", src)
		total_power_last_cycle = 0

	update_icons()

/obj/machinery/power/rad_collector/npc_tamper_act(mob/living/L)
	attack_hand(L)

/obj/machinery/power/rad_collector/mech
	machine_flags = 0
	var/obj/item/mecha_parts/mecha_equipment/tool/collector/connected_module

/obj/machinery/power/rad_collector/mech/Destroy()
	connected_module = null
	..()

/obj/machinery/power/rad_collector/mech/process()
	if(P)
		if(!active)
			return
		if(P.air_contents[GAS_PLASMA] <= 0)
			connected_module.occupant_message("<span class='warning>Warning: Radiation collector array tank empty.</span>")
			toggle_power()
			connected_module.update_equip_info()
		else
			P.air_contents.adjust_gas(GAS_PLASMA, -0.001 * drain_ratio)

/obj/machinery/power/rad_collector/mech/receive_pulse(const/pulse_strength)
	if(P && active && connected_module.chassis.cell)
		var/power_produced = (P.air_contents[GAS_PLASMA] * pulse_strength * 3.5)/100 // original was 20, nerfed to 2 now 3.5 should get you about 500kw
		connected_module.chassis.cell.charge = min(connected_module.chassis.cell.charge + power_produced, connected_module.chassis.cell.maxcharge)

/obj/machinery/power/rad_collector/examine(mob/user)
	..()
	if(isobserver(user))
		to_chat(user, "<span class='notice'>\The [src] registers that [format_watts(total_power_last_cycle)] is being produced every cycle.</span>")