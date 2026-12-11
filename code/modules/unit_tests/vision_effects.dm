/datum/unit_test/vision_effects/start()

//Taking mesons away from a mob nobody is connected to still has to undo what putting them on did.
/datum/unit_test/vision_effects/meson_removal_without_client/start()
	var/mob/living/carbon/human/test_human = new(locate(100, 92, 1))
	var/datum/visioneffect/meson/mesons = new
	test_human.apply_hud(mesons)
	//What on_apply() leaves behind when a client is attached.
	meson_wearers += test_human
	test_human.seedarkness = FALSE

	test_human.remove_hud(mesons)

	assert_eq(test_human.seedarkness, TRUE)
	assert_eq(meson_wearers.Find(test_human), 0)
	qdel(test_human)
