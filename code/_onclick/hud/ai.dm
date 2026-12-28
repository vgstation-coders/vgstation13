// Ported from /tg/

/mob/living/silicon/ai
	hud_type = /datum/hud/ai

/datum/hud/ai/initialize_screen_objects()
	//gives AI core button, or more based on map
	var/jump_number = 0
	for(var/obj/abstract/screen/jump in map.give_AI_jumps(list()))
		add_screen_object(jump, "ai_jump_[++jump_number]", HUD_GROUP_STATIC)

//Camera list
	add_screen_object(/obj/abstract/screen/nocontext/ai/camera_list, "camera_list", HUD_GROUP_STATIC, null, ui_ai_camera_list)

//Track
	add_screen_object(/obj/abstract/screen/nocontext/ai/track_with_camera, "track_with_camera", HUD_GROUP_STATIC, null, ui_ai_track_with_camera)

//Camera light
	add_screen_object(/obj/abstract/screen/nocontext/ai/camera_light, "camera_light", HUD_GROUP_STATIC, null, ui_ai_camera_light)

//Crew Manifest
	add_screen_object(/obj/abstract/screen/nocontext/ai/crew_manifest, "crew_manifest", HUD_GROUP_STATIC, null, ui_ai_crew_manifest)

//Alerts
	add_screen_object(/obj/abstract/screen/nocontext/ai/alerts, "alerts", HUD_GROUP_STATIC, null, ui_ai_alerts)

//Announcement
	add_screen_object(/obj/abstract/screen/nocontext/ai/announcement, "announcement", HUD_GROUP_STATIC, null, ui_ai_announcement)

//Shuttle
	add_screen_object(/obj/abstract/screen/nocontext/ai/shuttle, "shuttle", HUD_GROUP_STATIC, null, ui_ai_shuttle)

//Laws
	add_screen_object(/obj/abstract/screen/nocontext/ai/state_laws, "state_laws", HUD_GROUP_STATIC, null, ui_ai_state_laws)

//PDA message
	add_screen_object(/obj/abstract/screen/nocontext/ai/pda_send, "pda_send", HUD_GROUP_STATIC, null, ui_ai_pda_send)

//PDA log
	add_screen_object(/obj/abstract/screen/nocontext/ai/pda_log, "pda_log", HUD_GROUP_STATIC, null, ui_ai_pda_log)

//Take image
	add_screen_object(/obj/abstract/screen/nocontext/ai/take_image, "take_image", HUD_GROUP_STATIC, null, ui_ai_take_picture)

//View images
	add_screen_object(/obj/abstract/screen/nocontext/ai/view_images, "view_images", HUD_GROUP_STATIC, null, ui_ai_view_images)

//Radio Configuration
	add_screen_object(/obj/abstract/screen/nocontext/ai/configure_radio, "configure_radio", HUD_GROUP_STATIC, null, ui_ai_config_radio)

	mymob.client.screen += adding
