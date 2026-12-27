// Mecha equipment: abductor and carbon prober (split out of tools.dm).

/obj/item/mecha_parts/mecha_equipment/tool/ayy
	required_hardpoints = list(MECH_HARDPOINT_ALIEN)

/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor
	name = "\improper Carbon Abductor"
	desc = "Carbon Abductor."
	icon_state = "mecha_abductor"
	origin_tech = Tc_PROGRAMMING + "=2;" + Tc_ALIEN + "=3"
	energy_drain = 20
	range = MELEE
	equipment_slot = MECHA_SLOT_SPECIAL
	reliability = 1000
	equip_cooldown = 50
	var/datum/global_iterator/pr_mech_abductor
	var/mob/living/occupant = null
	var/mob/living/abducting //the mob held in the beam while the abduction cooldown runs

/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/New()
	..()
	pr_mech_abductor = new /datum/global_iterator/mech_abductor(list(src),0)
	pr_mech_abductor.set_delay(equip_cooldown)
	return

/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/Destroy()
	abductor_abort() //the abduction timer dies with the abductor
	go_out()
	QDEL_NULL(pr_mech_abductor)
	..()

/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/action(var/mob/living/target)
	if(!action_checks(target))
		return
	if(target.loc != chassis.loc)
		return
	if(!ishuman(target) && !istype(target,/mob/living/simple_animal/cow))
		occupant_message("Cannot abduct [target]: not humanoid or bovine.")
		return
	if(target.locked_to)
		occupant_message("Cannot abduct [target]: buckled to [target.locked_to].")
		return
	if(occupant)
		occupant_message("The ship is already occupied.")
		return
	for(var/mob/living/carbon/slime/M in range(1,target))
		if(M.Victim == target)
			occupant_message("Cannot abduct [target]: slime latched onto their head.")
			return
	occupant_message("You start abducting [target] into [src].")
	chassis.visible_message("[chassis] starts abducting [target] into \the [src].")
	var/C = chassis.loc
	var/T = target.loc
	animate(chassis, pixel_y = 16, time = 3, easing = SINE_EASING)
	animate(target, pixel_y = 16, time = 5 SECONDS)
	chassis.underlays.Cut()
	chassis.underlays += image(icon, chassis, "abductor_beam", pixel_y = -10)
	playsound(chassis.loc, 'sound/mecha/abduct.ogg', 100, 1)
	abducting = target
	start_cooldown()
	addtimer(new /callback(src, nameof(src::abductor_finished()), target, C, T), equip_cooldown)
	return 1

/// Finishes abducting the target after the cooldown, if both held still.
/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/proc/abductor_finished(mob/living/target, turf/chassis_loc, turf/target_loc)
	set_ready_state(1)
	if(abducting != target) //called off by abductor_abort()
		return
	abducting = null
	if(!chassis || QDELETED(target) || chassis.loc != chassis_loc || target.loc != target_loc)
		abductor_reset_anim(target)
		return
	if(occupant)
		occupant_message("<span class='warning'>The ship is already occupied!</span>")
		abductor_reset_anim(target)
		return
	target.forceMove(src)
	target.reset_view(src)
	target.sleeping = 30
	target.pixel_y = initial(target.pixel_y)
	occupant = target
	pr_mech_abductor.start()
	occupant_message("<span class='notice'>[target] was successfully loaded into [src]</span>.")
	chassis.visible_message("[chassis] loads [target] into [src].")
	log_message("[target] loaded.")
	abductor_reset_anim(target)

/// Puts the abductor and its target back on the floor visually.
/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/proc/abductor_reset_anim(atom/target)
	if(chassis)
		chassis.underlays.Cut()
		animate(chassis, pixel_y = 0, time = 1, easing = SINE_EASING)
	if(target && !QDELETED(target))
		animate(target, pixel_y = 0, time = 1)

/// Calls off an abduction that is still under way, while the chassis is still known.
/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/proc/abductor_abort()
	if(!abducting)
		return
	abductor_reset_anim(abducting)
	abducting = null

/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/get_equip_info()
	var/output = ..()
	if(output)
		return "[output] <br />\[Occupant: [occupant ? "[occupant] (Health: [occupant.health]%)" : "none"]\]<br />|<a href='?src=\ref[src];eject=1'>Eject</a>|"
	return

/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/get_tgui_controls()
	return list(
		"readouts" = list(
			tgui_readout("Occupant", occupant ? "[occupant]" : "None", !occupant),
			tgui_readout("Health", occupant ? "[occupant.health]%" : "N/A", occupant && occupant.health <= 0),
		),
		"buttons" = list(
			tgui_button("eject", "Eject occupant", "eject", list("eject" = 1), FALSE, !occupant),
		),
	)

/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/Topic(href,href_list)
	if(..())
		return TRUE
	var/datum/topic_input/topic_filter = new /datum/topic_input(href,href_list)
	if(topic_filter.get("eject"))
		go_out()
	return

/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/alt_action()
	if(occupant)
		go_out()
	else
		for(var/mob/living/L in chassis.loc)
			if(action(L))
				return

/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/detach()
	if(occupant)
		occupant_message("Unable to detach [src] - equipment occupied.")
		return
	abductor_abort()
	pr_mech_abductor.stop()
	return ..()

/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/proc/go_out()
	if(!occupant)
		return
	pr_mech_abductor.stop()
	occupant.forceMove(get_turf(src))
	occupant_message("[occupant] ejected.")
	log_message("[occupant] ejected.")
	occupant.reset_view()
	occupant = null
	return 1

