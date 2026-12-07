/mob/living/silicon
	gender = NEUTER
	voice_name = "synthesized voice"
	can_butcher = 0
	mob_property_flags = MOB_ROBOTIC
	meat_type = null
	standard_dizzy_reduce = 2 //This literally only exists because it was reworked a little and it keeps them behaving the same as before, set to 1 if you don't want that
	rested_dizzy_reduce = 2 //They don't use this
	rested_jitter_reduce = 1 //Likewise

	var/flashed = 0
	var/syndicate = 0
	var/cult_permitted = 0 //For use in some special items to allow silicons to be converted
	var/datum/ai_laws/laws = null//Now... THEY ALL CAN ALL HAVE LAWS
	var/list/alarms_to_show = list()
	var/list/alarms_to_clear = list()

	var/obj/item/device/radio/borg/radio = null //AIs dont use this but this is at the silicon level to advoid copypasta in say()
	var/list/speech_synthesizer_langs = list()	//which languages can be vocalized by the speech synthesizer
	var/sensor_mode = 0 //Determines the current HUD.
	#define SEC_HUD 1 //Security HUD mode
	#define MED_HUD 2 //Medical HUD mode
	#define MESON_VISION 3 // Engineering borg and mommis
	#define NIGHT 4 // night vision
	#define THERMAL_VISION 5 // combat borgs thermals
	var/global/list/vision_types_list = list("Security Hud","Medical Hud", "Meson Vision", "Night Vision", "Thermal Vision")
	var/list/alarm_types_show = list("Motion" = 0, "Fire" = 0, "Atmosphere" = 0, "Power" = 0, "Camera" = 0)
	var/list/alarm_types_clear = list("Motion" = 0, "Fire" = 0, "Atmosphere" = 0, "Power" = 0, "Camera" = 0)

	var/datum/state_laws_ui/state_laws_ui = new() //holds the UI state for the State Laws verb. See: state_laws.dm

	var/stored_freqs = 0
	var/time_last_speech = 0 // Used to prevent spam, put here so silicons can properly talk.

/mob/living/silicon/hasFullAccess()
	return 1

/mob/living/silicon/GetAccess()
	return get_all_accesses()

/mob/living/silicon/rest_action()
	to_chat(src, "<span class='notice'>You don't need to rest in this form.</span>")

/mob/living/silicon/feels_pain()
	return FALSE

/mob/living/silicon/get_typing_indicator_state()
	return TYPING_INDICATOR_SILICON

/mob/living/silicon/proc/can_diagnose()
	return null

/mob/living/silicon/proc/cancelAlarm()
	return

/mob/living/silicon/proc/triggerAlarm()
	return

/mob/living/silicon/proc/show_laws()
	return

/mob/living/silicon/proc/write_laws()
	if(laws)
		var/text = src.laws.write_laws()
		return text

