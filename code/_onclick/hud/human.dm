/mob/living/carbon/human
	hud_type = /datum/hud/human

/datum/hud/human/initialize_screen_objects()
	add_intent_selector(ui_style, "intent_"+mymob.a_intent)
	add_move_intent(ui_style, TRUE)

	add_screen_object(/obj/abstract/screen/drop, "drop", HUD_GROUP_HOTKEYS, ui_style, ui_drop_throw, TRUE)

	add_inventory_button("i_clothing", HUD_GROUP_TOGGLEABLE_INVENTORY, "i_clothing", slot_w_uniform, "center", ui_iclothing, SOUTH, ui_style, TRUE)
	add_inventory_button("o_clothing", HUD_GROUP_TOGGLEABLE_INVENTORY, "o_clothing", slot_wear_suit, "equip", ui_oclothing, SOUTH, ui_style, TRUE)

	init_hand_icons(ui_style, TRUE)
	add_swap_hand_buttons(ui_style, TRUE)

	add_inventory_button("id", HUD_GROUP_STATIC, "id", slot_wear_id, "id", ui_id, NORTH, ui_style, TRUE)
	add_inventory_button("mask", HUD_GROUP_TOGGLEABLE_INVENTORY, "mask", slot_wear_mask, "equip", ui_mask, NORTH, ui_style, TRUE)
	add_inventory_button("back", HUD_GROUP_STATIC, "back", slot_back, "back", ui_back, NORTH, ui_style, TRUE)
	add_inventory_button("storage1", HUD_GROUP_STATIC, "storage1", slot_l_store, "pocket", ui_storage1, SOUTH, ui_style, TRUE)
	add_inventory_button("storage2", HUD_GROUP_STATIC, "storage2", slot_r_store, "pocket", ui_storage2, SOUTH, ui_style, TRUE)
	add_inventory_button("suit_storage", HUD_GROUP_STATIC, "suit storage", slot_s_store, "belt", ui_sstore1, 8, ui_style, TRUE) //The sprite at dir=8 has the background whereas the others don't.

	add_screen_object(/obj/abstract/screen/resist, "resist", HUD_GROUP_HOTKEYS, ui_style, ui_pull_resist, TRUE)

	rest_intent = add_screen_object(/obj/abstract/screen/rest, "rest", HUD_GROUP_HOTKEYS, ui_style, ui_rest, TRUE)
	rest_intent.icon_state = (mymob.resting ? "act_rest_on" : "act_rest_off")

	add_screen_object(/obj/abstract/screen/toggle_inventory, "toggle_inventory", HUD_GROUP_STATIC, ui_style, ui_inventory, TRUE)
	add_screen_object(/obj/abstract/screen/equip, "equip", HUD_GROUP_STATIC, ui_style, ui_equip, TRUE)

	add_inventory_button("gloves", HUD_GROUP_TOGGLEABLE_INVENTORY, "gloves", slot_gloves, "gloves", ui_gloves, SOUTH, ui_style, TRUE)
	add_inventory_button("eyes", HUD_GROUP_TOGGLEABLE_INVENTORY, "eyes", slot_glasses, "glasses", ui_glasses, SOUTH, ui_style, TRUE)
	add_inventory_button("ears", HUD_GROUP_TOGGLEABLE_INVENTORY, "ears", slot_ears, "ears", ui_ears, SOUTH, ui_style, TRUE)
	add_inventory_button("head", HUD_GROUP_TOGGLEABLE_INVENTORY, "head", slot_head, "hair", ui_head, SOUTH, ui_style, TRUE)
	add_inventory_button("shoes", HUD_GROUP_TOGGLEABLE_INVENTORY, "shoes", slot_shoes, "shoes", ui_shoes, SOUTH, ui_style, TRUE)
	add_inventory_button("belt", HUD_GROUP_STATIC, "belt", slot_belt, "belt", ui_belt, SOUTH, ui_style, TRUE)

	add_screen_object(/obj/abstract/screen/throw_toggle, "throw", HUD_GROUP_HOTKEYS, ui_style, ui_drop_throw, TRUE, &mymob.throw_icon)
	add_screen_object(/obj/abstract/screen/kick, "kick", HUD_GROUP_HOTKEYS, ui_style, ui_kick_bite, TRUE, &mymob.kick_icon)
	add_screen_object(/obj/abstract/screen/bite, "bite", HUD_GROUP_HOTKEYS, ui_style, ui_kick_bite, TRUE, &mymob.bite_icon)

	add_screen_object(/obj/abstract/screen/internals, "internals", HUD_GROUP_INFO, null, ui_internal, FALSE, &mymob.internals)
	var/mob/living/carbon/C = mymob
	C.update_internals()

	add_health_display(ui_style)
	add_screen_object(/obj/abstract/screen/pull, "pull", HUD_GROUP_HOTKEYS, ui_style, ui_pull_resist, FALSE, &mymob.pullin)
	add_zone_selector(ui_style, TRUE)
	add_gun_buttons()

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