/datum/global_iterator/mech_abductor/process(var/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/A)
	if(!A.chassis)
		A.set_ready_state(1)
		return stop()
	if(!A.chassis.has_charge(A.energy_drain))
		A.set_ready_state(1)
		A.log_message("Deactivated.")
		A.occupant_message("[A] deactivated - no power.")
		A.go_out()
		return stop()
	A.chassis.use_power(A.energy_drain)
	A.update_equip_info()
	if(A.occupant)
		A.occupant.sleeping = 30
	return

/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober
	multi_equipment = FALSE
	name = "\improper Carbon Prober"
	desc = "Carbon Prober."
	icon_state = "mecha_prober"
	origin_tech = Tc_PROGRAMMING + "=2;" + Tc_ALIEN + "=3"
	energy_drain = 20
	range = MELEE
	equipment_slot = MECHA_SLOT_SPECIAL
	reliability = 1000
	equip_cooldown = 20
	var/obj/item/probe_item = null
	var/probing = 0

/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober/can_attach(obj/mecha/M, mob/user)
	if(!..())
		return FALSE
	var/obj/item/mecha_parts/mecha_equipment/E = M.get_equipment(/obj/item/mecha_parts/mecha_equipment/anticcw_armor_booster)
	if(E)
		if(user)
			user.show_message("<span class='warning'>\The [src] can't work alongside \the [E].</span>")
		return FALSE
	return TRUE

/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober/detach()
	if(probe_item)
		probe_item.forceMove(get_turf(src))
		probe_item = null
	..()
	return

/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober/Destroy()
	if(probe_item)
		probe_item.forceMove(get_turf(src))
		probe_item = null
	..()

/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober/on_mech_attackby(obj/item/weapon/W as obj, mob/user as mob)
	if(!chassis.operation_allowed(user))
		to_chat(user, "<span class='warning'>Access Denied.</span>")
		chassis.log_append_to_last("Permission denied.")
		return TRUE
	if(probe_item)
		to_chat(user,"<span class='warning'>There is already \a [probe_item] in the prober.</span>")
		return TRUE
	if(W.w_class > 2)
		to_chat(user,"<span class='warning'>This item is too big for the prober.</span>")
		return TRUE
	if(user.drop_item(W,src))
		probe_item = W
		to_chat(user,"<span class='notice'>You add \a [probe_item] to the prober.</span>")
	return TRUE

/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober/action(atom/target)
	if(target == chassis)
		alt_action()

/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober/alt_action()
	if(probing)
		return
	if(!action_checks(chassis))
		return
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/abd = locate() in chassis.equipment
	if(!abd)
		occupant_message("No abductor to capture probees with.")
		return
	if(!abd.occupant)
		occupant_message("No occupant in abductor.")
		return
	if(ishuman(abd.occupant))
		if(!probe_item)
			occupant_message("No item loaded into probe.")
			return
		var/mob/living/carbon/human/H = abd.occupant
		var/datum/organ/external/chest/affected = H.get_organ(LIMB_GROIN) // the crew gets an anal probe
		if(affected.hidden)
			occupant_message("Probe space already occupied.")
			return
		occupant_message("Beginning probal of [probe_item] into rectal cavity.")
		probing = 1
		var/delay_mult = 2.5
		start_cooldown(delay_mult)
		addtimer(new /callback(src, nameof(src::probe_human_finished()), H, affected, abd), equip_cooldown * delay_mult)
	else
		probing = 1
		chassis.visible_message("<span class='danger'>[chassis] makes some grinding noises!</span>")
		playsound(chassis.loc, 'sound/machines/ya_dun_clucked.ogg', 50, 1)
		start_cooldown()
		addtimer(new /callback(src, nameof(src::probe_cattle_finished()), abd.occupant, abd), equip_cooldown)

/// Finishes probing a human after the cooldown.
/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober/proc/probe_human_finished(mob/living/carbon/human/H, datum/organ/external/chest/affected, obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/abd)
	set_ready_state(1)
	if(!chassis)
		probing = 0
		return
	if(QDELETED(H) || QDELETED(abd) || abd.occupant != H) //ejected or swapped during the wait
		occupant_message("Probe failure: Occupant missing.")
		probing = 0
		return
	if(!probe_item)
		occupant_message("Probe failure: Probe item missing.")
		probing = 0
		return
	if(!affected || QDELETED(affected))
		occupant_message("Probe failure: Implant area not found.")
		probing = 0
		return
	occupant_message("Probing complete.")
	affected.hidden = probe_item
	probe_item.forceMove(H)
	if(istype(probe_item, /obj/item/weapon/implant))
		var/obj/item/weapon/implant/timp = probe_item
		timp.insert(H, affected.name, chassis.occupant)
	affected.cavity = 0
	probe_item = null
	abd.go_out()
	probing = 0

/// Finishes probing cattle after the cooldown.
/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober/proc/probe_cattle_finished(mob/living/target, obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/abd)
	set_ready_state(1)
	if(!chassis)
		probing = 0
		return
	if(target && !QDELETED(target) && abd && abd.occupant == target)
		target.adjustBruteLoss(target.maxHealth) // the thing UFOs do to cattle
	if(abd && !QDELETED(abd))
		abd.go_out()
	probing = 0
