/mob/living/carbon/complex/martian
	hud_type = /datum/hud/martian

/datum/hud/martian/initialize_screen_objects()
	// Martians always use their own icons, whatever the player picked
	var/martian_icon = 'icons/mob/screen1_martian.dmi'

	add_intent_selector(martian_icon, (mymob.a_intent == I_HURT ? "harm" : mymob.a_intent))
	add_move_intent(martian_icon)

	add_screen_object(/obj/abstract/screen/drop, "drop", HUD_GROUP_STATIC, martian_icon, ui_drop_throw)

	init_hand_icons(martian_icon)

	#define ui_swaphand_martian1 "CENTER-1:16,SOUTH:5"
	#define ui_swaphand_martian2 "CENTER:16,SOUTH:5"
	add_swap_hand_buttons(martian_icon, FALSE, ui_swaphand_martian1, ui_swaphand_martian2)
	#undef ui_swaphand_martian1
	#undef ui_swaphand_martian2

	add_screen_object(/obj/abstract/screen/resist, "resist", HUD_GROUP_STATIC, martian_icon, ui_pull_resist)

	add_inventory_button("head", HUD_GROUP_STATIC, "head", slot_head, "hair", ui_monkey_hat, SOUTH, martian_icon)

	add_screen_object(/obj/abstract/screen/throw_toggle, "throw", HUD_GROUP_INFO, martian_icon, ui_drop_throw, FALSE, &mymob.throw_icon)

	add_screen_object(/obj/abstract/screen/internals, "internals", HUD_GROUP_INFO, null, ui_internal, FALSE, &mymob.internals)
	var/mob/living/carbon/C = mymob
	C.update_internals()

	add_health_display(martian_icon)
	add_pull_display(martian_icon)
	add_zone_selector(martian_icon)

	//Handle the gun settings buttons
	add_gun_buttons(FALSE)

	mymob.client.reset_screen()

	mymob.client.screen += list( mymob.throw_icon, mymob.zone_sel, mymob.internals, mymob.healths, mymob.pullin, mymob.gun_setting_icon)
	mymob.client.screen += src.adding + src.other
