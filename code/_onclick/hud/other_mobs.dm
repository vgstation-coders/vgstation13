
/mob/dead/observer
	hud_type = /datum/hud/ghost

/datum/hud/ghost/initialize_screen_objects()
	var/obj/abstract/screen/S = add_screen_object(/obj/abstract/screen, "visible", HUD_GROUP_INFO, 'icons/mob/screen1_ghost.dmi', ui_health, FALSE, &mymob.visible)
	S.icon_state = "visible0"
	S.name = "visible"

	mymob.client.reset_screen()

	mymob.client.screen += list(mymob.visible)

/mob/living/simple_animal/corgi
	hud_type = /datum/hud/corgi

/datum/hud/corgi/initialize_screen_objects()
	var/corgi_icon = 'icons/mob/screen1_corgi.dmi'

	add_health_display(corgi_icon)
	add_pull_display(corgi_icon, ui_construct_pull)

	mymob.client.reset_screen()

	mymob.client.screen += list(mymob.healths, mymob.pullin)

/mob/living/carbon/slime
	hud_type = /datum/hud/slime

/mob/living/simple_animal/slime
	hud_type = /datum/hud/slime

/datum/hud/slime/initialize_screen_objects()
	var/slime_icon = 'icons/mob/screen1_slime.dmi'

	add_health_display(slime_icon, ui_construct_health, "slime_health0")
	add_pull_display(slime_icon, ui_construct_pull)
	add_zone_selector(slime_icon, FALSE, FALSE)

	mymob.client.reset_screen()

	mymob.client.screen += list(mymob.healths, mymob.pullin, mymob.zone_sel)

/mob/living/simple_animal/shade
	hud_type = /datum/hud/shade

/datum/hud/shade/initialize_screen_objects()
	var/shade_icon = 'icons/mob/screen1_shade.dmi'

	add_health_display(shade_icon, ui_construct_health, "shade_health0")
	add_pull_display(shade_icon, ui_construct_pull)
	add_zone_selector(shade_icon)

	////////SOUL BLADE HUD ELEMENTS////////
	var/obj/abstract/screen/S = add_screen_object(/obj/abstract/screen, "blade_integrity", HUD_GROUP_INFO, shade_icon, ui_construct_sword, FALSE, &mymob.healths2)
	S.icon_state = "blade_ok"
	S.name = "blade integrity"
	///////////////////////////////////////

	mymob.client.reset_screen()

	mymob.client.screen += list(mymob.healths, mymob.pullin, mymob.zone_sel)

/mob/living/simple_animal/borer
	hud_type = /datum/hud/borer

/datum/hud/borer/initialize_screen_objects()
	var/borer_icon = 'icons/mob/screen1_borer.dmi'

	add_health_display(borer_icon, ui_construct_health, "borer_health0")
	add_zone_selector(borer_icon)

	mymob.client.reset_screen()

	mymob.client.screen += list(mymob.healths, mymob.zone_sel)

/mob/living/simple_animal/construct
	hud_type = /datum/hud/construct

/datum/hud/construct/initialize_screen_objects()
	var/constructtype

	if(istype(mymob,/mob/living/simple_animal/construct/armoured))
		constructtype = "juggernaut"
	else if(istype(mymob,/mob/living/simple_animal/construct/builder))
		constructtype = "artificer"
	else if(istype(mymob,/mob/living/simple_animal/construct/wraith))
		constructtype = "wraith"
	else if(istype(mymob,/mob/living/simple_animal/construct/harvester))
		constructtype = "harvester"

	if(constructtype)
		var/construct_icon = 'icons/mob/screen1_construct.dmi'
		add_health_display(construct_icon, ui_construct_health, "[constructtype]_health0")
		add_pull_display(construct_icon, ui_construct_pull)
		add_zone_selector(construct_icon)

	mymob.client.reset_screen()

	mymob.client.screen += list(mymob.healths, mymob.pullin, mymob.zone_sel)

/mob/living/simple_animal/hostile/giant_spider
	hud_type = /datum/hud/spider

/datum/hud/spider/initialize_screen_objects()
	var/spider_icon = 'icons/mob/screen1_spider.dmi'

	add_health_display(spider_icon, ui_construct_health)
	add_pull_display(spider_icon, ui_construct_pull)
	add_zone_selector(spider_icon)

	mymob.client.screen += list(mymob.healths, mymob.pullin, mymob.zone_sel)

	spider_counters_hud()

