// Rigsuit radial module toggles: manual_disabled survives reseals, passive
// modules cannot be toggled, and icons fall back to the generic module sprite.

/datum/unit_test/rig_radials/start()

/datum/unit_test/rig_radials/proc/make_suit()
	var/obj/item/clothing/suit/space/rig/suit = new(run_loc_bottom_left)
	return suit

/datum/unit_test/rig_radials/proc/make_wearer()
	var/mob/living/carbon/human/wearer = new(run_loc_bottom_left)
	return wearer

/datum/unit_test/rig_radials/proc/add_module(var/obj/item/clothing/suit/space/rig/suit, var/module_type = /obj/item/rig_module)
	var/obj/item/rig_module/module = new module_type(suit)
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
	assert_eq(module.activated, FALSE)
	assert_eq(module.manual_disabled, TRUE)

/datum/unit_test/rig_radials/toggling_a_module_back_on_clears_manual_disabled/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_wearer()
	suit.wearer = wearer
	var/obj/item/rig_module/module = add_module(suit)
	module.manual_disabled = TRUE
	suit.activated = TRUE

	suit.toggle_module(module, wearer)
	assert_eq(module.activated, TRUE)
	assert_eq(module.manual_disabled, FALSE)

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
	assert_eq(switched_off.activated, FALSE)
	assert_eq(untouched.activated, TRUE)
	assert_eq(suit.activated, TRUE)

/datum/unit_test/rig_radials/passive_modules_cannot_be_toggled/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_wearer()
	suit.wearer = wearer
	suit.activated = TRUE
	var/obj/item/rig_module/health_readout/passive = add_module(suit, /obj/item/rig_module/health_readout)
	assert_eq(passive.toggleable, FALSE)

	suit.toggle_module(passive, wearer)
	assert_eq(passive.activated, FALSE)

	passive.activated = TRUE
	suit.toggle_module(passive, wearer)
	assert_eq(passive.activated, TRUE)
	assert_eq(passive.manual_disabled, FALSE)

/datum/unit_test/rig_radials/passive_modules_are_not_in_the_radial_choices/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/passive = add_module(suit, /obj/item/rig_module/health_readout)
	var/obj/item/rig_module/switchable = add_module(suit, /obj/item/rig_module/speed_boost)

	var/list/choices = suit.get_module_radial_choices()
	assert_eq(choices.len, 1)
	assert_eq(choices[1][1], switchable)
	assert_eq(choices.Find(passive), 0)

/datum/unit_test/rig_radials/nothing_switchable_gives_no_radial_choices/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_wearer()
	suit.forceMove(wearer)
	suit.wearer = wearer
	wearer.wear_suit = suit
	suit.activated = TRUE
	assert_eq(suit.get_module_radial_choices().len, 0) //No modules at all

	add_module(suit, /obj/item/rig_module/health_readout)
	assert_eq(suit.get_module_radial_choices().len, 0) //Only passive modules

	suit.toggle_module_menu(wearer) //Must warn and return instead of opening an empty menu (would hang the test otherwise)

/datum/unit_test/rig_radials/radial_icons_fall_back_to_the_generic_state/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/known = add_module(suit, /obj/item/rig_module/speed_boost)
	var/obj/item/rig_module/unknown = add_module(suit)
	unknown.radial_icon_state = "no_such_state"

	var/list/choices = suit.get_module_radial_choices()
	assert_eq(choices.len, 2)
	assert_eq(choices[1][1], known)
	assert_eq(choices[1][2].icon_state, "speed_off")
	assert_eq(choices[2][2].icon_state, "module")

	known.activated = TRUE
	unknown.activated = TRUE
	choices = suit.get_module_radial_choices()
	assert_eq(choices[1][2].icon_state, "speed_on")
	assert_eq(choices[2][2].icon_state, "module") //Same generic state while on, no tint
	assert_eq(choices[2][2].color, null)

	var/obj/item/rig_module/no_prefix = add_module(suit)
	no_prefix.radial_icon_state = null
	choices = suit.get_module_radial_choices()
	assert_eq(choices[3][2].icon_state, "module")

