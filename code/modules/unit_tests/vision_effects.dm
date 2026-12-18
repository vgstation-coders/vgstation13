/datum/unit_test/vision_effects
	abstract_type = /datum/unit_test/vision_effects

//Taking mesons away from a mob nobody is connected to still has to undo what putting them on did.
/datum/unit_test/vision_effects/meson_removal_without_client/start()
	var/mob/living/carbon/human/test_human = allocate(/mob/living/carbon/human)
	var/datum/visioneffect/meson/mesons = allocate(/datum/visioneffect/meson)
	test_human.apply_hud(mesons)
	//What on_apply() leaves behind when a client is attached.
	meson_wearers += test_human
	test_human.seedarkness = FALSE

	test_human.remove_hud(mesons)

	if(test_human in meson_wearers)
		meson_wearers -= test_human
		TEST_FAIL("Removing mesons from a mob without a client left it in the list of meson wearers.")
	TEST_ASSERT_EQUAL(test_human.seedarkness, TRUE, "Removing mesons from a mob without a client left it unable to see darkness.")
