/*
	The hud datum
	Used to show and hide huds for all the different mob types,
	including inventories and item quick actions.
*/
var/global/obj/abstract/screen/clicker/catcher = new()

/datum/hud
	var/mob/mymob

	// The look the player picked in the preferences, used by add_screen_object()
	var/ui_style = 'icons/mob/screen1_Midnight.dmi'
	var/ui_color
	var/ui_alpha = 255

	// Every screen object of this HUD, by its key (hud_key => screen object)
	var/list/screen_objects = list()
	// The same objects sorted by group (group => list of screen objects)
	var/list/screen_groups = list()

	var/obj/abstract/screen/grab_intent
	var/obj/abstract/screen/hurt_intent
	var/obj/abstract/screen/disarm_intent
	var/obj/abstract/screen/help_intent

	var/hud_shown = TRUE			//Used for the HUD toggle (F12)
	var/inventory_shown = TRUE		//the inventory
	var/show_intent_icons = FALSE
	var/hotkey_ui_hidden = FALSE	//This is to hide the buttons that can be used via hotkeys. (hotkeybuttons list of buttons)

	var/obj/abstract/screen/lingchemdisplay
	var/obj/abstract/screen/vampire_blood_display // /vg/
	var/obj/abstract/screen/spider_food_display // /vg/
	var/obj/abstract/screen/spiderling_growth_display // /vg/
	var/obj/abstract/screen/spider_queen_counter // /vg/
	var/obj/abstract/screen/countdown_display // /vg/
	var/obj/abstract/screen/cult_Act_display // /vg/
	var/obj/abstract/screen/cult_tattoo_display // /vg/
	var/list/obj/abstract/screen/hand_hud_objects = list()
	var/hand_style_applied = FALSE	// Whether the hand buttons follow the player's UI color and alpha
	var/list/datum/inventory_slot/inventory_slots = list()	// The equipment slots of this HUD, see add_inventory_slot()
	var/obj/abstract/screen/action_intent
	var/obj/abstract/screen/move_intent
	var/obj/abstract/screen/streamer_display // Sponsored
	var/obj/abstract/screen/rest_intent

	var/obj/abstract/screen/movable/action_button/hide_toggle/hide_actions_toggle
	var/action_buttons_hidden = FALSE

	// Older names for the lists in screen_groups. These are the very same list objects, never assign to them.
	var/list/adding	// HUD_GROUP_STATIC
	var/list/other	// HUD_GROUP_TOGGLEABLE_INVENTORY
	var/obj/abstract/screen/holomap/holomap_obj
	var/list/obj/abstract/screen/hotkeybuttons	// HUD_GROUP_HOTKEYS

/datum/hud/New(mob/owner)
	mymob = owner

	adding = screen_groups[HUD_GROUP_STATIC] = list()
	other = screen_groups[HUD_GROUP_TOGGLEABLE_INVENTORY] = list()
	hotkeybuttons = screen_groups[HUD_GROUP_HOTKEYS] = list()
	screen_groups[HUD_GROUP_INFO] = list()

	hide_actions_toggle = new
	hide_actions_toggle.InitialiseIcon(src)

	instantiate()
	..()

/datum/hud/Destroy()
	for(var/hud_key in screen_objects)
		var/obj/abstract/screen/S = screen_objects[hud_key]
		if(S)
			S.registered_hud = null
	screen_objects = null
	screen_groups = null
	grab_intent = null
	hurt_intent = null
	disarm_intent = null
	help_intent = null
	lingchemdisplay = null
	vampire_blood_display = null
	cult_Act_display = null
	cult_tattoo_display = null
	hand_hud_objects = null
	inventory_slots = null
	action_intent = null
	move_intent = null
	adding = null
	other = null
	hide_actions_toggle = null
	hotkeybuttons = null
	mymob = null

	return ..()


// Puts the items that sit in the slots of the HUD on the place of their slot button, or takes them off the screen when
// that part of the HUD is hidden. groups limits the update to the slots of those groups, by default all slots are updated.
/datum/hud/proc/update_inventory_slots(list/groups)
	if(!mymob)
		return

	for(var/datum/inventory_slot/slot in inventory_slots)
		if(groups && !(slot.group in groups))
			continue
		var/obj/item/I = mymob.get_item_by_slot(slot.slot_id)
		if(!I)
			continue
		I.screen_loc = (hud_shown && is_group_wanted(slot.group)) ? slot.screen_loc : null

/*
	Screen object registry

	Every screen object a HUD creates goes through add_screen_object(). It sits in screen_objects under its key and in
	screen_groups under its group, and it removes itself from both when it is deleted (see /obj/abstract/screen/Destroy).
*/