/mob/living/silicon/proc/queueAlarm(var/message, var/type, var/incoming = 1)
	var/in_cooldown = (alarms_to_show.len > 0 || alarms_to_clear.len > 0)
	if(incoming)
		alarms_to_show += message
		alarm_types_show[type] += 1
	else
		alarms_to_clear += message
		alarm_types_clear[type] += 1

	if(!in_cooldown)
		spawn(10 * 10) // 10 seconds

			if(alarms_to_show.len < 5)
				for(var/msg in alarms_to_show)
					to_chat(src, msg)
			else if(alarms_to_show.len)

				var/msg = "--- "

				if(alarm_types_show["Motion"])
					msg += "MOTION: [alarm_types_show["Motion"]] alarms detected. - "

				if(alarm_types_show["Fire"])
					msg += "FIRE: [alarm_types_show["Fire"]] alarms detected. - "

				if(alarm_types_show["Atmosphere"])
					msg += "ATMOSPHERE: [alarm_types_show["Atmosphere"]] alarms detected. - "

				if(alarm_types_show["Power"])
					msg += "POWER: [alarm_types_show["Power"]] alarms detected. - "

				if(alarm_types_show["Camera"])
					msg += "CAMERA: [alarm_types_show["Power"]] alarms detected. - "

				msg += "<A href=?src=\ref[src];showalerts=1'>\[Show Alerts\]</a>"
				to_chat(src, msg)

			if(alarms_to_clear.len < 3)
				for(var/msg in alarms_to_clear)
					to_chat(src, msg)

			else if(alarms_to_clear.len)
				var/msg = "--- "

				if(alarm_types_clear["Motion"])
					msg += "MOTION: [alarm_types_clear["Motion"]] alarms cleared. - "

				if(alarm_types_clear["Fire"])
					msg += "FIRE: [alarm_types_clear["Fire"]] alarms cleared. - "

				if(alarm_types_clear["Atmosphere"])
					msg += "ATMOSPHERE: [alarm_types_clear["Atmosphere"]] alarms cleared. - "

				if(alarm_types_clear["Power"])
					msg += "POWER: [alarm_types_clear["Power"]] alarms cleared. - "

				if(alarm_types_show["Camera"])
					msg += "CAMERA: [alarm_types_show["Power"]] alarms detected. - "

				msg += "<A href=?src=\ref[src];showalerts=1'>\[Show Alerts\]</a>"
				to_chat(src, msg)


			alarms_to_show = list()
			alarms_to_clear = list()
			for(var/i = 1; i < alarm_types_show.len; i++)
				alarm_types_show[i] = 0
			for(var/i = 1; i < alarm_types_clear.len; i++)
				alarm_types_clear[i] = 0

/mob/living/silicon/drop_item(var/obj/item/to_drop, var/atom/Target, force_drop = 0, failmsg)
	return 1

/mob/living/silicon/emp_act(severity)
	for(var/obj/item/stickybomb/B in src)
		if(B.stuck_to)
			visible_message("<span class='warning'>\The [B] stuck on \the [src] suddenly deactivates itself and falls to the ground.</span>")
			B.deactivate()
			B.unstick()

	if(flags & INVULNERABLE)
		return

	switch(severity)
		if(1)
			src.take_organ_damage(20)
			Stun(rand(10,12))
		if(2)
			src.take_organ_damage(10)
			Stun(rand(5,7))
	flash_eyes(visual = 1, type = /obj/abstract/screen/fullscreen/flash/noise)
	to_chat(src, "<span class='danger'>*BZZZT*</span>")
	to_chat(src, "<span class='warning'>Warning: Electromagnetic pulse detected.</span>")
	..()

/mob/living/silicon/proc/damage_mob(var/brute = 0, var/fire = 0, var/tox = 0)
	return

/mob/living/silicon/bullet_act(var/obj/item/projectile/Proj)
	if(!Proj.nodamage)
		adjustBruteLoss(Proj.damage)
	Proj.robot_on_hit(src,100) //Unique variant of on_hit
	return PROJECTILE_COLLISION_DEFAULT

/mob/living/silicon/apply_effect(var/effect = 0,var/effecttype = STUN, var/blocked = 0)
	return 0//The only effect that can hit them atm is flashes and they still directly edit so this works for now
/*
	if(!effect || (blocked >= 2))
		return 0
	switch(effecttype)
		if(STUN)
			stunned = max(stunned,(effect/(blocked+1)))
		if(WEAKEN)
			knockdown = max(knockdown,(effect/(blocked+1)))
		if(PARALYZE)
			paralysis = max(paralysis,(effect/(blocked+1)))
		if(IRRADIATE)
			radiation += min((effect - (effect*getarmor(null, "rad"))), 0)//Rads auto check armor
		if(STUTTER)
			stuttering = max(stuttering,(effect/(blocked+1)))
		if(EYE_BLUR)
			eye_blurry = max(eye_blurry,(effect/(blocked+1)))
		if(DROWSY)
			drowsyness = max(drowsyness,(effect/(blocked+1)))
	updatehealth()
	return 1*/

