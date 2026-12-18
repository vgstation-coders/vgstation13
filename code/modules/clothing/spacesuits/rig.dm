#define ONLY_DEPLOY 1
#define ONLY_RETRACT 2
#define HARDSUIT_HEADGEAR "h_head"
#define HARDSUIT_GLOVES "h_gloves"
#define HARDSUIT_BOOTS "h_boots"
#define RIG_LIGHT_POWER_USAGE 1
#define RIG_ICON_STATE_PREFIX "rig-"

var/list/all_hardsuit_pieces = list(HARDSUIT_HEADGEAR,HARDSUIT_GLOVES,HARDSUIT_BOOTS)

//Regular rig suits
/obj/item/clothing/head/helmet/space/rig
	name = "civilian hardsuit helmet"
	desc = "A special helmet designed for work in a hazardous, low-pressure environment. Has radiation shielding."
	icon_state = "rig0-engineering"
	item_state = "eng_helm"
	inhand_states = list("left_hand" = 'icons/mob/in-hand/left/clothing.dmi', "right_hand" = 'icons/mob/in-hand/right/clothing.dmi')
	armor = list(melee = 40, bullet = 5, laser = 20,energy = 5, bomb = 35, bio = 100, rad = 80)
	allowed = list(/obj/item/device/flashlight)
	light_power = 1.7
	var/brightness_on = 4 //Luminosity when on. If modified, do NOT run update_brightness() directly
	var/light_power_usage = RIG_LIGHT_POWER_USAGE //Cell charge used per process tick while lit
	var/color_on = null //Color when on.
	var/on = FALSE //Remember to run update_brightness() when modified, otherwise disasters happen
	var/no_light = FALSE //Disables the helmet light when set to TRUE. Make sure to run check_light() if this is updated
	_color = "engineering" //Determines used sprites: rig[on]-[_color]. Use update_icon() directly to update the sprite. NEEDS TO BE SET CORRECTLY FOR HELMETS
	actions_types = list(/datum/action/item_action/toggle_rig_light)
	max_heat_protection_temperature = SPACE_SUIT_MAX_HEAT_PROTECTION_TEMPERATURE
	pressure_resistance = 200 * ONE_ATMOSPHERE
	eyeprot = 3
	species_fit = list(GREY_SHAPED, TAJARAN_SHAPED, INSECT_SHAPED)
	species_restricted = list("exclude",VOX_SHAPED)
	flammable = FALSE
	var/obj/item/clothing/suit/space/rig/rig
	body_parts_visible_override = 0

/obj/item/clothing/head/helmet/space/rig/New()
	check_light() //Needed to properly handle helmets with no lights
	..()
	//Useful for helmets with special starting conditions (namely, starts lit)
	update_brightness()

/obj/item/clothing/head/helmet/space/rig/Destroy()
	if(rig)
		if(!rig.being_destroyed)
			rig.all_hardsuit_parts.Remove(src) //Don't leave a deleted reference behind.
		if(rig.H == src) //Two-timing suits!?
			if(!rig.being_destroyed) //The suit is already being deleted; don't run its retraction.
				rig.deactivate_suit()
			rig.H = null
		rig = null
	..()

/obj/item/clothing/head/helmet/space/rig/examine(mob/user)
	..()
	if(!no_light) //There is a light attached or integrated
		to_chat(user, "The helmet is mounted with an Internal Lighting System, it is [on ? "":"un"]lit.")

//We check no_light and update everything accordingly
//Used to clear up the action button and shut down the light if broken
//Minimizes snowflake coding and allows dynamically disabling the helmet's light if needed
/obj/item/clothing/head/helmet/space/rig/proc/check_light()
	if(no_light) //There's no light on the helmet
		if(on) //The helmet light is currently on
			on = FALSE //Force it off
			update_brightness() //Update as neccesary
		actions_types.Remove(/datum/action/item_action/toggle_rig_light)//Disable the action button (which is only used to toggle the light, in theory)
	else //We have a light
		actions_types |= /datum/action/item_action/toggle_rig_light //Make sure we restore the action button

/obj/item/clothing/head/helmet/space/rig/process() //Helmets are directly linked to the suit's power cell, they don't need it to be activated at all.
	if(on && rig)
		var/obj/item/weapon/cell/C = rig.get_cell()
		if(!C || !C.use(light_power_usage) || rig.loc != loc)
			toggle_light()

