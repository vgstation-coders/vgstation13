// Mecha equipment: clarke switchtool (split out of tools.dm).

/obj/item/mecha_parts/mecha_equipment/tool/switchtool
	name = "\improper Exosuit-Mounted Engineering Switchtool"
	desc = "An exosuit-mounted Engineering switchtool. (Can be attached to: Engineering exosuits)"
	icon_state = "mecha_switchtool"
	origin_tech = Tc_MATERIALS + "=3;" + Tc_PROGRAMMING + "=3;" + Tc_POWERSTORAGE + "=2"
	equip_cooldown = 10
	energy_drain = 50
	range = MELEE|RANGED
	var/datum/global_iterator/pr_switchtool
	var/obj/item/weapon/switchtool/engineering/mech/switchtool

/obj/item/mecha_parts/mecha_equipment/tool/switchtool/can_attach(var/obj/mecha/working/clarke/M)
	if(..())
		if(istype(M))
			return 1

/obj/item/mecha_parts/mecha_equipment/tool/switchtool/initialize(mapload)
	. = ..()
	switchtool = new(src)
	pr_switchtool = new /datum/global_iterator/mecha_switchtool(list(src),0)
	pr_switchtool.set_delay(equip_cooldown)
	pr_switchtool.toggle()

/obj/item/mecha_parts/mecha_equipment/tool/switchtool/Destroy()
	QDEL_NULL(switchtool)
	QDEL_NULL(pr_switchtool)
	..()

/obj/item/mecha_parts/mecha_equipment/tool/switchtool/action(atom/target)
	if(switchtool.deployed)
		switchtool.preattack(target, chassis.occupant, chassis.Adjacent(target))
		chassis.use_power(energy_drain)

/obj/item/mecha_parts/mecha_equipment/tool/switchtool/Topic(href,href_list)
	if(..())
		return TRUE
	if(href_list["change"])
		if(switchtool.deployed)
			switchtool.attack_self(chassis.occupant)
		switchtool.attack_self(chassis.occupant)
	if(href_list["refill"])
		pr_switchtool.toggle()
		occupant_message("<span class='notice'>Automatic tool refilling activated.</span>")
	update_equip_info()

/obj/item/mecha_parts/mecha_equipment/tool/switchtool/alt_action()
	switchtool.attack_self(chassis.occupant)

/obj/item/mecha_parts/mecha_equipment/tool/switchtool/get_equip_info()
	return "[..()] Current tool: [switchtool.deployed ? "[switchtool.deployed]" : "None"] \[<a href='?src=\ref[src];change=0'>change</a>\] [pr_switchtool.active() ? "" : "\[<a href='?src=\ref[src];refill=0'>activate refilling</a>\]"]"

/obj/item/mecha_parts/mecha_equipment/tool/switchtool/get_tgui_controls()
	return list(
		"readouts" = list(
			tgui_readout("Tool", switchtool.deployed ? "[switchtool.deployed]" : "None"),
			tgui_readout("Auto-refill", pr_switchtool.active() ? "On" : "Off"),
		),
		"buttons" = list(
			tgui_button("change", "Change tool", "wrench", list("change" = 1)),
			tgui_button("refill", "Auto-refill", "sync", list("refill" = 1), pr_switchtool.active()),
		),
	)

/datum/global_iterator/mecha_switchtool/process(var/obj/item/mecha_parts/mecha_equipment/tool/switchtool/mech_switchtool)
	if(!mech_switchtool.chassis || mech_switchtool.chassis.hasInternalDamage(MECHA_INT_SHORT_CIRCUIT))
		if(mech_switchtool.chassis)
			mech_switchtool.occupant_message("<span class='warning'>Electrical systems compromised. Automatic tool refilling deactivated.</span>")
		stop()
		mech_switchtool.set_ready_state(1)
		return
	if(!mech_switchtool.chassis.get_charge())
		stop()
		mech_switchtool.set_ready_state(1)
		mech_switchtool.occupant_message("No powercell detected.")
		return
	for(var/obj/item/I in mech_switchtool.switchtool.stored_modules)
		if(iswelder(I))
			var/obj/item/tool/weldingtool/W = I
			if(W.reagents.total_volume <= W.max_fuel-10)
				W.reagents.add_reagent(FUEL, 10)
				mech_switchtool.chassis.use_power(mech_switchtool.energy_drain/2)
		else if(iscablecoil(I))
			var/obj/item/stack/cable_coil/C = I
			if(C.amount <= C.max_amount-5)
				C.add(5)
				mech_switchtool.chassis.use_power(mech_switchtool.energy_drain/2)
		else if(issolder(I))
			var/obj/item/tool/solder/S = I
			if(S.reagents.total_volume < S.max_fuel-5)
				S.reagents.add_reagent(SACID, 5)
				mech_switchtool.chassis.use_power(mech_switchtool.energy_drain)
		else if(issilicatesprayer(I))
			var/obj/item/device/silicate_sprayer/SI = I
			if(SI.reagents.total_volume < SI.max_silicate-5)
				SI.reagents.add_reagent(SILICATE, 5)
				mech_switchtool.chassis.use_power(mech_switchtool.energy_drain/2)
