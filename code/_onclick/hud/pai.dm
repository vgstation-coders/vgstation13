/mob/living/silicon/pai
	hud_type = /datum/hud/pai

/datum/hud/pai/initialize_screen_objects()
	add_zone_selector('icons/mob/screen1_robot.dmi')

	mymob.client.reset_screen()

	mymob.client.screen += list(mymob.zone_sel)