/obj/item/clothing/head/helmet/space/rig/proc/toggle_light(var/mob/user)
	if(no_light)
		return
	if(rig)
		on = !on
		var/obj/item/weapon/cell/C = rig.get_cell()
		if(!C || C.charge < light_power_usage) //Not enough for even one tick of light.
			on = FALSE
		update_brightness()
		if(user)
			user.update_inv_head()
	else
		to_chat(user, "<span class = 'warning'>\The [src] has no linked suit!</span>")

/obj/item/clothing/head/helmet/space/rig/proc/update_brightness()
	if(on)
		processing_objects.Add(src)
		set_light(brightness_on,null,color_on)
	else
		processing_objects.Remove(src)
		set_light(0)
	update_icon()

/obj/item/clothing/head/helmet/space/rig/update_icon()
	icon_state = "rig[on]-[_color]" //No need for complicated if trees
	..()

//Monster hide plating names the rig sprite after the rig's own _color instead
//of the flat item_state suffix used by normal clothing. The state itself stays
//the unlit initial item_state so a lit helmet resolves the same sprite as an
//unlit one.
/obj/item/clothing/head/helmet/space/rig/get_hide_reinforcement_color(var/hide_suffix)
	return "[initial(_color)]_[hide_suffix][hidecount]"

//The plated sprite is set from the unlit initial icon_state, so rebuild it from
//rig[on]-[_color] or a helmet plated while lit would look unlit.
/obj/item/clothing/head/helmet/space/rig/apply_hide_reinforcement(var/hide_suffix)
	..()
	update_icon()

/obj/item/clothing/head/helmet/space/rig/unequipped(mob/living/carbon/human/user, var/from_slot = null)
	..()
	if(from_slot == slot_head && istype(user))
		if(rig && !rig.being_destroyed && rig.is_worn_by(user) && rig.activated)
			rig.deactivate_suit(FALSE) //Do not unequip everything if they're just retracting their helmet.
		if(on)
			toggle_light(user)

/obj/item/clothing/head/helmet/space/rig/equipped(mob/living/carbon/human/user, var/slot)
	..()
	if(slot == slot_head && rig)
		if(QDELETED(rig)) //The suit is gone.
			rig = null
			canremove = TRUE
	if(slot == slot_head && !rig && user.is_wearing_item(/obj/item/clothing/suit/space/rig, slot_wear_suit)) //Autolink, if possible.
		var/obj/item/clothing/suit/space/rig/RS = user.wear_suit
		if(RS.H) //They already have a helmet.
			return
		if(RS.head_type && istype(src, RS.head_type)) //It's my suit! It was made for me!
			rig = user.wear_suit
			canremove = FALSE
			RS.H = src
			if(!(src in RS.all_hardsuit_parts))
				RS.all_hardsuit_parts.Add(src)

/obj/item/clothing/suit/space/rig
	name = "civilian hardsuit"
	desc = "A special suit that protects against hazardous, low pressure environments."
	icon_state = "rig-engineering"
	item_state = "eng_hardsuit"
	inhand_states = list("left_hand" = 'icons/mob/in-hand/left/clothing.dmi', "right_hand" = 'icons/mob/in-hand/right/clothing.dmi')
	slowdown = HARDSUIT_SLOWDOWN_LOW
	species_fit = list(GREY_SHAPED, TAJARAN_SHAPED, INSECT_SHAPED)
	species_restricted = list("exclude",VOX_SHAPED)
	armor = list(melee = 40, bullet = 5, laser = 20,energy = 5, bomb = 35, bio = 100, rad = 10)
	flammable = FALSE
	allowed = list(/obj/item/device/flashlight,/obj/item/weapon/tank,/obj/item/weapon/storage/bag/ore,/obj/item/device/t_scanner,/obj/item/weapon/pickaxe, /obj/item/device/rcd, /obj/item/tool/wrench/socket)
	max_heat_protection_temperature = SPACE_SUIT_MAX_HEAT_PROTECTION_TEMPERATURE
	pressure_resistance = 200 * ONE_ATMOSPHERE
	actions_types = list(/datum/action/item_action/toggle_rig_suit, /datum/action/item_action/toggle_rig_modules)

	var/activated = FALSE
	var/list/modules = list()
	var/list/initial_modules = list()
	/// Complexity budget for installed modules.
	var/complexity_max = RIG_CAPACITY_CIVILIAN
	/// The suit's slowdown before any module modifies it; recalculate_slowdown() restores from this.
	var/base_slowdown = null

	var/obj/item/clothing/head/helmet/space/rig/H = null
	var/obj/item/clothing/gloves/G = null
	var/obj/item/clothing/shoes/magboots/MB = null
	var/obj/item/weapon/tank/T = null
	var/obj/item/weapon/cell/cell = null
	var/list/all_hardsuit_parts = list()

	var/head_type = /obj/item/clothing/head/helmet/space/rig
	var/boots_type =  null
	var/gloves_type = null
	var/tank_type = null
	var/cell_type = /obj/item/weapon/cell/high //The cell_type we're actually using

	var/mob/living/carbon/human/wearer = null
	var/being_destroyed = FALSE