/mob/living/simple_animal/hostile/pulse_demon
	hud_type = /datum/hud/pulsedemon

/datum/hud/pulsedemon/initialize_screen_objects()
	add_health_display('icons/mob/screen1_pulsedemon.dmi')

	var/obj/abstract/screen/S = add_screen_object(/obj/abstract/screen, "vampire_blood_display", HUD_GROUP_INFO, null, ui_under_health, FALSE, &vampire_blood_display)
	S.name = "Charge"
	S.icon_state = "dark128"

	mymob.client.reset_screen()

	mymob.client.screen += list(mymob.healths,vampire_blood_display)

/mob/living/simple_animal/hostile/grue
	hud_type = /datum/hud/grue

/datum/hud/grue/initialize_screen_objects()
	var/grue_icon = 'icons/mob/screen1_grue.dmi'

	add_health_display(grue_icon)

	var/obj/abstract/screen/S = add_screen_object(/obj/abstract/screen, "darkness", HUD_GROUP_INFO, grue_icon, ui_under_health, FALSE, &mymob.healths2)
	S.icon_state = "lightlevel_dim"
	S.name = "darkness"

	mymob.client.screen += list(mymob.healths,mymob.healths2)

// Role overlays. They are not tied to a kind of mob, so they stay procs that roles and mobs call when they need them.

/datum/hud/proc/vampire_hud()
	var/obj/abstract/screen/S = add_screen_object(/obj/abstract/screen, "vampire_blood_display", HUD_GROUP_INFO, null, ui_under_health, FALSE, &vampire_blood_display)
	S.name = "Vampire Blood"
	S.icon_state = "dark128"

	mymob.client.screen += list(vampire_blood_display)

/datum/hud/proc/streamer_hud()
	var/obj/abstract/screen/S = add_screen_object(/obj/abstract/screen, "streamer_display", HUD_GROUP_INFO, null, ui_more_under_health_and_to_the_left, FALSE, &streamer_display)
	S.name = "Streaming Stats"
	S.icon = null

	mymob.client.screen += list(streamer_display)

/datum/hud/proc/changeling_hud()
	var/obj/abstract/screen/S = add_screen_object(/obj/abstract/screen, "vampire_blood_display", HUD_GROUP_INFO, null, ui_under_health, FALSE, &vampire_blood_display)
	S.name = "Changeling Chems"
	S.icon_state = "dark128"

	mymob.client.screen += list(vampire_blood_display)

/datum/hud/proc/countdown_blob()
	var/obj/abstract/screen/S = add_screen_object(/obj/abstract/screen, "countdown_display", HUD_GROUP_INFO, 'icons/mob/screen_countdowns.dmi', ui_under_health, FALSE, &countdown_display)
	S.name = "Burst Countdown"
	S.icon_state = "countdown_blob"

	mymob.client.screen += list(countdown_display)

/datum/hud/proc/countdown_monkey()
	var/obj/abstract/screen/S = add_screen_object(/obj/abstract/screen, "countdown_display", HUD_GROUP_INFO, 'icons/mob/screen_countdowns.dmi', ui_under_health, FALSE, &countdown_display)
	S.name = "Primitive Countdown"
	S.icon_state = "countdown_monkey"

	mymob.client.screen += list(countdown_display)

/datum/hud/proc/countdown_time_agent()
	var/obj/abstract/screen/S = add_screen_object(/obj/abstract/screen, "countdown_display", HUD_GROUP_INFO, 'icons/mob/screen_countdowns.dmi', ui_under_health, FALSE, &countdown_display)
	S.name = "Time Countdown"
	S.icon_state = "countdown_default"

	mymob.client.screen += list(countdown_display)

/datum/hud/proc/cult_hud()
	var/cult_icon = 'icons/mob/screen1_cult.dmi'

	var/obj/abstract/screen/S = add_screen_object(/obj/abstract/screen, "cult_Act_display", HUD_GROUP_INFO, cult_icon, ui_cult_Act, FALSE, &cult_Act_display)
	S.name = "Prologue: The Reunion"
	S.icon_state = ""
	pulse_atom(cult_Act_display)

	S = add_screen_object(/obj/abstract/screen, "cult_tattoo_display", HUD_GROUP_INFO, cult_icon, ui_cult_tattoos, FALSE, &cult_tattoo_display)
	S.name = "Arcane Tattoos: none"
	S.icon_state = ""

	//pulse_atom(cult_tattoo_display)

	if (mymob?.client)
		mymob.client.screen += list(cult_Act_display,cult_tattoo_display)

