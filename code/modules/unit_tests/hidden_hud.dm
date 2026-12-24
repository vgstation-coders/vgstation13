//Items worn in the slots F12 hides have to stay hidden when they're redrawn, and come back with the rest of the HUD.
/datum/unit_test/hidden_hud/start()
	var/mob/living/carbon/human/wearer = EASY_ALLOCATE()
	wearer.hud_used = new /datum/hud(wearer) //Login() makes it, and nobody is connected.
	var/obj/item/bag = allocate(/obj/item/weapon/storage/backpack)
	var/obj/item/toolbelt = allocate(/obj/item/weapon/storage/belt/utility)
	var/obj/item/pda = allocate(/obj/item/device/pda)

	wearer.hud_used.hud_shown = FALSE
	wearer.equip_to_slot(bag, slot_back)
	wearer.equip_to_slot(toolbelt, slot_belt)
	wearer.equip_to_slot(pda, slot_wear_id)
	for(var/obj/item/worn in list(bag, toolbelt, pda))
		TEST_ASSERT_NULL(worn.screen_loc, "[worn] was put on the screen while the HUD was hidden.")

	wearer.hud_used.hud_shown = TRUE
	wearer.update_icons()
	TEST_ASSERT_EQUAL(bag.screen_loc, ui_back, "The bag didn't come back with the HUD.")
	TEST_ASSERT_EQUAL(toolbelt.screen_loc, ui_belt, "The belt didn't come back with the HUD.")
	TEST_ASSERT_EQUAL(pda.screen_loc, ui_id, "The PDA didn't come back with the HUD.")
