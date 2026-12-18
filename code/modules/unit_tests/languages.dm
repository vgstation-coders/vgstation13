// Every language needs its own key, or the prefix a player types picks the wrong one.
/datum/unit_test/languages/start()
	var/list/keys_used = list()
	for (var/language in subtypesof(/datum/language))
		var/datum/language/L = allocate(language)

		// 1. Check the list
		var/list/dupes = list()
		for (var/name in keys_used)
			if (keys_used[name] == L.key)
				dupes += name
		if (dupes.len)
			TEST_FAIL("[L.name] ([L.key]) uses a duplicate key. Dupes: [english_list(dupes)]")

		// 2. Add it
		keys_used[L.name] = L.key

// Universal speak/understand cover every language, including the ones that were
// never added to the mob's languages list, so the pickers and help pages must
// use the language helpers instead of reading the list directly.
/datum/unit_test/languages/universal_languages_cover_all_languages/start()
	var/mob/living/test_mob = allocate(/mob/living)

	var/datum/language/outside = null
	var/datum/language/restricted = null
	var/datum/language/common = all_languages[LANGUAGE_GALACTIC_COMMON]
	for (var/language_name in all_languages)
		var/datum/language/candidate = all_languages[language_name]
		if (candidate in test_mob.languages)
			continue
		if ((candidate.flags & RESTRICTED) && !istype(candidate, /datum/language/common))
			if (!restricted)
				restricted = candidate
			continue
		if (!outside)
			outside = candidate

	TEST_ASSERT_NOTNULL(outside, "every non-restricted language is already in the test mob's languages list")

	TEST_ASSERT(!test_mob.can_speak_lang(outside), "a mob can speak [outside.name] without knowing it")
	TEST_ASSERT(!(outside in test_mob.get_spoken_languages()), "a mob lists [outside.name] as spoken without knowing it")
	TEST_ASSERT(!(outside in test_mob.get_known_languages()), "a mob lists [outside.name] as known without knowing it")

	test_mob.universal_speak = TRUE
	TEST_ASSERT(test_mob.can_speak_lang(outside), "universal speak does not let a mob speak [outside.name]")
	TEST_ASSERT(outside in test_mob.get_spoken_languages(), "universal speak does not list [outside.name] as spoken")
	TEST_ASSERT(outside in test_mob.get_known_languages(), "universal speak does not list [outside.name] as known")

	// Setting the default language must accept a language that only universal
	// speak grants.
	test_mob.set_default_language(outside)
	TEST_ASSERT_EQUAL(test_mob.default_language, outside, "A mob with universal speak could not pick [outside.name] as its default language.")

	// Universal understand alone makes it known, but not spoken.
	test_mob.universal_speak = FALSE
	test_mob.universal_understand = TRUE
	TEST_ASSERT(!(outside in test_mob.get_spoken_languages()), "universal understand lists [outside.name] as spoken")
	TEST_ASSERT(outside in test_mob.get_known_languages(), "universal understand does not list [outside.name] as known")

	// Restricted languages only join the picker when they are in languages.
	test_mob.universal_speak = TRUE
	if (restricted)
		TEST_ASSERT(test_mob.can_speak_lang(restricted), "universal speak does not let a mob speak the restricted [restricted.name]")
		TEST_ASSERT(!(restricted in test_mob.get_spoken_languages()), "universal speak lists the restricted [restricted.name] in the picker")
		var/datum/language/previous = test_mob.default_language
		test_mob.set_default_language(restricted)
		TEST_ASSERT_EQUAL(test_mob.default_language, previous, "A mob picked the restricted [restricted.name] as its default language through universal speak.")

	// Galactic Common is restricted but should still be selectable by a mob that
	// can speak it through the universal flags.
	if (common && !(common in test_mob.languages))
		TEST_ASSERT(common in test_mob.get_spoken_languages(), "universal speak does not list Galactic Common in the picker")
		test_mob.set_default_language(common)
		TEST_ASSERT_EQUAL(test_mob.default_language, common, "A mob with universal speak could not pick Galactic Common as its default language.")

// A default language the mob can no longer speak must fall back to init_language
// (or the first known language) instead of staying selected.
/datum/unit_test/languages/default_language_falls_back_when_unspeakable/start()
	var/mob/living/test_mob = allocate(/mob/living)

	var/datum/language/known = null
	var/datum/language/outside = null
	for (var/language_name in all_languages)
		var/datum/language/candidate = all_languages[language_name]
		if (candidate.flags & RESTRICTED)
			continue
		if (!known)
			known = candidate
		else if (!outside)
			outside = candidate

	TEST_ASSERT(known && outside, "not enough non-restricted languages to run this test")

	test_mob.languages.Add(known)
	test_mob.init_language = known

	// Simulate a pAI that set a default through universal speak and then lost it.
	test_mob.universal_speak = TRUE
	test_mob.set_default_language(outside)
	TEST_ASSERT_EQUAL(test_mob.default_language, outside, "A mob with universal speak could not pick [outside.name] as its default language.")

	test_mob.universal_speak = FALSE
	TEST_ASSERT_EQUAL(test_mob.get_default_language(), known, "A mob that lost universal speak did not fall back to its init_language.")

