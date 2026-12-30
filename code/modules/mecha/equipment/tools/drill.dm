/obj/item/mecha_parts/mecha_equipment/tool/drill
	name = "\improper Exosuit-Mounted Drill"
	desc = "This is the drill that'll pierce the heavens! (Can be attached to: Combat and Mining Exosuits)"
	icon_state = "mecha_drill"
	equip_cooldown = 45
	energy_drain = 10
	force = 15
	var/drill_level = MECHDRILL_LEVEL_BASIC

/obj/item/mecha_parts/mecha_equipment/tool/drill/proc/effects_pre(atom/target)
	playsound(target, 'sound/items/surgicaldrill.ogg', 100, 1)
	if(!istype(target, /mob/living))
		spark(target)

/obj/item/mecha_parts/mecha_equipment/tool/drill/proc/effects_post(atom/target)
	playsound(target, 'sound/mecha/mechdrill.ogg', 100, 1)
	if(!istype(target, /mob/living))
		spark(target)
	else
		playsound(target, pick('sound/effects/squelch1.ogg', 'sound/effects/flesh_squelch.ogg'), 100, 1)

/obj/item/mecha_parts/mecha_equipment/tool/drill/action(atom/target)
	if(!action_checks(target))
		return
	var/delay_mult = target.can_mech_drill(src)
	if(!delay_mult)
		target.mech_drill_refused(src)
		return
	set_ready_state(FALSE)
	chassis.visible_message("<span class='red'><b>[chassis] starts to drill [target]!</b></span>", "You hear a drill.")
	occupant_message("<span class='red'><b>You start to drill [target]!</b></span>")
	effects_pre(target)
	start_cooldown(delay_mult)
	addtimer(new /callback(src, nameof(src::drill_finished()), target, target.type, chassis.loc, target.loc, chassis.occupant), equip_cooldown * delay_mult)
	return TRUE

/// user is the pilot who started drilling. They may have climbed out since, so the chassis occupant is not read here.
/// target_type is what the target was then: a turf keeps its reference when it becomes another turf.
/obj/item/mecha_parts/mecha_equipment/tool/drill/proc/drill_finished(atom/target, target_type, turf/chassis_loc, turf/target_loc, mob/user)
	set_ready_state(TRUE)
	if(!chassis)
		return
	if(!QDELETED(target) && target.type == target_type && chassis_loc == chassis.loc && src == chassis.selected && target.loc == target_loc)
		target.mech_drill_act(MECHDRILL_SEVERITY, null, src, user)
	chassis.use_power(energy_drain)

/obj/item/mecha_parts/mecha_equipment/tool/drill/proc/report_drilled(atom/target, own_text, others_text, heard_text)
	if(!own_text)
		own_text = "You drill into \the [target]."
	if(!others_text)
		others_text = "\The [chassis] drills into \the [target]!"
	if(!heard_text)
		heard_text = "You hear a drill breaking something."
	log_message("Drilled through [target]")
	effects_post(target)
	occupant_message("<span class='red'><b>[own_text]</b></span>")
	chassis.visible_message("<span class='red'><b>[others_text]</b></span>", heard_text)

/obj/item/mecha_parts/mecha_equipment/tool/drill/proc/report_too_durable(atom/target)
	occupant_message("<span class='red'>\The [target] is too durable to drill through.</span>")

/obj/item/mecha_parts/mecha_equipment/tool/drill/proc/load_ore(list/ores, noun)
	if(!istype(chassis, /obj/mecha/working))
		return
	var/obj/mecha/working/W = chassis
	if(!W.hydraulic_clamp || !W.ore_box)
		return
	var/count = 0
	for(var/obj/item/stack/ore/ore in ores)
		if(W.ore_box.try_add_ore(ore))
			qdel(ore)
			count += ore.amount
	if(count)
		occupant_message("<span class='notice'>[count] [noun] successfully loaded into the cargo compartment.</span>")

/obj/item/mecha_parts/mecha_equipment/tool/drill/can_attach(obj/mecha/M as obj)
	if(..())
		if((istype(M, /obj/mecha/working) || istype(M, /obj/mecha/combat)) && !istype(M, /obj/mecha/working/clarke))
			return 1
	return 0

/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill
	name = "\improper Exosuit-Mounted Diamond Drill"
	desc = "This is an upgraded version of the drill that'll pierce the heavens! (Can be attached to: Combat and Mining Exosuits)"
	icon_state = "mecha_diamond_drill"
	origin_tech = Tc_MATERIALS + "=4;" + Tc_ENGINEERING + "=3"
	equip_cooldown = 15
	force = 15
	drill_level = MECHDRILL_LEVEL_DIAMOND

	//OBJECT
	//ORIENTED
	//PROGRAMMING