/datum/hud/proc/apply_ui_style(obj/abstract/screen/S)
	// Gives the object the color and alpha of the player's UI choice. Only the elements that opt in get them,
	// the others keep their own look (fixed icons like screen1.dmi, the colored race and role huds...).
	if(ui_color)
		S.color = ui_color
	if(ui_alpha)
		S.alpha = ui_alpha

// type_or_obj: the type of the screen object to create, or an existing screen object to register.
// hud_key: the name the object can be found under in screen_objects. Adding a second object under a key that is
//   in use unregisters the old one, but does not delete it.
// group: one of the HUD_GROUP_ defines.
// ui_icon: the icon file to use. Leave it out to keep the icon of the object.
// ui_loc: the screen_loc to use. Leave it out to keep the screen_loc of the object.
// apply_style: TRUE if the object follows the color and alpha the player chose in the preferences.
// var_pointer: a pointer (&mymob.healths) to the var that holds the object. The var is set to the object now.
// clear_var: TRUE if the var is also set back to null when the object is deleted. Leave it FALSE for the vars that the
//   rest of the code expects to stay set after the HUD is rebuilt (like the zone selector of a possessed NPC).
/datum/hud/proc/add_screen_object(type_or_obj, hud_key, group, ui_icon, ui_loc, apply_style = FALSE, var_pointer, clear_var = TRUE)
	var/obj/abstract/screen/S
	if(ispath(type_or_obj))
		S = new type_or_obj
	else
		S = type_or_obj

	if(ui_icon)
		S.icon = ui_icon
	if(ui_loc)
		S.screen_loc = ui_loc
	if(apply_style)
		apply_ui_style(S)

	var/obj/abstract/screen/old = screen_objects[hud_key]
	if(old && old != S)
		remove_screen_object(old)
	S.registered_hud = src
	S.hud_key = hud_key
	S.hud_group = group
	screen_objects[hud_key] = S
	var/list/group_list = screen_groups[group]
	if(!group_list)
		group_list = screen_groups[group] = list()
	group_list += S

	if(var_pointer)
		*var_pointer = S
		if(clear_var)
			S.pointer_to_var = var_pointer
	return S

// Takes the object out of the registry. This does not delete it and does not touch the client's screen.
// The object forgets its var pointer, so deleting it later cannot clear a var that holds a newer object.
/datum/hud/proc/remove_screen_object(obj/abstract/screen/S)
	if(screen_objects && screen_objects[S.hud_key] == S)
		screen_objects -= S.hud_key
	if(screen_groups)
		var/list/group_list = screen_groups[S.hud_group]
		if(group_list)
			group_list -= S
	if(hand_hud_objects)
		hand_hud_objects -= S
	S.registered_hud = null
	S.pointer_to_var = null

// Adds the intent selector and, if it is asked for, the four small clickable quarters on top of it.
// ui_icon is the icon file of the selector, icon_state its starting state.
/datum/hud/proc/add_intent_selector(ui_icon, icon_state, corners = TRUE)
	add_screen_object(/obj/abstract/screen/act_intent, "act_intent", HUD_GROUP_STATIC, ui_icon, ui_acti, FALSE, &action_intent)
	action_intent.icon_state = icon_state
	if(!corners)
		return

	var/obj/abstract/screen/act_intent_corner/corner
	corner = add_screen_object(/obj/abstract/screen/act_intent_corner/help, "help_intent", HUD_GROUP_STATIC, null, ui_acti, FALSE, &help_intent)
	corner.make_click_icon(ui_icon)
	corner = add_screen_object(/obj/abstract/screen/act_intent_corner/disarm, "disarm_intent", HUD_GROUP_STATIC, null, ui_acti, FALSE, &disarm_intent)
	corner.make_click_icon(ui_icon)
	corner = add_screen_object(/obj/abstract/screen/act_intent_corner/grab, "grab_intent", HUD_GROUP_STATIC, null, ui_acti, FALSE, &grab_intent)
	corner.make_click_icon(ui_icon)
	corner = add_screen_object(/obj/abstract/screen/act_intent_corner/harm, "harm_intent", HUD_GROUP_STATIC, null, ui_acti, FALSE, &hurt_intent)
	corner.make_click_icon(ui_icon)

