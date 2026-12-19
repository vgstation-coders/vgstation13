// Mecha subsystem: the pAI slot as an exosuit pilot or co-pilot (split out of mecha.dm).
//
// The card lives in the framework slot (integratedpai), and the pAI mob stays
// inside its card. A pAI pilot is also written to occupant, so every cockpit
// path (relaymove, click_action, the HTML Topic, GetAccess) sees it. A
// co-pilot is a slotted pAI that is not occupant. The role is derived by
// pai_role() and nothing new is stored on the chassis, which keeps teardown to
// the single pai_teardown() body.

/obj/mecha
	can_take_pai = TRUE
	var/ejecting_pai = FALSE

/obj/mecha/proc/has_internal_airtank()
	if(!internal_tank || !enclosed)
		return FALSE
	return TRUE

/obj/mecha/proc/on_pilot_vacate(mob/living/pilot)
	return

/obj/mecha/get_pai_insert_delay()
	return MECHA_PAI_MMI_INSERT_DELAY

/obj/mecha/proc/pai_dna_lock_refusal_message(mob/user, obj/item/device/paicard/P)
	if(user.dna && user.dna.unique_enzymes == dna)
		return "The DNA lock recognizes you, but still rejects \the [P]."
	return "The exosuit's DNA lock rejects \the [P]."

/obj/mecha/can_insert_pai(obj/item/device/paicard/P, mob/user)
	if(!..())
		return FALSE
	var/mob/living/silicon/pai/pilot = P.pai
	if(!pilot)
		return FALSE
	if(pilot.stat == DEAD)
		to_chat(user, "<span class='warning'>\The [pilot] is not responding.</span>")
		return FALSE
	if(!pilot.pai_has_client())
		to_chat(user, "<span class='warning'>\The [pilot] has no active connection.</span>")
		return FALSE
	if(!(SOFT_MECH in pilot.software))
		to_chat(user, "<span class='warning'>\The [pilot] does not have the exosuit control software installed.</span>")
		return FALSE
	if(pilot.uninstallprogress >= 0)
		to_chat(user, "<span class='warning'>\The [pilot] is busy uninstalling software.</span>")
		return FALSE
	if(dna)
		to_chat(user, "<span class='warning'>[pai_dna_lock_refusal_message(user, P)]</span>")
		return FALSE
	if(operation_req_access.len && !operation_allowed(user))
		to_chat(user, "<span class='warning'>Access Denied.</span>")
		return FALSE
	if(state)
		to_chat(user, "<span class='warning'>Close the maintenance panel before inserting \the [P].</span>")
		return FALSE
	return TRUE

/obj/mecha/install_pai(obj/item/device/paicard/P)
	..()
	if(integratedpai != P || !P.pai)
		return
	P.pai.reset_view(src)
	if(!occupant && pai_take_control(P.pai))
		return
	to_chat(P.pai, "<span class='notice'>You are connected to \the [src] as a co-pilot.</span>")
	log_message("[P.pai] slotted as co-pilot.")

/obj/mecha/state_controls_pai(obj/item/device/paicard/P)
	..()
	if(!P.pai)
		return
	if(pai_role(P.pai) == MECH_PAI_PILOT)
		to_chat(P.pai, "<span class='notice'><b>Exosuit link established.</b> You are piloting \the [src]. Movement keys drive the exosuit and clicks use the selected equipment. The Exosuit Control screen can relinquish the controls or disconnect.</span>")
	else
		to_chat(P.pai, "<span class='notice'><b>Exosuit link established.</b> You are the co-pilot of \the [src]. The pilot's seat is taken; the Exosuit Control screen drives the support systems, or takes the seat once it is free.</span>")

/obj/mecha/pAImove(mob/living/user, dir)
	// A co-pilot is not the occupant, so relaymove() would eject it from its
	// card; only the occupant can use it to drive.
	if(user != occupant)
		return FALSE
	// The chassis has its own move_cooldown, so skip the framework delayer.
	return relaymove(user, dir)

