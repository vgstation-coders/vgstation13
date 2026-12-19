// Mecha subsystem: entering, exiting, ejecting and pilot state (split out of mecha.dm).

/obj/mecha/MouseDropTo(mob/M as mob, mob/user as mob)
	if(M != user)
		return
	move_inside(M, user)

/obj/mecha/verb/move_inside()
	set category = "Object"
	set name = "Enter Exosuit"
	set src in oview(1)

	if(usr.incapacitated() || usr.lying)
		return
	if(!Adjacent(usr) || !usr.Adjacent(src))
		return
	if(!ishuman(usr))
		return
	src.log_message("[usr] tries to move in.")
	if (src.occupant)
		to_chat(usr, "<span class='bnotice'>\The [src] is already occupied!</span>")
		src.log_append_to_last("Permission denied.")
		return
/*
	if (usr.abiotic())
		to_chat(usr, "<span class='notice'><B>Subject cannot have abiotic items on.</B></span>")
		return
*/
	if(!operation_allowed(usr))
		to_chat(usr, "<span class='warning'>Access Denied.</span>")
		log_append_to_last("Permission denied.")
		return
	for(var/mob/living/carbon/slime/M in range(1,usr))
		if(M.Victim == usr)
			to_chat(usr, "You're too busy getting your life sucked out of you.")
			return

	if(get_equipment(/obj/item/mecha_parts/mecha_equipment/passive/runningboard))
		moved_inside(usr)
		refresh_spells()
		visible_message("<span class='good'>[usr] is instantly lifted into \the [src] by the running board!</span>")
	else
		visible_message("<span class='notice'>[usr] starts to climb into \the [src].</span>")
		if(do_after(usr, src, enter_delay))
			if(!src.occupant)
				moved_inside(usr)
				refresh_spells()
			else if(src.occupant!=usr)
				to_chat(usr, "[src.occupant] was faster. Try better next time, loser.")
		else
			to_chat(usr, "You stop entering the exosuit.")

	for (var/datum/faction/F in factions_with_hud_icons)
		F.update_hud_icons()

/obj/mecha/proc/moved_inside(var/mob/living/carbon/human/H as mob)
	if(!isnull(src.loc) && H && H.client && (H in range(1)))
		H.reset_view(src)
		H.stop_pulling()
		H.unlock_from()
		H.forceMove(src)
		src.occupant = H
		H.update_canmove() //A pilot with no usable legs can still drive
		src.add_fingerprint(H)
		src.forceMove(src.loc)
		src.log_append_to_last("[H] moved in as pilot.")
		src.icon_state = src.initial_icon
		dir = dir_in
		if(!lights) //if the main lights are off, turn on cabin lights
			light_power = light_brightness_off
			set_light(light_range_off)
		playsound(src, 'sound/mecha/mechentry.ogg', 50, 1)
		if(!hasInternalDamage())
			src.occupant << sound('sound/mecha/nominalsyndi.ogg',volume=50)

		//change the cursor
		if(H.client && cursor_enabled)
			H.client.mouse_pointer_icon = file("icons/mouse/mecha_mouse.dmi")

		//open-topped handler
		if(enclosed)
			return 1
		if(!visholder)
			create_visholder()
		handle_vis_enter()
		return 1
	else
		return 0

/obj/mecha/proc/mmi_move_inside(var/obj/item/device/mmi/mmi_as_oc as obj,mob/user as mob)
	if(!mmi_as_oc.brainmob || !mmi_as_oc.brainmob.client)
		to_chat(user, "Consciousness matrix not detected.")
		return 0
	else if(mmi_as_oc.brainmob.stat)
		to_chat(user, "Beta-rhythm below acceptable level.")
		return 0
	else if(occupant)
		to_chat(user, "Occupant detected.")
		return 0
	else if(dna)
		if(!mmi_as_oc.brainmob.dna)
			to_chat(user, "Remove the DNA-lock before proceeding.") //Avoids a posibrain runtime since posibrains don't have DNA
			return 0
		if(mmi_as_oc.brainmob.dna && dna!=mmi_as_oc.brainmob.dna.unique_enzymes)
			to_chat(user, "The DNA-lock rejects \the [mmi_as_oc], the DNAs do not match.") //Gives a clue that the MMI could be inserted if it was the original DNA lock holder.
			return 0
	//Added a message here since people assume their first click failed or something./N
//	to_chat(user, "Installing MMI, please stand by.")

	visible_message("<span class='notice'>\The [user] starts to insert \the [mmi_as_oc] into \the [src].</span>")

	if(do_after(user, src, MECHA_PAI_MMI_INSERT_DELAY))
		if(!occupant)
			return mmi_moved_inside(mmi_as_oc,user)
		else
			to_chat(user, "Occupant detected.")
	else
		to_chat(user, "You stop inserting \the [mmi_as_oc].")
	return 0

