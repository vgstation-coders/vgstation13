// A spell list fixed along the bottom of the screen, with an arrow at its right end that folds it away.
// To give a mob one, pass a subtype of this as the master_type of add_spell(). Each subtype is a bar of its own:
// a mob with two of them needs two values of bar_row, or they cover each other.
/obj/abstract/screen/movable/spell_master/bar
	name = "Abilities"
	icon_state = "grey_spell_ready"
	override_icon = 'icons/mob/screen_spell_bar.dmi'
	open_state = "bar_open"
	closed_state = "bar_closed"
	length = 15 // Buttons per row, the arrow included. The rest goes on the rows above.
	var/bar_row = 0 // Rows between this bar and the bottom of the screen

/obj/abstract/screen/movable/spell_master/bar/MouseDrop()
	return

/obj/abstract/screen/movable/spell_master/bar/MouseEntered(location,control,params)
	usr.client?.tooltips.show(src, mouse=params, title=name, content="Click to [is_folded() ? "show" : "hide"] these buttons")

// Kept on the client, so a player who folds a bar finds it folded in their next body too.
/obj/abstract/screen/movable/spell_master/bar/proc/is_folded()
	return type in spell_holder?.client?.folded_spell_bars

// 0 is a click on the arrow. The other values ask for a redraw after a login or a change of spells, which doesn't fold or unfold the bar.
/obj/abstract/screen/movable/spell_master/bar/toggle_open(var/forced_state = 0)
	var/client/C = spell_holder?.client
	if(!C)
		return
	if(!forced_state)
		C.folded_spell_bars ^= type
	showing = !is_folded()
	overlays.len = 0
	overlays += image(icon = override_icon, icon_state = showing ? open_state : closed_state)
	open_spellmaster()

// Buttons are placed from right to left, starting at the arrow, so that neither the arrow nor the pinned buttons move when the bar is folded.
/obj/abstract/screen/movable/spell_master/bar/open_spellmaster()
	var/client/C = spell_holder?.client
	if(!C)
		return
	var/list/pinned = list()
	var/list/foldable = list()
	for(var/obj/abstract/screen/spell/button in spell_objects)
		if(button.spell.pinned_to_bar)
			pinned.Insert(1, button)
		else
			foldable.Insert(1, button)

	var/slot = 0
	screen_loc = slot_screen_loc(slot++)
	for(var/obj/abstract/screen/spell/button in pinned + foldable)
		if(!showing && !button.spell.pinned_to_bar)
			button.handle_icon_updates = 0
			C.screen -= button
			continue
		button.screen_loc = slot_screen_loc(slot++)
		button.handle_icon_updates = 1
		button.update_charge(1)
		button.update_alert(spell_holder)
		C.screen += button

/obj/abstract/screen/movable/spell_master/bar/proc/slot_screen_loc(var/slot)
	var/columns = length
	var/view = get_view_size()
	if(isnum(view))
		columns = min(columns, view*2 + 1)
	return "EAST-[slot % columns],SOUTH+[bar_row + round(slot / columns)]:[6*PIXEL_MULTIPLIER]"

/obj/abstract/screen/movable/spell_master/bar/ghost
	name = "Ghost Abilities"

/obj/abstract/screen/spell
	var/image/alert_overlay

// Makes the button flash for as long as its spell wants the user's attention.
/obj/abstract/screen/spell/proc/update_alert(var/mob/user)
	var/wanted = spell?.wants_attention(user)
	if(wanted && !alert_overlay)
		alert_overlay = image(icon = 'icons/mob/screen_spell_bar.dmi', icon_state = "alert")
		overlays += alert_overlay
	else if(!wanted && alert_overlay)
		overlays -= alert_overlay
		alert_overlay = null

// Call this when what a spell's wants_attention() returns may have changed.
/mob/proc/update_spell_alerts()
	for(var/obj/abstract/screen/movable/spell_master/bar/bar in spell_masters)
		for(var/obj/abstract/screen/spell/button in bar.spell_objects)
			button.update_alert(src)

/client
	// Types of the spell bars this player has folded away
	var/list/folded_spell_bars = list()

/spell
	/// On a spell bar, keeps the button on the screen while the bar is folded
	var/pinned_to_bar = FALSE

/// Public: whether the spell's button on a spell bar should flash for this user. See /mob/proc/update_spell_alerts()
/spell/proc/wants_attention(mob/user)
	return FALSE
