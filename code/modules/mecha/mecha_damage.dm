// Mecha subsystem: internal damage and incoming damage handling (split out of mecha.dm).

///////////////////////////////////
////////  Internal damage  ////////
///////////////////////////////////

/obj/mecha/proc/check_for_internal_damage(var/list/possible_int_damage,var/ignore_threshold=null)
	if(!islist(possible_int_damage) || isemptylist(possible_int_damage))
		return
	if(prob(20))
		if(ignore_threshold || src.health*100/initial(src.health)<src.internal_damage_threshold)
			for(var/T in possible_int_damage)
				if(internal_damage & T)
					possible_int_damage -= T
			var/int_dam_flag = safepick(possible_int_damage)
			if(int_dam_flag)
				setInternalDamage(int_dam_flag)
	if(prob(5))
		if(ignore_threshold || src.health*100/initial(src.health)<src.internal_damage_threshold)
			var/obj/item/mecha_parts/mecha_equipment/destr = safepick(equipment)
			if(destr)
				qdel(destr)
	return

/obj/mecha/proc/hasInternalDamage(int_dam_flag=null)
	return int_dam_flag ? internal_damage&int_dam_flag : internal_damage

/obj/mecha/proc/setInternalDamage(int_dam_flag)
	internal_damage |= int_dam_flag
	pr_internal_damage.start()
	log_append_to_last("Internal damage of type [int_dam_flag].",1)
	occupant << sound('sound/machines/warning.ogg',wait=0)
	return

/obj/mecha/proc/clearInternalDamage(int_dam_flag)
	internal_damage &= ~int_dam_flag
	switch(int_dam_flag)
		if(MECHA_INT_TEMP_CONTROL)
			occupant_message("<span class='notice'><b>Life support system reactivated.</b></span>")
			pr_int_temp_processor.start()
		if(MECHA_INT_FIRE)
			occupant_message("<span class='notice'><b>Internal fire extinquished.</b></span>")
		if(MECHA_INT_TANK_BREACH)
			occupant_message("<span class='notice'><b>Damaged internal tank has been sealed.</b></span>")
	return

////////////////////////////////////////
////////  Health related procs  ////////
////////////////////////////////////////

/obj/mecha/proc/take_flat_damage(amount, type="brute")
	if(amount)
		health -= amount
		update_health()
		log_append_to_last("Took [amount] points of damage.",1)
	return

/obj/mecha/take_damage(incoming_damage, damage_type = "brute", skip_break, mute)
	if(incoming_damage)
		var/damage = absorbDamage(incoming_damage, damage_type)
		health -= damage
		update_health()
		log_append_to_last("Took [damage] points of damage. Damage type: \"[damage_type]\".",1)
	return

/obj/mecha/proc/absorbDamage(damage,damage_type)
	return damage*(listgetindex(damage_absorption,damage_type) || 1)

/obj/mecha/proc/update_health()
	if(src.health > 0)
		spark(src, 2, FALSE)
	else
		wreck()

/// The exosuit is destroyed in play, by damage or by an explosion. It is deleted, which leaves its wreckage, and
/// an enclosed one may explode. An exosuit that is deleted any other way doesn't explode.
/obj/mecha/proc/wreck()
	if(QDELETED(src))
		return
	var/turf/T = get_turf(src)
	var/explodes = src.enclosed && prob(30) // no enclosed space no explosion :)
	qdel(src)
	if(explodes)
		explosion(T, 0, 0, 1, 3)

/// Logs an attack on the exosuit as one on its pilot, or on the exosuit itself if it's empty. Admins are only warned
/// about players attacking players.
/obj/mecha/proc/log_attacked_by(mob/attacker, what_done, object)
	if(!istype(attacker))
		return
	if(occupant)
		add_attacklogs(attacker, occupant, what_done, object, "piloting \the [src]", (attacker.ckey && occupant.ckey) ? TRUE : FALSE)
	else
		add_attacklogs(attacker, src, what_done, object, admin_warn = FALSE)

