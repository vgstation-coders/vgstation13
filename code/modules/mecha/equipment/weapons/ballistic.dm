// Mecha equipment: ballistic weapons (split out of weapons.dm).

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic
	name = "\improper General Ballistic Weapon"
	var/max_projectiles
	var/projectiles
	var/projectile_energy_cost
	var/rearmable = TRUE
	var/fire_volume = 50
	var/stock_round_name = "round"
	var/list/feed_calibers
	var/feed_capacity = 0
	var/feed_ammo_name
	/// The hopper holds a casing type and a count, not casings.
	var/feed_type
	var/feed_count = 0
	var/feed_held = FALSE
	var/feed_busy = FALSE

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/New()
	..()
	projectiles = max_projectiles

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/alt_action()
	rearm()

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/action_checks(atom/target)
	if(..())
		if(projectiles > 0 || feed_ready())
			return 1
	return 0

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/get_equip_info()
	return "[..()]\[[src.projectiles]\][(src.projectiles < src.max_projectiles)?" - <a href='?src=\ref[src];rearm=1'>Rearm</a>":null][get_feed_info()]"

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/proc/get_feed_info()
	if(!feed_capacity)
		return null
	if(!feed_count)
		return " \[Feed: empty\]"
	return " \[Feed: [feed_count]/[feed_capacity] [feed_round_name()]\] - <a href='?src=\ref[src];hold_feed=1'>[feed_held ? "Use" : "Hold"]</a> - <a href='?src=\ref[src];unload_feed=1'>Unload</a>"

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/get_tgui_controls()
	if(!feed_capacity)
		return ..()
	return list(
		"readouts" = list(
			tgui_readout("Feed", feed_count ? "[feed_count]/[feed_capacity] [feed_round_name()]" : "Empty"),
		),
		"buttons" = list(
			tgui_button("hold_feed", feed_held ? "Use feed" : "Hold feed", "pause", list("hold_feed" = TRUE), feed_held, !feed_count),
			tgui_button("unload_feed", "Unload feed", "eject", list("unload_feed" = TRUE), FALSE, !feed_count),
		),
	)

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
	if(href_list["hold_feed"])
		toggle_feed_held()
	if(href_list["unload_feed"])
		unload_feed()
	return

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/examine(mob/user)
	..()
	if(feed_capacity)
		to_chat(user, "<span class='info'>Its special feed hopper takes [feed_ammo_name]. It holds [feed_count ? "[feed_count] [feed_round_name()]\s" : "nothing"], out of [feed_capacity].</span>")

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/attackby(obj/item/W, mob/user)
	if(load_feed(W, user))
		return
	return ..()

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/attack_self(mob/user)
	if(!feed_count)
		return ..()
	var/unloaded_name = feed_round_name()
	var/unloaded = unload_feed()
	if(unloaded)
		to_chat(user, "<span class='notice'>You unload [unloaded] [unloaded_name]\s from \the [src].</span>")

// Leave it for another weapon that has room.
/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/on_mech_attackby(obj/item/W, mob/user)
	var/list/rounds = feed_rounds_in(W)
	if(!rounds.len)
		return FALSE
	if(!length(feed_takeable(rounds)))
		for(var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/other in chassis.equipment)
			if(other != src && length(other.feed_takeable(other.feed_rounds_in(W))))
				return FALSE
	return load_feed(W, user)

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/proc/feed_ready()
	return feed_count && !feed_held

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/proc/feed_rounds_in(obj/item/W)
	. = list()
	if(!feed_capacity)
		return
	var/list/candidates
	if(istype(W, /obj/item/ammo_casing))
		candidates = list(W)
	else if(istype(W, /obj/item/ammo_storage))
		var/obj/item/ammo_storage/magazine = W
		candidates = magazine.stored_ammo
	else if(istype(W, /obj/item/weapon/storage))
		var/obj/item/weapon/storage/box = W
		if(!box.storage_locked)
			candidates = box.contents
	for(var/obj/item/ammo_casing/AC in candidates)
		if(AC.BB && feed_calibers[AC.caliber])
			. += AC

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/proc/feed_takeable(list/rounds)
	. = list()
	var/kind = feed_type
	var/room = feed_capacity - feed_count
	for(var/obj/item/ammo_casing/AC in rounds)
		if(length(.) >= room)
			break
		if(!kind)
			kind = AC.type
		if(AC.type == kind)
			. += AC

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/proc/feed_insert(obj/item/W)
	var/list/taken = feed_takeable(feed_rounds_in(W))
	if(!taken.len)
		return 0
	var/obj/item/ammo_storage/magazine = W
	var/obj/item/weapon/storage/box = W
	for(var/obj/item/ammo_casing/AC in taken)
		feed_type = AC.type
		feed_count++
		if(istype(magazine))
			magazine.stored_ammo -= AC
		else if(istype(box))
			box.remove_from_storage(AC, src)
		qdel(AC)
	if(istype(magazine))
		magazine.update_icon()
	update_equip_info()
	return taken.len

