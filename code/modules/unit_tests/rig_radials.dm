// Rigsuit radial module toggles: manual_disabled survives reseals, passive
// modules cannot be toggled, and icons fall back to the generic module sprite.

/datum/unit_test/rig_radials
	abstract_type = /datum/unit_test/rig_radials

/datum/unit_test/rig_radials/proc/make_suit()
	var/obj/item/clothing/suit/space/rig/suit = EASY_ALLOCATE()
	return suit

/datum/unit_test/rig_radials/proc/make_wearer()
	var/mob/living/carbon/human/wearer = EASY_ALLOCATE()
	return wearer

/datum/unit_test/rig_radials/proc/add_module(var/obj/item/clothing/suit/space/rig/suit, var/module_type = /obj/item/rig_module)
	var/obj/item/rig_module/module = allocate(module_type, suit)
	module.rig = suit
	suit.modules += module
	return module

/datum/unit_test/rig_radials/toggling_a_module_off_sets_manual_disabled/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_wearer()
	suit.wearer = wearer
	var/obj/item/rig_module/module = add_module(suit)
	module.activated = TRUE
	suit.activated = TRUE

	suit.toggle_module(module, wearer)
	TEST_ASSERT_EQUAL(module.activated, FALSE, "Toggling an active module did not switch it off.")
	TEST_ASSERT_EQUAL(module.manual_disabled, TRUE, "A module the wearer switched off was not marked as manually disabled.")

/datum/unit_test/rig_radials/toggling_a_module_back_on_clears_manual_disabled/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_wearer()
	suit.wearer = wearer
	var/obj/item/rig_module/module = add_module(suit)
	module.manual_disabled = TRUE
	suit.activated = TRUE

	suit.toggle_module(module, wearer)
	TEST_ASSERT_EQUAL(module.activated, TRUE, "Toggling a manually disabled module did not switch it back on.")
	TEST_ASSERT_EQUAL(module.manual_disabled, FALSE, "A module the wearer switched back on was still marked as manually disabled.")

/datum/unit_test/rig_radials/resealing_keeps_manually_disabled_modules_off/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_wearer()
	suit.forceMove(wearer)
	suit.wearer = wearer
	wearer.wear_suit = suit
	wearer.head = suit.H
	var/obj/item/rig_module/switched_off = add_module(suit)
	switched_off.manual_disabled = TRUE
	var/obj/item/rig_module/untouched = add_module(suit)

	suit.initialize_suit(FALSE)
	TEST_ASSERT_EQUAL(switched_off.activated, FALSE, "Sealing the suit switched on a module the wearer had switched off.")
	TEST_ASSERT_EQUAL(untouched.activated, TRUE, "Sealing the suit did not switch on a module the wearer had left alone.")
	TEST_ASSERT_EQUAL(suit.activated, TRUE, "The suit did not seal.")

/datum/unit_test/rig_radials/passive_modules_cannot_be_toggled/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_wearer()
	suit.wearer = wearer
	suit.activated = TRUE
	var/obj/item/rig_module/health_readout/passive = add_module(suit, /obj/item/rig_module/health_readout)
	TEST_ASSERT_EQUAL(passive.toggleable, FALSE, "The articulated spine, a passive module, is toggleable.")

	suit.toggle_module(passive, wearer)
	TEST_ASSERT_EQUAL(passive.activated, FALSE, "Toggling an inactive passive module switched it on.")

	passive.activated = TRUE
	suit.toggle_module(passive, wearer)
	TEST_ASSERT_EQUAL(passive.activated, TRUE, "Toggling an active passive module switched it off.")
	TEST_ASSERT_EQUAL(passive.manual_disabled, FALSE, "Toggling a passive module marked it as manually disabled.")

