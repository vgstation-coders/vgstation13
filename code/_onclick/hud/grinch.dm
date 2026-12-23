/mob/living/simple_animal/hostile/gremlin/grinch
	hud_type = /datum/hud/grinch

/datum/hud/grinch/initialize_screen_objects()
	// The Grinch always uses the white icons, whatever the player picked
	var/grinch_icon = 'icons/mob/screen1_White.dmi'

	add_intent_selector(grinch_icon, (mymob.a_intent == I_HURT ? "harm" : mymob.a_intent))
	add_move_intent(grinch_icon)

	add_screen_object(/obj/abstract/screen/drop, "drop", HUD_GROUP_STATIC, grinch_icon, ui_drop_throw)

	init_hand_icons(grinch_icon)
	add_swap_hand_buttons(grinch_icon)

	add_screen_object(/obj/abstract/screen/equip, "equip", HUD_GROUP_STATIC, grinch_icon, ui_equip)

	add_inventory_button("back", HUD_GROUP_STATIC, "back", slot_back, "back", ui_back, NORTH, grinch_icon)
	add_inventory_button("i_clothing", HUD_GROUP_STATIC, "i_clothing", slot_w_uniform, "center", ui_belt, SOUTH, grinch_icon)

	add_screen_object(/obj/abstract/screen/throw_toggle, "throw", HUD_GROUP_INFO, grinch_icon, ui_drop_throw, FALSE, &mymob.throw_icon)

	add_health_display(grinch_icon)
	add_pull_display(grinch_icon)
	add_zone_selector(grinch_icon)

	mymob.client.reset_screen()

	mymob.client.screen += list(mymob.throw_icon, mymob.zone_sel, mymob.healths, mymob.pullin)
	mymob.client.screen += src.adding + src.other
