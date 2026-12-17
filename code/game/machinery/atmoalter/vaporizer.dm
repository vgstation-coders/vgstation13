/obj/machinery/vaporizer
	name = "industrial vaporizer"
	desc = "A vaporizer which uses power to synthesize liquid oxygen and nitrogen when supplied with vapor salts."

	icon = 'icons/obj/atmos.dmi'
	icon_state = "vaporizer_closed_unlocked"

	anchored = 1
	use_power = MACHINE_POWER_USE_IDLE
	density = 1
	machine_flags = EMAGGABLE
	flags = OPENCONTAINER | NOREACT
	stat = NOPOWER
	req_access = list(access_atmospherics)
	ui_while_inoperable = TRUE //Screen displays unpowered state

	var/obj/item/weapon/reagent_containers/glass/beaker/noreact/large/mixing_chamber = null //We can't just use a holder because the machine is NOREACT,
																					//we need an internal holder without that flag.

	var/mixrate = 0 //Rate at which Vapor Salts are added. Cannot be higher than 50.
	var/mixratio = 20 //Percent Oxygen to synthesize.
	var/on = 0
	var/screen = 0
	var/unlocked = 1
	var/power_use_this_tick = 0

/obj/machinery/vaporizer/New()
	..()
	create_reagents(1000)
	mixing_chamber = new(src)
	reagents.add_reagent(VAPORSALT, 1000)

/obj/machinery/vaporizer/Destroy()
	..()
	QDEL_NULL(mixing_chamber)

/obj/machinery/vaporizer/proc/toggle_power()
	on = !on
	if(stat & (BROKEN|NOPOWER|FORCEDISABLE))
		on = FALSE
		visible_message("<span class='warning'>\The [src] buzzes and shuts off.</span>")
	update_icon()

/obj/machinery/vaporizer/update_icon()
	if(stat & (FORCEDISABLE|NOPOWER))
		icon_state = "vaporizer_off"
	else
		icon_state = "vaporizer_[on ? "open" : "closed"]_[unlocked ? "unlocked" : "locked"]"

/obj/machinery/vaporizer/process()
	power_use_this_tick = 0
	if(!on)
		return
	if(!anchored || (stat & (BROKEN|NOPOWER|FORCEDISABLE)))
		toggle_power()
		return
	if(mixrate)
		reagents.trans_id_to(mixing_chamber,VAPORSALT,mixrate)
		SStgui.update_uis(src)
	if(mixing_chamber.reagents.get_reagent_amount(VAPORSALT)>50)
		//We're not supposed to have more than 50u
		visible_message("<span class='notice'>\The [src]'s centrifugal limiter begins to whirr...</span>")
		power_use_this_tick += 30
		mixing_chamber.reagents.trans_id_to(reagents,VAPORSALT,mixing_chamber.reagents.get_reagent_amount(VAPORSALT)-50)
	if(mixing_chamber.reagents.has_reagent(VAPORSALT))
		var/target_value = mixing_chamber.reagents.get_reagent_amount(VAPORSALT)*0.01
		handle_tanks(target_value*mixratio,OXYGEN)
		handle_tanks(target_value*(100-mixratio),NITROGEN)
		SStgui.update_uis(src)
	use_power(power_use_this_tick)

/obj/machinery/vaporizer/proc/force_reaction()
	mixing_chamber.flags &= ~NOREACT
	mixing_chamber.reagents.handle_reactions()
	SStgui.update_uis(src)

/obj/machinery/vaporizer/proc/handle_tanks(var/target, var/rid)
	if(stat & (FORCEDISABLE|BROKEN|NOPOWER))
		visible_message("<span class='warning'>\The [src] buzzes and shuts off.</span>")
		on = 0
		return
	mixing_chamber.flags |= NOREACT
	while(target>0 && !mixing_chamber.is_full())
		//First, try to pull out from the main tank
		if(reagents.has_reagent(rid))
			target -= reagents.trans_id_to(mixing_chamber,rid,min(target,1))
		//Next, if there ISN'T oxygen, let's electrolyze water instead because that's energy-cheaper than synthesis (30 charge for 0.5 oxygen is 40% the cost)
		else if(rid == OXYGEN && reagents.get_reagent_amount(WATER)>=1) //Don't bother if it's less than 1u
			reagents.remove_reagent(WATER,1)
			mixing_chamber.reagents.add_reagent(OXYGEN,min(target,0.5))
			target -= min(0.5,target)
			visible_message(target)
			power_use_this_tick += 30
		//We still need O2 and have no other sources. We can burn 150 charge per unit.
		else
			mixing_chamber.reagents.add_reagent(rid,min(target,1))
			target -= min(1,target)
			visible_message(target)
			power_use_this_tick += 150
	mixing_chamber.flags &= ~NOREACT
	mixing_chamber.reagents.handle_reactions()

