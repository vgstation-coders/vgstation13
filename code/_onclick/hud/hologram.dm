/mob/living/simple_animal/hologram/advanced
	hud_type = /datum/hud/hologram

/datum/hud/hologram/initialize_screen_objects()
	// Holograms always use the white icons, whatever the player picked
	var/hologram_icon = 'icons/mob/screen1_White.dmi'

	add_intent_selector(hologram_icon, (mymob.a_intent == I_HURT ? "harm" : mymob.a_intent))
	add_move_intent(hologram_icon)

	add_screen_object(/obj/abstract/screen/drop, "drop", HUD_GROUP_STATIC, hologram_icon, ui_drop_throw)

	init_hand_icons(hologram_icon)
	add_swap_hand_buttons(hologram_icon)

	add_screen_object(/obj/abstract/screen/equip, "equip", HUD_GROUP_STATIC, hologram_icon, ui_equip)

	add_inventory_button("head", HUD_GROUP_STATIC, "head", slot_head, "hair", ui_id, SOUTH, hologram_icon)
	add_inventory_button("i_clothing", HUD_GROUP_STATIC, "i_clothing", slot_w_uniform, "center", ui_belt, SOUTH, hologram_icon)
	add_inventory_button("o_clothing", HUD_GROUP_STATIC, "o_clothing", slot_wear_suit, "equip", ui_back, SOUTH, hologram_icon)

	add_screen_object(/obj/abstract/screen/throw_toggle, "throw", HUD_GROUP_INFO, hologram_icon, ui_drop_throw, FALSE, &mymob.throw_icon)

	add_health_display(hologram_icon)
	add_pull_display(hologram_icon)
	add_zone_selector(hologram_icon, FALSE, FALSE)

	//Handle the gun settings buttons
	add_gun_buttons(FALSE)

	mymob.client.reset_screen()

	mymob.client.screen += list( mymob.throw_icon, mymob.zone_sel, mymob.healths, mymob.pullin, mymob.gun_setting_icon)
	mymob.client.screen += src.adding + src.other
