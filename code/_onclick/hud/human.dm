/mob/living/carbon/human
	hud_type = /datum/hud/human

// The slots are made without a client too, worn items take their place on the screen from them.
/datum/hud/human/New(mob/owner)
	for(var/slot_type in list(/datum/inventory_slot/uniform, /datum/inventory_slot/suit, /datum/inventory_slot/id, /datum/inventory_slot/mask, /datum/inventory_slot/back, /datum/inventory_slot/left_pocket, /datum/inventory_slot/right_pocket, /datum/inventory_slot/suit_storage, /datum/inventory_slot/gloves, /datum/inventory_slot/glasses, /datum/inventory_slot/ears, /datum/inventory_slot/head, /datum/inventory_slot/shoes, /datum/inventory_slot/belt))
		inventory_slots += new slot_type
	..()

/datum/hud/human/initialize_screen_objects()
	add_intent_selector(ui_style, "intent_"+mymob.a_intent)
	add_move_intent(ui_style, TRUE)

	add_screen_object(/obj/abstract/screen/drop, "drop", HUD_GROUP_HOTKEYS, ui_style, ui_drop_throw, TRUE)

	init_hand_icons(ui_style, TRUE)
	add_swap_hand_buttons(ui_style, TRUE)

	for(var/datum/inventory_slot/slot in inventory_slots)
		add_inventory_slot(slot, ui_style, TRUE)

	add_screen_object(/obj/abstract/screen/resist, "resist", HUD_GROUP_HOTKEYS, ui_style, ui_pull_resist, TRUE)

	rest_intent = add_screen_object(/obj/abstract/screen/rest, "rest", HUD_GROUP_HOTKEYS, ui_style, ui_rest, TRUE)
	rest_intent.icon_state = (mymob.resting ? "act_rest_on" : "act_rest_off")

	add_screen_object(/obj/abstract/screen/toggle_inventory, "toggle_inventory", HUD_GROUP_STATIC, ui_style, ui_inventory, TRUE)
	add_screen_object(/obj/abstract/screen/equip, "equip", HUD_GROUP_STATIC, ui_style, ui_equip, TRUE)

	add_screen_object(/obj/abstract/screen/throw_toggle, "throw", HUD_GROUP_HOTKEYS, ui_style, ui_drop_throw, TRUE, &mymob.throw_icon)
	add_screen_object(/obj/abstract/screen/kick, "kick", HUD_GROUP_HOTKEYS, ui_style, ui_kick_bite, TRUE, &mymob.kick_icon)
	add_screen_object(/obj/abstract/screen/bite, "bite", HUD_GROUP_HOTKEYS, ui_style, ui_kick_bite, TRUE, &mymob.bite_icon)

	add_screen_object(/obj/abstract/screen/internals, "internals", HUD_GROUP_INFO, null, ui_internal, FALSE, &mymob.internals)
	var/mob/living/carbon/C = mymob
	C.update_internals()

	add_health_display(ui_style)
	add_screen_object(/obj/abstract/screen/pull, "pull", HUD_GROUP_HOTKEYS, ui_style, ui_pull_resist, FALSE, &mymob.pullin)
	add_zone_selector(ui_style, TRUE, FALSE)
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
		if(hud_used.hud_shown) //F12 brings them back otherwise
			client.screen += hud_used.hotkeybuttons
		hud_used.hotkey_ui_hidden = 0
	else
		client.screen -= hud_used.hotkeybuttons
		hud_used.hotkey_ui_hidden = 1
