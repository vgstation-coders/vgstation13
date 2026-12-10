/datum/unit_test/preferences
	abstract_type = /datum/unit_test/preferences

// A saved skin tone left over from another species (the default -100 is a Human
// tone) used to fail SetUIValue()'s assertion inside copy_to(). The skin tone DNA
// block then kept ResetUI()'s random value, so the next appearance update from
// DNA (cloning, genetics) gave the character a random skin tone.
/datum/unit_test/preferences/skin_tone_clamped_to_species/start()
	var/turf/centre = locate(100, 100, 1)
	var/datum/preferences/prefs = allocate(/datum/preferences)
	prefs.init_datums()

	var/datum/preference_setting/toggle/be_random_body/random_body = prefs.get_pref_datum(/datum/preference_setting/toggle/be_random_body)
	random_body.setting = FALSE
	var/datum/preference_setting/numerical/s_tone/tone = prefs.get_pref_datum(/datum/preference_setting/numerical/s_tone)

	for(var/species in list("Human", "Grey", "Vox", "Plasmaman"))
		for(var/saved_tone in list(-9999, -100, 3, 35, 9999))
			tone.setting = saved_tone
			var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, centre, species)
			prefs.copy_to(H)
			var/label = "[species] with saved skin tone [saved_tone]"

			// The tone must be one the species' DNA encoding can represent,
			// and a saved tone that already is one must be kept as is.
			var/s_tone = H.my_appearance.s_tone
			var/low = 1
			var/high = H.species.max_skin_tone
			if(H.species.anatomy_flags & HAS_SKIN_TONE)
				low = -185
				high = 35
			if(s_tone < low || s_tone > high)
				TEST_FAIL("[label]: s_tone [s_tone] outside [low]..[high]")
			else if(saved_tone >= low && saved_tone <= high && s_tone != saved_tone)
				TEST_FAIL("[label]: a valid saved tone was changed to [s_tone]")

			// The DNA copy_to() built must hold that same tone.
			H.UpdateAppearance()
			if(H.my_appearance.s_tone != s_tone)
				TEST_FAIL("[label]: DNA holds a different skin tone ([H.my_appearance.s_tone], not [s_tone])")
			qdel(H) // Twenty humans: don't keep them all until the test ends