/obj/mecha/proc/pai_pilot_click(mob/living/silicon/pai/user, atom/A)
	if(user != occupant || user.timestopped || user.isStunned())
		return FALSE
	if(user.click_delayer && user.click_delayer.blocked())
		return FALSE
	if(user.attack_delayer && user.attack_delayer.blocked())
		return FALSE
	// Match /mob/proc/ClickOn(): prevent drilling items inside inventory while
	// keeping crate shelves clickable.
	if(!(locate(/turf) in list(A, A.loc)) && !istype(A.loc, /obj/structure/rack/crate_shelf))
		return FALSE
	click_action(A, user)
	return TRUE

/obj/mecha/on_integrated_pai_click(mob/living/silicon/pai/user, var/atom/A)
	if(user == occupant)
		pai_pilot_click(user, A)
		return
	..()

/obj/mecha/attack_integrated_pai(mob/living/silicon/pai/user)
	if(user == occupant)
		pai_pilot_click(user, src)
		return
	user.open_mech_control()

/obj/mecha/intenthelp_integrated_pai(mob/living/silicon/pai/user)
	if(user == occupant)
		user.a_intent = I_HELP

/obj/mecha/intentdisarm_integrated_pai(mob/living/silicon/pai/user)
	if(user == occupant)
		user.a_intent = I_DISARM

/obj/mecha/intentgrab_integrated_pai(mob/living/silicon/pai/user)
	if(user == occupant)
		user.a_intent = I_GRAB

/obj/mecha/intenthurt_integrated_pai(mob/living/silicon/pai/user)
	if(user == occupant)
		user.a_intent = I_HURT

/obj/mecha/intentright_integrated_pai(mob/living/silicon/pai/user)
	if(user == occupant)
		user.a_intent = intent_numeric((intent_numeric(user.a_intent)+1) % 4)

/obj/mecha/intentleft_integrated_pai(mob/living/silicon/pai/user)
	if(user == occupant)
		user.a_intent = intent_numeric((intent_numeric(user.a_intent)+3) % 4)

/obj/mecha/can_remove_pai()
	if(state < STATE_BOLTSEXPOSED)
		to_chat(usr, "<span class='warning'>You need to expose the maintenance bolts before you can pull out the pAI card.</span>")
		return FALSE
	return TRUE

/obj/mecha/eject_integratedpai_if_present()
	ejecting_pai = TRUE
	var/obj/item/device/paicard/P = ..()
	ejecting_pai = FALSE
	if(P)
		pai_teardown(P)
	return P

/obj/mecha/on_pai_card_destroyed(obj/item/device/paicard/P)
	if(integratedpai == P)
		pai_teardown(P)
	return ..()

/obj/mecha/on_pai_death(obj/item/device/paicard/P)
	if(integratedpai != P)
		return
	pai_release(get_turf(src))

// The role a pAI has in this chassis. Derived, never stored: occupant is the
// pilot, a slotted pAI that is not occupant is the co-pilot.
/obj/mecha/proc/pai_role(mob/living/silicon/pai/P)
	if(!P)
		return NONE
	if(occupant == P)
		return MECH_PAI_PILOT
	if(integratedpai && integratedpai.pai == P)
		return MECH_PAI_COPILOT
	return NONE

/obj/mecha/proc/is_mech_operator(mob/M)
	return M && (M == occupant || pai_role(M) == MECH_PAI_COPILOT)

// Whether the current occupant is an active pilot who must not be displaced.
// The client half is its own proc so the tests can supply a client for the
// stat half; production code has no other caller.
/obj/mecha/proc/pai_pilot_has_client(mob/living/M)
	return M && M.client

/obj/mecha/proc/pai_pilot_is_active(mob/living/M)
	return pai_pilot_has_client(M) && M.stat != DEAD

/obj/mecha/proc/pai_can_take_control(mob/living/silicon/pai/P)
	if(pai_role(P) != MECH_PAI_COPILOT)
		return FALSE
	if(P.stat == DEAD || P.incapacitated())
		return FALSE
	if(dna || state || lock_controls)
		return FALSE
	if(pai_pilot_is_active(occupant))
		return FALSE
	return TRUE