// The buttons that show what each hand holds. apply_style is remembered so update_hand_icons() can rebuild them alike.
/datum/hud/proc/init_hand_icons(new_icon, apply_style = FALSE)
	hand_style_applied = apply_style
	for(var/i = 1 to mymob.held_items.len) //Hands
		var/limb_name = mymob.get_index_limb_name(i)
		var/hand_type = /obj/abstract/screen/inventory/held_item
		if(limb_name == "hand") // Hands past the first two have no left/right name, see held_item/extra
			hand_type = /obj/abstract/screen/inventory/held_item/extra

		var/obj/abstract/screen/inventory/inv_box = add_screen_object(hand_type, "hand_[i]", HUD_GROUP_STATIC, new_icon ? new_icon : 'icons/mob/screen1_White.dmi', mymob.get_held_item_ui_location(i), apply_style)
		if(hand_type == /obj/abstract/screen/inventory/held_item)
			inv_box.name = limb_name

		if(mymob.get_direction_by_index(i) == "right_hand")
			inv_box.dir = WEST
		else
			inv_box.dir = EAST

		if(mymob && mymob.active_hand == i)
			inv_box.icon_state = "hand_active"
		inv_box.slot_id = null
		inv_box.hand_index = i
		hand_hud_objects += inv_box

/datum/hud/proc/update_hand_icons()
	var/obj/abstract/screen/inventory/example = locate(/obj/abstract/screen/inventory) in hand_hud_objects

	var/new_icon = 'icons/mob/screen1_White.dmi'
	if(example)
		new_icon = example.icon

	for(var/obj/abstract/screen/inventory/IN in hand_hud_objects)
		if(mymob.client)
			mymob.client.screen -= IN

		remove_screen_object(IN)
		qdel(IN)

	if(mymob.client)
		init_hand_icons(new_icon, hand_style_applied)
		mymob.client.screen += hand_hud_objects

// Creates the screen objects of this kind of HUD and gives them to the client. Every kind of mob that has its own
// HUD gets a subtype of /datum/hud that overrides this and is named by the mob's hud_type var.
/datum/hud/proc/initialize_screen_objects()
	return

// The movement intent button
/datum/hud/proc/add_move_intent(ui_icon, apply_style = FALSE)
	add_screen_object(/obj/abstract/screen/move_intent, "move_intent", HUD_GROUP_STATIC, ui_icon, ui_movi, apply_style, &move_intent)
	move_intent.icon_state = (mymob.m_intent == "run" ? "running" : "walking")

// The health indicator of the mob. icon_state is optional, the health icons are named differently for some mobs.
/datum/hud/proc/add_health_display(ui_icon, ui_loc = ui_health, icon_state, clear_var = TRUE)
	var/obj/abstract/screen/S = add_screen_object(/obj/abstract/screen/health, "health", HUD_GROUP_INFO, ui_icon, ui_loc, FALSE, &mymob.healths, clear_var)
	if(icon_state)
		S.icon_state = icon_state
	return S

// The pull indicator of mobs that do not have it with the hotkey buttons.
/datum/hud/proc/add_pull_display(ui_icon, ui_loc = ui_pull_resist, clear_var = TRUE)
	return add_screen_object(/obj/abstract/screen/pull, "pull", HUD_GROUP_INFO, ui_icon, ui_loc, FALSE, &mymob.pullin, clear_var)

// The body part selector. Some mobs keep the default icon, so ui_icon can be left out.
// clear_var is FALSE for the mobs whose combat code keeps reading zone_sel.selecting after the HUD is gone (a possessed
// NPC that ghosts, for one), so deleting the selector must not null mymob.zone_sel for them.
/datum/hud/proc/add_zone_selector(ui_icon, apply_style = FALSE, clear_var = TRUE)
	var/obj/abstract/screen/zone_sel/S = add_screen_object(/obj/abstract/screen/zone_sel, "zone_sel", HUD_GROUP_INFO, ui_icon, null, apply_style, &mymob.zone_sel, clear_var)
	S.update_icon()
	return S

// The gun mode button, plus the buttons for the permissions that show up while aiming at someone.
/datum/hud/proc/add_gun_buttons(clear_var = TRUE)
	add_screen_object(/obj/abstract/screen/gun/mode, "gun_mode", HUD_GROUP_INFO, null, null, FALSE, &mymob.gun_setting_icon, clear_var)

	if (mymob.client)
		if (mymob.client.gun_mode) // If in aim mode, correct the sprite
			mymob.gun_setting_icon.dir = 2
	for(var/obj/item/weapon/gun/G in mymob) // If targeting someone, display other buttons
		if (G.target)
			mymob.item_use_icon = add_screen_object(/obj/abstract/screen/gun/item, "gun_item", HUD_GROUP_STATIC)
			if (mymob.client.target_can_click)
				mymob.item_use_icon.dir = 1

			if (mymob.client.target_can_move)
				mymob.gun_run_icon = add_screen_object(/obj/abstract/screen/gun/run, "gun_run", HUD_GROUP_STATIC)
				if (mymob.client.target_can_run)
					mymob.gun_run_icon.dir = 1

			mymob.gun_move_icon = add_screen_object(/obj/abstract/screen/gun/move, "gun_move", HUD_GROUP_STATIC)
			if (mymob.client.target_can_move)
				mymob.gun_move_icon.dir = 1