///An active muscle tissue module locks the suit on independently of glue; letting
///temporary superglue wear off must not clear that lock.
/obj/item/clothing/suit/space/rig/should_stay_locked()
	for(var/obj/item/rig_module/muscle_tissue/M in modules)
		if(!QDELETED(M) && M.activated)
			return TRUE
	return FALSE

/obj/item/clothing/suit/space/rig/New()
	..()
	base_slowdown = slowdown
	if(cell_type)
		cell = new cell_type(src)
	if(head_type)
		H = new head_type(src)
		H.canremove = FALSE
		H.rig = src
	if(gloves_type)
		G = new gloves_type(src)
		G.canremove = FALSE
	if(boots_type)
		MB = new boots_type(src)
		MB.canremove = FALSE
	if(tank_type)
		T = new tank_type(src)
	for(var/part in list(H,G,T,MB))
		all_hardsuit_parts += part
	if(initial_modules && initial_modules.len)
		for(var/path in initial_modules)
			//Bypass the budget: map-spawned loadouts keep working even if a
			//future balance pass lowers a capacity.
			install_module(new path(src), null, TRUE)
	processing_objects |= src

//Monster hide plating names the rig sprite after the rig's own variant instead
//of the flat item_state suffix used by normal clothing.
/obj/item/clothing/suit/space/rig/proc/get_hide_reinforcement_variant()
	var/base_state = initial(icon_state)
	if(copytext(base_state, 1, length(RIG_ICON_STATE_PREFIX) + 1) == RIG_ICON_STATE_PREFIX)
		return copytext(base_state, length(RIG_ICON_STATE_PREFIX) + 1)
	return base_state

/obj/item/clothing/suit/space/rig/get_hide_reinforcement_color(var/hide_suffix)
	return "[get_hide_reinforcement_variant()]_[hide_suffix][hidecount]"

//Looked up under the icon_state apply_hide_reinforcement() assigns, so a rig
//can't pass the check on one state and then be given another.
/obj/item/clothing/suit/space/rig/get_hide_reinforcement_state(var/hide_suffix, var/new_color)
	return "[initial(icon_state)]_[hide_suffix][hidecount]"

/obj/item/clothing/suit/space/rig/emp_act(severity)
	for(var/obj/item/rig_module/M in modules)
		if(M.emp_act(severity)) //EMP shielding module returns TRUE if it has charges.
			return
	for(var/obj/item/I in all_hardsuit_parts)
		I.emp_act(severity)
	var/obj/item/weapon/cell/C = get_cell()
	if(C)
		C.emp_act(severity)
	if(activated)
		deactivate_suit(FALSE)
	..(severity)

/obj/item/clothing/suit/space/rig/Destroy()
	processing_objects -= src
	being_destroyed = TRUE
	// Modules can leave buffs on the wearer; turn them off while the suit and
	// its parts still exist, instead of qdeling them while active.
	deactivate_suit(FALSE)
	for(var/obj/item/I in all_hardsuit_parts)
		if(QDELETED(I))
			continue
		if(istype(I.loc, /mob/living))
			var/mob/living/M = I.loc
			M.drop_from_inventory(I)
		qdel(I)
	H = null
	G = null
	T = null
	MB = null
	// Uninstall first (hooks run while rig is still set, no module keeps a buff
	// on the wearer), then delete the uninstalled modules themselves. modules
	// is empty by then, so delete a snapshot instead of QDEL_LIST_NULL(modules).
	var/list/old_modules = modules.Copy()
	for(var/obj/item/rig_module/M in old_modules)
		uninstall_module(M, null, TRUE)
	QDEL_LIST_NULL(old_modules)
	if(cell)
		qdel(cell)
	cell = null
	wearer = null
	..()

