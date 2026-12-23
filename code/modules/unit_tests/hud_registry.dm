// The screen object registry of /datum/hud (see /datum/hud/proc/add_screen_object). The HUD is built without a client
// here: its constructor only sets the registry up when there is no client, and add_screen_object() does not need one.

/datum/unit_test/hud_registry
	abstract_type = /datum/unit_test/hud_registry

/// An object made by add_screen_object() leaves the registry, its group and the var that held it when it is deleted.
/datum/unit_test/hud_registry/delete_clears_registry/start()
	var/mob/living/carbon/human/test_mob = allocate(/mob/living/carbon/human)
	var/datum/hud/test_hud = allocate(/datum/hud, test_mob)

	var/obj/abstract/screen/test_screen = test_hud.add_screen_object(/obj/abstract/screen/health, "health", HUD_GROUP_INFO, null, null, FALSE, &test_mob.healths)
	TEST_ASSERT_EQUAL(test_hud.screen_objects["health"], test_screen, "the object was not registered under its key")
	TEST_ASSERT(test_screen in test_hud.screen_groups[HUD_GROUP_INFO], "the object was not put in its group")
	TEST_ASSERT_EQUAL(test_mob.healths, test_screen, "the var pointer was not set to the object")

	qdel(test_screen)
	TEST_ASSERT_NULL(test_hud.screen_objects["health"], "the deleted object is still registered under its key")
	TEST_ASSERT(!(test_screen in test_hud.screen_groups[HUD_GROUP_INFO]), "the deleted object is still in its group")
	TEST_ASSERT_NULL(test_mob.healths, "the var that held the deleted object was not cleared")

/// A zone selector made with clear_var FALSE (human, monkey, robot, slime, hologram) leaves mob.zone_sel alone when it
/// is deleted. Combat code keeps reading zone_sel.selecting for a possessed NPC after the player ghosted.
/datum/unit_test/hud_registry/delete_keeps_var_when_not_cleared/start()
	var/mob/living/carbon/human/test_mob = allocate(/mob/living/carbon/human)
	var/datum/hud/test_hud = allocate(/datum/hud, test_mob)

	var/obj/abstract/screen/test_screen = test_hud.add_screen_object(/obj/abstract/screen/zone_sel, "zone_sel", HUD_GROUP_INFO, null, null, FALSE, &test_mob.zone_sel, FALSE)
	TEST_ASSERT_EQUAL(test_mob.zone_sel, test_screen, "the var pointer was not set to the object")

	qdel(test_screen)
	TEST_ASSERT_NULL(test_hud.screen_objects["zone_sel"], "the deleted object is still registered under its key")
	TEST_ASSERT_EQUAL(test_mob.zone_sel, test_screen, "deleting the object cleared a var that was not meant to be cleared")
	test_mob.zone_sel = null

/// The helper for the zone selector passes the flag on.
/datum/unit_test/hud_registry/zone_selector_flag/start()
	var/mob/living/carbon/human/test_mob = allocate(/mob/living/carbon/human)
	var/datum/hud/test_hud = allocate(/datum/hud, test_mob)

	var/obj/abstract/screen/zone_sel/kept = test_hud.add_zone_selector(null, FALSE, FALSE)
	TEST_ASSERT_NULL(kept.pointer_to_var, "add_zone_selector(clear_var = FALSE) still made the object clear the var")
	var/obj/abstract/screen/zone_sel/cleared = test_hud.add_zone_selector()
	TEST_ASSERT_NOTNULL(cleared.pointer_to_var, "add_zone_selector() did not make the object clear the var")

	qdel(cleared)
	TEST_ASSERT_NULL(test_mob.zone_sel, "the var that held the deleted zone selector was not cleared")

/// An object that was replaced under its key is only unregistered. Deleting it later must not clear the var that now
/// holds the new object.
/datum/unit_test/hud_registry/replaced_object_keeps_var/start()
	var/mob/living/carbon/human/test_mob = allocate(/mob/living/carbon/human)
	var/datum/hud/test_hud = allocate(/datum/hud, test_mob)

	var/obj/abstract/screen/old_screen = test_hud.add_screen_object(/obj/abstract/screen/health, "health", HUD_GROUP_INFO, null, null, FALSE, &test_mob.healths)
	var/obj/abstract/screen/new_screen = test_hud.add_screen_object(/obj/abstract/screen/health, "health", HUD_GROUP_INFO, null, null, FALSE, &test_mob.healths)
	TEST_ASSERT_EQUAL(test_hud.screen_objects["health"], new_screen, "the new object does not hold the key")
	TEST_ASSERT(!(old_screen in test_hud.screen_groups[HUD_GROUP_INFO]), "the replaced object is still in its group")
	TEST_ASSERT_NULL(old_screen.registered_hud, "the replaced object still points to the HUD")
	TEST_ASSERT_NULL(old_screen.pointer_to_var, "the replaced object still has its var pointer")

	qdel(old_screen)
	TEST_ASSERT_EQUAL(test_mob.healths, new_screen, "deleting the replaced object cleared the var of the new one")
	TEST_ASSERT_EQUAL(test_hud.screen_objects["health"], new_screen, "deleting the replaced object removed the new one from the registry")

/// Hands that are rebuilt (see /datum/hud/proc/update_hand_icons) are taken out of the registry and the hand list.
/datum/unit_test/hud_registry/remove_screen_object/start()
	var/mob/living/carbon/human/test_mob = allocate(/mob/living/carbon/human)
	var/datum/hud/test_hud = allocate(/datum/hud, test_mob)

	var/obj/abstract/screen/inventory/hand = test_hud.add_screen_object(/obj/abstract/screen/inventory/held_item, "hand_1", HUD_GROUP_STATIC)
	test_hud.hand_hud_objects += hand
	test_hud.remove_screen_object(hand)
	TEST_ASSERT_NULL(test_hud.screen_objects["hand_1"], "the removed object is still registered")
	TEST_ASSERT(!(hand in test_hud.screen_groups[HUD_GROUP_STATIC]), "the removed object is still in its group")
	TEST_ASSERT(!(hand in test_hud.hand_hud_objects), "the removed object is still in the hand list")
	qdel(hand)