/obj/mecha/proc/mmi_moved_inside(var/obj/item/device/mmi/mmi_as_oc as obj,mob/user as mob)
	if(!isnull(src.loc) && mmi_as_oc && (user in range(1)))
		if(!mmi_as_oc.brainmob || !mmi_as_oc.brainmob.client)
			to_chat(user, "Consciousness matrix not detected.")
			return 0
		else if(mmi_as_oc.brainmob.stat)
			to_chat(user, "Beta-rhythm below acceptable level.")
			return 0
		user.drop_from_inventory(mmi_as_oc)
		var/mob/brainmob = mmi_as_oc.brainmob
		brainmob.reset_view(src)
		occupant = brainmob
		brainmob.forceMove(src) //should allow relaymove
		brainmob.canmove = 1
		mmi_as_oc.forceMove(src)
		mech_parts.Add(mmi_as_oc)
		mmi_as_oc.mecha = src
		src.verbs -= /obj/mecha/verb/eject
		src.Entered(mmi_as_oc)
		src.Move(src.loc)
		src.silicon_pilot = TRUE
		if(src.silicon_icon_state)
			src.icon_state = src.silicon_icon_state
		else
			icon_state = initial_icon
		if(!lights) //if the main lights are off, turn on cabin lights
			light_power = light_brightness_off
			set_light(light_range_off)
		dir = dir_in
		src.log_message("[mmi_as_oc] moved in as pilot.")
		if(!hasInternalDamage())
			src.occupant << sound('sound/mecha/nominalsyndi.ogg',volume=50)
		refresh_spells()

		//change the cursor
		if(occupant.client && cursor_enabled)
			occupant.client.mouse_pointer_icon = file("icons/mouse/mecha_mouse.dmi")

		log_admin("[key_name(user)] has inserted [mmi_as_oc] (played by: [mmi_as_oc.brainmob.ckey]) into the [src] at X=[src.x];Y=[src.y];Z=[src.z]")
		message_admins("[key_name(user)] has inserted [mmi_as_oc] (played by: [mmi_as_oc.brainmob.ckey]) into the [src]. (<A HREF='?_src_=holder;adminplayerobservecoodjump=1;X=[src.x];Y=[src.y];Z=[src.z]'>JMP</a>)")
		return 1
	else
		return 0

/obj/mecha/verb/view_stats()
	set name = "View Stats"
	set category = "Exosuit Interface"
	set src = usr.loc
	set popup_menu = 0
	if(!is_mech_operator(usr))
		return
	//pr_update_stats.start()
	usr << browse(src.get_stats_html(), "window=exosuit")
	return

/*
/obj/mecha/verb/force_eject()
	set category = "Object"
	set name = "Force Eject"
	set src in view(5)
	src.go_out()
	return
*/

/obj/mecha/verb/eject()
	set name = "Eject"
	set category = "Exosuit Interface"
	set src = usr.loc
	set popup_menu = 0

	if(usr != occupant)
		return
	src.go_out()
	add_fingerprint(usr)
	return

/obj/mecha/verb/lock_direction()
	set name = "Lock direction"
	set category = "Exosuit Interface"
	set src = usr.loc
	set popup_menu = 0
	if(!is_mech_operator(usr))
		return
	lock_dir = !lock_dir

/obj/mecha/MouseDropFrom(over_object, src_location, var/turf/over_location, src_control, over_control, params)
	if(!Adjacent(over_location))
		return
	if(!istype(over_location) || over_location.density)
		return
	if(istype(occupant, /mob/living/carbon/brain) || ispAI(occupant))
		return
	if(usr.incapacitated() || !occupant)
		return
	if(usr != occupant)
		if(occupant.isUnconscious())
			visible_message("<span class='notice'>[usr] starts pulling [occupant.name] out of \the [src].</span>")
			if(do_after(usr, src, 30 SECONDS))
				if(!occupant || !occupant.isUnconscious())
					if(occupant)
						visible_message("<span class='notice'>[occupant.name] woke up and pushed [usr] away.</span>")
					return
				go_out(over_location)
				add_fingerprint(usr)
		return
	for(var/atom/movable/A in over_location.contents)
		if(A.density)
			if((A == src) || istype(A, /mob))
				continue
			return
	if(istype(over_location))
		go_out(over_location)
	add_fingerprint(usr)

