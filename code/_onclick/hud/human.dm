// Adds the button of one equipment slot of the human HUD. The slot datums of step 4 replace this.
/datum/hud/proc/add_slot_button(hud_key, group, button_name, slot, button_icon_state, button_loc, button_dir = SOUTH)
	var/obj/abstract/screen/inventory/inv_box = add_screen_object(/obj/abstract/screen/inventory, hud_key, group, ui_style, button_loc, TRUE)
	inv_box.name = button_name
	inv_box.dir = button_dir
	inv_box.slot_id = slot
	inv_box.icon_state = button_icon_state
	return inv_box

/datum/hud/proc/human_hud()
	var/obj/abstract/screen/using

	add_intent_selector(ui_style, "intent_"+mymob.a_intent)

	using = add_screen_object(/obj/abstract/screen/move_intent, "move_intent", HUD_GROUP_STATIC, ui_style, ui_movi, TRUE, &move_intent)
	using.icon_state = (mymob.m_intent == "run" ? "running" : "walking")

	add_screen_object(/obj/abstract/screen/drop, "drop", HUD_GROUP_HOTKEYS, ui_style, ui_drop_throw, TRUE)

	add_slot_button("i_clothing", HUD_GROUP_TOGGLEABLE_INVENTORY, "i_clothing", slot_w_uniform, "center", ui_iclothing)
	add_slot_button("o_clothing", HUD_GROUP_TOGGLEABLE_INVENTORY, "o_clothing", slot_wear_suit, "equip", ui_oclothing)

	init_hand_icons(ui_style, TRUE)

	using = add_screen_object(/obj/abstract/screen/inventory/swap_hand, "swap_hand_1", HUD_GROUP_STATIC, ui_style, ui_swaphand1, TRUE)
	using.icon_state = "hand1"
	using.dir = SOUTH

	using = add_screen_object(/obj/abstract/screen/inventory/swap_hand, "swap_hand_2", HUD_GROUP_STATIC, ui_style, ui_swaphand2, TRUE)
	using.icon_state = "hand2"
	using.dir = SOUTH

	add_slot_button("id", HUD_GROUP_STATIC, "id", slot_wear_id, "id", ui_id, NORTH)
	add_slot_button("mask", HUD_GROUP_TOGGLEABLE_INVENTORY, "mask", slot_wear_mask, "equip", ui_mask, NORTH)
	add_slot_button("back", HUD_GROUP_STATIC, "back", slot_back, "back", ui_back, NORTH)
	add_slot_button("storage1", HUD_GROUP_STATIC, "storage1", slot_l_store, "pocket", ui_storage1)
	add_slot_button("storage2", HUD_GROUP_STATIC, "storage2", slot_r_store, "pocket", ui_storage2)
	add_slot_button("suit_storage", HUD_GROUP_STATIC, "suit storage", slot_s_store, "belt", ui_sstore1, 8) //The sprite at dir=8 has the background whereas the others don't.

	add_screen_object(/obj/abstract/screen/resist, "resist", HUD_GROUP_HOTKEYS, ui_style, ui_pull_resist, TRUE)

	rest_intent = add_screen_object(/obj/abstract/screen/rest, "rest", HUD_GROUP_HOTKEYS, ui_style, ui_rest, TRUE)
	rest_intent.icon_state = (mymob.resting ? "act_rest_on" : "act_rest_off")

	add_screen_object(/obj/abstract/screen/toggle_inventory, "toggle_inventory", HUD_GROUP_STATIC, ui_style, ui_inventory, TRUE)
	add_screen_object(/obj/abstract/screen/equip, "equip", HUD_GROUP_STATIC, ui_style, ui_equip, TRUE)

	add_slot_button("gloves", HUD_GROUP_TOGGLEABLE_INVENTORY, "gloves", slot_gloves, "gloves", ui_gloves)
	add_slot_button("eyes", HUD_GROUP_TOGGLEABLE_INVENTORY, "eyes", slot_glasses, "glasses", ui_glasses)
	add_slot_button("ears", HUD_GROUP_TOGGLEABLE_INVENTORY, "ears", slot_ears, "ears", ui_ears)
	add_slot_button("head", HUD_GROUP_TOGGLEABLE_INVENTORY, "head", slot_head, "hair", ui_head)
	add_slot_button("shoes", HUD_GROUP_TOGGLEABLE_INVENTORY, "shoes", slot_shoes, "shoes", ui_shoes)
	add_slot_button("belt", HUD_GROUP_STATIC, "belt", slot_belt, "belt", ui_belt)

	add_screen_object(/obj/abstract/screen/throw_toggle, "throw", HUD_GROUP_HOTKEYS, ui_style, ui_drop_throw, TRUE, &mymob.throw_icon)
	add_screen_object(/obj/abstract/screen/kick, "kick", HUD_GROUP_HOTKEYS, ui_style, ui_kick_bite, TRUE, &mymob.kick_icon)
	add_screen_object(/obj/abstract/screen/bite, "bite", HUD_GROUP_HOTKEYS, ui_style, ui_kick_bite, TRUE, &mymob.bite_icon)

	add_screen_object(/obj/abstract/screen/internals, "internals", HUD_GROUP_INFO, null, ui_internal, FALSE, &mymob.internals)
	if(iscarbon(mymob))
		var/mob/living/carbon/C = mymob
		C.update_internals()

	add_screen_object(/obj/abstract/screen/health, "health", HUD_GROUP_INFO, ui_style, ui_health, FALSE, &mymob.healths)

	add_screen_object(/obj/abstract/screen/pull, "pull", HUD_GROUP_HOTKEYS, ui_style, ui_pull_resist, FALSE, &mymob.pullin)

	mymob.zone_sel = add_screen_object(/obj/abstract/screen/zone_sel, "zone_sel", HUD_GROUP_INFO, ui_style, null, TRUE)
	mymob.zone_sel.update_icon()

	//Handle the gun settings buttons
	add_screen_object(/obj/abstract/screen/gun/mode, "gun_mode", HUD_GROUP_INFO, null, null, FALSE, &mymob.gun_setting_icon)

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

	mymob.client.reset_screen()

	mymob.client.screen += list(mymob.throw_icon, mymob.kick_icon, mymob.bite_icon, mymob.zone_sel, mymob.internals, mymob.healths, mymob.pullin, mymob.gun_setting_icon)
	mymob.client.screen += src.adding + src.hotkeybuttons
	inventory_shown = 0

/mob/living/carbon/human/verb/toggle_hotkey_verbs()
	set category = "OOC"
	set name = "Toggle hotkey buttons"
	set desc = "This disables or enables the user interface buttons which can be used with hotkeys."

	if(hud_used.hotkey_ui_hidden)
		client.screen += hud_used.hotkeybuttons
		hud_used.hotkey_ui_hidden = 0
	else
		client.screen -= hud_used.hotkeybuttons
		hud_used.hotkey_ui_hidden = 1
