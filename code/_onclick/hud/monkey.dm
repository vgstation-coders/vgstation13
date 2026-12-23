/mob/living/carbon/monkey
	hud_type = /datum/hud/monkey

/datum/hud/monkey/initialize_screen_objects()
	var/mob/living/carbon/monkey/MO = mymob //sorry

	add_intent_selector(ui_style, (mymob.a_intent == I_HURT ? "harm" : mymob.a_intent))
	add_move_intent(ui_style)

	if(MO.held_items.len)
		add_screen_object(/obj/abstract/screen/drop, "drop", HUD_GROUP_STATIC, ui_style, ui_drop_throw)
		add_screen_object(/obj/abstract/screen/throw_toggle, "throw", HUD_GROUP_STATIC, ui_style, ui_drop_throw)

	init_hand_icons(ui_style)
	if(MO.held_items.len > 1)
		add_swap_hand_buttons(ui_style)

	add_screen_object(/obj/abstract/screen/resist, "resist", HUD_GROUP_STATIC, ui_style, ui_pull_resist)

	if(MO.canWearClothes)
		add_inventory_button("i_clothing", HUD_GROUP_STATIC, "i_clothing", slot_w_uniform, "center", ui_monkey_uniform, SOUTH, ui_style)

	if(MO.canWearHats)
		add_inventory_button("head", HUD_GROUP_STATIC, "head", slot_head, "hair", ui_monkey_hat, SOUTH, ui_style)

	if(MO.canWearGlasses)
		add_inventory_button("eyes", HUD_GROUP_STATIC, "eyes", slot_glasses, "glasses", ui_monkey_glasses, SOUTH, ui_style)

	if(MO.canWearMasks)
		add_inventory_button("mask", HUD_GROUP_STATIC, "mask", slot_wear_mask, "equip", ui_monkey_mask, NORTH, ui_style)

	if(MO.canWearBack)
		add_inventory_button("back", HUD_GROUP_STATIC, "back", slot_back, "equip", ui_back, NORTHEAST, ui_style)

	add_screen_object(/obj/abstract/screen/internals, "internals", HUD_GROUP_INFO, null, ui_internal, FALSE, &mymob.internals, FALSE)
	MO.update_internals()

	// The monkey HUD never cleared these vars when its objects were deleted, so it still does not
	add_health_display(ui_style, ui_health, null, FALSE)
	add_pull_display(ui_style, ui_pull_resist, FALSE)
	add_zone_selector(ui_style, FALSE, FALSE)
	add_gun_buttons(FALSE)

	mymob.client.reset_screen()

	mymob.client.screen += list(mymob.zone_sel, mymob.internals, mymob.healths, mymob.pullin, mymob.gun_setting_icon)
	mymob.client.screen += src.adding + src.other
