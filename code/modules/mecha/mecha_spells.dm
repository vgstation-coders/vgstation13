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
	// Finish any recharge loop that is still counting so it does not outlive the spell.
	charge_counter = charge_cooldown_max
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
	if((user!=linked_mech.occupant) || (linked_mech.get_charge() <= 0))
		return FALSE
	else
		// A module's cooldown is checked by the module itself (action_checks), so its
		// button never blocks a click or prints the spell recharge message.
		return ..(linked_equipment ? TRUE : skipcharge, user)

/// A module's button only shows its cooldown, so casting it never starts a recharge.
/spell/mech/take_charge(mob/user, skipcharge)
	if(linked_equipment)
		return
	..()

/// Starts showing a module cooldown of delay deciseconds: the base recharge fill grows from
/// empty to full. The fill is advanced by the spell's own recharge loop (process()).
/spell/mech/proc/start_equipment_cooldown(delay)
	if(delay <= 0)
		return
	// A loop that is already counting keeps running for the new, restarted cooldown.
	var/loop_running = charge_counter < charge_cooldown_max
	charge_cooldown_max = delay
	charge_counter = 0
	if(!loop_running)
		process()
	connected_button?.update_charge(TRUE)

/// The module is ready again: show the full ready button and stop the recharge loop.
/spell/mech/proc/end_equipment_cooldown()
	if(charge_counter >= charge_cooldown_max)
		return
	charge_counter = charge_cooldown_max
	connected_button?.update_charge(TRUE)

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