/datum/unit_test/rig_radials/passive_modules_are_not_in_the_radial_choices/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/passive = add_module(suit, /obj/item/rig_module/health_readout)
	var/obj/item/rig_module/switchable = add_module(suit, /obj/item/rig_module/speed_boost)

	var/list/choices = suit.get_module_radial_choices()
	TEST_ASSERT_EQUAL(choices.len, 1, "A suit with one passive and one switchable module did not offer exactly one radial choice.")
	TEST_ASSERT_EQUAL(choices[1][1], switchable, "The radial choice is not the switchable module.")
	for(var/list/choice in choices) //Each choice is list(module, icon, label), never a bare module.
		TEST_ASSERT(choice[1] != passive, "The passive module is among the radial choices.")

/datum/unit_test/rig_radials/nothing_switchable_gives_no_radial_choices/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_wearer()
	suit.forceMove(wearer)
	suit.wearer = wearer
	wearer.wear_suit = suit
	suit.activated = TRUE
	TEST_ASSERT_EQUAL(suit.get_module_radial_choices().len, 0, "A suit with no modules offered radial choices.") //No modules at all

	add_module(suit, /obj/item/rig_module/health_readout)
	TEST_ASSERT_EQUAL(suit.get_module_radial_choices().len, 0, "A suit with only a passive module offered radial choices.") //Only passive modules

	suit.toggle_module_menu(wearer) //Must warn and return instead of opening an empty menu (would hang the test otherwise)

/datum/unit_test/rig_radials/radial_icons_fall_back_to_the_generic_state/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/known = add_module(suit, /obj/item/rig_module/speed_boost)
	var/obj/item/rig_module/unknown = add_module(suit)
	unknown.radial_icon_state = "no_such_state"

	var/list/choices = suit.get_module_radial_choices()
	TEST_ASSERT_EQUAL(choices.len, 2, "A suit with two switchable modules did not offer two radial choices.")
	TEST_ASSERT_EQUAL(choices[1][1], known, "The first radial choice is not the first module installed.")
	TEST_ASSERT_EQUAL(choices[1][2].icon_state, "speed_off", "An inactive speed module does not show its own off sprite.")
	TEST_ASSERT_EQUAL(choices[2][2].icon_state, "module", "A module whose off sprite is missing does not fall back to the generic module sprite.")

	known.activated = TRUE
	unknown.activated = TRUE
	choices = suit.get_module_radial_choices()
	TEST_ASSERT_EQUAL(choices[1][2].icon_state, "speed_on", "An active speed module does not show its own on sprite.")
	TEST_ASSERT_EQUAL(choices[2][2].icon_state, "module", "A module whose on sprite is missing does not fall back to the generic module sprite.") //Same generic state while on, no tint
	TEST_ASSERT_EQUAL(choices[2][2].color, null, "The generic module sprite is tinted while its module is on.")

	var/obj/item/rig_module/no_prefix = add_module(suit)
	no_prefix.radial_icon_state = null
	choices = suit.get_module_radial_choices()
	TEST_ASSERT_EQUAL(choices[3][2].icon_state, "module", "A module with no radial icon state does not use the generic module sprite.")

/datum/unit_test/rig_radials/muscle_tissue_restores_canremove_without_a_wearer/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_wearer()
	suit.wearer = wearer
	var/obj/item/rig_module/muscle_tissue/muscle = add_module(suit, /obj/item/rig_module/muscle_tissue)
	muscle.activated = TRUE
	suit.canremove = FALSE

	suit.wearer = null
	muscle.deactivate()
	TEST_ASSERT_EQUAL(muscle.activated, FALSE, "Muscle tissue did not deactivate with nobody wearing the suit.")
	TEST_ASSERT_EQUAL(suit.canremove, TRUE, "Muscle tissue deactivated with nobody wearing the suit left the suit locked on.")

