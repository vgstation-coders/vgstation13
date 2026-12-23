// Mecha equipment: missile rack and munitions (split out of weapons.dm).

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack
	name = "\improper SRM-8 Missile Rack"
	icon_state = "mecha_missilerack"
	projectile = /obj/item/missile
	fire_sound = 'sound/weapons/rocket.ogg'
	max_projectiles = 8
	projectile_energy_cost = 1000
	equip_cooldown = 60
	stock_round_name = "missile"
	feed_calibers = list(ROCKETGRENADE = TRUE)
	feed_ammo_name = "rockets"
	feed_capacity = 4
	var/missile_speed = 2
	var/missile_range = 30

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/action(target)
	if(!action_checks(target))
		return
	var/originaltarget = target
	var/round_name = next_round_name()
	var/round_type = next_round_type()
	if(feed_ready())
		var/turf/curloc = get_turf(chassis)
		var/turf/targloc = get_turf(target)
		if(!curloc || !targloc || targloc == curloc)
			return
		var/obj/item/projectile/A = take_round(curloc)
		if(!A)
			return
		aim_and_fire(A, target, curloc, targloc)
	else
		var/obj/item/missile/M = new projectile(chassis.loc)
		M.primed = TRUE
		M.throw_at(target, missile_range, missile_speed)
		projectiles--
	playsound(chassis, fire_sound, fire_volume, TRUE)
	log_shot(originaltarget, round_name, round_type)
	start_cooldown()
	return

/obj/item/missile
	icon = 'icons/obj/grenade.dmi'
	icon_state = "missile"
	var/primed = null
	throwforce = 15

/obj/item/missile/throw_impact(atom/hit_atom)
	if(primed)
		explosion(hit_atom, 0, 1, 2)
		qdel(src)
	else
		..()
	return

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/flashbang
	name = "\improper SGL-6 Grenade Launcher"
	icon_state = "mecha_grenadelnchr"
	projectile = /obj/item/weapon/grenade/flashbang
	fire_sound = 'sound/weapons/grenadelauncher.ogg'
	max_projectiles = 6
	missile_speed = 1.5
	projectile_energy_cost = 800
	feed_calibers = null
	feed_capacity = 0
	equip_cooldown = 60
	var/det_time = 20
	var/obj/item/weapon/grenade/grenade
	var/can_pre_detonate = FALSE

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/flashbang/action(target)
	if(can_pre_detonate && grenade)
		grenade.prime(chassis.occupant)
		grenade = null
		return
	if(!action_checks(target))
		return
	set_ready_state(0)
	var/obj/item/weapon/grenade/G = new projectile(chassis.loc)
	grenade = G
	playsound(chassis, fire_sound, 50, 1)
	var/originaltarget = target
	G.throw_at(target, missile_range, missile_speed)
	projectiles--
	log_message("Fired from [src.name], targeting [originaltarget].")
	message_admins("[key_name_and_info(chassis.occupant)] fired \a [src] towards [originaltarget] ([formatJumpTo(chassis)])",0,1)
	log_attack("[key_name(chassis.occupant)] fired \a [src] from [chassis] towards [originaltarget] ([formatLocation(chassis)])")
	spawn(det_time)
		if(grenade)
			grenade = null
			G.prime(chassis.occupant)
	start_cooldown()
	return

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/flashbang/clusterbang//Because I am a heartless bastard -Sieve
	name = "\improper SOP-6 Grenade Launcher"
	projectile = /obj/item/weapon/grenade/flashbang/clusterbang

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/flashbang/clusterbang/limited/get_equip_info()//Limited version of the clusterbang launcher that can't reload
	return "<span style=\"color:[is_ready()?"#0f0":"#f00"];\">*</span>&nbsp;[chassis.selected==src?"<b>":"<a href='?src=\ref[chassis];select_equip=\ref[src]'>"][src.name][chassis.selected==src?"</b>":"</a>"]\[[src.projectiles]\]"

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/flashbang/clusterbang/limited
	rearmable = FALSE

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/flashbang/clusterbang/limited/rearm()
	return//Extra bit of security

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/flashbang/metalfoam
	name = "\improper Metal Foam Grenade Launcher"
	desc = "An exosuit-mounted Metal Foam Grenade Launcher. (Can be attached to: Engineering exosuits)"
	projectile = /obj/item/weapon/grenade/chem_grenade/metalfoam
	origin_tech = Tc_MATERIALS + "=3;" + Tc_MAGNETS + "=2;" + Tc_ENGINEERING + "=3"
	can_pre_detonate = TRUE
	equip_cooldown = 30
	range = RANGED | MELEE

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/flashbang/metalfoam/can_attach(var/obj/mecha/working/clarke/M)
	if(istype(M))
		return ..(M,TRUE)

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/flashbang/inflatable
	name = "\improper Inflatable Barrier Launcher"
	desc = "An exosuit-mounted Inflatable Barrier Launcher. (Can be attached to: Engineering exosuits)"
	projectile = /obj/item/weapon/grenade/inflatable
	origin_tech = Tc_MATERIALS + "=2;" + Tc_MAGNETS + "=1;" + Tc_PROGRAMMING + "=3;" + Tc_ENGINEERING + "=2"
	can_pre_detonate = TRUE
	equip_cooldown = 10
	range = RANGED | MELEE
	var/mode = 0
	var/inflatable_type = 0

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/flashbang/inflatable/Topic(href,href_list)
	if(..())
		return TRUE
	if(href_list["inflatable_type"])
		inflatable_type = !inflatable_type
		if(inflatable_type)
			projectile = /obj/item/weapon/grenade/inflatable/door
			occupant_message("Now set to launch inflatable doors.")
		else
			projectile = /obj/item/weapon/grenade/inflatable
			occupant_message("Now set to launch inflatable walls.")
	if(href_list["mode"])
		mode = !mode
		if(mode)
			occupant_message("Now set to deflate inflatable barriers.")
		else
			occupant_message("Now set to deploy inflatable barriers.")
	update_equip_info()

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/flashbang/inflatable/get_equip_info()
	return "[..()] \n[mode ? "" : "Current projectile: inflatable [inflatable_type ? "door" : "wall"]\[<a href='?src=\ref[src];inflatable_type=0'>change</a>\]"]\[<a href='?src=\ref[src];mode=0'>switch to [mode ? "deploy" : "deflate"] mode</a>\]"

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/flashbang/inflatable/get_tgui_controls()
	return list(
		"readouts" = list(
			tgui_readout("Projectile", inflatable_type ? "Door" : "Wall"),
			tgui_readout("Mode", mode ? "Deflate" : "Deploy"),
		),
		"buttons" = list(
			tgui_button("type", "Change projectile", "compress", list("inflatable_type" = 1)),
			tgui_button("mode", "Toggle mode", "sync", list("mode" = 1)),
		),
	)

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/flashbang/inflatable/action(target)
	if(mode)
		if(istype(target, /obj/structure/inflatable))
			if(!chassis.Adjacent(target))
				occupant_message("You must be next to \the [target] in order to deflate it.")
				return
			var/obj/structure/inflatable/I = target
			I.deflate()
		return
	else if(chassis.Adjacent(target))
		if(istype(target, /obj/structure/inflatable/door))
			var/obj/structure/inflatable/door/D = target
			D.toggle(chassis.occupant)
		if(isturf(target))
			..()
		return
	..()

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/flashbang/inflatable/can_attach(var/obj/mecha/working/clarke/M)
	if(istype(M))
		return ..(M,TRUE)