/obj/mecha/attack_hand(mob/living/user as mob, monkey = FALSE)
	if(monkey)
		src.log_message("Attack by paw. Attacker - [user].",1)
	else
		src.log_message("Attack by hand. Attacker - [user].",1)
	var/obj/item/mecha_parts/mecha_equipment/passive/rack/R = get_equipment(/obj/item/mecha_parts/mecha_equipment/passive/rack)
	if(R && operation_allowed(user))
		R.rack.AltClick(user)
		return
	user.do_attack_animation(src, user)
	if ((M_HULK in user.mutations) && !prob(src.deflect_chance))
		log_attacked_by(user, "punched")
		src.take_damage(15)
		src.check_for_internal_damage(list(MECHA_INT_TEMP_CONTROL,MECHA_INT_TANK_BREACH,MECHA_INT_CONTROL_LOST))
		user.visible_message("<span class='red'><b>[user] hits [src.name], doing some damage.</b></span>", "<span class='red'><b>You hit [src.name] with all your might. The metal creaks and bends.</b></span>")
	else
		user.visible_message("<span class='red'><b>[user] hits [src.name]. Nothing happens.</b></span>","<span class='red'><b>You hit [src.name] with no visible effect.</b></span>")
		src.log_append_to_last("Armor saved.")

	user.delayNextAttack(10)

/obj/mecha/attack_paw(mob/user as mob)
	return src.attack_hand(user, TRUE)

/obj/mecha/attack_alien(mob/living/user as mob)
	user.do_attack_animation(src, user)
	src.log_message("Attack by alien. Attacker - [user].",1)
	log_attacked_by(user, "slashed")
	if(!prob(src.deflect_chance))
		src.take_damage(15)
		src.check_for_internal_damage(list(MECHA_INT_TEMP_CONTROL,MECHA_INT_TANK_BREACH,MECHA_INT_CONTROL_LOST))
		playsound(src, 'sound/weapons/slash.ogg', 50, 1, -1)
		to_chat(user, "<span class='warning'>You slash at the armored suit!</span>")
		visible_message("<span class='warning'>The [user] slashes at [src.name]'s armor!</span>")
	else
		src.log_append_to_last("Armor saved.")
		playsound(src, 'sound/weapons/slash.ogg', 50, 1, -1)
		to_chat(user, "<span class='good'>Your claws had no effect!</span>")
		src.occupant_message("<span class='notice'>The [user]'s claws are stopped by the armor.</span>")
		visible_message("<span class='notice'>The [user] rebounds off [src.name]'s armor!</span>")

	user.delayNextAttack(10)

/obj/mecha/attack_animal(mob/living/simple_animal/user as mob)
	user.do_attack_animation(src, user)
	src.log_message("Attack by simple animal. Attacker - [user].",1)
	if(user.melee_damage_upper == 0)
		user.emote("[user.friendly] [src]")
	else
		add_logs(user, occupant || src, "attacked", admin = user.ckey ? TRUE : FALSE, addition = occupant ? "(piloting \the [src])" : null) //Only add this to the server logs if they're controlled by a player.
		if(!prob(src.deflect_chance))
			var/damage = rand(user.melee_damage_lower, user.melee_damage_upper)
			src.take_damage(damage)
			src.check_for_internal_damage(list(MECHA_INT_TEMP_CONTROL,MECHA_INT_TANK_BREACH,MECHA_INT_CONTROL_LOST))
			visible_message("<span class='warning'><B>[user]</B> [user.attacktext] [src]!</span>")
			user.attack_log += text("\[[time_stamp()]\] <font color='red'>attacked [src.name]</font>")
		else
			src.log_append_to_last("Armor saved.")
			playsound(src, 'sound/weapons/slash.ogg', 50, 1, -1)
			src.occupant_message("<span class='notice'>The [user]'s attack is stopped by the armor.</span>")
			visible_message("<span class='notice'>The [user] rebounds off [src.name]'s armor!</span>")
			user.attack_log += text("\[[time_stamp()]\] <font color='red'>attacked [src.name]</font>")
	user.delayNextAttack(10)

