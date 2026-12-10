// Skin tone must survive a trip through DNA (ResetUIFrom() then UpdateAppearance())
// unchanged. Both sides key on HAS_SKIN_TONE, which phazon's advanced_mutate() can
// randomise on a mob's own species datum, so flipped flags are tested too.
/datum/unit_test/skin_tone_dna_round_trip/start()
	var/turf/centre = locate(100, 100, 1)

	// species, s_tone, HAS_SKIN_TONE override (null = leave the species default)
	var/list/cases = list(
		list("Human", -100, null),
		list("Human", 30, null),
		list("Human", 35, null), // lightest the pref allows, encodes to UI 0
		list("Manifested", -100, null), // HAS_SKIN_TONE, but not named "Human"
		list("Vox", 3, null),
		list("Grey", 4, null),
		list("Human", 3, FALSE), // phazon cleared the flag
		list("Vox", 3, TRUE), // phazon set the flag
	)
	for(var/list/C in cases)
		var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, centre, C[1])
		if(!isnull(C[3]))
			if(C[3])
				H.species.anatomy_flags |= HAS_SKIN_TONE
			else
				H.species.anatomy_flags &= ~HAS_SKIN_TONE
		H.my_appearance.s_tone = C[2]
		H.update_dna_from_appearance()
		H.UpdateAppearance()
		if(H.my_appearance.s_tone != C[2])
			TEST_FAIL("[C[1]] (HAS_SKIN_TONE=[!!(H.species.anatomy_flags & HAS_SKIN_TONE)]): s_tone [C[2]] came back as [H.my_appearance.s_tone]")
		qdel(H)

	// A Human that lost HAS_SKIN_TONE still holds an inverted (negative) tone. Encoding it
	// must not fail SetUIValue()'s assertion (a runtime fails this test), and must leave a
	// tone the now-direct range can represent, held in DNA as that same tone.
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, centre, "Human")
	H.species.anatomy_flags &= ~HAS_SKIN_TONE
	H.my_appearance.s_tone = -100
	H.update_dna_from_appearance()
	var/tone = H.my_appearance.s_tone
	TEST_ASSERT(tone >= 1 && tone <= H.species.max_skin_tone, "Human without HAS_SKIN_TONE: s_tone -100 encoded as [tone], outside 1..[H.species.max_skin_tone]")
	H.UpdateAppearance()
	TEST_ASSERT_EQUAL(H.my_appearance.s_tone, tone, "Human without HAS_SKIN_TONE: DNA holds a different skin tone.")