/datum/unit_test/rig_radials/glued_rig_stays_on_when_muscle_tissue_is_toggled_off/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_wearer()
	suit.wearer = wearer
	var/obj/item/rig_module/muscle_tissue/muscle = add_module(suit, /obj/item/rig_module/muscle_tissue)
	muscle.activated = TRUE
	suit.activated = TRUE
	suit.glue_act(1 SECONDS, GLUE_STATE_PERMA)
	TEST_ASSERT_EQUAL(suit.canremove, FALSE, "Permanent superglue did not stop the suit from being removed.")

	suit.toggle_module(muscle, wearer)
	TEST_ASSERT_EQUAL(muscle.activated, FALSE, "Toggling active muscle tissue did not switch it off.")
	TEST_ASSERT_EQUAL(suit.canremove, FALSE, "Switching muscle tissue off made a permanently glued suit removable.")

/datum/unit_test/rig_radials/temporarily_glued_rig_stays_on_when_muscle_tissue_is_toggled_off/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_wearer()
	suit.wearer = wearer
	var/obj/item/rig_module/muscle_tissue/muscle = add_module(suit, /obj/item/rig_module/muscle_tissue)
	muscle.activated = TRUE
	suit.activated = TRUE
	suit.glue_act(1 SECONDS, GLUE_STATE_TEMP)
	TEST_ASSERT_EQUAL(suit.current_glue_state, GLUE_STATE_TEMP, "Temporary superglue did not glue the suit temporarily.")
	TEST_ASSERT_EQUAL(suit.canremove, FALSE, "Temporary superglue did not stop the suit from being removed.")

	suit.toggle_module(muscle, wearer)
	TEST_ASSERT_EQUAL(muscle.activated, FALSE, "Toggling active muscle tissue did not switch it off.")
	TEST_ASSERT_EQUAL(suit.canremove, FALSE, "Switching muscle tissue off made a temporarily glued suit removable.")

/datum/unit_test/rig_radials/unglued_rig_can_be_removed_when_muscle_tissue_is_toggled_off/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_wearer()
	suit.wearer = wearer
	var/obj/item/rig_module/muscle_tissue/muscle = add_module(suit, /obj/item/rig_module/muscle_tissue)
	muscle.activated = TRUE
	suit.activated = TRUE
	suit.canremove = FALSE

	suit.toggle_module(muscle, wearer)
	TEST_ASSERT_EQUAL(muscle.activated, FALSE, "Toggling active muscle tissue did not switch it off.")
	TEST_ASSERT_EQUAL(suit.canremove, TRUE, "Switching muscle tissue off left an unglued suit locked on.")

/datum/unit_test/rig_radials/glued_rig_stays_on_when_muscle_tissue_deactivates_without_a_wearer/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/muscle_tissue/muscle = add_module(suit, /obj/item/rig_module/muscle_tissue)
	muscle.activated = TRUE
	suit.glue_act(1 SECONDS, GLUE_STATE_PERMA)
	TEST_ASSERT_EQUAL(suit.canremove, FALSE, "Permanent superglue did not stop the suit from being removed.")

	suit.wearer = null
	muscle.deactivate()
	TEST_ASSERT_EQUAL(muscle.activated, FALSE, "Muscle tissue did not deactivate with nobody wearing the suit.")
	TEST_ASSERT_EQUAL(suit.canremove, FALSE, "Muscle tissue deactivated with nobody wearing the suit made a permanently glued suit removable.")

/datum/unit_test/rig_radials/glued_rig_stays_on_when_the_suit_is_deactivated/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_wearer()
	suit.forceMove(wearer)
	suit.wearer = wearer
	wearer.wear_suit = suit
	var/obj/item/rig_module/muscle_tissue/muscle = add_module(suit, /obj/item/rig_module/muscle_tissue)
	muscle.activated = TRUE
	suit.activated = TRUE
	suit.glue_act(1 SECONDS, GLUE_STATE_PERMA)
	TEST_ASSERT_EQUAL(suit.canremove, FALSE, "Permanent superglue did not stop the suit from being removed.")

	suit.deactivate_suit(FALSE)
	TEST_ASSERT_EQUAL(suit.activated, FALSE, "The suit did not unseal.")
	TEST_ASSERT_EQUAL(muscle.activated, FALSE, "Unsealing the suit left its muscle tissue active.")
	TEST_ASSERT_EQUAL(suit.canremove, FALSE, "Unsealing the suit made a permanently glued suit removable.")