/proc/islinked(var/mob/living/silicon/robot/bot, var/mob/living/silicon/ai/ai)
	if(!istype(bot) || !istype(ai))
		return 0
	if (bot.connected_ai == ai)
		return 1
	return 0

/mob/living/silicon/proc/system_integrity()
	return round((health / maxHealth) * 100)

// this function shows the health of a silicon in the Status panel
/mob/living/silicon/proc/show_system_integrity()
	if(stat == CONSCIOUS)
		stat(null, text("System integrity: [system_integrity()]%"))
	else
		stat(null, text("Systems nonfunctional"))

// This is a pure virtual function, it should be overwritten by all subclasses
/mob/living/silicon/proc/show_malf_ai()
	return 0

// this function displays the station time in the status panel
/mob/living/silicon/proc/show_station_time()
	stat(null, "Station Time: [worldtime2text()]")


// this function displays the shuttles ETA in the status panel if the shuttle has been called
/mob/living/silicon/proc/show_emergency_shuttle_eta()
	if(emergency_shuttle.online && emergency_shuttle.location < 2)
		var/timeleft = emergency_shuttle.timeleft()
		if (timeleft)
			var/acronym = emergency_shuttle.location == 1 ? "ETD" : "ETA"
			stat(null, "[acronym]-[(timeleft / 60) % 60]:[add_zero(num2text(timeleft % 60), 2)]")


// This adds the basic clock, shuttle recall timer, and malf_ai info to all silicon lifeforms
/mob/living/silicon/Stat()
	..()
	if(statpanel("Status"))
		show_station_time()
		show_emergency_shuttle_eta()
		show_system_integrity()
		if(ticker?.mode)
			for(var/datum/faction/F in ticker.mode.factions)
				var/F_stat = F.get_statpanel_addition()
				if(F_stat)
					stat(null, "[F_stat]")

// this function displays the stations manifest in a separate window
/mob/living/silicon/proc/show_station_manifest()
	var/dat
	dat += "<h4>Crew Manifest</h4>"
	if(data_core)
		dat += data_core.get_manifest(1) // make it monochrome
	dat += "<br>"
	src << browse(HTML_SKELETON(dat), "window=airoster")
	onclose(src, "airoster")

/mob/living/silicon/electrocute_act(const/shock_damage, const/obj/source, const/siemens_coeff = 1.0)
	if(istype(source, /obj/machinery/containment_field))
		var/damage = shock_damage * siemens_coeff * 0.75 // take reduced damage

		if(damage <= 0)
			damage = 0

		if(take_overall_damage(0, damage, "[source]") == 0) // godmode
			return 0

		visible_message( \
			"<span class='warning'>[src] was shocked by \the [source]!</span>", \
			"<span class='danger'>Energy pulse detected, system damaged!</span>", \
			"<span class='warning'>You hear a heavy electrical crack.</span>" \
		)

		if(prob(20))
			Stun(2)

		spark(loc, 5)

		return damage

	return 0

/mob/living/silicon/assess_threat() //Secbots will not target silicons!
	return -10

/mob/living/silicon/put_in_hand_check(var/obj/item/W)
	return 0

/mob/living/silicon/can_speak_lang(datum/language/speaking)
	return universal_speak || (speaking in src.speech_synthesizer_langs)	//need speech synthesizer support to vocalize a language

/mob/living/silicon/add_language(var/language_name, var/can_speak=1)
	var/datum/language/added_language = all_languages[language_name]
	if(!added_language) //Are you trying to pull my leg? This language does not exist.
		return

	. = ..(language_name)
	if(can_speak && (added_language in languages) && !(added_language in speech_synthesizer_langs)) //This got changed because we couldn't give borgs the ability to speak a language that they already understood. Bay's solution.
		speech_synthesizer_langs |= added_language
		return 1

