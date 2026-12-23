/mob/living/silicon/robot/mommi
	hud_type = /datum/hud/mommi

// Process the MoMMI's visual HuD
/datum/hud/mommi/initialize_screen_objects()
	// Typecast the mymob to a MoMMI type
	var/mob/living/silicon/robot/mommi/M = mymob
	var/robot_icon = 'icons/mob/screen1_robot.dmi'

	// Radio
	add_screen_object(/obj/abstract/screen/robot_radio, "radio", HUD_GROUP_STATIC, null, ui_movi)

	// Module select
	add_screen_object(/obj/abstract/screen/mommi_tool, "inv_tool", HUD_GROUP_STATIC, null, ui_inv2, FALSE, &M.inv_tool)
	add_screen_object(/obj/abstract/screen/robot_sight, "sensor", HUD_GROUP_STATIC, null, ui_mommi_sight, FALSE, &M.sensor)
	// End of module select

	// Head
	add_inventory_button("head", HUD_GROUP_STATIC, "head", slot_head, "hair", ui_mommi_hats, NORTH)

	// Intent
	add_intent_selector(robot_icon, (mymob.a_intent == I_HURT ? "harm" : mymob.a_intent), FALSE)

	// Health
	add_health_display(robot_icon, ui_borg_health)

	// Installed Module
	add_screen_object(/obj/abstract/screen/robot_module, "module", HUD_GROUP_INFO, null, ui_mommi_module, FALSE, &mymob.hands)

	// Module Panel
	add_screen_object(/obj/abstract/screen/robot_panel, "panel", HUD_GROUP_STATIC, null, ui_borg_panel)

	//Robot Module Hud
	add_screen_object(/obj/abstract/screen/modules_background, "robot_modules_background", HUD_GROUP_STATIC, null, null, FALSE, &M.robot_modules_background)

	// Store
	add_screen_object(/obj/abstract/screen/robot_store, "store", HUD_GROUP_INFO, null, ui_mommi_store, FALSE, &mymob.store_icon)

	// Pulling
	add_pull_display(robot_icon, ui_borg_pull)

	// Zone
	add_zone_selector(robot_icon)

	// Reset the client's screen
	mymob.client.reset_screen()
	// Add everything to their screen
	mymob.client.screen += list(mymob.store_icon, mymob.zone_sel, mymob.hands, mymob.healths, mymob.pullin)
	mymob.client.screen += src.adding + src.other
