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
	/// TRUE while the module is busy: not ready, with no timed cooldown running.
	var/equipment_busy = FALSE
	/// Set when the module was made ready before its cooldown ran out.
	var/equipment_cooldown_dismissed = FALSE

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
	if((user!=linked_mech.occupant) || (linked_mech.get_charge() <= 0))
		return FALSE
	else
		// A module's cooldown is checked by the module itself (action_checks), so its
		// button never blocks a click or prints the spell recharge message.
		return ..(linked_equipment ? TRUE : skipcharge, user)

/// A module's button only shows its cooldown, so casting it never changes the fill.
/spell/mech/take_charge(mob/user, skipcharge)
	if(linked_equipment)
		return
	..()

/// Works out what a module button shows from the module and the chassis cooldown:
/// - a timed cooldown running: the base icon with a fill of (total - remaining) / total, where
///   the total is the length of the cooldown the chassis started (so a module attached half way
///   through shows the same fill as the others of its type);
/// - busy (not ready, no timed cooldown): the base icon with no fill;
/// - otherwise: the ready icon.
/// The button reads the chassis deadline instead of running its own countdown. It sets
/// charge_counter, charge_cooldown_max and the busy flag (plus the early-ready flag when asked),
/// so the fill always matches the real cooldown.
/spell/mech/proc/sync_equipment_cooldown()
	if(!linked_equipment || QDELETED(linked_equipment) || !linked_equipment.chassis)
		return
	var/remaining = linked_equipment.get_cooldown_remaining()
	var/busy = !linked_equipment.equip_ready && !linked_equipment.cooldown_active
	if(remaining <= 0)
		equipment_cooldown_dismissed = FALSE
		equipment_busy = busy
		charge_counter = 0
		charge_cooldown_max = busy ? MECHA_BUTTON_BUSY_COOLDOWN : 0
		return
	if(equipment_cooldown_dismissed)
		// The module was made ready early, so the button stays ready (or busy) until the next shot.
		equipment_busy = !linked_equipment.equip_ready
		charge_counter = 0
		charge_cooldown_max = equipment_busy ? MECHA_BUTTON_BUSY_COOLDOWN : 0
		return
	equipment_busy = FALSE
	var/total = max(linked_equipment.chassis.get_equipment_cooldown_length(linked_equipment.type), remaining)
	charge_cooldown_max = total
	// world.time is a float, so the difference can come out a hair above 0 at the very start of a
	// cooldown. Keeping it to 0.01 of a decisecond stops that from drawing a fill.
	charge_counter = round(max(total - remaining, 0), 0.01)

/// Redraws the button after the module or its cooldown changed. If dismiss is set and a
/// cooldown is still running, the module was made ready early and the button shows it.
/spell/mech/proc/refresh_equipment_cooldown(dismiss = FALSE)
	if(dismiss && linked_equipment?.get_cooldown_remaining() > 0)
		equipment_cooldown_dismissed = TRUE
	sync_equipment_cooldown()
	connected_button?.update_charge(TRUE)

/// A timed cooldown just started on this module (or one of its type).
/spell/mech/proc/start_equipment_cooldown()
	equipment_cooldown_dismissed = FALSE
	refresh_equipment_cooldown()

/// A busy module has no real cooldown, so its tooltip does not show one.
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
