// Mecha equipment: repair droid (split out of tools.dm).

/obj/item/mecha_parts/mecha_equipment/repair_droid
	name = "\improper Repair Droid Module"
	desc = "Automated repair droid. Scans exosuit for damage and repairs it. Can fix almost all types of external or internal damage."
	icon_state = "repair_droid"
	origin_tech = Tc_MAGNETS + "=3;" + Tc_PROGRAMMING + "=3"
	equip_cooldown = 20
	energy_drain = 100
	range = 0
	active = FALSE
	toggleable = TRUE
	var/health_boost = 2
	var/datum/global_iterator/pr_repair_droid
	var/icon/droid_overlay
	var/list/repairable_damage = list(MECHA_INT_TEMP_CONTROL,MECHA_INT_TANK_BREACH)

/obj/item/mecha_parts/mecha_equipment/repair_droid/initialize(mapload)
	. = ..()
	pr_repair_droid = new /datum/global_iterator/mecha_repair_droid(list(src),0)
	pr_repair_droid.set_delay(equip_cooldown)
	return

/obj/item/mecha_parts/mecha_equipment/repair_droid/attach(obj/mecha/M as obj)
	..()
	droid_overlay = new(src.icon, icon_state = "repair_droid")
	M.overlays += droid_overlay
	linked_spell = new /spell/mech/repair(M, src)
	return

/obj/item/mecha_parts/mecha_equipment/repair_droid/Destroy()
	if(chassis) //Not while it lies detached, or in a wreck
		chassis.overlays -= droid_overlay
	QDEL_NULL(pr_repair_droid)
	..()

/obj/item/mecha_parts/mecha_equipment/repair_droid/detach()
	chassis.overlays -= droid_overlay
	pr_repair_droid.stop()
	set_active(FALSE)
	..()
	return

/obj/item/mecha_parts/mecha_equipment/repair_droid/activate()
	chassis.overlays -= droid_overlay
	set_active(pr_repair_droid.toggle())
	if(active)
		droid_overlay = new(src.icon, icon_state = "repair_droid_a")
		log_message("Activated.")
	else
		droid_overlay = new(src.icon, icon_state = "repair_droid")
		log_message("Deactivated.")
	chassis.overlays += droid_overlay

/obj/item/mecha_parts/mecha_equipment/repair_droid/get_equip_info()
	if(!chassis)
		return
	return "<span style=\"color:[active?"#0f0":"#f00"];\">*</span>&nbsp;[src.name] - <a href='?src=\ref[src];toggle_repairs=1'>[active?"Dea":"A"]ctivate</a>"

/obj/item/mecha_parts/mecha_equipment/repair_droid/Topic(href, href_list)
	if(..())
		return TRUE
	if(href_list["toggle_repairs"])
		chassis.overlays -= droid_overlay
		set_active(pr_repair_droid.toggle())
		if(active)
			droid_overlay = new(src.icon, icon_state = "repair_droid_a")
			log_message("Activated.")
		else
			droid_overlay = new(src.icon, icon_state = "repair_droid")
			log_message("Deactivated.")
		chassis.overlays += droid_overlay
		send_byjax(chassis.occupant,"exosuit.browser","\ref[src]",src.get_equip_info())
	return

/datum/global_iterator/mecha_repair_droid/process(var/obj/item/mecha_parts/mecha_equipment/repair_droid/RD as obj)
	if(!RD.chassis)
		stop()
		RD.set_active(FALSE)
		return
	var/health_boost = RD.health_boost
	var/repaired = 0
	if(RD.chassis.hasInternalDamage(MECHA_INT_SHORT_CIRCUIT))
		health_boost *= -2
	else if(RD.chassis.hasInternalDamage() && prob(15))
		for(var/int_dam_flag in RD.repairable_damage)
			if(RD.chassis.hasInternalDamage(int_dam_flag))
				RD.chassis.clearInternalDamage(int_dam_flag)
				repaired = 1
				break
	if(health_boost<0 || RD.chassis.health < initial(RD.chassis.health))
		RD.chassis.health += min(health_boost, initial(RD.chassis.health)-RD.chassis.health)
		repaired = 1
	if(repaired)
		if(!RD.chassis.use_power(RD.energy_drain))
			stop()
			RD.set_active(FALSE)
			return
	return

/spell/mech/repair
	name = "Repair Droid Module"
	desc = "Automated repair droid. Scans exosuit for damage and repairs it. Can fix almost all types of external or internal damage."

/spell/mech/repair/cast(list/targets, mob/user)
	linked_equipment.activate()
	return
