// A spell list laid out as a bar, with an arrow at one end that folds it away. Dragging the arrow moves the bar.
// To give a mob one, pass a subtype of this as the master_type of add_spell(). Each subtype is a bar of its own:
// a mob with two of them needs two values of screen_loc, or they cover each other.
/obj/abstract/screen/movable/spell_master/bar
	name = "Abilities"
	icon_state = "grey_spell_ready"
	override_icon = 'icons/mob/screen_spell_bar.dmi'
	open_state = "bar_open"
	closed_state = "bar_closed"
	length = 15 // Buttons per row at most, the arrow included. The rest goes on the rows below, or above if the bar is in the bottom half.
	movable_while_open = TRUE

/obj/abstract/screen/movable/spell_master/bar/MouseDrop(over_object, src_location, over_location, src_control, over_control, params)
	if(over_object == src) // A click with an unsteady hand
		return Click(src_location, src_control, params)
	..()
	var/client/C = spell_holder?.client
	if(moved && C)
		C.spell_bar_locs[type] = moved
	toggle_open(1)

/obj/abstract/screen/movable/spell_master/bar/Click(location, control, params)
	if(params2list(params)["right"]) // The right button only drags
		return
	..()

/obj/abstract/screen/movable/spell_master/bar/MouseEntered(location,control,params)
	usr.client?.tooltips.show(src, mouse=params, title=name, content="Click to [is_folded() ? "show" : "hide"] these buttons. Drag to move them.")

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
	open_spellmaster()
	// The arrow points the way the buttons go when it's clicked. The icons are drawn for a bar on the left of its arrow.
	overlays.len = 0
	overlays += image(icon = override_icon, icon_state = showing == goes_left() ? open_state : closed_state)

// Buttons are placed starting at the arrow, so that neither the arrow nor the pinned buttons move when the bar is folded.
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

	screen_loc = C.spell_bar_locs[type] || initial(screen_loc)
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

// Whether the buttons are on the left of the arrow: they go towards the far side of the screen, where there is room for them.
/obj/abstract/screen/movable/spell_master/bar/proc/goes_left()
	return decode_screen_X(splittext(screen_loc, ",")[1]) > get_view_size()

// Slot 0 is the arrow, at screen_loc. A row ends early at the edge of the screen: a button past it would shrink the whole map.
/obj/abstract/screen/movable/spell_master/bar/proc/slot_screen_loc(var/slot)
	var/list/arrow = splittext(screen_loc, ",")
	var/x_pixels = text2num(splittext(arrow[1], ":")[2])
	var/y_pixels = text2num(splittext(arrow[2], ":")[2])
	var/x = decode_screen_X(splittext(arrow[1], ":")[1])
	var/y = decode_screen_Y(splittext(arrow[2], ":")[1])
	var/view = get_view_size()
	var/size = view*2 + 1

	var/left = goes_left()
	var/columns = left ? x : size - x + 1
	if(left ? x_pixels < 0 : x_pixels > 0) // The last button would be cut off
		columns--
	columns = min(columns, length)
	var/column = slot % columns
	var/row = round(slot / columns)

	// Counted from the edges, so the bar keeps its shape if the size of the view changes
	var/x_loc = left ? "EAST-[size - x + column]" : "WEST+[x - 1 + column]"
	var/y_loc = y > view ? "NORTH-[size - y + row]" : "SOUTH+[y - 1 + row]"
	return "[x_loc]:[x_pixels],[y_loc]:[y_pixels]"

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
	// Where this player has moved their spell bars to: screen_loc by type
	var/list/spell_bar_locs = list()

/spell
	/// On a spell bar, keeps the button on the screen while the bar is folded
	var/pinned_to_bar = FALSE

/// Public: whether the spell's button on a spell bar should flash for this user. See /mob/proc/update_spell_alerts()
/spell/proc/wants_attention(mob/user)
	return FALSE