/// TRUE if W was ammunition for this weapon, whether or not it went in.
/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/proc/load_feed(obj/item/W, mob/user)
	var/list/rounds = feed_rounds_in(W)
	if(!rounds.len)
		return FALSE
	if(feed_busy)
		to_chat(user, "<span class='warning'>Someone is already loading \the [src].</span>")
		return TRUE
	if(!length(feed_takeable(rounds)))
		if(feed_count >= feed_capacity)
			to_chat(user, "<span class='warning'>\The [src]'s hopper is full.</span>")
		else
			to_chat(user, "<span class='warning'>\The [src]'s hopper holds [feed_count] [feed_round_name()]\s. Unload it before loading another kind.</span>")
		return TRUE
	var/atom/holder = chassis || src
	if(istype(W, /obj/item/ammo_casing))
		if(!user.drop_item(W, src, failmsg = TRUE))
			return TRUE
	else
		feed_busy = TRUE
		user.visible_message("<span class='notice'>[user] starts feeding rounds from \the [W] into \the [holder].</span>", "<span class='notice'>You start feeding rounds from \the [W] into \the [src].</span>")
		var/finished = do_after(user, holder, MECHA_FEED_LOAD_TIME)
		feed_busy = FALSE
		if(!finished || QDELETED(src) || QDELETED(W))
			return TRUE
	var/loaded = feed_insert(W)
	if(loaded)
		playsound(holder, 'sound/weapons/magazine_load_click.ogg', MECHA_FEED_SOUND_VOLUME, TRUE)
		to_chat(user, "<span class='notice'>You load [loaded] [feed_round_name()]\s into \the [src].</span>")
		occupant_message(feed_loaded_notice(user, loaded))
		log_message("Loaded [loaded] [feed_round_name()]\s.")
		log_attack(feed_loaded_record(user, loaded))
	return TRUE

/// Attack log only: the pilot can read the exosuit log, so that one does not name the loader.
/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/proc/feed_loaded_record(mob/user, loaded)
	return "[key_name(user)] loaded [loaded] [feed_round_name()]\s ([feed_type]) into \a [src][chassis ? " on [chassis]" : ""] ([formatLocation(chassis || src)])"

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/proc/feed_loaded_notice(mob/user, loaded)
	var/mob/pilot = chassis?.occupant
	var/loader = "Someone"
	if(user && pilot && user.invisibility <= pilot.see_invisible)
		loader = "[user]"
	return "[loader] loaded [loaded] [feed_round_name()]\s into \the [src]."

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/proc/unload_feed()
	var/turf/T = get_turf(src)
	if(!feed_count || !T)
		return 0
	. = feed_count
	var/unloaded_name = feed_round_name()
	for(var/i in 1 to feed_count)
		new feed_type(T)
	feed_type = null
	feed_count = 0
	feed_held = FALSE
	occupant_message("Unloaded [.] [unloaded_name]\s.")
	log_message("Unloaded [.] [unloaded_name]\s.")
	update_equip_info()

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/proc/toggle_feed_held()
	if(!feed_count)
		return
	feed_held = !feed_held
	occupant_message(feed_held ? "Holding the special feed. Firing [stock_round_name]s." : "Firing [feed_round_name()]s from the special feed.")
	update_equip_info()