/obj/mecha/proc/empty_bad_contents(var/list/extra_stuff=null) //stuff that shouldn't be there, possibly caused by the driver dropping it while inside the mech
	for(var/obj/O in src)
		// The integrated pAI card is the slot, not loose contents: it stays until
		// pai_release() ejects it on the exits that should.
		if(O == integratedpai)
			continue
		if(O in mech_parts) //One of our internal components
			continue
		if(O in equipment) //It's our equipment
			continue
		if(extra_stuff && (O in extra_stuff)) //Something else we need to keep? Say no more!
			continue
		O.forceMove(loc) //Somehow got inside, drop it.

/obj/mecha/Exited(var/atom/movable/O) // Used for teleportation from within the mecha.
	if(O == integratedpai && !ejecting_pai)
		var/obj/item/device/paicard/card = integratedpai
		integratedpai = null
		verbs -= /atom/movable/proc/remove_pai
		QDEL_NULL(pAImove_delayer)
		pai_teardown(card)
	if (O == occupant)
		occupant << browse(null, "window=exosuit")
		SStgui.close_uis(src)
		remove_mech_spells()
		if(occupant.client)
			occupant.client.mouse_pointer_icon = initial(occupant.client.mouse_pointer_icon)
		on_pilot_vacate(occupant)
		//open topped handling
		if(!enclosed)
			handle_vis_exit()
		var/mob/living/carbon/pilot = occupant
		occupant = null
		if(pilot.loc) //Not being deleted
			pilot.update_canmove() //Out of the exosuit the pilot is back to their own limbs
		icon_state = initial_icon+"-open"
		for (var/datum/faction/F in factions_with_hud_icons)
			F.update_hud_icons()
	..()

/obj/mecha/proc/go_out(var/exit = loc, var/exploding = FALSE)
	if(!occupant)
		return

	if(lock_controls) //No ejecting while using the Gravpult!
		return

	if(!exploding && exit == loc) //We don't actually want to eject our occupant on the same tile that we are, that puts them "under" us, which lets them use the mech like a personal forcefield they can shoot out of.
		var/list/turf_candidates = list(get_step(loc, dir)) + trange(1, loc) //Evaluate all 9 turfs around us, but put "directly in front of us" as the first choice.
		for(var/turf/simulated/T in turf_candidates)
			if(!is_blocked_turf(T) && Adjacent(T))
				exit = T
				break

	var/atom/movable/mob_container
	if(ishuman(occupant))
		mob_container = occupant
	else if(isbrain(occupant))
		var/mob/living/carbon/brain/brain = occupant
		mob_container = brain.container
	else if(ispAI(occupant))
		// The pAI stays inside its card, so pai_release() handles the whole exit.
		pai_release(exit)
		for (var/datum/faction/F in factions_with_hud_icons)
			F.update_hud_icons()
		return
	else
		return

	var/obj/structure/deathsquad_gravpult/G = locate() in get_turf(src)
	if(mob_container)
		log_message("[mob_container] moved out.")
		occupant.reset_view()
		empty_bad_contents()
		occupant << browse(null, "window=exosuit")

		//open topped handling
		if(!enclosed)
			handle_vis_exit()

		//change the cursor
		if(occupant && occupant.client)
			occupant.client.mouse_pointer_icon = initial(occupant.client.mouse_pointer_icon)

		mob_container.forceMove(exit)

		if(istype(mob_container, /obj/item/device/mmi) || istype(mob_container, /obj/item/device/mmi/posibrain))
			var/obj/item/device/mmi/mmi = mob_container
			if(mmi.brainmob)
				mmi.brainmob.forceMove(mmi)
				mmi.brainmob.canmove = FALSE
				mech_parts.Remove(mmi)
			mmi.mecha = null
			verbs += /obj/mecha/verb/eject

		occupant = null
		icon_state = initial_icon+"-open"
		if(!lights) //if the lights are off, turn off the cabin lights
			set_light(0)
		dir = dir_in
		if(G)
			G.hud_off()

	for (var/datum/faction/F in factions_with_hud_icons)
		F.update_hud_icons()

/obj/mecha/proc/shock_n_boot(var/exit = loc)
	spark(src, 2, FALSE)
	if (occupant)
		to_chat(occupant, "<span class='danger'>You feel a sharp shock!</span>")
		occupant.Knockdown(10)
		occupant.Stun(10)
		spawn(10)
		emergency_eject()

/obj/mecha/proc/emergency_eject(var/exit = loc)
	if (occupant)
		occupant << sound('sound/machines/warning.ogg',wait=0)
		log_message("Emergency ejection.",1)
		occupant_message("<span class='red'>Emergency ejection protocol engaged.</span>")
		spawn(10)
		if (occupant)
			go_out()