/obj/item/clothing/suit/space/rig/examine(mob/user)
	..()
	for(var/obj/item/rig_module/M in modules)
		M.examine_addition(user)
	to_chat(user, "<span class='notice'>Its module rack is using [get_complexity_used()] of [complexity_max] capacity.</span>")

/obj/item/clothing/suit/space/rig/get_cell()
	if(QDELETED(cell))
		cell = null
	return cell

/obj/item/clothing/suit/space/rig/proc/has_cell_charge()
	var/obj/item/weapon/cell/C = get_cell()
	return C && C.charge > 0

/obj/item/clothing/suit/space/rig/proc/get_complexity_used()
	var/used = 0
	for(var/obj/item/rig_module/M in modules)
		if(QDELETED(M))
			continue
		used += M.complexity
	return used

/// Reason \the [M] cannot be installed in this suit, or null if it can.
/// Optional extra_modules and extra_capacity project earlier modules in a
/// queued batch (such as the suit modifier) against the suit before installing.
/obj/item/clothing/suit/space/rig/proc/install_refusal(var/obj/item/rig_module/M, var/list/extra_modules = null, var/extra_capacity = 0)
	if(!M || !istype(M) || QDELETED(M))
		return "The module is no longer available for installation."
	if(M.rig && M.rig != src)
		return "\The [M] is already installed in \the [M.rig]."
	if(M in modules)
		return "\The [M] is already installed in \the [src]."
	if(extra_modules && (M in extra_modules))
		return "\The [M] is already queued for installation."
	var/list/existing = modules
	if(extra_modules && extra_modules.len)
		existing = modules + extra_modules
	if(!M.redundant)
		for(var/obj/item/rig_module/O in existing)
			if(!QDELETED(O) && O.type == M.type) //Exact type: subtypes are handled by incompatible_modules
				return "\The [src] already has a module of that type."
	for(var/obj/item/rig_module/O in existing)
		if(QDELETED(O))
			continue
		if(is_type_in_list(M, O.incompatible_modules) || is_type_in_list(O, M.incompatible_modules))
			return "\The [M] is incompatible with \the [O]."
	var/used = get_complexity_used()
	if(extra_modules && extra_modules.len)
		for(var/obj/item/rig_module/O in extra_modules)
			if(!QDELETED(O))
				used += O.complexity
	var/effective_max = complexity_max + extra_capacity
	if(M.complexity && used + M.complexity > effective_max)
		var/free_capacity = max(0, effective_max - used)
		return "\The [src] has no room left for \the [M] (it needs [M.complexity], [free_capacity] free)."
	return M.install_refusal(src)

/// Single source of truth for module installation. Used by New() and the suit
/// modification station.
/obj/item/clothing/suit/space/rig/proc/can_install_module(var/obj/item/rig_module/M, var/mob/user, var/feedback = TRUE)
	if(!M || !istype(M) || QDELETED(M))
		return FALSE
	var/refusal = install_refusal(M)
	if(refusal)
		if(feedback && user)
			to_chat(user, "<span class='warning'>[refusal]</span>")
		return FALSE
	return TRUE

/obj/item/clothing/suit/space/rig/proc/install_module(var/obj/item/rig_module/M, var/mob/user, var/bypass_checks = FALSE)
	if(!M || !istype(M) || QDELETED(M) || (M in modules) || (M.rig && M.rig != src))
		return FALSE
	if(!bypass_checks && !can_install_module(M, user))
		return FALSE
	// A module can only be installed from a mob's hands through the proper
	// inventory removal, otherwise held_items keeps a stale reference and the
	// same module can be installed on a second suit.
	if(ismob(M.loc))
		var/mob/holder = M.loc
		if(!holder.drop_item(M, src))
			return FALSE
	if(!(M in modules))
		modules.Add(M)
	M.rig = src
	M.forceMove(src)
	M.installed(user)
	recalculate_slowdown()
	if(wearer)
		M.on_equip()
	return TRUE