/// Casings with only the generic name are told apart by their description.
/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/proc/feed_round_name()
	var/obj/item/ammo_casing/casing = feed_type
	var/obj/item/ammo_casing/generic = /obj/item/ammo_casing
	if(initial(casing.name) != initial(generic.name))
		return initial(casing.name)
	var/static/regex/article = regex("^An? ")
	var/static/regex/full_stop = regex(@"( casing)?\.$")
	return full_stop.Replace(article.Replace(initial(casing.desc), ""), "")

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/proc/feed_projectile_type()
	var/obj/item/ammo_casing/casing = feed_type
	var/round_type = initial(casing.projectile_type)
	return ispath(round_type) ? round_type : text2path(round_type)

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/proc/next_round_name()
	return feed_ready() ? feed_round_name() : stock_round_name

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/proc/next_round_type()
	return feed_ready() ? feed_type : projectile

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/proc/take_round(atom/where)
	var/round_type
	if(feed_ready())
		round_type = feed_projectile_type()
		feed_count--
		if(!feed_count)
			feed_type = null
	else if(projectiles > 0)
		round_type = projectile
		projectiles--
	if(round_type)
		return new round_type(where)

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/proc/aim_and_fire(obj/item/projectile/A, atom/target, turf/curloc, turf/targloc)
	A.firer = chassis.occupant
	A.original = target
	A.current = curloc
	A.starting = curloc
	A.yo = targloc.y - curloc.y
	A.xo = targloc.x - curloc.x
	A.OnFired()
	A.process()

/// Carries the type because two shells can share a name.
/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/proc/describe_shot(round_name, round_type)
	return "\a [src] ([round_name], [round_type])"

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/proc/log_shot(atom/target, round_name, round_type)
	log_message("Fired from [src.name] ([round_name]), targeting [target].")
	message_admins("[key_name_and_info(chassis.occupant)] fired [describe_shot(round_name, round_type)] towards [target] ([formatJumpTo(chassis)])")
	log_attack("[key_name(chassis.occupant)] fired [describe_shot(round_name, round_type)] from [chassis] towards [target] ([formatLocation(chassis)])")

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot
	name = "\improper LBX AC 10 \"Scattershot\""
	icon_state = "mecha_scatter"
	equip_cooldown = 20
	projectile = /obj/item/projectile/bullet/buckshot
	fire_sound = 'sound/weapons/shotgun.ogg'
	fire_volume = 80
	max_projectiles = 20
	projectile_energy_cost = 25
	stock_round_name = "buckshot shell"
	feed_calibers = list(GAUGE12 = TRUE)
	feed_ammo_name = "12 gauge shells"
	feed_capacity = 16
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
	var/round_name = next_round_name()
	var/round_type = next_round_type()
	for(var/i=1 to projectiles_per_shot)
//		targloc = locate(target_x+GaussRandRound(deviation,1),target_y+GaussRandRound(deviation,1),target_z)
		if(!targloc || targloc == curloc)
			break
		var/obj/item/projectile/A = take_round(curloc)
		if(!A)
			break
		playsound(chassis, fire_sound, fire_volume, TRUE)
		aim_and_fire(A, target, curloc, targloc)
	log_shot(originaltarget, round_name, round_type)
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
	stock_round_name = "autocannon round"
	feed_calibers = list(POINT380 = TRUE)
	feed_ammo_name = ".380AUTO rounds"
	feed_capacity = 90
	var/projectiles_per_shot = 3
//	var/deviation = 0.3

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/action(atom/target)
	if(!action_checks(target))
		return
	log_shot(target, next_round_name(), next_round_type())
	fire_burst_round(target, get_turf(target), projectiles_per_shot)
	start_cooldown()
	return

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/proc/fire_burst_round(atom/target, turf/targloc, rounds_left)
	if(QDELETED(src) || !chassis)
		return
	var/turf/curloc = get_turf(chassis)
	if(targloc && curloc && targloc != curloc)
		var/obj/item/projectile/A = take_round(curloc)
		if(!A)
			return
		playsound(chassis, fire_sound, fire_volume, TRUE)
		aim_and_fire(A, target, curloc, targloc)
		update_equip_info()
	rounds_left--
	if(rounds_left)
		addtimer(new /callback(src, nameof(src::fire_burst_round()), target, targloc, rounds_left), MECHA_LMG_BURST_INTERVAL)