// A button for one equipment slot. dir picks the sprite of the button, some icons only have a background in one direction.
/datum/hud/proc/add_inventory_button(hud_key, group, button_name, slot, button_icon_state, button_loc, button_dir = SOUTH, ui_icon, apply_style = FALSE)
	var/obj/abstract/screen/inventory/inv_box = add_screen_object(/obj/abstract/screen/inventory, hud_key, group, ui_icon, button_loc, apply_style)
	inv_box.name = button_name
	inv_box.dir = button_dir
	inv_box.slot_id = slot
	inv_box.icon_state = button_icon_state
	return inv_box

// Builds the button of a slot from its datum and remembers the datum, so update_inventory_slots() can place the item of the slot.
/datum/hud/proc/add_inventory_slot(datum/inventory_slot/slot, ui_icon, apply_style = FALSE)
	inventory_slots += slot
	return add_inventory_button(slot.get_hud_key(), slot.group, slot.name, slot.slot_id, slot.icon_state, slot.screen_loc, slot.dir, ui_icon, apply_style)

// The two small buttons that swap the active hand.
/datum/hud/proc/add_swap_hand_buttons(ui_icon, apply_style = FALSE, loc1 = ui_swaphand1, loc2 = ui_swaphand2)
	var/obj/abstract/screen/using = add_screen_object(/obj/abstract/screen/inventory/swap_hand, "swap_hand_1", HUD_GROUP_STATIC, ui_icon, loc1, apply_style)
	using.icon_state = "hand1"
	using = add_screen_object(/obj/abstract/screen/inventory/swap_hand, "swap_hand_2", HUD_GROUP_STATIC, ui_icon, loc2, apply_style)
	using.icon_state = "hand2"

/datum/hud/proc/instantiate()
	if(!ismob(mymob))
		return FALSE
	if(!mymob.client)
		return FALSE

	if(!mymob.client.prefs)
		ui_style = ui_style2icon("Midnight")
		ui_color = null
		ui_alpha = 255
	else
		ui_style = ui_style2icon(mymob.client.prefs.get_pref(/datum/preference_setting/string/UI_style))
		ui_color = mymob.client.prefs.get_pref(/datum/preference_setting/string/UI_style_color)
		ui_alpha = mymob.client.prefs.get_pref(/datum/preference_setting/numerical/UI_style_alpha)

	initialize_screen_objects()
	var/datum/role/cultist/C = iscultist(mymob)
	if (C)
		C.update_cult_hud()

	if(isliving(mymob))
		var/mob/living/L = mymob
		L.schematics_background = add_screen_object(/obj/abstract/screen/modules_background, "schematics_background", HUD_GROUP_STATIC)

	add_screen_object(/obj/abstract/screen/holomap, "holomap", HUD_GROUP_INFO, null, "SOUTH,WEST", FALSE, &holomap_obj)
	holomap_obj.name = "holomap"
	holomap_obj.icon = null
	holomap_obj.icon_state = ""
	holomap_obj.mouse_opacity = 0
	holomap_obj.alpha = 255

	mymob.client.screen += src.holomap_obj

	reload_fullscreen()
	update_parallax_existence()

// Whether the player wants the objects of a group on screen while the HUD is shown.
/datum/hud/proc/is_group_wanted(group)
	switch(group)
		if(HUD_GROUP_TOGGLEABLE_INVENTORY)
			return inventory_shown
		if(HUD_GROUP_HOTKEYS)
			return !hotkey_ui_hidden
	return TRUE