/datum/unit_test/rig_radials/muscle_tissue_removes_hulk_from_a_wearer/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_wearer()
	suit.wearer = wearer
	var/obj/item/rig_module/muscle_tissue/muscle = add_module(suit, /obj/item/rig_module/muscle_tissue)

	muscle.activate()
	TEST_ASSERT_EQUAL(muscle.activated, TRUE, "Muscle tissue did not activate.")
	var/has_hulk = (M_HULK in wearer.mutations)
	TEST_ASSERT_EQUAL(has_hulk, TRUE, "Active muscle tissue did not give its wearer hulk.")
	TEST_ASSERT_EQUAL(suit.canremove, FALSE, "Active muscle tissue did not lock the suit on.")

	muscle.deactivate()
	TEST_ASSERT_EQUAL(muscle.activated, FALSE, "Muscle tissue did not deactivate.")
	has_hulk = (M_HULK in wearer.mutations)
	TEST_ASSERT_EQUAL(has_hulk, FALSE, "Deactivated muscle tissue left its wearer with hulk.")
	TEST_ASSERT_EQUAL(suit.canremove, TRUE, "Deactivated muscle tissue left the suit locked on.")

/datum/unit_test/rig_radials/unglue_does_not_clear_active_muscle_tissue_lock/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_wearer()
	suit.wearer = wearer
	var/obj/item/rig_module/muscle_tissue/muscle = add_module(suit, /obj/item/rig_module/muscle_tissue)
	muscle.activate()
	TEST_ASSERT_EQUAL(muscle.activated, TRUE, "Muscle tissue did not activate.")
	TEST_ASSERT_EQUAL(suit.canremove, FALSE, "Active muscle tissue did not lock the suit on.")
	suit.glue_act(1 SECONDS, GLUE_STATE_TEMP)
	TEST_ASSERT_EQUAL(suit.current_glue_state, GLUE_STATE_TEMP, "Temporary superglue did not glue the suit temporarily.")
	TEST_ASSERT_EQUAL(suit.canremove, FALSE, "Temporary superglue did not stop the suit from being removed.")

	suit.unglue()
	TEST_ASSERT_EQUAL(suit.current_glue_state, GLUE_STATE_NONE, "Temporary superglue did not wear off.")
	TEST_ASSERT_EQUAL(suit.canremove, FALSE, "Temporary superglue wearing off unlocked the suit while muscle tissue was active.")
	TEST_ASSERT_EQUAL(muscle.activated, TRUE, "Superglue wearing off deactivated the muscle tissue module.")

	muscle.deactivate()
	TEST_ASSERT_EQUAL(muscle.activated, FALSE, "Muscle tissue did not deactivate.")
	TEST_ASSERT_EQUAL(suit.canremove, TRUE, "Turning muscle tissue off after the glue wore off left the suit locked on.")

/datum/unit_test/rig_radials/unglue_still_unlocks_a_plain_rig/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	suit.glue_act(1 SECONDS, GLUE_STATE_TEMP)
	TEST_ASSERT_EQUAL(suit.current_glue_state, GLUE_STATE_TEMP, "Temporary superglue did not glue the suit temporarily.")
	TEST_ASSERT_EQUAL(suit.canremove, FALSE, "Temporary superglue did not stop the suit from being removed.")

	suit.unglue()
	TEST_ASSERT_EQUAL(suit.current_glue_state, GLUE_STATE_NONE, "Temporary superglue did not wear off.")
	TEST_ASSERT_EQUAL(suit.canremove, TRUE, "Temporary superglue wearing off left a plain rig locked on.")