/obj/item/clothing/suit/space/rig/proc/uninstall_module(var/obj/item/rig_module/M, var/mob/user, var/deleting = FALSE)
	if(!M || !(M in modules))
		return FALSE
	if(!deleting && !M.can_uninstall(src, user, TRUE))
		return FALSE
	M.deactivate() //While rig is still set, so event-registering modules can unregister.
	if(wearer)
		M.on_unequip() //Mirror install_module(): a worn suit tells the module it is going away.
	modules.Remove(M)
	M.rig = null
	M.uninstalled(src, user)
	if(!deleting)
		if(!user || !user.put_in_hands(M))
			M.forceMove(get_turf(src))
	recalculate_slowdown()
	return TRUE

/// Restores slowdown from the unmodified base and re-applies every active
/// module's modifier. Replaces the old single previous_slowdown saved by the
/// speed module, which broke when two modules touched the same value.
/obj/item/clothing/suit/space/rig/proc/recalculate_slowdown()
	var/value = isnull(base_slowdown) ? slowdown : base_slowdown
	for(var/obj/item/rig_module/M in modules)
		if(QDELETED(M) || !M.activated)
			continue
		value = M.modify_slowdown(value)
	slowdown = value

/obj/item/clothing/suit/space/rig/equipped(mob/living/carbon/human/user, var/slot)
	if(slot == slot_wear_suit)
		wearer = user
		for(var/obj/item/rig_module/M in modules)
			if(QDELETED(M))
				continue
			M.on_equip()
	..()

/obj/item/clothing/suit/space/rig/unequipped(mob/living/carbon/human/user, var/from_slot = null)
	if(from_slot == slot_wear_suit)
		deactivate_suit(TRUE)
		for(var/obj/item/rig_module/M in modules)
			if(QDELETED(M))
				continue
			M.on_unequip()
	wearer = null
	..()

/obj/item/clothing/suit/space/rig/dropped()
	..()
	for(var/piece in all_hardsuit_pieces)
		toggle_piece(piece, wearer, ONLY_RETRACT)
	wearer = null

/obj/item/clothing/suit/space/rig/proc/is_fully_equipped()
	if(wearer?.wear_suit != src || loc != wearer)
		return FALSE
	if(head_type && !(H && wearer.head == H))
		return FALSE
	if(gloves_type && !(G && wearer.gloves == G))
		return FALSE
	if(boots_type && !(MB && wearer.shoes == MB))
		return FALSE
	return TRUE

/obj/item/clothing/suit/space/rig/process()
	if(gcDestroyed)
		return

	check_builtin_pieces()

	if(!is_fully_equipped())
		if(activated)
			deactivate_suit(FALSE)
	else if(activated)
		process_rig_modules()

/obj/item/clothing/suit/space/rig/proc/process_rig_modules()
	if(wearer?.timestopped)
		return

	if(!has_cell_charge())
		var/shut_down = FALSE
		for(var/obj/item/rig_module/R in modules)
			if(R.activated)
				R.deactivate()
				if(!R.activated)
					shut_down = TRUE
		if(shut_down && wearer)
			to_chat(wearer, "\The [src] reports: <span class = 'binaryradio'>Not enough power available! Modules shutting down.</span>")
		return

	for(var/obj/item/rig_module/R in modules)
		if(!R.activated)
			continue
		var/usage = R.get_power_usage()
		if(usage && !cell.use(usage))
			R.say_to_wearer("Not enough power available in [src]!")
			R.deactivate()
			continue
		R.do_process()

/obj/item/clothing/suit/space/rig/proc/check_builtin_pieces()
	for(var/obj/item/piece in all_hardsuit_parts)
		if(QDELETED(piece))
			all_hardsuit_parts.Remove(piece)
			continue
		if(piece?.loc != src && !(wearer?.is_wearing_item(piece)))
			if(istype(piece.loc, /mob/living))
				var/mob/living/M = piece.loc
				M.drop_from_inventory(piece)
			piece.forceMove(src)

