/mob/living/silicon/robot
	hud_type = /datum/hud/robot

/datum/hud/robot/initialize_screen_objects()
	var/mob/living/silicon/robot/R = mymob
	var/robot_icon = 'icons/mob/screen1_robot.dmi'

//Radio
	add_screen_object(/obj/abstract/screen/robot_radio, "radio", HUD_GROUP_STATIC, null, ui_movi)

//Module select
	add_screen_object(/obj/abstract/screen/robot_sight, "sensor", HUD_GROUP_STATIC, null, ui_borg_sight, FALSE, &R.sensor)
	add_screen_object(/obj/abstract/screen/robot_inv_slot/slot1, "inv1", HUD_GROUP_STATIC, null, ui_inv1, FALSE, &R.inv1)
	add_screen_object(/obj/abstract/screen/robot_inv_slot/slot2, "inv2", HUD_GROUP_STATIC, null, ui_inv2, FALSE, &R.inv2)
	add_screen_object(/obj/abstract/screen/robot_inv_slot/slot3, "inv3", HUD_GROUP_STATIC, null, ui_inv3, FALSE, &R.inv3)
	add_screen_object(/obj/abstract/screen/modules_background, "robot_modules_background", HUD_GROUP_STATIC, null, null, FALSE, &R.robot_modules_background)
//End of module select

//Intent
	add_intent_selector(robot_icon, (mymob.a_intent == I_HURT ? "harm" : mymob.a_intent), FALSE)

	//Module Panel
	add_screen_object(/obj/abstract/screen/robot_panel, "panel", HUD_GROUP_STATIC, null, ui_borg_panel)

//Health
	add_health_display(robot_icon, ui_borg_health)

//Installed Module
	add_screen_object(/obj/abstract/screen/robot_module, "module", HUD_GROUP_INFO, null, ui_borg_module, FALSE, &mymob.hands)

//Store
	add_screen_object(/obj/abstract/screen/robot_store, "store", HUD_GROUP_INFO, null, ui_borg_store, FALSE, &mymob.store_icon)

//Photography stuff
	add_screen_object(/obj/abstract/screen/robot_take_image, "take_image", HUD_GROUP_INFO, null, ui_borg_camera, FALSE, &mymob.camera_icon)
	add_screen_object(/obj/abstract/screen/robot_view_images, "view_images", HUD_GROUP_INFO, null, ui_borg_album, FALSE, &mymob.album_icon)

	add_pull_display(robot_icon, ui_borg_pull)

	add_zone_selector(robot_icon, FALSE, FALSE)

	//Handle the gun settings buttons
	add_gun_buttons(FALSE)

	mymob.client.reset_screen()

	mymob.client.screen += list( mymob.store_icon, mymob.zone_sel, mymob.hands, mymob.healths, mymob.pullin, mymob.gun_setting_icon, mymob.camera_icon, mymob.album_icon)
	mymob.client.screen += src.adding + src.other

/datum/hud/proc/toggle_show_robot_modules()
	if(!isrobot(mymob))
		return

	var/mob/living/silicon/robot/r = mymob

	r.shown_robot_modules = !r.shown_robot_modules
	update_robot_modules_display()

/datum/hud/proc/update_robot_modules_display()
	if(!isrobot(mymob) || !mymob.client)
		return

	var/mob/living/silicon/robot/r = mymob

	if(r.shown_robot_modules)
		//Modules display is shown

		if(!r.module)
			to_chat(usr, "<span class='danger'>No module selected</span>")
			return

		if(!r.module.modules)
			to_chat(usr, "<span class='danger'>Selected module has no modules to select</span>")
			return

		if(!r.robot_modules_background)
			return

		var/display_rows = round((r.module.modules.len) / 8) +1 //+1 because round() returns floor of number
		r.robot_modules_background.screen_loc = "CENTER-4:[WORLD_ICON_SIZE/2],SOUTH+1:[7*PIXEL_MULTIPLIER] to CENTER+3:[WORLD_ICON_SIZE/2],SOUTH+[display_rows]:[7*PIXEL_MULTIPLIER]"
		r.client.screen += r.robot_modules_background

		var/x = -4	//Start at CENTER-4,SOUTH+1
		var/y = 1

		for(var/atom/movable/A in r.module.modules)
			if( (A != r.module_state_1) && (A != r.module_state_2) && (A != r.module_state_3) )
				//Module is not currently active
				r.client.screen += A
				if(x < 0)
					A.screen_loc = "CENTER[x]:[WORLD_ICON_SIZE/2],SOUTH+[y]:[7*PIXEL_MULTIPLIER]"
				else
					A.screen_loc = "CENTER+[x]:[WORLD_ICON_SIZE/2],SOUTH+[y]:[7*PIXEL_MULTIPLIER]"
				A.layer = HUD_ITEM_LAYER
				A.plane = HUD_PLANE

				x++
				if(x == 4)
					x = -4
					y++

	else
		//Modules display is hidden
		if(r.module)
			for(var/atom/A in r.module.modules)
				if( (A != r.module_state_1) && (A != r.module_state_2) && (A != r.module_state_3) )
					//Module is not currently active
					r.client.screen -= A
			r.shown_robot_modules = 0
			r.client.screen -= r.robot_modules_background
