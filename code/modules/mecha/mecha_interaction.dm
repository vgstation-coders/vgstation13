//////////////////////
////// AttackBy //////
//////////////////////

/obj/mecha/attackby(obj/item/weapon/W as obj, mob/user as mob)
	if(istype(W, /obj/item/device/paicard))
		try_insert_pai(W, user)
		return
	if(istype(W, /obj/item/device/mmi))
		var/device_name = "MMI"
		if(istype(W, /obj/item/device/mmi/posibrain))
			device_name = "positronic"
		if(mmi_move_inside(W, user))
			to_chat(user, "[src]-[device_name] interface initialized successfully")
		else
			to_chat(user, "[src]-[device_name] interface initialization failed.")
		return

	if(istype(W, /obj/item/mecha_parts/mecha_equipment))
		var/obj/item/mecha_parts/mecha_equipment/E = W
		if(!is_killdozer() && !E.can_attach(src, user))
			return
		if(!get_remaining_equipment_slots())
			to_chat(user, "<span class='warning'>\The [src] has no free equipment mounts.</span>")
			return
		if(user.drop_item(W))
			E.attach(src)
			user.visible_message("[user] attaches \the [W] to \the [src].", "You attach \the [W] to \the [src].")
			playsound(src, 'sound/items/Deconstruct.ogg', 50, 1)
		return
	if(istype(W, /obj/item/weapon/card/id)||istype(W, /obj/item/device/pda))
		if(add_req_access || maint_access)
			if(internals_access_allowed(usr))
				var/obj/item/weapon/card/id/id_card
				if(istype(W, /obj/item/weapon/card/id))
					id_card = W
				else
					var/obj/item/device/pda/pda = W
					id_card = pda.id
				output_maintenance_dialog(id_card, user)
				return
			else
				to_chat(user, "<span class='warning'>Invalid ID: Access denied.</span>")
		else
			to_chat(user, "<span class='warning'>Maintenance protocols disabled by operator.</span>")
	else if(W.is_wrench(user))
		if(state==STATE_BOLTSEXPOSED)
			state = STATE_BOLTSOPENED
			to_chat(user, "You undo the securing bolts.")
			mech_maints_ready = TRUE
			W.playtoolsound(src, 50)
		else if(state==STATE_BOLTSOPENED)
			state = STATE_BOLTSEXPOSED
			mech_maints_ready = FALSE
			to_chat(user, "You tighten the securing bolts.")
			W.playtoolsound(src, 50)
		return
	else if(iscrowbar(W))
		if(state==STATE_BOLTSOPENED)
			var/list/removable_components = list()
			if(cell)
				removable_components += "power cell"
			if(tracking)
				removable_components += "exosuit tracking beacon"
			if(electropack)
				removable_components += "electropack"
			var/list/pryable_parts = list()
			for(var/obj/item/mecha_parts/mecha_equipment/E in equipment)
				var/list/parts = E.get_pryable_parts()
				for(var/part_name in parts)
					removable_components += part_name
					pryable_parts[part_name] = parts[part_name]
			var/obj/remove = input(user, "Which component do you want to pry out?", "Remove Component") as null|anything in removable_components
			if(!remove)
				return
			switch(remove)
				if ("power cell")
					if(!cell)
						return
					cell.forceMove(loc)
					mech_parts.Remove(cell)
					cell = null
				if ("exosuit tracking beacon")
					if(!tracking)
						return
					tracking.forceMove(loc)
					mech_parts.Remove(tracking)
					tracking = null
				if ("electropack")
					if(!electropack)
						return
					electropack.forceMove(loc)
					mech_parts.Remove(electropack)
					electropack = null
				else
					var/obj/part = pryable_parts[remove]
					var/obj/item/mecha_parts/mecha_equipment/E = part?.loc
					if(!(E in equipment))
						return
					part.forceMove(loc)
					E.on_part_pried(part)
			playsound(src, 'sound/items/Deconstruct.ogg', 50, 1)
			to_chat(user, "<span class='notice'>You pry out \the [remove] from \the [src].</span>")
			src.log_message("Internal component removed - [remove]")
		return
	else if(istype(W, /obj/item/stack/cable_coil))
		if(state == STATE_BOLTSOPENED && hasInternalDamage(MECHA_INT_SHORT_CIRCUIT))
			var/obj/item/stack/cable_coil/CC = W
			if(CC.amount > 1)
				CC.use(2)
				clearInternalDamage(MECHA_INT_SHORT_CIRCUIT)
				to_chat(user, "You replace the fused wires.")
			else
				to_chat(user, "There's not enough wire to finish the task.")
		return
	else if(W.is_screwdriver(user))
		if(hasInternalDamage(MECHA_INT_TEMP_CONTROL))
			clearInternalDamage(MECHA_INT_TEMP_CONTROL)
			to_chat(user, "You repair the damaged temperature controller.")
		return
	else if(istype(W, /obj/item/weapon/cell))
		if(state==STATE_BOLTSOPENED)
			if(!cell)
				if(user.drop_item(W, src))
					to_chat(user, "You install the powercell.")
					cell = W
					mech_parts.Add(cell)
					log_message("Powercell installed.")
			else
				to_chat(user, "There's already a powercell installed.")
		return
	else if(istype(W, /obj/item/mecha_parts/mecha_tracking))
		if(state==STATE_BOLTSOPENED)
			if(!tracking)
				if(user.drop_item(W, src))
					to_chat(user, "You install the tracking beacon and safeties.")
					tracking = W
					mech_parts.Add(tracking)
					log_message("Exosuit tracking beacon installed.")
			else
				to_chat(user, "There's already a tracking beacon installed.")
		return
	else if(istype(W, /obj/item/device/radio/electropack))
		if(state==STATE_BOLTSOPENED)
			if(!electropack)
				if(user.drop_item(W, src))
					to_chat(user, "You rig the electropack to the cockpit.")
					electropack = W
					mech_parts.Add(electropack)
					log_message("Emergency ejection routines installed.") //not exactly a legitimate upgrade!
			else
				to_chat(user, "There's already an electropack installed.")
		return

	else if(iswelder(W) && user.a_intent != I_HURT)
		var/obj/item/tool/weldingtool/WT = W
		if (WT.remove_fuel(0,user))
			if (hasInternalDamage(MECHA_INT_TANK_BREACH))
				clearInternalDamage(MECHA_INT_TANK_BREACH)
				to_chat(user, "<span class='notice'>You repair the damaged gas tank.</span>")
		else
			return
		if(src.health<initial(src.health))
			to_chat(user, "<span class='notice'>You repair some damage to [src.name].</span>")
			src.health += min(10, initial(src.health)-src.health)
		else
			to_chat(user, "The [src.name] is at full integrity")
		return

	else
		if(state == STATE_BOLTSOPENED)
			for(var/obj/item/mecha_parts/mecha_equipment/E in equipment)
				if(E.on_mech_maintenance_attackby(W, user))
					return
		var/handled = FALSE
		for(var/obj/item/mecha_parts/mecha_equipment/E in equipment)
			if(E.on_mech_attackby(W, user))
				handled = TRUE
				break
		// A module that takes the item goes before one that takes the hit.
		if(!handled)
			for(var/obj/item/mecha_parts/mecha_equipment/E in equipment)
				if(E.on_mech_melee_hit(W, user))
					handled = TRUE
					break
		if(!handled)
			default_attackby(W, user)
/*
		src.log_message("Attacked by [W]. Attacker - [user]")
		if(prob(src.deflect_chance))
			to_chat(user, "<span class='warning'>The [W] bounces off [src.name] armor.</span>")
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
*/
	return

/*
/obj/mecha/attack_ai(var/mob/living/silicon/ai/user as mob)
	if(!istype(user, /mob/living/silicon/ai))
		return
	var/output = {"<b>Assume direct control over [src]?</b>
						<a href='?src=\ref[src];ai_take_control=\ref[user];duration=3000'>Yes</a><br>
						"}
	user << browse(output, "window=mecha_attack_ai")
	return
*/