/obj/mecha/hitby(atom/movable/A as mob|obj) //wrapper
	. = ..()
	if(.)
		return
	src.log_message("Hit by [A].",1)
	if(isobj(A) && A.fingerprintslast)
		var/client/assailant = directory[ckey(A.fingerprintslast)]
		log_attacked_by(assailant?.mob, "hit", "thrown [A.name], which they touched last")
	var/handled = FALSE
	for(var/obj/item/mecha_parts/mecha_equipment/E in equipment)
		if(E.on_mech_hitby(A))
			handled = TRUE
			break
	if(!handled)
		default_hitby(A)

/obj/mecha/proc/default_hitby(atom/movable/A)
	if(istype(A, /obj/item/mecha_parts/mecha_tracking) && !tracking && prob(25))
		A.forceMove(src)
		tracking = A
		src.visible_message("The [A] fastens firmly to [src].")
		return
	if(prob(src.deflect_chance) || istype(A, /mob))
		src.occupant_message("<span class='notice'>The [A] bounces off the armor.</span>")
		src.visible_message("The [A] bounces off the [src.name] armor")
		src.log_append_to_last("Armor saved.")
		if(istype(A, /mob/living))
			var/mob/living/M = A
			M.take_organ_damage(10)
	else if(istype(A, /obj))
		var/obj/O = A
		if(O.throwforce)
			src.take_damage(O.throwforce)
			src.check_for_internal_damage(list(MECHA_INT_TEMP_CONTROL,MECHA_INT_TANK_BREACH,MECHA_INT_CONTROL_LOST))
	return

/obj/mecha/bullet_act(var/obj/item/projectile/Proj) //wrapper
	log_attacked_by(Proj.firer, "shot", Proj)
	if(!enclosed && occupant && !silicon_pilot)
		if(prob(75))
			occupant.bullet_act(Proj)
			visible_message("<span class='warning'>[occupant] is hit by \the [Proj]!")
			Proj.on_hit(src,2)
			return PROJECTILE_COLLISION_DEFAULT
	src.log_message("Hit by projectile. Type: [Proj.name]([Proj.flag]).",1)
	var/handled = FALSE
	for(var/obj/item/mecha_parts/mecha_equipment/E in equipment)
		if(E.on_mech_bullet_act(Proj))
			handled = TRUE
			break
	if(!handled)
		default_bullet_act(Proj)
	return ..()

/obj/mecha/proc/default_bullet_act(var/obj/item/projectile/Proj)
	if(prob(src.deflect_chance) && !is_type_in_list(Proj, never_deflect))
		src.occupant_message("<span class='notice'>The armor deflects incoming projectile.</span>")
		src.visible_message("<span class='warning'>\The [src.name] armor deflects the projectile.</span>")
		src.log_append_to_last("Armor saved.")
		return
	var/ignore_threshold
	if(Proj.flag == "taser")
		use_power(200)
		return
	if(istype(Proj, /obj/item/projectile/beam/pulse))
		ignore_threshold = 1
	src.take_damage(Proj.damage, damage_type = Proj.flag)
	src.check_for_internal_damage(list(MECHA_INT_FIRE,MECHA_INT_TEMP_CONTROL,MECHA_INT_TANK_BREACH,MECHA_INT_CONTROL_LOST,MECHA_INT_SHORT_CIRCUIT),ignore_threshold)
	Proj.on_hit(src)
	return

/obj/mecha/ex_act(severity)
	src.log_message("Affected by explosion of severity: [severity].",1)
	if(prob(src.deflect_chance))
		severity++
		src.log_append_to_last("Armor saved, changing severity to [severity].")
	switch(severity)
		if(1.0)
			wreck()
		if(2.0)
			if (prob(30))
				wreck()
			else
				src.take_damage(initial(src.health)/2)
				src.check_for_internal_damage(list(MECHA_INT_FIRE,MECHA_INT_TEMP_CONTROL,MECHA_INT_TANK_BREACH,MECHA_INT_CONTROL_LOST,MECHA_INT_SHORT_CIRCUIT),1)
		if(3.0)
			src.take_damage(initial(src.health)/5)
			src.check_for_internal_damage(list(MECHA_INT_FIRE,MECHA_INT_TEMP_CONTROL,MECHA_INT_TANK_BREACH,MECHA_INT_CONTROL_LOST,MECHA_INT_SHORT_CIRCUIT),1)
	return

