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

//A human's mesons and thermals have to light up the dark for them, and stop doing so once they're off.
/datum/unit_test/vision_effects/human_huds_light_up_the_dark/start()
	var/mob/living/carbon/human/test_human = allocate(/mob/living/carbon/human)
	test_human.dark_plane = allocate(/obj/abstract/screen/plane/dark) //Login() makes it, and nobody is connected.
	for(var/hud_type in list(/datum/visioneffect/meson, /datum/visioneffect/thermal))
		var/datum/visioneffect/hud = allocate(hud_type)
		test_human.apply_hud(hud)
		test_human.update_perception()
		TEST_ASSERT_EQUAL(test_human.dark_plane.alpha, 255, "[hud_type] left the dark dark for a human.")

		test_human.remove_hud(hud)
		test_human.update_perception()
		TEST_ASSERT_EQUAL(test_human.dark_plane.alpha, initial(test_human.dark_plane.alpha), "Turning off [hud_type] left the dark lit for a human.")

//A cyborg's mesons and thermals have to light up the dark for it, and stop doing so once they're off.
/datum/unit_test/vision_effects/robot_sensors_light_up_the_dark/start()
	var/mob/living/silicon/robot/mommi/nt/robot = allocate(/mob/living/silicon/robot/mommi/nt)
	robot.dark_plane = allocate(/obj/abstract/screen/plane/dark) //Login() makes it, and nobody is connected.
	for(var/hud_type in list(/datum/visioneffect/meson, /datum/visioneffect/thermal))
		robot.apply_sensor_hud(hud_type)
		TEST_ASSERT_EQUAL(robot.dark_plane.alpha, 255, "[hud_type] left the dark dark for a cyborg.")

		robot.unequip_sight()
		TEST_ASSERT_EQUAL(robot.dark_plane.alpha, initial(robot.dark_plane.alpha), "Turning off [hud_type] left the dark lit for a cyborg.")

//A pAI's meson software has to light up the dark for it, and stop doing so once it's off.
/datum/unit_test/vision_effects/pai_mesons_light_up_the_dark/start()
	var/obj/item/device/paicard/card = allocate(/obj/item/device/paicard, get_test_centre())
	var/mob/living/silicon/pai/pai = allocate(/mob/living/silicon/pai, card)
	card.setPersonality(pai)
	pai.dark_plane = allocate(/obj/abstract/screen/plane/dark) //Login() makes it, and nobody is connected.
	pai.software |= SOFT_ME

	usr = pai
	pai.Topic("", list("software" = SOFT_ME, "sub" = "0", "toggle" = "1"))
	usr = null
	TEST_ASSERT(pai.mesons, "The pAI could not turn its mesons on.")
	TEST_ASSERT_EQUAL(pai.dark_plane.alpha, 255, "pAI mesons left the dark dark.")

	usr = pai
	pai.Topic("", list("software" = SOFT_ME, "sub" = "0", "toggle" = "1"))
	usr = null
	TEST_ASSERT(!pai.mesons, "The pAI could not turn its mesons off.")
	TEST_ASSERT_EQUAL(pai.dark_plane.alpha, initial(pai.dark_plane.alpha), "Turning off pAI mesons left the dark lit.")