/obj/item/clothing/suit/space/rig/proc/toggle_suit()
	if(!wearer?.is_wearing_item(src, slot_wear_suit))
		return
	if(!has_cell_charge())
		warn_parts_unpowered(wearer) // Carry on: deactivating still has to shut the modules down.
	if(!activated)
		initialize_suit()
	else
		deactivate_suit(FALSE, HARDSUIT_HEADGEAR)

/obj/item/clothing/suit/space/rig/proc/warn_parts_unpowered(var/mob/user)
	if(user && !user.incapacitated())
		to_chat(user, "\The [src] reports: <span class = 'binaryradio'>Insufficient power to move its parts. Replace or recharge the internal cell.</span>")

/obj/item/clothing/suit/space/rig/proc/initialize_suit(var/equip_all = TRUE)
	if(equip_all)
		for(var/piece in all_hardsuit_pieces)
			toggle_piece(piece, wearer, ONLY_DEPLOY)
	if(is_fully_equipped()) //Fully equipped? GOOD!
		if(H && wearer?.is_wearing_item(H, slot_head)) //I know we JUST ran a check, but still...
			H.toggle_light(wearer) //Lights on
			//We have a built-in tank, mask and our built-in helmet is equipped. Only connect: toggling would cut off internals that are already running.
			if(T && !wearer.internal && (wearer.wear_mask?.clothing_flags & MASKINTERNALS))
				wearer.toggle_internals(wearer, T)
		if(!has_cell_charge()) //No power to run the modules.
			return
		for(var/obj/item/rig_module/module in modules)
			if(!module.activated && !module.manual_disabled) //Skip what is already active or was switched off by the wearer.
				module.activate()
		activated = TRUE
		recalculate_slowdown()

/obj/item/clothing/suit/space/rig/proc/deactivate_suit(var/unequip_all = TRUE, var/unequip_single_piece = null)
	if(unequip_all)
		for(var/piece in all_hardsuit_pieces)
			toggle_piece(piece, wearer, ONLY_RETRACT)
	if(unequip_single_piece)
		toggle_piece(unequip_single_piece,wearer)
	for(var/obj/item/rig_module/R in modules)
		R.deactivate()
	activated = FALSE
	recalculate_slowdown()

/obj/item/clothing/suit/space/rig/proc/toggle_piece(var/piece, var/mob/living/initiator, var/deploy_mode)
	if(!has_cell_charge() || !wearer || !piece)
		return
	if(initiator == wearer && wearer.incapacitated()) // If the initiator isn't wearing the suit it's probably something like an AI/Bus.
		return

	var/obj/item/check_slot
	var/equip_to
	var/obj/item/use_obj

	switch(piece)
		if(HARDSUIT_HEADGEAR)
			equip_to = slot_head
			use_obj = H
			check_slot = wearer.head
		if(HARDSUIT_GLOVES)
			equip_to = slot_gloves
			use_obj = G
			check_slot = wearer.gloves
		if(HARDSUIT_BOOTS)
			equip_to = slot_shoes
			use_obj = MB
			check_slot = wearer.shoes

	if(use_obj)
		if(check_slot == use_obj && deploy_mode != ONLY_DEPLOY)
			var/mob/living/carbon/human/holder
			if(use_obj)
				holder = use_obj.loc
				if(istype(holder))
					if(use_obj && check_slot == use_obj)
						if(wearer.remove_from_mob(use_obj))
							to_chat(wearer, "\The [src] reports: <span class = 'binaryradio'>[use_obj.name] retracted successfully.</span>")
						use_obj.forceMove(src)
		else
			if(deploy_mode != ONLY_RETRACT)
				if(check_slot && check_slot == use_obj)
					return
				use_obj.forceMove(wearer)
				if(!wearer.equip_to_slot_if_possible(use_obj, equip_to, 0, 1))
					use_obj.forceMove(src)
					if(check_slot)
						if(initiator)
							to_chat(initiator, "\The [src] reports: <span class = 'binaryradio'>ERROR: Unable to deploy \the [use_obj.name] as \the [check_slot] [check_slot.gender == PLURAL ? "are" : "is"] in the way.</span>")
						return
				else
					to_chat(wearer, "\The [src] reports: <span class = 'binaryradio'>[use_obj.name] deployed successfully.</span>")