/*Will fix later -Sieve
/obj/mecha/attack_blob(mob/user as mob)
	src.log_message("Attack by blob. Attacker - [user].",1)
	if(!prob(src.deflect_chance))
		src.take_damage(6)
		src.check_for_internal_damage(list(MECHA_INT_TEMP_CONTROL,MECHA_INT_TANK_BREACH,MECHA_INT_CONTROL_LOST))
		playsound(src, 'sound/effects/blobattack.ogg', 50, 1, -1)
		to_chat(user, "<span class='warning'>You smash at the armored suit!</span>")
		for (var/mob/V in viewers(src))
			if(V.client && !(V.blinded))
				V.show_message("<span class='warning'>The [user] smashes against [src.name]'s armor!</span>", 1)
	else
		src.log_append_to_last("Armor saved.")
		playsound(src, 'sound/effects/blobattack.ogg', 50, 1, -1)
		to_chat(user, "<span class='good'>Your attack had no effect!</span>")
		src.occupant_message("<span class='notice'>The [user]'s attack is stopped by the armor.</span>")
		for (var/mob/V in viewers(src))
			if(V.client && !(V.blinded))
				V.show_message("<span class='notice'>The [user] rebounds off the [src.name] armor!</span>", 1)
	return
*/

/obj/mecha/blob_act()
	take_damage(30, damage_type = "brute")
	return

/obj/mecha/emp_act(severity)
	if(get_charge())
		cell.emp_act(severity*1.25)
		take_damage(50 / severity, damage_type = "energy")
	src.log_message("EMP detected",1)
	check_for_internal_damage(list(MECHA_INT_FIRE,MECHA_INT_TEMP_CONTROL,MECHA_INT_CONTROL_LOST,MECHA_INT_SHORT_CIRCUIT),1)
	// Outside the cell check, so an empty cell doesn't spare the card.
	integratedpai?.emp_act(severity)
	for(var/obj/item/mecha_parts/mecha_equipment/M in equipment)
		M.emp_act(severity)
	return

/obj/mecha/fire_act(datum/gas_mixture/air, exposed_temperature, exposed_volume)
	if(exposed_temperature>src.max_temperature)
		src.log_message("Exposed to dangerous temperature.",1)
		src.take_damage(5, damage_type = "fire")
		src.check_for_internal_damage(list(MECHA_INT_FIRE, MECHA_INT_TEMP_CONTROL))

	if(enclosed)// || mecha_flags & SILICON_PILOT)
		return
	for(var/mob/living/cookedalive as anything in occupant)
		if(cookedalive.fire_stacks < 5)
			cookedalive.adjust_fire_stacks(1)
			cookedalive.ignite()

	return

/obj/mecha/proc/default_attackby(obj/item/weapon/W as obj, mob/living/user as mob)
	user.delayNextAttack(8)
	user.do_attack_animation(src, W)
	src.log_message("Attacked by [W]. Attacker - [user]")
	log_attacked_by(user, "attacked", W)
	if(prob(src.deflect_chance))
		to_chat(user, "<span class='attack'>\The [W] bounces off [src.name] armor.</span>")
		src.log_append_to_last("Armor saved.")
/*
		for (var/mob/V in viewers(src))
			if(V.client && !(V.blinded))
				V.show_message("The [W] bounces off [src.name] armor.", 1)
*/
	else
		src.occupant_message("<span class='red'><b>[user] hits [src] with [W].</b></span>")
		user.visible_message("<span class='red'><b>[user] hits [src] with [W].</b></span>", "<span class='red'><b>You hit [src] with [W].</b></span>")
		src.take_damage(W.force, damage_type = W.damtype)
		src.check_for_internal_damage(list(MECHA_INT_TEMP_CONTROL,MECHA_INT_TANK_BREACH,MECHA_INT_CONTROL_LOST))
	return

/obj/mecha/proc/get_remaining_equipment_slots()
	if(equipment.len >= max_equip)
		return 0
	return max_equip - equipment.len

/obj/mecha/proc/is_killdozer()
	for(var/obj/I in equipment)
		if(istype(I, /obj/item/mecha_parts/mecha_equipment/passive/killdozer_kit))
			return TRUE
	return FALSE
