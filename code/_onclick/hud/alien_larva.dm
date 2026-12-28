/mob/living/carbon/alien/larva
	hud_type = /datum/hud/larva

/datum/hud/larva/initialize_screen_objects()
	var/alien_icon = 'icons/mob/screen1_alien.dmi'

	add_intent_selector(alien_icon, (mymob.a_intent == I_HURT ? "harm" : mymob.a_intent), FALSE)
	add_move_intent(alien_icon)

	add_health_display(alien_icon, ui_alien_health)
	add_pull_display(alien_icon)
	add_zone_selector()

	mymob.client.reset_screen()

	mymob.client.screen += list( mymob.zone_sel, mymob.healths, mymob.pullin)
	mymob.client.screen += src.adding + src.other
