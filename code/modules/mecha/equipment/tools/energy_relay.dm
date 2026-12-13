// Mecha equipment: tesla energy relay (split out of tools.dm).

/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay
	name = "\improper Energy Relay Module"
	desc = "Wirelessly drains energy from any available power channel in area. The performance index is quite low."
	icon_state = "tesla"
	origin_tech = Tc_MAGNETS + "=4;" + Tc_SYNDICATE + "=2"
	equip_cooldown = 10
	energy_drain = 0
	range = 0
	active = FALSE
	toggleable = TRUE
	var/datum/global_iterator/pr_energy_relay
	var/coeff = 100
	var/list/use_channels = list(EQUIP,ENVIRON,LIGHT)

/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/New()
	pr_energy_relay = new /datum/global_iterator/mecha_energy_relay(list(src),0)
	pr_energy_relay.set_delay(equip_cooldown)
	..()
	return

/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/Destroy()
	QDEL_NULL(pr_energy_relay)
	..()

/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/detach()
	pr_energy_relay.stop()
	set_active(FALSE)
	..()
	return

/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/attach(obj/mecha/M)
	..()
	linked_spell = new /spell/mech/tesla(M, src)
	return

/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/can_attach(obj/mecha/M)
	if(..())
		if(!M.get_equipment(src.type))
			return 1
	return 0

/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/get_mecha_charge()
	if(!active) //disabled
		return null
	var/area/A = get_area(chassis)
	if(get_power_channel(A))
		return 1000 //making magic
	return null

/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/proc/get_power_channel(var/area/A)
	var/pow_chan
	if(A)
		for(var/c in use_channels)
			if(A.powered(c))
				pow_chan = c
				break
	return pow_chan

/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/Topic(href, href_list)
	if(..())
		return TRUE
	if(href_list["toggle_relay"])
		activate()
	return

/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/get_equip_info()
	if(!chassis)
		return
	return "<span style=\"color:[active?"#0f0":"#f00"];\">*</span>&nbsp;[src.name] - <a href='?src=\ref[src];toggle_relay=1'>[active?"Dea":"A"]ctivate</a>"

/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/activate()
	if(pr_energy_relay.toggle())
		set_active(TRUE)
		log_message("Activated.")
		to_chat(chassis.occupant, "<span class='notice'>Relay enabled.</span>")
	else
		set_active(FALSE)
		log_message("Deactivated.")
		to_chat(chassis.occupant, "<span class='notice'>Relay disabled.</span>")

/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/emp_act()
	if(active)
		pr_energy_relay.stop()
		set_active(FALSE)
		log_message("Disabled.")
		to_chat(chassis.occupant, "<span class='warning'>Relay shut down.</span>")

/spell/mech/tesla
	name = "Tesla Energy Relay"
	desc = "Wirelessly drains energy from any available power channel in area. The performance index is quite low."

/spell/mech/tesla/cast(list/targets, mob/user)
	linked_equipment.activate()

/datum/global_iterator/mecha_energy_relay/process(var/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/ER)
	if(!ER.chassis || ER.chassis.hasInternalDamage(MECHA_INT_SHORT_CIRCUIT))
		stop()
		ER.set_active(FALSE)
		return
	var/cur_charge = ER.chassis.get_charge()
	if(isnull(cur_charge) || !ER.chassis.cell)
		stop()
		ER.set_active(FALSE)
		ER.occupant_message("No powercell detected.")
		return
	if(cur_charge<ER.chassis.cell.maxcharge)
		var/area/A = get_area(ER.chassis)
		if(A)
			var/pow_chan
			for(var/c in list(EQUIP,ENVIRON,LIGHT))
				if(A.powered(c))
					pow_chan = c
					break
			if(pow_chan)
				var/delta = min(12, ER.chassis.cell.maxcharge-cur_charge)
				ER.chassis.give_power(delta)
				A.use_power(delta*ER.coeff, pow_chan)
	return
