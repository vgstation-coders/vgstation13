// The HUD is built without a client: its constructor only sets the registry up then, and add_screen_object() needs no client.

/datum/unit_test/hud_registry
	abstract_type = /datum/unit_test/hud_registry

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

/// A zone selector made with clear_var FALSE (human, monkey, robot, slime, hologram, grinch) leaves mob.zone_sel alone when it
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

/// adding, other and hotkeybuttons are the same list objects as the entries of screen_groups, and stay so.
/datum/unit_test/hud_registry/group_aliases/start()
	var/mob/living/carbon/human/test_mob = allocate(/mob/living/carbon/human)
	var/datum/hud/test_hud = allocate(/datum/hud, test_mob)

	TEST_ASSERT(test_hud.adding == test_hud.screen_groups[HUD_GROUP_STATIC], "adding is not the list of the static group")
	TEST_ASSERT(test_hud.other == test_hud.screen_groups[HUD_GROUP_TOGGLEABLE_INVENTORY], "other is not the list of the toggleable inventory group")
	TEST_ASSERT(test_hud.hotkeybuttons == test_hud.screen_groups[HUD_GROUP_HOTKEYS], "hotkeybuttons is not the list of the hotkeys group")

	var/obj/abstract/screen/static_screen = test_hud.add_screen_object(/obj/abstract/screen/drop, "drop", HUD_GROUP_STATIC)
	var/obj/abstract/screen/other_screen = test_hud.add_screen_object(/obj/abstract/screen/inventory, "boots", HUD_GROUP_TOGGLEABLE_INVENTORY)
	var/obj/abstract/screen/hotkey_screen = test_hud.add_screen_object(/obj/abstract/screen/resist, "resist", HUD_GROUP_HOTKEYS)
	TEST_ASSERT(static_screen in test_hud.adding, "adding does not hold the static object")
	TEST_ASSERT(other_screen in test_hud.other, "other does not hold the toggleable inventory object")
	TEST_ASSERT(hotkey_screen in test_hud.hotkeybuttons, "hotkeybuttons does not hold the hotkey object")
	TEST_ASSERT(test_hud.adding == test_hud.screen_groups[HUD_GROUP_STATIC], "adding stopped being the static group list")

	test_hud.remove_screen_object(static_screen)
	TEST_ASSERT(!(static_screen in test_hud.adding), "adding still holds the removed object")
	qdel(static_screen)
	qdel(other_screen)
	qdel(hotkey_screen)

/// Adding an object again under its own key keeps it in its group once.
/datum/unit_test/hud_registry/readd_same_key/start()
	var/mob/living/carbon/human/test_mob = allocate(/mob/living/carbon/human)
	var/datum/hud/test_hud = allocate(/datum/hud, test_mob)

	var/obj/abstract/screen/test_screen = test_hud.add_screen_object(/obj/abstract/screen/health, "health", HUD_GROUP_INFO)
	test_hud.add_screen_object(test_screen, "health", HUD_GROUP_INFO)
	var/count = 0
	for(var/obj/abstract/screen/S in test_hud.screen_groups[HUD_GROUP_INFO])
		if(S == test_screen)
			count++
	TEST_ASSERT_EQUAL(count, 1, "the object is in its group [count] times")
	TEST_ASSERT_EQUAL(test_hud.screen_objects["health"], test_screen, "the object lost its key")
	qdel(test_screen)

/// F12 and the pop-up inventory move the worn items by their slot group, and no client is needed for that.
/datum/unit_test/hud_registry/update_inventory_slots/start()
	var/mob/living/carbon/human/test_mob = allocate(/mob/living/carbon/human)
	var/datum/hud/test_hud = allocate(/datum/hud, test_mob)
	test_hud.add_inventory_slot(new /datum/inventory_slot/uniform)
	test_hud.add_inventory_slot(new /datum/inventory_slot/belt)

	var/obj/item/clothing/under/color/grey/jumpsuit = allocate(/obj/item/clothing/under/color/grey)
	var/obj/item/weapon/storage/belt/utility/belt = allocate(/obj/item/weapon/storage/belt/utility)
	test_mob.equip_to_slot_or_del(jumpsuit, slot_w_uniform)
	test_mob.equip_to_slot_or_del(belt, slot_belt)

	test_hud.hud_shown = TRUE
	test_hud.inventory_shown = TRUE
	test_hud.update_inventory_slots()
	TEST_ASSERT_EQUAL(jumpsuit.screen_loc, ui_iclothing, "the jumpsuit is not on its button with the HUD shown")
	TEST_ASSERT_EQUAL(belt.screen_loc, ui_belt, "the belt is not on its button with the HUD shown")

	test_hud.inventory_shown = FALSE
	test_hud.update_inventory_slots()
	TEST_ASSERT_NULL(jumpsuit.screen_loc, "the jumpsuit stayed on screen with the pop-up inventory closed")
	TEST_ASSERT_EQUAL(belt.screen_loc, ui_belt, "the belt left the screen with the pop-up inventory closed")

	test_hud.hud_shown = FALSE
	test_hud.update_inventory_slots()
	TEST_ASSERT_NULL(jumpsuit.screen_loc, "the jumpsuit stayed on screen with the HUD hidden")
	TEST_ASSERT_NULL(belt.screen_loc, "the belt stayed on screen with the HUD hidden")

	test_hud.inventory_shown = TRUE
	test_hud.update_inventory_slots()
	TEST_ASSERT_NULL(jumpsuit.screen_loc, "the jumpsuit came back while the HUD is hidden")
	TEST_ASSERT_NULL(belt.screen_loc, "the belt came back while the HUD is hidden")

	test_hud.hud_shown = TRUE
	test_hud.update_inventory_slots(list(HUD_GROUP_STATIC))
	TEST_ASSERT_EQUAL(belt.screen_loc, ui_belt, "the groups argument skipped the static slot")
	TEST_ASSERT_EQUAL(jumpsuit.screen_loc, null, "the groups argument moved a slot of another group")

/// Deleting the HUD detaches every object that is registered in it.
/datum/unit_test/hud_registry/hud_destroy_clears_registered_hud/start()
	var/mob/living/carbon/human/test_mob = allocate(/mob/living/carbon/human)
	var/datum/hud/test_hud = new /datum/hud(test_mob)
	var/list/screens = list()
	screens += test_hud.add_screen_object(/obj/abstract/screen/health, "health", HUD_GROUP_INFO, null, null, FALSE, &test_mob.healths)
	screens += test_hud.add_screen_object(/obj/abstract/screen/drop, "drop", HUD_GROUP_STATIC)
	screens += test_hud.add_screen_object(/obj/abstract/screen/inventory, "boots", HUD_GROUP_TOGGLEABLE_INVENTORY)
	screens += test_hud.add_screen_object(/obj/abstract/screen/resist, "resist", HUD_GROUP_HOTKEYS)
	for(var/obj/abstract/screen/S in screens)
		TEST_ASSERT_EQUAL(S.registered_hud, test_hud, "[S.hud_key] does not point to its HUD")

	qdel(test_hud)
	for(var/obj/abstract/screen/S in screens)
		TEST_ASSERT_NULL(S.registered_hud, "[S.hud_key] still points to the deleted HUD")
		qdel(S)
