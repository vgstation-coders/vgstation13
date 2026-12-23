// Mecha equipment: bolas launcher (split out of weapons.dm).

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/bolas
	name = "\improper PCMK-6 Bolas Launcher"
	icon_state = "mecha_bolas"
	projectile = /obj/item/weapon/legcuffs/bolas/mech
	fire_sound = 'sound/weapons/whip.ogg'
	max_projectiles = 10
	missile_speed = 1
	missile_range = 30
	projectile_energy_cost = 50
	feed_calibers = null
	feed_capacity = 0
	equip_cooldown = 10

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/bolas/action(target)
	if(!action_checks(target))
		return
	set_ready_state(0)
	var/obj/item/weapon/legcuffs/bolas/mech/M = new projectile(chassis.loc)
	playsound(chassis, fire_sound, 50, 1)
	var/originaltarget = target
	M.throw_at(target, missile_range, missile_speed)
	playsound(src,'sound/weapons/whip.ogg', 20, 1) //because mechs play the sound anyways
	projectiles--
	log_message("Fired from [src.name], targeting [originaltarget].")
	message_admins("[key_name_and_info(chassis.occupant)] fired \a [src] towards [originaltarget] ([formatJumpTo(chassis)])",0,1)
	log_attack("[key_name(chassis.occupant)] fired \a [src] from [chassis] towards [originaltarget] ([formatLocation(chassis)])")
	start_cooldown()
	return

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/bolas/restrainment
	name = "\improper PCMK-7 Restrainment Module"
	desc = "This upgraded version of the PCMK-6 is capable of applying handcuffs as well as launching bolas."
	range = MELEE | RANGED

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/bolas/restrainment/action(target)
	if(!action_checks(target))
		return
	if(loc.Adjacent(target) && istype(target, /mob/living/carbon))
		var/obj/mecha/M = loc
		if(!istype(M))
			return ..()
		var/mob/living/carbon/human/user = M.occupant
		if(!istype(user))
			return ..()

		var/mob/living/carbon/C = target
		if(ishuman(C))
			var/mob/living/carbon/human/H = C
			if (!H.has_organ_for_slot(slot_handcuffed))
				to_chat(user, "<span class='danger'>\The [C] needs at least two wrists before you can cuff them together!</span>")
				return

		playsound(src, 'sound/weapons/handcuffs.ogg', 30, 1, -2)
		user.visible_message("<span class='danger'>\The [M] is trying to handcuff \the [C]!</span>",
							 "<span class='danger'>You try to handcuff \the [C]!</span>")

		if(do_after(user, C, 3 SECONDS, 10, FALSE, TRUE))
			var/obj/item/weapon/handcuffs/cuffs = new(src)
			feedback_add_details("handcuffs", "H")

			user.visible_message("<span class='danger'>\The [M] has put \the [cuffs] on \the [C]!</span>")
			user.attack_log += text("\[[time_stamp()]\] <font color='red'>Has put \the [cuffs] on [C.name] ([C.ckey])</font>")
			C.attack_log += text("\[[time_stamp()]\] <font color='red'>Handcuffed with \the [cuffs] by [user.name] ([user.ckey])</font>")
			log_attack("[user.name] ([user.ckey]) has cuffed [C.name] ([C.ckey]) with \the [cuffs] while piloting \the [M]")

			C.equip_to_slot(cuffs, slot_handcuffed)
			projectiles--
	else
		..()