/obj/machinery/vaporizer/attack_paw(var/mob/user as mob)
	return attack_hand(user)

/obj/machinery/vaporizer/attack_hand(var/mob/user as mob)
	return tgui_interact(user)

/obj/machinery/vaporizer/attackby(obj/item/weapon/W, mob/living/user)
	if(isID(W)||isPDA(W) && (emagged || allowed(user)))
		unlocked = !unlocked
		to_chat(user,"<span class='notice'>\The [src] is now [unlocked ? "unlocked" : "locked"].</span>")
		update_icon()
	else
		..()
	SStgui.update_uis(src)

/obj/machinery/vaporizer/tgui_interact(mob/user, datum/tgui/ui)
	if (gcDestroyed || !get_turf(src) || !anchored)
		SStgui.close_user_uis(user, src)
		return

	ui = SStgui.try_update_ui(user, src, ui)
	if (!ui)
		ui = new(user, src, "Vaporizer", "Industrial Vaporizer")
		ui.open()

/obj/machinery/vaporizer/ui_data(mob/user)
	var/list/data = list()
	data["name"] = name
	data["powered"] = !(stat & NOPOWER)
	data["tankVolume"] = reagents.total_volume
	data["mixrate"] = mixrate
	data["mixratio"] = mixratio
	data["valveOpen"] = on
	data["awaiting_ID"] = screen
	data["unlocked"] = unlocked
	data["powerConsumption"] = power_use_this_tick
	return data

/obj/machinery/vaporizer/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	if(stat & (BROKEN|FORCEDISABLE))
		return TRUE

	if(!isturf(loc))
		return TRUE //We're most likely inside the collapsed vaporizer
	if(!unlocked && !emagged)
		to_chat(usr,"<span class='warning'>The interface is locked.</span>")
		return TRUE

	switch(action)
		if("toggle")
			toggle_power()
			investigation_log(I_ATMOS, "had its valve [on ? "opened" : "closed"] by [key_name(usr)].")
		if("set_mixrate")
			var/new_rate = tgui_input_number(usr, "Units of vapor salts per tick:", "New mix rate", mixrate, 50, 0)
			if(isnull(new_rate)) // cancelled
				return TRUE
			mixrate = round(clamp(new_rate, 0, 50))
		if("set_mixratio")
			var/new_ratio = tgui_input_number(usr, "Percentage of oxygen to synthesize:", "New mix ratio", mixratio, 100, 0)
			if(isnull(new_ratio)) // cancelled
				return TRUE
			mixratio = round(clamp(new_ratio, 0, 100))
		if("prepare_dump")
			if(!screen && !allowed(usr)) //This is pretty much only to dump now
				return TRUE
			screen = !screen //Unauth inviduals can hit back.
		if("dump_contents")
			if(!screen) //No href exploits
				return TRUE
			reagents.clear_reagents()
			mixing_chamber.reagents.clear_reagents()
			screen = 0
		if("force")
			force_reaction()
		if("collapse")
			screen = 0
			if(!collapse())
				to_chat(usr,"<span class='warning'>\The [src] must be off and unlocked to collapse.</span>")
		else
			return FALSE

	add_fingerprint(usr)
	update_icon()
	SStgui.update_uis(src)
	return TRUE

/obj/machinery/vaporizer/power_change()
	..()
	update_icon()

/obj/machinery/vaporizer/AltClick(mob/user)
	if(!user.incapacitated() && Adjacent(user) && user.dexterity_check())
		if(!collapse())
			..()
	else
		..()

/obj/machinery/vaporizer/proc/collapse()
	if(on || !unlocked)
		return 0
	var/obj/item/vaporizer/V = new /obj/item/vaporizer(get_turf(src))
	forceMove(V)
	V.folded = src
	stat |= NOPOWER
	power_change()
	screen = 0 //Return to main screen
	SStgui.update_uis(src)
	return 1

/obj/item/vaporizer
	name = "collapsed industrial vaporizer"
	desc = "A vaporizer which has been collapsed to conserve space. In space, space is the realest estate."
	icon = 'icons/obj/atmos.dmi'
	icon_state = "vaporizer_small-unsecured"
	item_state = "toolbox_yellow"
	var/obj/machinery/vaporizer/folded

/obj/item/vaporizer/attack_self(mob/user)
	unfold()

/obj/item/vaporizer/AltClick(mob/user)
	if(!user.incapacitated() && Adjacent(user) && user.dexterity_check())
		unfold()
	else
		..()

/obj/item/vaporizer/proc/unfold()
	if(!folded)
		folded = new /obj/machinery/vaporizer(src)
	folded.forceMove(get_turf(src))
	folded.power_change()
	folded = null
	qdel(src)

