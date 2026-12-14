// Mecha equipment: ballistic weapons (split out of weapons.dm).

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic
	name = "\improper General Ballistic Weapon"
	var/max_projectiles
	var/projectiles
	var/projectile_energy_cost
	var/rearmable = TRUE

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/initialize(mapload)
	. = ..()
	projectiles = max_projectiles

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/alt_action()
	rearm()

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/action_checks(atom/target)
	if(..())
		if(projectiles > 0)
			return 1
	return 0

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/get_equip_info()
	return "[..()]\[[src.projectiles]\][(src.projectiles < src.max_projectiles)?" - <a href='?src=\ref[src];rearm=1'>Rearm</a>":null]"

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/proc/rearm()
	if(projectiles < max_projectiles)
		var/projectiles_to_add = max_projectiles - projectiles
		while(chassis.get_charge() >= projectile_energy_cost && projectiles_to_add)
			projectiles++
			projectiles_to_add--
			chassis.use_power(projectile_energy_cost)
	send_byjax(chassis.occupant,"exosuit.browser","\ref[src]",src.get_equip_info())
	log_message("Rearmed [src.name].")
	to_chat(chassis.occupant, "<span class='notice'>Rearmed [src.name].</span>")
	return

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/Topic(href, href_list)
	if(..())
		return TRUE
	if (href_list["rearm"])
		src.rearm()
	return

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot
	name = "\improper LBX AC 10 \"Scattershot\""
	icon_state = "mecha_scatter"
	equip_cooldown = 20
	projectile = /obj/item/projectile/bullet/buckshot
	fire_sound = 'sound/weapons/shotgun.ogg'
	max_projectiles = 20
	projectile_energy_cost = 25
	var/projectiles_per_shot = 1
	var/deviation = 0.7  //the shots were perfectly accurate no matter what this was set to

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot/action(atom/target)
	if(!action_checks(target))
		return
	var/originaltarget = target
	var/turf/curloc = get_turf(chassis)
	var/turf/targloc = get_turf(target)
	if(!curloc || !targloc)
		return
//	var/target_x = targloc.x
//	var/target_y = targloc.y
//	var/target_z = targloc.z
//	targloc = null
	for(var/i=1 to min(projectiles, projectiles_per_shot))
//		targloc = locate(target_x+GaussRandRound(deviation,1),target_y+GaussRandRound(deviation,1),target_z)
		if(!targloc || targloc == curloc)
			break
		playsound(chassis, fire_sound, 80, 1)
		var/obj/item/projectile/A = new projectile(curloc)//new projectile(curloc)
		src.projectiles--
		A.firer = chassis.occupant
		A.original = target
		A.current = curloc
		A.starting = curloc
		A.yo = targloc.y - curloc.y
		A.xo = targloc.x - curloc.x
		set_ready_state(0)
		A.OnFired()
		A.process()
	log_message("Fired from [src.name], targeting [originaltarget].")
	message_admins("[key_name_and_info(chassis.occupant)] fired \a [src] towards [originaltarget] ([formatJumpTo(chassis)])",0,1)
	log_attack("[key_name(chassis.occupant)] fired \a [src] from [chassis] towards [originaltarget] ([formatLocation(chassis)])")
	start_cooldown()
	return

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg
	name = "\improper Ultra AC 2"
	icon_state = "mecha_uac2"
	equip_cooldown = 10
	projectile = /obj/item/projectile/bullet/weakbullet/mech
	fire_sound = 'sound/weapons/Gunshot_smg.ogg'
	max_projectiles = 300
	projectile_energy_cost = 20
	var/projectiles_per_shot = 3
//	var/deviation = 0.3

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/action(atom/target)
	if(!action_checks(target))
		return
	var/originaltarget = target
	var/turf/targloc = get_turf(target)
//	var/target_x = targloc.x
//	var/target_y = targloc.y
//	var/target_z = targloc.z
//	targloc = null
	spawn	for(var/i=1 to min(projectiles, projectiles_per_shot))
		if(!chassis)
			break
		var/turf/curloc = get_turf(chassis)
//		targloc = locate(target_x+GaussRandRound(deviation,1),target_y+GaussRandRound(deviation,1),target_z)
		if (!targloc || !curloc)
			continue
		if (targloc == curloc)
			continue

		playsound(chassis, fire_sound, 50, 1)
		var/obj/item/projectile/A = new projectile(curloc)
		src.projectiles--
		A.firer = chassis.occupant
		A.original = target
		A.current = curloc
		A.starting = curloc
		A.yo = targloc.y - curloc.y
		A.xo = targloc.x - curloc.x
		A.OnFired()
		A.process()
		sleep(2)
	set_ready_state(0)
	log_message("Fired from [src.name], targeting [originaltarget].")
	message_admins("[key_name_and_info(chassis.occupant)] fired \a [src] towards [originaltarget] ([formatJumpTo(chassis)])",0,1)
	log_attack("[key_name(chassis.occupant)] fired \a [src] from [chassis] towards [originaltarget] ([formatLocation(chassis)])")
	start_cooldown()
	return