// Carbons override get_default_language(), so they need the same fallback. A
// human that picked a default through universal speak (phazon can grant and
// later remove it) must go back to a language it can speak once it loses it.
/datum/unit_test/languages/human_default_language_falls_back_when_unspeakable/start()
	var/mob/living/carbon/human/test_human = allocate(/mob/living/carbon/human)

	var/datum/language/outside = null
	for (var/language_name in all_languages)
		var/datum/language/candidate = all_languages[language_name]
		if ((candidate.flags & RESTRICTED) || (candidate in test_human.languages))
			continue
		outside = candidate
		break

	TEST_ASSERT_NOTNULL(outside, "every non-restricted language is already in the test human's languages list")

	var/datum/language/original = test_human.get_default_language()

	test_human.universal_speak = TRUE
	test_human.set_default_language(outside)
	TEST_ASSERT_EQUAL(test_human.default_language, outside, "A human with universal speak could not pick [outside.name] as their default language.")

	test_human.universal_speak = FALSE
	var/datum/language/fallback = test_human.get_default_language()
	TEST_ASSERT(test_human.can_speak_lang(fallback), "a human that lost universal speak fell back to a language they cannot speak")
	TEST_ASSERT_EQUAL(fallback, original, "A human that lost universal speak did not fall back to their original default language.")

#define TEST_SPEECH_MESSAGE "hello there friend"

// A listener that understands the speech, with no need to compose its own line,
// reads it as it was said.
/datum/unit_test/languages/understood_speech_is_untouched/start()
	var/mob/living/listener = allocate(/mob/living)
	var/datum/language/language = get_test_language()
	TEST_ASSERT_NOTNULL(language, "no non-restricted language to test with")
	var/datum/speech/speech = new_test_speech(listener, language)

	var/datum/speech/prepared = listener.prepare_heard_speech(speech, TRUE)
	if (prepared != speech)
		allocated += prepared
	TEST_ASSERT_EQUAL(prepared.message, TEST_SPEECH_MESSAGE, "A listener who understands the language did not get the speech as it was said.")
	TEST_ASSERT_EQUAL(speech.message, TEST_SPEECH_MESSAGE, "Preparing speech for a listener who understands it changed the original speech.")

// force_compose (AI hrefs) still needs the filtered copy, but it keeps the text
// readable; the original speech is left untouched.
/datum/unit_test/languages/force_compose_filters_a_copy/start()
	var/mob/living/listener = allocate(/mob/living)
	var/datum/language/language = get_test_language()
	TEST_ASSERT_NOTNULL(language, "no non-restricted language to test with")
	listener.force_compose = TRUE
	var/datum/speech/speech = new_test_speech(listener, language)

	var/datum/speech/prepared = listener.prepare_heard_speech(speech, TRUE)
	TEST_ASSERT(prepared != speech, "force_compose filtered the shared speech instead of a copy")
	allocated += prepared
	TEST_ASSERT_EQUAL(prepared.message, capitalize(TEST_SPEECH_MESSAGE), "The filtered copy is not the readable, capitalised message.")
	TEST_ASSERT_EQUAL(speech.message, TEST_SPEECH_MESSAGE, "Filtering a copy changed the original speech.")

// A listener that does not understand the language reads one garbled copy, and
// the original speech stays intact for everybody else.
/datum/unit_test/languages/foreign_speech_is_garbled_in_a_copy/start()
	var/mob/living/listener = allocate(/mob/living)
	var/datum/language/language = get_test_language()
	TEST_ASSERT_NOTNULL(language, "no non-restricted language to test with")
	var/datum/speech/speech = new_test_speech(listener, language)

	var/datum/speech/prepared = listener.prepare_heard_speech(speech, FALSE)
	TEST_ASSERT(prepared != speech, "foreign speech was garbled in the shared speech instead of a copy")
	allocated += prepared
	TEST_ASSERT(prepared.message != TEST_SPEECH_MESSAGE, "a listener who does not understand the language read it as it was said")
	TEST_ASSERT_EQUAL(speech.message, TEST_SPEECH_MESSAGE, "Garbling a copy changed the original speech.")
	check_chat_line_shows(listener, prepared)

// Language-less speech a listener understands is never copied; one it does not
// understand is stars()-garbled in a copy, once, for both chat and runechat.
/datum/unit_test/languages/languageless_speech_is_garbled_in_a_copy/start()
	var/mob/living/listener = allocate(/mob/living)
	var/datum/speech/speech = new_test_speech(listener, null)

	var/datum/speech/understood = listener.prepare_heard_speech(speech, TRUE)
	if (understood != speech)
		allocated += understood
	TEST_ASSERT_EQUAL(understood.message, TEST_SPEECH_MESSAGE, "A listener who understands language-less speech did not get it as it was said.")

	var/datum/speech/prepared = listener.prepare_heard_speech(speech, FALSE)
	TEST_ASSERT(prepared != speech, "language-less speech was garbled in the shared speech instead of a copy")
	allocated += prepared
	TEST_ASSERT(prepared.message != TEST_SPEECH_MESSAGE, "a listener who does not understand language-less speech read it as it was said")
	TEST_ASSERT_EQUAL(speech.message, TEST_SPEECH_MESSAGE, "Garbling a copy changed the original speech.")
	check_chat_line_shows(listener, prepared)

// The chat line rendered from a prepared copy carries exactly the text runechat
// shows, so the two never disagree.
/datum/unit_test/languages/proc/check_chat_line_shows(var/mob/living/listener, var/datum/speech/prepared)
	var/rendered = listener.render_speech(prepared, TRUE)
	if (!findtext(rendered, html_encode(prepared.message)))
		TEST_FAIL("chat line \"[rendered]\" does not contain the runechat text \"[prepared.message]\"")

/datum/unit_test/languages/proc/get_test_language()
	for (var/language_name in all_languages)
		var/datum/language/candidate = all_languages[language_name]
		if (!(candidate.flags & RESTRICTED))
			return candidate
	return null

/datum/unit_test/languages/proc/new_test_speech(var/atom/movable/speaker, var/datum/language/language)
	var/datum/speech/speech = allocate(/datum/speech)
	speech.speaker = speaker
	speech.message = TEST_SPEECH_MESSAGE
	speech.language = language
	return speech

#undef TEST_SPEECH_MESSAGE
