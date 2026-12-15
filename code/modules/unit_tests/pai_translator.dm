// The pAI universal translator lets the pAI understand every language and speak
// ordinary ones, but RESTRICTED languages are only speakable by a pAI that was
// actually given them. They stay on the known languages page as understood, but
// without a set-default link.

/datum/unit_test/pai_translator
	abstract_type = /datum/unit_test/pai_translator

/datum/unit_test/pai_translator/proc/make_pai(atom/where)
	var/obj/item/device/paicard/card = allocate(/obj/item/device/paicard, where)
	var/mob/living/silicon/pai/pai = allocate(/mob/living/silicon/pai, card)
	card.setPersonality(pai)
	pai.software += SOFT_UT
	return pai

/datum/unit_test/pai_translator/proc/toggle_translator(mob/living/silicon/pai/pai)
	usr = pai
	pai.Topic("", list("software" = SOFT_UT, "sub" = "0", "toggle" = "1"))
	usr = null

/datum/unit_test/pai_translator/proc/get_restricted_languages()
	var/list/restricted = list()
	for (var/language_name in all_languages)
		var/datum/language/candidate = all_languages[language_name]
		if ((candidate.flags & RESTRICTED) && !istype(candidate, /datum/language/common))
			restricted += candidate
	return restricted

/datum/unit_test/pai_translator/proc/get_free_language(mob/living/silicon/pai/pai)
	for (var/language_name in all_languages)
		var/datum/language/candidate = all_languages[language_name]
		if (!(candidate.flags & RESTRICTED) && !(candidate in pai.languages))
			return candidate
	return null

/datum/unit_test/pai_translator/translator_on_blocks_restricted_languages/start()
	var/mob/living/silicon/pai/pai = make_pai(run_loc_bottom_left)
	var/list/restricted = get_restricted_languages()
	TEST_ASSERT(restricted.len, "no restricted language except Galactic Common to test with")

	toggle_translator(pai)
	TEST_ASSERT(pai.universal_speak, "the pAI's universal translator did not enable universal speak.")
	TEST_ASSERT(pai.universal_understand, "the pAI's universal translator did not enable universal understand.")

	var/datum/language/common = all_languages[LANGUAGE_GALACTIC_COMMON]
	TEST_ASSERT(pai.can_speak_lang(common), "the pAI with its translator on cannot speak Galactic Common.")
	TEST_ASSERT(common in pai.get_known_languages(), "the pAI with its translator on forgot Galactic Common.")

	var/list/known = pai.get_known_languages()
	var/list/spoken = pai.get_spoken_languages()
	for (var/datum/language/restricted_language in restricted)
		TEST_ASSERT(!pai.can_speak_lang(restricted_language), "the pAI with its translator on can speak the restricted [restricted_language.name].")
		TEST_ASSERT(pai.parse_language(":[restricted_language.key] hello") != restricted_language, "the pAI with its translator on accepted the restricted [restricted_language.name] prefix.")
		TEST_ASSERT(!(restricted_language in spoken), "the pAI with its translator on lists the restricted [restricted_language.name] as a default language.")
		TEST_ASSERT(pai.say_understands(null, restricted_language), "the pAI with its translator on cannot understand [restricted_language.name].")
		TEST_ASSERT(restricted_language in known, "the pAI with its translator on does not list the understood restricted [restricted_language.name] as known.")

/datum/unit_test/pai_translator/translator_on_allows_normal_languages/start()
	var/mob/living/silicon/pai/pai = make_pai(run_loc_bottom_left)
	var/datum/language/free = get_free_language(pai)
	TEST_ASSERT_NOTNULL(free, "no non-restricted language outside the pAI's native languages to test with")

	var/datum/language/common = all_languages[LANGUAGE_GALACTIC_COMMON]
	var/datum/language/tradeband = all_languages[LANGUAGE_TRADEBAND]
	var/datum/language/gutter = all_languages[LANGUAGE_GUTTER]

	TEST_ASSERT(!pai.can_speak_lang(free), "a pAI without a translator can already speak [free.name].")

	toggle_translator(pai)
	TEST_ASSERT(pai.can_speak_lang(common), "the pAI with its translator on cannot speak Galactic Common.")
	TEST_ASSERT(pai.can_speak_lang(tradeband), "the pAI with its translator on cannot speak Tradeband.")
	TEST_ASSERT(pai.can_speak_lang(gutter), "the pAI with its translator on cannot speak Gutter.")
	TEST_ASSERT(pai.can_speak_lang(free), "the pAI with its translator on cannot speak the non-restricted [free.name].")
	TEST_ASSERT_EQUAL(pai.parse_language(":[free.key] hello"), free, "the pAI with its translator on did not accept the non-restricted [free.name] prefix.")
	TEST_ASSERT(free in pai.get_known_languages(), "the pAI with its translator on does not list the non-restricted [free.name] as known.")

/datum/unit_test/pai_translator/translator_off_unchanged/start()
	var/mob/living/silicon/pai/pai = make_pai(run_loc_bottom_left)
	var/datum/language/free = get_free_language(pai)
	TEST_ASSERT_NOTNULL(free, "no non-restricted language outside the pAI's native languages to test with")
	var/list/restricted = get_restricted_languages()
	TEST_ASSERT(restricted.len, "no restricted language except Galactic Common to test with")

	toggle_translator(pai)
	toggle_translator(pai)
	TEST_ASSERT(!pai.universal_speak, "toggling the pAI universal translator twice left universal speak on.")
	TEST_ASSERT(!pai.universal_understand, "toggling the pAI universal translator twice left universal understand on.")

	var/datum/language/common = all_languages[LANGUAGE_GALACTIC_COMMON]
	var/datum/language/tradeband = all_languages[LANGUAGE_TRADEBAND]
	var/datum/language/gutter = all_languages[LANGUAGE_GUTTER]
	TEST_ASSERT(pai.can_speak_lang(common), "a pAI with its translator off cannot speak Galactic Common.")
	TEST_ASSERT(pai.can_speak_lang(tradeband), "a pAI with its translator off cannot speak Tradeband.")
	TEST_ASSERT(pai.can_speak_lang(gutter), "a pAI with its translator off cannot speak Gutter.")
	TEST_ASSERT(!pai.can_speak_lang(free), "a pAI with its translator off can speak [free.name].")

	var/list/known = pai.get_known_languages()
	TEST_ASSERT(!(free in known), "a pAI with its translator off lists [free.name] as known.")
	for (var/datum/language/restricted_language in restricted)
		TEST_ASSERT(!pai.can_speak_lang(restricted_language), "a pAI with its translator off can speak the restricted [restricted_language.name].")
		TEST_ASSERT(!(restricted_language in known), "a pAI with its translator off lists the restricted [restricted_language.name] as known.")

/datum/unit_test/pai_translator/admin_granted_restricted_language_allowed/start()
	var/mob/living/silicon/pai/pai = make_pai(run_loc_bottom_left)
	var/datum/language/cult = all_languages[LANGUAGE_CULT]
	TEST_ASSERT_NOTNULL(cult, "no Cult language to test with")

	toggle_translator(pai)
	pai.add_language(LANGUAGE_CULT, 1)
	TEST_ASSERT(pai.can_speak_lang(cult), "a pAI granted a restricted language cannot speak it with its translator on.")
	TEST_ASSERT_EQUAL(pai.parse_language(":[cult.key] hello"), cult, "a pAI granted a restricted language did not accept its prefix with its translator on.")
	TEST_ASSERT(cult in pai.get_known_languages(), "a pAI granted a restricted language does not list it as known.")