// Hides or shows the HUD, this is what F12 does. The hands, the intent selector and the status displays stay visible.
/datum/hud/proc/toggle_hud_shown()
	var/client/C = mymob.client
	if(hud_shown)
		hud_shown = FALSE
		for(var/group in list(HUD_GROUP_STATIC, HUD_GROUP_TOGGLEABLE_INVENTORY, HUD_GROUP_HOTKEYS))
			C.screen -= screen_groups[group]

		//Due to some poor coding some things need special treatment:
		//These ones are a part of the groups above but we want them to stay
		C.screen += hand_hud_objects
		C.screen += action_intent		//we want the intent swticher visible
		action_intent.screen_loc = ui_acti_alt	//move this to the alternative position, where zone_select usually is.

		//These ones are status displays that are not in the groups above but we want them gone.
		for(var/obj/abstract/screen/S in screen_groups[HUD_GROUP_INFO])
			if(S.hides_with_hud)
				C.screen -= S

	else
		hud_shown = TRUE
		for(var/group in list(HUD_GROUP_STATIC, HUD_GROUP_TOGGLEABLE_INVENTORY, HUD_GROUP_HOTKEYS))
			if(is_group_wanted(group))
				C.screen += screen_groups[group]

		action_intent.screen_loc = ui_acti //Restore intent selection to the original position
		for(var/obj/abstract/screen/S in screen_groups[HUD_GROUP_INFO])
			if(S.hides_with_hud)
				C.screen += S

//Triggered when F12 is pressed (Unless someone changed something in the DMF)
/mob/verb/button_pressed_F12()
	set name = "F12"
	set hidden = TRUE

	if(hud_used && client)
		if(ishuman(src))
			if(!src.client)
				return

			hud_used.toggle_hud_shown()

			hud_used.update_inventory_slots()
			update_action_buttons(TRUE)
		else
			to_chat(usr, "<span class='warning'>Inventory hiding is currently only supported for human mobs, sorry.</span>")
	else
		to_chat(usr, "<span class='warning'>This mob type does not use a HUD.</span>")

/datum/hud/proc/toggle_show_schematics_display(var/list/override = null,clear = 0, var/obj/item/device/rcd/R)
	if(!isliving(mymob))
		return

	var/mob/living/L = mymob

	L.shown_schematics_background = (!clear ? !L.shown_schematics_background : 0)
	update_schematics_display(override, clear, R)

/datum/hud/proc/update_schematics_display(var/list/override = null, clear,var/obj/item/device/rcd/R)
	if(!isliving(mymob))
		return

	var/mob/living/L = mymob

	if(L.shown_schematics_background && !clear)

		if(!istype(R))
			R = L.get_active_hand()
			if(!istype(R))
				return

		if((!R.schematics || !R.schematics.len) && !override)
			to_chat(usr, "<span class='danger'>This [R] has no schematics to choose from.</span>")
			return

		if(!L.schematics_background)
			return
		if(!override)
			override = R.schematics
		if(!R.closer)
			R.closer = new /obj/abstract/screen/close
			R.closer.icon_state = "x"
			R.closer.master = R
			R.closer.transform *= 0.8
		var/display_rows = round((override.len) / 8) +1 //+1 because round() returns floor of number
		L.schematics_background.screen_loc = "CENTER-4:[WORLD_ICON_SIZE/2],SOUTH+1:[7*PIXEL_MULTIPLIER] to CENTER+3:[WORLD_ICON_SIZE/2],SOUTH+[display_rows]:[7*PIXEL_MULTIPLIER]"
		L.client.screen += L.schematics_background

		var/x = -4	//Start at CENTER-4,SOUTH+1
		var/y = 1

		for(var/datum/schematic in override)
			var/datum/rcd_schematic/RS = schematic
			if(!istype(RS))
				if(!istype(RS, /datum/selection_schematic))
					to_chat(usr, "<span class='danger'>Unexpected type in schematics list. [RS][RS ? "/[RS.type]" : "null"]")
					continue
			if(!RS.ourobj)
				RS.ourobj = new /obj/abstract/screen/schematics(null, RS)
			var/obj/abstract/screen/A = RS.ourobj
			//Module is not currently active
			L.client.screen += A
			if(x < 0)
				A.screen_loc = "CENTER[x]:[WORLD_ICON_SIZE/2],SOUTH+[y]:[7*PIXEL_MULTIPLIER]"
			else
				A.screen_loc = "CENTER+[x]:[WORLD_ICON_SIZE/2],SOUTH+[y]:[7*PIXEL_MULTIPLIER]"
			A.layer = HUD_ITEM_LAYER

			x++
			if(x == 4)
				x = -4
				y++
		R.closer.screen_loc = "CENTER[x < 0 ? "" : "+"][x]:[WORLD_ICON_SIZE/2],SOUTH+[y]:[7*PIXEL_MULTIPLIER]"
		L.client.screen += R.closer

	else
		for(var/obj/abstract/screen/schematics/A in L.client.screen)
			L.client.screen -= A
		L.client.screen -= L.schematics_background
		L.client.screen -= R.closer
		if(clear && override && override.len)
			L.shown_schematics_background = TRUE
			.(override, 0, R)
