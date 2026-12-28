// Things that need a part of the body some species don't have.

/datum/unit_test/species_traits
	abstract_type = /datum/unit_test/species_traits

/// Pills never looked for a mouth, and nothing noticed a missing head (#26950, #32774, #24165).
/datum/unit_test/species_traits/swallowing_needs_a_mouth/start()
	var/mob/living/carbon/human/human = allocate(/mob/living/carbon/human)
	var/mob/living/carbon/human/mushroom = allocate(/mob/living/carbon/human, run_loc_bottom_left, "Mushroom")
	var/mob/living/carbon/human/headless = allocate(/mob/living/carbon/human)
	var/datum/organ/external/head/head = headless.get_organ(LIMB_HEAD)
	head.droplimb(TRUE)

	check_swallowing(human, TRUE, "human")
	check_swallowing(mushroom, FALSE, "mushroom person")
	check_swallowing(headless, FALSE, "human without a head")

/datum/unit_test/species_traits/swallowing_needs_a_mouth/proc/check_swallowing(mob/living/carbon/human/H, expected, who)
	TEST_ASSERT_EQUAL(!!H.hasmouth(), expected, "hasmouth() is wrong for a [who].")

	var/obj/item/weapon/reagent_containers/glass/beaker/beaker = allocate(/obj/item/weapon/reagent_containers/glass/beaker)
	TEST_ASSERT_EQUAL(!!beaker.can_drink(H), expected, "can_drink() is wrong for a [who].")

	var/obj/item/weapon/reagent_containers/food/snacks/candy/candy = allocate(/obj/item/weapon/reagent_containers/food/snacks/candy)
	candy.wrapped = FALSE
	TEST_ASSERT_EQUAL(!!candy.can_consume(H, H), expected, "can_consume() is wrong for a [who].")

	var/obj/item/weapon/reagent_containers/pill/pill = allocate(/obj/item/weapon/reagent_containers/pill)
	pill.reagents.add_reagent(SUGAR, 5)
	pill.try_feed(H, H)
	TEST_ASSERT_EQUAL(!!H.reagents.has_reagent(SUGAR), expected, "Swallowing a pill went wrong for a [who].")

	var/obj/item/weapon/reagent_containers/food/condiment/condiment = allocate(/obj/item/weapon/reagent_containers/food/condiment)
	condiment.reagents.add_reagent(SUGAR, 5)
	TEST_ASSERT_EQUAL(!!condiment.attack(H, H), expected, "Swallowing a condiment went wrong for a [who].")

	// Feeding somebody else takes time, so only ask whether it would start
	var/mob/living/carbon/human/feeder = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/reagent_containers/food/drinks/bottle/whiskey/bottle = allocate(/obj/item/weapon/reagent_containers/food/drinks/bottle/whiskey)
	TEST_ASSERT_EQUAL(!!bottle.can_swallow(H, feeder), expected, "Being fed from a bottle went wrong for a [who].")

/// Unathi do not sweat (#28041).
/datum/unit_test/species_traits/sweat_needs_glands/start()
	var/turf/simulated/T = get_test_centre()
	var/datum/disease2/effect/sweat/effect = allocate(/datum/disease2/effect/sweat)
	var/mob/living/carbon/human/unathi = allocate(/mob/living/carbon/human, T, "Unathi")
	for(var/i in 1 to 50)
		effect.activate(unathi)
	TEST_ASSERT(!T.is_wet(), "an unathi sweated")

	var/mob/living/carbon/human/human = allocate(/mob/living/carbon/human, T)
	for(var/i in 1 to 50)
		effect.activate(human)
	TEST_ASSERT(T.is_wet(), "a human did not sweat")

/// Plasmamen have no teeth to lose, and tooth decay runtimed looking for them.
/datum/unit_test/species_traits/tooth_decay_without_teeth/start()
	var/datum/disease2/effect/toothdecay/effect = allocate(/datum/disease2/effect/toothdecay)
	var/mob/living/carbon/human/plasmaman = allocate(/mob/living/carbon/human, run_loc_bottom_left, "Plasmaman")
	effect.activate(plasmaman)
	TEST_ASSERT_EQUAL(effect.affect_voice_active, 1, "Tooth decay did not activate on a plasmaman.")

/// Skeletal vox had eyes to damage, unlike other skellingtons (#35226).
/datum/unit_test/species_traits/skeletal_vox_have_no_eyes/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, run_loc_bottom_left, "Skeletal Vox")
	TEST_ASSERT_NULL(H.internal_organs_by_name["eyes"], "a skeletal vox has eyes")
	TEST_ASSERT(H.internal_organs_by_name["brain"], "a skeletal vox has no brain")

/// Skellingtons fall apart into bones, not flesh (#24692).
/datum/unit_test/species_traits/skellingtons_leave_no_gibs/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T, "Skellington")
	H.gib()
	TEST_ASSERT(!has_gibs(), "a gibbed skellington left gibs")
	TEST_ASSERT(locate(/obj/effect/decal/remains/human) in T, "a gibbed skellington left no bones")

	H = allocate(/mob/living/carbon/human, T)
	H.gib()
	TEST_ASSERT(has_gibs(), "a gibbed human left no gibs")

/// Dissolve looked for NO_BLOOD in the wrong flags, so it saw blood in a plasmaman.
/datum/unit_test/species_traits/dissolve_needs_blood_for_gibs/start()
	var/turf/T = get_test_centre()
	var/spell/targeted/melt/dissolve = allocate(/spell/targeted/melt)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T, "Plasmaman")
	dissolve.cast(list(H), H)
	TEST_ASSERT(isskellington(H), "Dissolve did not turn a plasmaman into a skellington")
	TEST_ASSERT(!has_gibs(), "a dissolved plasmaman left gibs")

	H = allocate(/mob/living/carbon/human, T)
	dissolve.cast(list(H), H)
	TEST_ASSERT(has_gibs(), "a dissolved human left no gibs")

/datum/unit_test/species_traits/proc/has_gibs()
	for(var/turf/T in block(run_loc_bottom_left, run_loc_top_right))
		if(locate(/obj/effect/decal/cleanable/blood/gibs) in T)
			return TRUE
	return FALSE

/// A lisp needs a tongue, and some languages don't use one (#29242).
/datum/unit_test/species_traits/lisp_needs_a_spoken_language/start()
	var/datum/dna/gene/disability/lisp/gene = allocate(/datum/dna/gene/disability/lisp)
	var/datum/speech/speech = allocate(/datum/speech)

	speech.message = "salsa"
	speech.language = all_languages[LANGUAGE_ROOTSPEAK]
	gene.OnSay(null, speech)
	TEST_ASSERT_EQUAL(speech.message, "salsa", "A lisp changed rootspeak.")

	speech.language = all_languages[LANGUAGE_GALACTIC_COMMON]
	gene.OnSay(null, speech)
	TEST_ASSERT_EQUAL(speech.message, "thaltha", "A lisp did not change galactic common.")