/datum/unit_test/rig_radials/muscle_tissue_restores_canremove_without_a_wearer/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_wearer()
	suit.wearer = wearer
	var/obj/item/rig_module/muscle_tissue/muscle = add_module(suit, /obj/item/rig_module/muscle_tissue)
	muscle.activated = TRUE
	suit.canremove = FALSE

	suit.wearer = null
	muscle.deactivate()
	assert_eq(muscle.activated, FALSE)
	assert_eq(suit.canremove, TRUE)

/datum/unit_test/rig_radials/glued_rig_stays_on_when_muscle_tissue_is_toggled_off/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_wearer()
	suit.wearer = wearer
	var/obj/item/rig_module/muscle_tissue/muscle = add_module(suit, /obj/item/rig_module/muscle_tissue)
	muscle.activated = TRUE
	suit.activated = TRUE
	suit.glue_act(1 SECONDS, GLUE_STATE_PERMA)
	assert_eq(suit.canremove, FALSE)

	suit.toggle_module(muscle, wearer)
	assert_eq(muscle.activated, FALSE)
	assert_eq(suit.canremove, FALSE)

/datum/unit_test/rig_radials/temporarily_glued_rig_stays_on_when_muscle_tissue_is_toggled_off/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_wearer()
	suit.wearer = wearer
	var/obj/item/rig_module/muscle_tissue/muscle = add_module(suit, /obj/item/rig_module/muscle_tissue)
	muscle.activated = TRUE
	suit.activated = TRUE
	suit.glue_act(1 SECONDS, GLUE_STATE_TEMP)
	assert_eq(suit.current_glue_state, GLUE_STATE_TEMP)
	assert_eq(suit.canremove, FALSE)

	suit.toggle_module(muscle, wearer)
	assert_eq(muscle.activated, FALSE)
	assert_eq(suit.canremove, FALSE)

/datum/unit_test/rig_radials/unglued_rig_can_be_removed_when_muscle_tissue_is_toggled_off/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_wearer()
	suit.wearer = wearer
	var/obj/item/rig_module/muscle_tissue/muscle = add_module(suit, /obj/item/rig_module/muscle_tissue)
	muscle.activated = TRUE
	suit.activated = TRUE
	suit.canremove = FALSE

	suit.toggle_module(muscle, wearer)
	assert_eq(muscle.activated, FALSE)
	assert_eq(suit.canremove, TRUE)

/datum/unit_test/rig_radials/glued_rig_stays_on_when_muscle_tissue_deactivates_without_a_wearer/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/muscle_tissue/muscle = add_module(suit, /obj/item/rig_module/muscle_tissue)
	muscle.activated = TRUE
	suit.glue_act(1 SECONDS, GLUE_STATE_PERMA)
	assert_eq(suit.canremove, FALSE)

	suit.wearer = null
	muscle.deactivate()
	assert_eq(muscle.activated, FALSE)
	assert_eq(suit.canremove, FALSE)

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
	assert_eq(suit.canremove, FALSE)

	suit.deactivate_suit(FALSE)
	assert_eq(suit.activated, FALSE)
	assert_eq(muscle.activated, FALSE)
	assert_eq(suit.canremove, FALSE)

/datum/unit_test/rig_radials/muscle_tissue_removes_hulk_from_a_wearer/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_wearer()
	suit.wearer = wearer
	var/obj/item/rig_module/muscle_tissue/muscle = add_module(suit, /obj/item/rig_module/muscle_tissue)

	muscle.activate()
	assert_eq(muscle.activated, TRUE)
	var/has_hulk = (M_HULK in wearer.mutations)
	assert_eq(has_hulk, TRUE)
	assert_eq(suit.canremove, FALSE)

	muscle.deactivate()
	assert_eq(muscle.activated, FALSE)
	has_hulk = (M_HULK in wearer.mutations)
	assert_eq(has_hulk, FALSE)
	assert_eq(suit.canremove, TRUE)