/obj/item/clothing/suit/space/rig/verb/toggle_helmet()

	set name = "Toggle Helmet"
	set desc = "Deploys or retracts your helmet."
	set category = "Hardsuit"
	set hidden = TRUE
	set src = usr.contents

	if(!wearer || !wearer.is_wearing_item(src, slot_wear_suit))
		to_chat(usr,"<span class='warning'>\The [src] is not being worn.</span>")
		return

	if(!has_cell_charge())
		warn_parts_unpowered(wearer)
		return
	toggle_piece(HARDSUIT_HEADGEAR,wearer)

/obj/item/clothing/suit/space/rig/verb/toggle_boots()

	set name = "Toggle Boots"
	set desc = "Deploys or retracts your boots."
	set category = "Hardsuit"
	set hidden = TRUE
	set src = usr.contents

	if(!wearer || !wearer.is_wearing_item(src, slot_wear_suit))
		to_chat(usr,"<span class='warning'>\The [src] is not being worn.</span>")
		return

	if(!has_cell_charge())
		warn_parts_unpowered(wearer)
		return
	toggle_piece(HARDSUIT_BOOTS,wearer)

/obj/item/clothing/suit/space/rig/verb/toggle_gloves()

	set name = "Toggle Gloves"
	set desc = "Deploys or retracts your gloves."
	set category = "Hardsuit"
	set hidden = TRUE
	set src = usr.contents

	if(!wearer || !wearer.is_wearing_item(src, slot_wear_suit))
		to_chat(usr,"<span class='warning'>\The [src] is not being worn.</span>")
		return

	if(!has_cell_charge())
		warn_parts_unpowered(wearer)
		return
	toggle_piece(HARDSUIT_GLOVES,wearer)

/obj/item/clothing/suit/space/rig/proc/get_module_radial_choices()
	var/list/choices = list()
	for(var/obj/item/rig_module/M in modules)
		if(QDELETED(M) || !M.toggleable) //Passive modules have nothing to switch, so they are left out of the menu.
			continue
		var/menu_state = M.radial_icon_state ? "[M.radial_icon_state]_[M.activated ? "on" : "off"]" : null
		var/image/module_icon
		if(has_icon(M.radial_icon, menu_state)) //Same helper cyborgs use to pick overlay states.
			module_icon = image(icon = M.radial_icon, icon_state = menu_state)
		else //No sprite for this module (or its on/off state): use the generic module icon.
			module_icon = image(icon = M.radial_icon, icon_state = "module")
		var/status
		if(M.activated)
			status = "active"
		else if(M.manual_disabled)
			status = "disabled"
		else
			status = "inactive"
		var/power = M.active_power_usage ? " ([M.active_power_usage] W)" : ""
		choices += list(list(M, module_icon, "[M.name] - [status][power]"))
	return choices

/obj/item/clothing/suit/space/rig/proc/toggle_module_menu(mob/user)
	if(!user || user.incapacitated()) //Stunned or restrained: no menu, and no "not wearing it" scolding.
		return
	if(user != wearer || !user.is_wearing_item(src, slot_wear_suit))
		to_chat(user, "<span class='warning'>You must be wearing \the [src].</span>")
		return
	if(!activated)
		to_chat(user, "<span class='warning'>Activate \the [src] first.</span>")
		return
	var/list/choices = get_module_radial_choices()
	if(!choices.len)
		to_chat(user, "<span class='warning'>\The [src] has no switchable modules installed.</span>")
		return
	var/obj/item/rig_module/chosen = show_radial_menu(user, user, choices, close_other_menus = TRUE)
	if(!chosen || user.incapacitated() || user != wearer || !activated || !(chosen in modules))
		return
	toggle_module(chosen, user)

/obj/item/clothing/suit/space/rig/proc/toggle_module(var/obj/item/rig_module/M, mob/user)
	if(!M || !(M in modules) || user.incapacitated() || user != wearer || !activated || !M.toggleable)
		return
	if(M.activated)
		M.deactivate()
		if(!M.activated)
			M.manual_disabled = TRUE
	else
		if(!has_cell_charge())
			warn_parts_unpowered(user)
			return
		if(!M.check_activate())
			to_chat(user, "<span class='warning'>\The [M] cannot be activated.</span>")
			return
		M.activate()
		if(M.activated)
			M.manual_disabled = FALSE