// The food, queen and growth counters of the spiders. Which ones a spider gets depends on its kind.
/datum/hud/proc/spider_counters_hud()
	var/obj/abstract/screen/S
	//Nurse
	if (istype(mymob,/mob/living/simple_animal/hostile/giant_spider/nurse))
		S = add_screen_object(/obj/abstract/screen, "spider_food_display", HUD_GROUP_INFO, 'icons/mob/screen_spells.dmi', ui_under_health, FALSE, &spider_food_display)
		S.icon_state = "spider_spell_base"
		S.name = "Food"
		mymob.client.screen += list(spider_food_display)

		if (!istype(mymob,/mob/living/simple_animal/hostile/giant_spider/nurse/queen_spider))
			S = add_screen_object(/obj/abstract/screen, "spider_queen_counter", HUD_GROUP_INFO, 'icons/mob/screen_spells.dmi', ui_more_under_health, FALSE, &spider_queen_counter)
			S.icon_state = "spider_spell_base"
			S.name = "Queen Requirement"
			mymob.client.screen += list(spider_queen_counter)

	//Spiderling
	if (istype(mymob,/mob/living/simple_animal/hostile/giant_spider/spiderling))
		S = add_screen_object(/obj/abstract/screen, "spiderling_growth_display", HUD_GROUP_INFO, 'icons/mob/screen_spells.dmi', ui_under_health, FALSE, &spiderling_growth_display)
		S.icon_state = "spider_spell_base"
		S.name = "Growth"

		mymob.client.screen += list(spiderling_growth_display)

/datum/hud/proc/pulse_atom(var/obj/abstract/screen/A)
	animate(A, color = list(1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1,0,0,0,0), time = 10, loop = -1)
	animate(color = list(1.125,0.06,0,0,0,1.125,0.06,0,0.06,0,1.125,0,0,0,0,1,0,0,0,0), time = 2)
	animate(color = list(1.25,0.12,0,0,0,1.25,0.12,0,0.12,0,1.25,0,0,0,0,1,0,0,0,0), time = 2)
	animate(color = list(1.375,0.19,0,0,0,1.375,0.19,0,0.19,0,1.375,0,0,0,0,1,0,0,0,0), time = 1.5)
	animate(color = list(1.5,0.27,0,0,0,1.5,0.27,0,0.27,0,1.5,0,0,0,0,1,0,0,0,0), time = 1.5)
	animate(color = list(1.625,0.35,0.06,0,0.06,1.625,0.35,0,0.35,0.06,1.625,0,0,0,0,1,0,0,0,0), time = 1)
	animate(color = list(1.75,0.45,0.12,0,0.12,1.75,0.45,0,0.45,0.12,1.75,0,0,0,0,1,0,0,0,0), time = 1)
	animate(color = list(1.875,0.56,0.19,0,0.19,1.875,0.56,0,0.56,0.19,1.875,0,0,0,0,1,0,0,0,0), time = 1)
	animate(color = list(2,0.67,0.27,0,0.27,2,0.67,0,0.67,0.27,2,0,0,0,0,1,0,0,0,0), time = 5)
	animate(color = list(1.875,0.56,0.19,0,0.19,1.875,0.56,0,0.56,0.19,1.875,0,0,0,0,1,0,0,0,0), time = 1)
	animate(color = list(1.75,0.45,0.12,0,0.12,1.75,0.45,0,0.45,0.12,1.75,0,0,0,0,1,0,0,0,0), time = 1)
	animate(color = list(1.625,0.35,0.06,0,0.06,1.625,0.35,0,0.35,0.06,1.625,0,0,0,0,1,0,0,0,0), time = 1)
	animate(color = list(1.5,0.27,0,0,0,1.5,0.27,0,0.27,0,1.5,0,0,0,0,1,0,0,0,0), time = 1)
	animate(color = list(1.375,0.19,0,0,0,1.375,0.19,0,0.19,0,1.375,0,0,0,0,1,0,0,0,0), time = 1)
	animate(color = list(1.25,0.12,0,0,0,1.25,0.12,0,0.12,0,1.25,0,0,0,0,1,0,0,0,0), time = 1)
	animate(color = list(1.125,0.06,0,0,0,1.125,0.06,0,0.06,0,1.125,0,0,0,0,1,0,0,0,0), time = 1)
