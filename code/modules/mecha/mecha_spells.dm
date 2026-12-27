// Mecha subsystem: equipment spells shown on the pilot's HUD (split out of mecha.dm).

//////////////////////
/////// Spells ///////
//////////////////////
/spell/mech
	user_type = USER_TYPE_MECH
	range = 0
	invocation = "none"
	invocation_type = SP_INV_NONE
	panel = "Mech Modules"
	spell_flags = null
	charge_type = SP_RECHARGE
	charge_cooldown_max = 0
	charge_counter = 0
	hud_state = "mecha_equip"
	override_base = "mech"
	var/obj/mecha/linked_mech
	var/obj/item/mecha_parts/mecha_equipment/linked_equipment
	/// Not ready, with no timed cooldown running.
	var/equipment_busy = FALSE
	var/cooldown_cut_short = FALSE

/spell/mech/New(var/obj/mecha/M, var/obj/item/mecha_parts/mecha_equipment/ME)
	src.linked_mech = M
	if(ME)
		src.linked_equipment = ME
		name = ME.name
		hud_state = ME.icon_state
		override_icon = ME.icon
	charge_counter = charge_cooldown_max
	desc = "[name]"

/spell/mech/Destroy()
	..()
	linked_mech = null
	linked_equipment = null

/spell/mech/cast(list/targets, mob/user)
	if(!linked_mech)
		return
	if(linked_equipment)
		if(!(linked_equipment in linked_mech.equipment))
			return
		if(linked_mech.selected != linked_equipment)
			linked_equipment.activate()
		else
			linked_equipment.alt_action()

/spell/mech/cast_check(skipcharge = 0, mob/user = usr)
	if(!linked_mech)
		return FALSE
	if(linked_equipment && !(linked_equipment in linked_mech.equipment))
		return FALSE
	if(!linked_mech.is_pilot(user) || (linked_mech.get_charge() <= 0))
		return FALSE
	else
		// The module checks its own cooldown (action_checks), so its button never blocks a click.
		return ..(linked_equipment ? TRUE : skipcharge, user)

/// A module's button only shows its cooldown, so casting it never changes the fill.
/spell/mech/take_charge(mob/user, skipcharge)
	if(linked_equipment)
		return
	..()

/// Syncs the button fill to the chassis cooldown deadline.
/spell/mech/proc/sync_equipment_cooldown()
	if(!linked_equipment || QDELETED(linked_equipment) || !linked_equipment.chassis)
		return
	var/remaining = linked_equipment.get_cooldown_remaining()
	var/busy = !linked_equipment.equip_ready && !linked_equipment.cooldown_active
	if(remaining <= 0)
		cooldown_cut_short = FALSE
		equipment_busy = busy
		charge_counter = 0
		charge_cooldown_max = busy ? MECHA_BUTTON_BUSY_COOLDOWN : 0
		return
	if(cooldown_cut_short)
		equipment_busy = !linked_equipment.equip_ready
		charge_counter = 0
		charge_cooldown_max = equipment_busy ? MECHA_BUTTON_BUSY_COOLDOWN : 0
		return
	equipment_busy = FALSE
	// The stored length, because deadline - world.time can come out a hair over it as a float.
	var/total = linked_equipment.chassis.get_equipment_cooldown_length(linked_equipment.type) || remaining
	charge_cooldown_max = total
	// world.time is a float, so the difference can come out a hair above 0 at the very start of a
	// cooldown. Keeping it to 0.01 of a decisecond stops that from drawing a fill.
	charge_counter = round(max(total - remaining, 0), 0.01)

/spell/mech/proc/refresh_equipment_cooldown(dismiss = FALSE)
	if(dismiss && linked_equipment?.get_cooldown_remaining() > 0)
		cooldown_cut_short = TRUE
	sync_equipment_cooldown()
	connected_button?.update_charge(TRUE)

/spell/mech/proc/start_equipment_cooldown()
	cooldown_cut_short = FALSE
	refresh_equipment_cooldown()

/spell/mech/show_cooldown_in_tooltip()
	return !equipment_busy

/spell/mech/generate_tooltip(var/previous_data = "")
	. = ..()
	if(equipment_busy)
		. += "<br>Busy"

/spell/mech/choose_targets(mob/user = usr)
	return list(user)

/obj/mecha/proc/refresh_spells()
	if(!occupant)
		return
	for(var/spell/mech/MS in intrinsic_spells)
		occupant.add_spell(MS, "mech_spell_ready", /obj/abstract/screen/movable/spell_master/mech)
	for(var/obj/item/mecha_parts/mecha_equipment/W in equipment)
		var/spell/mech/MS
		if(W.linked_spell)
			MS = W.linked_spell
			occupant.add_spell(MS, "mech_spell_ready", /obj/abstract/screen/movable/spell_master/mech)
		for(var/spell/mech/ES in W.extra_spells)
			occupant.add_spell(ES, "mech_spell_ready", /obj/abstract/screen/movable/spell_master/mech)

/obj/mecha/proc/remove_mech_spells()
	for(var/spell/mech/MS in occupant.spell_list)
		occupant.remove_spell(MS)

/obj/mecha/proc/equip_module(var/obj/item/mecha_parts/mecha_equipment/ME)
	if(ME)
		src.selected = ME
		src.occupant_message("You switch to [ME]")
		src.visible_message("[src] raises [ME]")
		send_byjax(src.occupant,"exosuit.browser","eq_list",src.get_equipment_list())

/spell/mech/proc/update_spell_icon() //overwritten by painting a mech