/mob/living/silicon/remove_language(var/rem_language, var/can_understand=0)
	var/datum/language/removed_language = all_languages[rem_language]
	if(!removed_language) //Oh, look. Now you're trying to remove what does not exist.
		return

	if(!can_understand)
		..(rem_language)
	speech_synthesizer_langs -= removed_language

/mob/living/silicon/check_languages()
	set name = "Check Known Languages"
	set category = "IC"
	set src = usr

	var/dat = "<b><font size = 5>Known Languages</font></b><br/><br/>"

	if(default_language)
		dat += "Current default language: [default_language] - <a href='byond://?src=\ref[src];default_lang=reset'>reset</a><br/><br/>"

	var/list/spoken_languages = get_spoken_languages()

	for(var/datum/language/L in get_known_languages())
		var/default_str
		if(L == default_language)
			default_str = " - default - <a href='byond://?src=\ref[src];default_lang=reset'>reset</a>"
		else
			default_str = " - <a href='byond://?src=\ref[src];default_lang=[html_encode("[L]")]'>set default</a>"

		var/synth = (L in speech_synthesizer_langs)
		// Universal speak lets the mob speak languages the synthesizer cannot, so
		// the default link follows the same spoken list as set_default_language()
		// while the marker stays about the synthesizer itself.
		dat += "<b>[L.name] (:[L.key])</b>[(L in spoken_languages) ? default_str : null]<br/>Speech Synthesizer: <i>[synth ? "YES" : "NOT SUPPORTED"]</i><br/>[L.desc]<br/><br/>"

	src << browse(HTML_SKELETON(dat), "window=checklanguage")
	return

/mob/living/silicon/dexterity_check()
	return TRUE

/mob/living/silicon/html_mob_check(var/typepath)
	for(var/atom/movable/AM in html_machines)
		if(typepath == AM.type)
			if(max(abs(AM.x-src.x),abs(AM.y-src.y)) <= client.view)
				return 1
	return 0

/mob/living/silicon/spook(mob/dead/observer/ghost)
	if(!..(ghost, TRUE) || !client)
		return
	to_chat(src, "<i>[pick(boo_phrases_silicon)]</i>")

/mob/living/silicon/bite_act(mob/living/carbon/human/H)
	if(H.hallucinating() || (M_BEAK in H.mutations)) //If we're hallucinating, bite the silicon and lose some of our teeth. Doesn't apply to vox who have beaks
		..()

		H.knock_out_teeth()
	else
		to_chat(H, "<span class='info'>Your self-preservation instinct prevents you from breaking your teeth on \the [src].</span>")

/mob/living/silicon/flash_eyes(intensity = 1, override_blindness_check = 0, affect_silicon = 0, visual = 0, type = /obj/abstract/screen/fullscreen/flash/noise)
	if(affect_silicon)
		return ..()

/mob/living/silicon/earprot()
	return 1

/mob/living/silicon/show_inv(mob/user)
	return

/mob/living/silicon/get_survive_objective()
	return new /datum/objective/siliconsurvive

/mob/living/silicon/Topic(href, href_list)
	. = ..()
	if(usr && (src != usr))
		return
	if(href_list["ui_key"] == "state_laws")
		return state_laws_Topic(href, href_list) //state_laws.dm

/mob/living/silicon/ui_interact(mob/user, ui_key, datum/nanoui/ui = null, force_open = 1)
	if(..())
		return
	if(ui_key == "state_laws")
		return state_laws_ui_interact(user, ui_key, ui, force_open) //state_laws.dm

//A separate check from attacked_by (a carbon-level proc), with only a fragment in order to play hitsounds
/mob/living/silicon/attacked_by(var/obj/item/I, var/mob/living/user, def_zone, originator, crit, flavor, force)
	if(!..())
		return FALSE
	if(I.hitsound)
		playsound(loc, I.hitsound, 50, 1, -1)
	return TRUE
