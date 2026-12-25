/mob/living/carbon/alien
	hud_type = /datum/hud/alien

/datum/hud/alien/initialize_screen_objects()
	var/alien_icon = 'icons/mob/screen1_alien.dmi'

	add_intent_selector(alien_icon, (mymob.a_intent == I_HURT ? "harm" : mymob.a_intent))
	add_move_intent(alien_icon)

	add_screen_object(/obj/abstract/screen/drop, "drop", HUD_GROUP_STATIC, alien_icon, ui_drop_throw)

//equippable shit
	init_hand_icons(alien_icon)
	add_swap_hand_buttons(alien_icon)

	//pocket 1
	add_inventory_button("storage1", HUD_GROUP_STATIC, "storage1", slot_l_store, "pocket", ui_storage1, SOUTH, alien_icon)

	//pocket 2
	add_inventory_button("storage2", HUD_GROUP_STATIC, "storage2", slot_r_store, "pocket", ui_storage2, SOUTH, alien_icon)

	add_screen_object(/obj/abstract/screen/throw_toggle, "throw", HUD_GROUP_INFO, alien_icon, ui_drop_throw, FALSE, &mymob.throw_icon)
	add_health_display(alien_icon, ui_alien_health)
	add_pull_display(alien_icon)
	add_zone_selector(alien_icon)

	plasma_hud()

	mymob.client.reset_screen()

	mymob.client.screen += list(mymob.throw_icon, mymob.zone_sel, mymob.healths, mymob.pullin, vampire_blood_display)
	mymob.client.screen += src.adding + src.other

/datum/hud/proc/plasma_hud()
	// Displaying plasma levels
	var/obj/abstract/screen/S = add_screen_object(/obj/abstract/screen, "vampire_blood_display", HUD_GROUP_INFO, null, ui_under_health, FALSE, &vampire_blood_display)
	S.name = "Alien Plasma"
	S.icon_state = "dark128"