/obj/mecha/proc/pai_take_control(mob/living/silicon/pai/P)
	if(!pai_can_take_control(P))
		return FALSE
	if(occupant)
		// pai_can_take_control() only allows replacing a dead or disconnected
		// pilot. Eject that pilot through the mech's normal exit path first.
		go_out()
		if(occupant)
			return FALSE
	occupant = P
	silicon_pilot = TRUE
	P.reset_view(src)
	if(silicon_icon_state)
		icon_state = silicon_icon_state
	else
		icon_state = initial_icon
	if(!lights) //if the main lights are off, turn on cabin lights
		light_power = light_brightness_off
		set_light(light_range_off)
	dir = dir_in
	playsound(src, 'sound/mecha/mechentry.ogg', 50, 1)
	if(!hasInternalDamage())
		P << sound('sound/mecha/nominalsyndi.ogg', volume=50)
	if(P.client && cursor_enabled)
		P.client.mouse_pointer_icon = file("icons/mouse/mecha_mouse.dmi")
	refresh_spells()
	// go_out() above can empty loose contents on some chassis; the card is the
	// slot, so make sure it is back home before the pilot is announced.
	if(P.card && !QDELETED(P.card) && P.card.loc != src)
		P.card.forceMove(src)
	log_message("[P] took the pilot's seat.")
	log_admin("[key_name(P)] took the pilot's seat of \the [src] at X=[x];Y=[y];Z=[z]")
	message_admins("[key_name(P)] took the pilot's seat of \the [src]. (<A HREF='?_src_=holder;adminplayerobservecoodjump=1;X=[x];Y=[y];Z=[z]'>JMP</a>)")
	return TRUE

/obj/mecha/proc/pai_relinquish(mob/living/silicon/pai/P)
	if(pai_role(P) != MECH_PAI_PILOT)
		return FALSE
	if(lock_controls)
		to_chat(P, "<span class='warning'>The controls are locked; you cannot relinquish the seat right now.</span>")
		return FALSE
	pai_vacate_seat()
	to_chat(P, "<span class='notice'>You relinquish the controls of \the [src] and remain connected as its co-pilot.</span>")
	log_message("[P] relinquished the pilot's seat.")
	return TRUE

// The non-container half of go_out, for a pAI pilot: the pAI stays inside its
// card, so there is nothing to forceMove and no open-top visholder to update.
/obj/mecha/proc/pai_vacate_seat()
	if(!occupant)
		return FALSE
	var/mob/living/pilot = occupant
	pilot << browse(null, "window=exosuit")
	remove_mech_spells()
	if(pilot.client)
		pilot.client.mouse_pointer_icon = initial(pilot.client.mouse_pointer_icon)
	on_pilot_vacate(pilot)
	occupant = null
	silicon_pilot = FALSE
	icon_state = initial_icon + "-open"
	if(!lights) //if the lights are off, turn off the cabin lights
		set_light(0)
	dir = dir_in
	for(var/datum/faction/F in factions_with_hud_icons)
		F.update_hud_icons()
	return TRUE

// The only teardown body. Every exit reaches it through
// eject_integratedpai_if_present(), on_pai_card_destroyed(), or Exited().
/obj/mecha/proc/pai_teardown(obj/item/device/paicard/card = integratedpai)
	if(!card)
		return FALSE
	var/mob/living/silicon/pai/P = card.pai
	if(P && occupant == P)
		pai_vacate_seat()
	if(P)
		P << browse(null, "window=exosuit")
		P.reset_view(null)
		to_chat(P, "<span class='notice'>You disconnect from \the [src].</span>")
	log_message("[card] disconnected.")
	return TRUE

// A free turf to drop a card on, preferring the tile in front.
/obj/mecha/proc/pai_exit_turf()
	var/turf/T = get_step(src, dir)
	if(T && !is_blocked_turf(T))
		return T
	return get_turf(src)

/obj/mecha/proc/pai_release(atom/exit)
	var/atom/destination = exit
	if(!isturf(destination))
		destination = get_turf(exit)
	var/obj/item/device/paicard/P = eject_integratedpai_if_present()
	if(!P)
		return FALSE
	if(destination)
		P.forceMove(destination)
	return TRUE
